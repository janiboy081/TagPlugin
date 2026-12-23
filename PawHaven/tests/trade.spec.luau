local STORE, LEDGER = "PlayerData_v1", "TradeLedger"
local ANNA, BEN, CLEO = 11, 12, 13

-- Helpers -----------------------------------------------------------------------------------------

local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

local function dataOf(sim, player)
	return sim:Require("Services.DataService").Get(player)
end

local function addPlayer(sim, name, id)
	local player = sim:AddPlayer(name, id)
	local data = dataOf(sim, player)
	assert(data, name .. " has no data")
	data.Flags.TradePlaytime = 100000
	return player
end

local function givePet(sim, player, petId, options)
	options = options or {}
	options.Origin = options.Origin or "test"
	local pet = sim:Require("Services.PetService").Create(player, petId, options)
	assert(pet, "could not create " .. petId)
	return pet.Uid
end

local function call(sim, player, name, ...)
	local ok, result = sim:Call(player, name, ...)
	assert(ok, `{name} by {player.Name} refused: {result}`)
	return result
end

local function refused(sim, player, name, ...)
	local ok, message = sim:Call(player, name, ...)
	assert(not ok, `{name} should have been refused`)
	assert(type(message) == "string" and #message > 0, "no message")
	assert(message ~= "Da ist etwas schiefgelaufen.", name .. " raised an error")
	return message
end

local function newSim(Sim, storeData)
	local sim = Sim.new()
	if storeData then
		sim.StoreData = deepCopy(storeData)
		for _, record in sim.StoreData[STORE] or {} do
			record.Lock = nil -- as if the lock of the crashed server had timed out
		end
	end
	sim:StartServer()
	return sim
end

-- Anna and Ben with a few things. Returns sim, anna, ben, { Dragon, Fox, ... uids }
local function pair(Sim)
	local sim = newSim(Sim)
	local anna, ben = addPlayer(sim, "Anna", ANNA), addPlayer(sim, "Ben", BEN)
	local uids = {
		Puppy = givePet(sim, anna, "puppy", { Xp = 500 }),
		Kitten = givePet(sim, anna, "kitten", { Kind = "Neon" }),
		Bunny = givePet(sim, ben, "bunny"),
	}
	local Inventory = sim:Require("Services.InventoryService")
	Inventory.Add(anna, "toy_ball", 5)
	Inventory.Add(ben, "food_cake", 3)
	for _, player in { anna, ben } do -- so that a crash falls back to these goods
		assert(sim:Await(sim:Require("Services.DataService").SaveNow, player))
	end
	return sim, anna, ben, uids
end

local function startTrade(sim, a, b)
	call(sim, a, "Trade_Request", b.UserId)
	call(sim, b, "Trade_Respond", a.UserId, true)
	return call(sim, a, "Trade_Get")
end

local function revision(sim, player)
	return call(sim, player, "Trade_Get").Revision
end

local function stage(sim, player)
	local state = call(sim, player, "Trade_Get")
	return state and state.Stage
end

local function bothAccept(sim, a, b)
	sim:Advance(3.2)
	call(sim, a, "Trade_Accept", revision(sim, a), true)
	call(sim, b, "Trade_Accept", revision(sim, b), true)
	assert(stage(sim, a) == "Confirming")
end

local function bothConfirm(sim, a, b)
	sim:Advance(5.2)
	call(sim, a, "Trade_Confirm", revision(sim, a))
	call(sim, b, "Trade_Confirm", revision(sim, b))
end

-- Puppy + 2 balls against bunny + 3 cakes
local function standardOffer(sim, anna, ben, uids)
	startTrade(sim, anna, ben)
	call(sim, anna, "Trade_SetPet", uids.Puppy, true)
	call(sim, anna, "Trade_SetItem", "toy_ball", 2)
	call(sim, ben, "Trade_SetPet", uids.Bunny, true)
	call(sim, ben, "Trade_SetItem", "food_cake", 3)
	bothAccept(sim, anna, ben)
end

-- Runs up to the moment in which the second confirmation arrives, without advancing time afterwards.
local function fireLastConfirm(sim, anna, ben)
	sim:Advance(5.2)
	call(sim, anna, "Trade_Confirm", revision(sim, anna))
	local rev = revision(sim, ben)
	local remote = sim.Shared:FindFirstChild("NetRemotes"):FindFirstChild("Trade_Confirm")
	local handler = rawget(remote, "_raw").props.OnServerInvoke
	sim.task.spawn(function()
		assert(handler(ben, rev))
	end)
end

local function tally(datas)
	local pets, items = {}, {}
	local function addAll(petMap, itemMap)
		for uid in petMap do
			pets[uid] = (pets[uid] or 0) + 1
		end
		for id, count in itemMap do
			items[id] = (items[id] or 0) + count
		end
	end
	for _, data in datas do
		addAll(data.Pets, data.Inventory)
		if data.PendingTrade then
			addAll(data.PendingTrade.Give.Pets, data.PendingTrade.Give.Items)
		end
	end
	return pets, items
end

-- Total goods must be the same, every uid must exist exactly once.
local function assertSame(before, after, label)
	local petsBefore, itemsBefore = tally(before)
	local petsAfter, itemsAfter = tally(after)
	for uid in petsBefore do
		assert(petsAfter[uid] == 1, `{label}: pet {uid} exists {petsAfter[uid] or 0} times`)
	end
	for uid in petsAfter do
		assert(petsBefore[uid], `{label}: pet {uid} appeared`)
	end
	for id in table.clone(itemsBefore) do
		assert(itemsBefore[id] == itemsAfter[id], `{label}: {id} {itemsBefore[id]} -> {itemsAfter[id]}`)
	end
	for id in itemsAfter do
		assert(itemsBefore[id], `{label}: {id} appeared`)
	end
end

-- "swapped" or "original"; anything in between fails.
local function outcome(annaData, benData, uids, label)
	assert(annaData.PendingTrade == nil and benData.PendingTrade == nil, label .. ": escrow left")
	local swapped = annaData.Pets[uids.Bunny] ~= nil
	local function check(condition, what)
		assert(condition, `{label}: half a trade ({what}, swapped={swapped})`)
	end
	check((benData.Pets[uids.Puppy] ~= nil) == swapped, "puppy at Ben")
	check((annaData.Pets[uids.Puppy] ~= nil) == not swapped, "puppy at Anna")
	check((benData.Pets[uids.Bunny] ~= nil) == not swapped, "bunny at Ben")
	check((annaData.Inventory.toy_ball or 0) == (if swapped then 3 else 5), "balls of Anna")
	check((benData.Inventory.toy_ball or 0) == (if swapped then 2 else 0), "balls of Ben")
	check((annaData.Inventory.food_cake or 0) == (if swapped then 3 else 0), "cakes of Anna")
	check((benData.Inventory.food_cake or 0) == (if swapped then 0 else 3), "cakes of Ben")
	return if swapped then "swapped" else "original"
end

local function liveDatas(sim, players)
	local out = {}
	for _, player in players do
		table.insert(out, deepCopy(dataOf(sim, player)))
	end
	return out
end

local function goneTexts(log, name)
	local out = {}
	for _, entry in log do
		if entry.Name == name then
			table.insert(out, entry.Args[1])
		end
	end
	return out
end

-- Boots a second server on the stored data and loads both players.
local function reload(Sim, storeData, uids, label)
	local sim = newSim(Sim, storeData)
	local anna, ben = sim:AddPlayer("Anna", ANNA), sim:AddPlayer("Ben", BEN)
	local a, b = dataOf(sim, anna), dataOf(sim, ben)
	assert(a and b, label .. ": not loaded")
	return outcome(a, b, uids, label), a, b, sim, anna, ben
end

local STORE_WARNINGS = { "[DataService]", "[Trade] ledger" }

return {
	-- Happy path ----------------------------------------------------------------------------------

	["a complete trade swaps pets and items and is remembered"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local PetService = sim:Require("Services.PetService")
		assert(PetService.Equip(anna, uids.Puppy))
		dataOf(sim, anna).Pets[uids.Puppy].Name = "Bello"
		local completed = {}
		sim:Require("Bus").On("TradeCompleted", function(player, info)
			completed[player.UserId] = info.PartnerId
		end)
		local log = sim:Record(anna)
		local before = liveDatas(sim, { anna, ben })
		standardOffer(sim, anna, ben, uids)
		local state = call(sim, ben, "Trade_Get")
		assert(#state.Partner.Offer == 2 and state.Partner.Offer[1].Name == "Bello")
		assert(state.Partner.Offer[1].Level > 1 and state.Partner.Offer[1].Rarity == "Common")
		assert(state.Partner.Offer[2].Count == 2)
		bothConfirm(sim, anna, ben)
		sim:Advance(2)

		local a, b = dataOf(sim, anna), dataOf(sim, ben)
		assert(outcome(a, b, uids, "live") == "swapped")
		assertSame(before, { a, b }, "live")
		assert(not a.EquippedPets[uids.Puppy] and #PetService.GetEquipped(anna) == 0, "still equipped")
		assert(b.Pets[uids.Puppy].Name == "Bello" and b.Pets[uids.Puppy].Xp == 500 and b.Pets[uids.Puppy].Origin == "trade")
		assert(b.Journal.puppy.Normal and a.Journal.bunny.Normal, "journal")
		assert(completed[ANNA] == BEN and completed[BEN] == ANNA, "bus")
		assert(a.Stats.TradesCompleted == 1 and b.Stats.TradesCompleted == 1)
		local entry = a.TradeHistory[1]
		assert(#a.TradeHistory == 1 and entry.PartnerName == "Ben" and entry.PartnerId == BEN and entry.Time > 0)
		assert(#entry.Given == 2 and #entry.Received == 2 and entry.Received[1].Id == "bunny")
		local ended = goneTexts(log, "Trade_Ended")
		assert(#ended == 1 and ended[1].Result == "Done" and #ended[1].Received == 2)
		assert(stage(sim, anna) == nil)
		assert(not PetService.IsLocked(ben, uids.Puppy))

		-- the new owner can use it, and everything survives a restart
		assert(PetService.Equip(ben, uids.Puppy))
		sim:RemovePlayer(anna)
		sim:RemovePlayer(ben)
		sim:Advance(3)
		local result, a2, b2 = reload(Sim, sim.StoreData, uids, "after restart")
		assert(result == "swapped" and #a2.TradeHistory == 1 and b2.Stats.TradesCompleted == 1)
		sim:AssertClean()
	end,

	["a gift is possible, an empty trade is not"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		startTrade(sim, anna, ben)
		sim:Advance(3.2)
		refused(sim, anna, "Trade_Accept", 1, true)
		call(sim, anna, "Trade_SetPet", uids.Kitten, true)
		bothAccept(sim, anna, ben)
		bothConfirm(sim, anna, ben)
		sim:Advance(2)
		assert(dataOf(sim, ben).Pets[uids.Kitten].Kind == "Neon")
		sim:AssertClean()
	end,

	-- Requests ------------------------------------------------------------------------------------

	["requests: decline, cooldown, expiry, mutual request"] = function(Sim)
		local sim, anna, ben = pair(Sim)
		local log = sim:Record(ben)
		assert(call(sim, anna, "Trade_Request", BEN) == "sent")
		assert(goneTexts(log, "Trade_Incoming")[1].UserId == ANNA)
		call(sim, ben, "Trade_Respond", ANNA, false)
		refused(sim, ben, "Trade_Respond", ANNA, true)
		refused(sim, anna, "Trade_Request", BEN) -- cooldown
		sim:Advance(16)
		call(sim, anna, "Trade_Request", BEN)
		sim:Advance(22)
		assert(#goneTexts(log, "Trade_RequestGone") == 2, "expiry not announced")
		refused(sim, ben, "Trade_Respond", ANNA, true)
		call(sim, anna, "Trade_Request", BEN)
		assert(call(sim, ben, "Trade_Request", ANNA) == "started")
		assert(stage(sim, anna) == "Negotiating" and stage(sim, ben) == "Negotiating")
		sim:AssertClean()
	end,

	["requests: privacy setting, playtime, self, strangers"] = function(Sim)
		local sim, anna, ben = pair(Sim)
		refused(sim, anna, "Trade_Request", ANNA)
		refused(sim, anna, "Trade_Request", 999)
		refused(sim, anna, "Trade_Request", 0 / 0)
		refused(sim, anna, "Trade_Request", "12")
		sim:Advance(1)
		dataOf(sim, ben).Settings.TradeRequests = "Nobody"
		refused(sim, anna, "Trade_Request", BEN)
		dataOf(sim, ben).Settings.TradeRequests = "Friends"
		refused(sim, anna, "Trade_Request", BEN)
		sim:Advance(1)
		local list = call(sim, anna, "Trade_Players")
		assert(#list == 1 and list[1].Status == "Closed")
		local cleo = sim:AddPlayer("Cleo", CLEO)
		sim.Friends[CLEO .. "_" .. BEN] = true
		local message = refused(sim, cleo, "Trade_Request", BEN)
		assert(message:find("Min"), "new accounts must wait: " .. message)
		sim:Advance(301)
		assert(call(sim, cleo, "Trade_Request", BEN) == "sent", "friend refused")
		sim:AssertClean()
	end,

	["only one trade at a time, a third player cannot interfere"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local cleo = addPlayer(sim, "Cleo", CLEO)
		call(sim, cleo, "Trade_Request", BEN)
		startTrade(sim, anna, ben)
		refused(sim, ben, "Trade_Respond", CLEO, true)
		refused(sim, cleo, "Trade_Request", ANNA)
		refused(sim, anna, "Trade_Request", CLEO)
		for _, args in { { "Trade_SetPet", uids.Puppy, true }, { "Trade_SetItem", "toy_ball", 1 }, { "Trade_Accept", 1, true }, { "Trade_Confirm", 1 }, { "Trade_Cancel" } } do
			refused(sim, cleo, table.unpack(args))
		end
		assert(call(sim, cleo, "Trade_Get") == nil)
		assert(stage(sim, anna) == "Negotiating")
		sim:AssertClean()
	end,

	-- Offers --------------------------------------------------------------------------------------

	["only own, unlocked, tradeable goods can be offered"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		startTrade(sim, anna, ben)
		refused(sim, anna, "Trade_SetPet", uids.Bunny, true) -- belongs to Ben
		refused(sim, anna, "Trade_SetPet", "nonsense", true)
		dataOf(sim, anna).Pets[uids.Kitten].Favorite = true
		refused(sim, anna, "Trade_SetPet", uids.Kitten, true)
		dataOf(sim, anna).Pets[uids.Kitten].Favorite = nil
		sim:Require("Services.PetService").SetLocked(anna, uids.Kitten, true)
		refused(sim, anna, "Trade_SetPet", uids.Kitten, true)
		refused(sim, anna, "Trade_SetItem", "toy_ball", 6)
		refused(sim, anna, "Trade_SetItem", "toy_ball", -1)
		sim:Advance(1)
		refused(sim, anna, "Trade_SetItem", "toy_ball", 1.5)
		refused(sim, anna, "Trade_SetItem", "puppy", 1)
		refused(sim, anna, "Trade_SetItem", "nonsense", 1)
		refused(sim, anna, "Trade_SetItem", "Pets", 1)
		refused(sim, anna, "Trade_SetItem", "egg_starter", 1)
		assert(#call(sim, anna, "Trade_Get").You.Offer == 0)
		-- offering twice does not add a second slot
		call(sim, anna, "Trade_SetPet", uids.Puppy, true)
		call(sim, anna, "Trade_SetPet", uids.Puppy, true)
		call(sim, anna, "Trade_SetItem", "toy_ball", 2)
		call(sim, anna, "Trade_SetItem", "toy_ball", 4)
		sim:Advance(1)
		local offer = call(sim, anna, "Trade_Get").You.Offer
		assert(#offer == 2 and offer[2].Count == 4)
		sim:AssertClean()
	end,

	["at most 18 slots per side"] = function(Sim)
		local sim, anna, ben = pair(Sim)
		startTrade(sim, anna, ben)
		for i = 1, 19 do
			local uid = givePet(sim, anna, "hamster")
			if i <= 18 then
				call(sim, anna, "Trade_SetPet", uid, true)
			else
				refused(sim, anna, "Trade_SetPet", uid, true)
			end
			sim:Advance(0.2)
		end
		refused(sim, anna, "Trade_SetItem", "toy_ball", 1)
		bothAccept(sim, anna, ben)
		bothConfirm(sim, anna, ben)
		sim:Advance(2)
		assert(sim:Require("Services.PetService").Count(ben) >= 19)
		sim:AssertClean()
	end,

	["a trade that would overflow an inventory is refused"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		dataOf(sim, ben).Inventory.toy_ball = 9998
		startTrade(sim, anna, ben)
		call(sim, anna, "Trade_SetItem", "toy_ball", 2)
		sim:Advance(3.2)
		refused(sim, anna, "Trade_Accept", revision(sim, anna), true)
		call(sim, anna, "Trade_SetItem", "toy_ball", 1)
		bothAccept(sim, anna, ben)
		dataOf(sim, ben).Inventory.toy_ball = 9999 -- filled up on the final screen
		bothConfirm(sim, anna, ben)
		sim:Advance(1)
		assert(stage(sim, anna) == "Negotiating", "commit was not refused")
		assert(dataOf(sim, anna).Inventory.toy_ball == 5 and dataOf(sim, ben).Inventory.toy_ball == 9999)
		assert(dataOf(sim, anna).PendingTrade == nil and dataOf(sim, ben).PendingTrade == nil)
		-- full pet inventory
		local limit = sim:Require("Shared.PetRules").InventoryLimit
		while sim:Require("Services.PetService").Count(ben) < limit do
			givePet(sim, ben, "hamster")
		end
		call(sim, anna, "Trade_SetItem", "toy_ball", 0)
		call(sim, anna, "Trade_SetPet", uids.Puppy, true)
		sim:Advance(3.2)
		refused(sim, anna, "Trade_Accept", revision(sim, anna), true)
		call(sim, ben, "Trade_SetPet", uids.Bunny, true) -- one for one fits
		bothAccept(sim, anna, ben)
		bothConfirm(sim, anna, ben)
		sim:Advance(2)
		assert(dataOf(sim, ben).Pets[uids.Puppy])
		sim:AssertClean()
	end,

	-- Swap attacks --------------------------------------------------------------------------------

	["every change resets the accepts and locks for three seconds"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		startTrade(sim, anna, ben)
		call(sim, anna, "Trade_SetPet", uids.Kitten, true)
		sim:Advance(3.2)
		local seen = revision(sim, ben)
		call(sim, ben, "Trade_Accept", seen, true)
		-- Anna swaps the neon pet for a worse one and accepts at once
		call(sim, anna, "Trade_SetPet", uids.Kitten, false)
		call(sim, anna, "Trade_SetPet", uids.Puppy, true)
		local state = call(sim, ben, "Trade_Get")
		assert(not state.You.Accepted and state.LockLeft > 2.5, "accept survived the swap")
		refused(sim, anna, "Trade_Accept", state.Revision, true)
		refused(sim, ben, "Trade_Accept", seen, true)
		sim:Advance(3.2)
		refused(sim, ben, "Trade_Accept", seen, true) -- the click was meant for the old offer
		call(sim, ben, "Trade_Accept", state.Revision, true)
		assert(stage(sim, ben) == "Negotiating")
		-- a smaller count is a change as well, and the partner is told
		call(sim, anna, "Trade_SetItem", "toy_ball", 5)
		call(sim, anna, "Trade_SetItem", "toy_ball", 1)
		state = call(sim, ben, "Trade_Get")
		assert(state.Notice and state.Notice:find("Ball"), "no notice")
		sim:AssertClean()
	end,

	["nothing can be changed on the final screen, and it cannot be rushed"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		standardOffer(sim, anna, ben, uids)
		refused(sim, anna, "Trade_SetPet", uids.Puppy, false)
		refused(sim, anna, "Trade_SetItem", "toy_ball", 1)
		refused(sim, anna, "Trade_Confirm", revision(sim, anna)) -- countdown
		sim:Advance(5.2)
		call(sim, anna, "Trade_Confirm", revision(sim, anna))
		-- back: the confirmation must not survive
		call(sim, anna, "Trade_Accept", revision(sim, anna), false)
		assert(stage(sim, ben) == "Negotiating")
		refused(sim, ben, "Trade_Confirm", revision(sim, ben))
		call(sim, anna, "Trade_SetPet", uids.Puppy, false)
		bothAccept(sim, anna, ben)
		sim:Advance(5.2)
		call(sim, ben, "Trade_Confirm", revision(sim, ben))
		sim:Advance(2)
		assert(stage(sim, ben) == "Confirming", "one confirmation was enough")
		assert(dataOf(sim, anna).Pets[uids.Puppy])
		sim:AssertClean()
	end,

	["double confirms trade only once"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local before = liveDatas(sim, { anna, ben })
		standardOffer(sim, anna, ben, uids)
		sim:Advance(5.2)
		local rev = revision(sim, anna)
		for _ = 1, 3 do
			call(sim, anna, "Trade_Confirm", rev)
		end
		assert(stage(sim, anna) == "Confirming")
		fireLastConfirm(sim, anna, ben)
		for _, player in { anna, ben, anna, ben } do
			sim.task.spawn(function()
				local remote = sim.Shared:FindFirstChild("NetRemotes"):FindFirstChild("Trade_Confirm")
				rawget(remote, "_raw").props.OnServerInvoke(player, rev)
			end)
		end
		refused(sim, anna, "Trade_Cancel") -- too late
		sim:Advance(3)
		assert(outcome(dataOf(sim, anna), dataOf(sim, ben), uids, "double") == "swapped")
		assertSame(before, liveDatas(sim, { anna, ben }), "double")
		assert(dataOf(sim, anna).Stats.TradesCompleted == 1)
		sim:AssertClean()
	end,

	["offered goods that vanish leave the offer and reset the trade"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local PetService, Inventory = sim:Require("Services.PetService"), sim:Require("Services.InventoryService")
		startTrade(sim, anna, ben)
		call(sim, anna, "Trade_SetPet", uids.Puppy, true)
		refused(sim, anna, "Pet_Release", uids.Puppy)
		refused(sim, anna, "Pet_Favorite", uids.Puppy, true)
		call(sim, anna, "Trade_SetPet", uids.Puppy, false)
		assert(not PetService.IsLocked(anna, uids.Puppy), "lock not removed with the offer")

		-- behind the back of the locks: removed on the final screen
		call(sim, anna, "Trade_SetPet", uids.Puppy, true)
		call(sim, anna, "Trade_SetItem", "toy_ball", 4)
		bothAccept(sim, anna, ben)
		PetService.Remove(anna, uids.Puppy)
		sim:Advance(5.2)
		local state = call(sim, ben, "Trade_Get")
		assert(state.Stage == "Negotiating" and #state.Partner.Offer == 1 and state.Notice, "vanished pet still offered")

		-- eaten between the last check and the confirmation
		bothAccept(sim, anna, ben)
		sim:Advance(5.2)
		call(sim, ben, "Trade_Confirm", revision(sim, ben))
		Inventory.TryRemove(anna, "toy_ball", 2)
		refused(sim, anna, "Trade_Confirm", state.Revision)
		assert(#call(sim, ben, "Trade_Get").Partner.Offer == 0)
		sim:Advance(2)
		assert((dataOf(sim, ben).Inventory.toy_ball or 0) == 0 and dataOf(sim, anna).Inventory.toy_ball == 3)
		sim:AssertClean()
	end,

	["an offered pet cannot be fused"] = function(Sim)
		local sim, anna, ben = pair(Sim)
		local max = sim:Require("Shared.PetMath").MAX_XP
		local list = {}
		for i = 1, 4 do
			list[i] = givePet(sim, anna, "hamster", { Xp = max })
		end
		startTrade(sim, anna, ben)
		call(sim, anna, "Trade_SetPet", list[1], true)
		refused(sim, anna, "Pet_Fuse", list)
		call(sim, anna, "Trade_Cancel")
		sim:Advance(2)
		call(sim, anna, "Pet_Fuse", list) -- free again
		sim:AssertClean()
	end,

	["goods in escrow cannot be spent during the commit"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		standardOffer(sim, anna, ben, uids)
		fireLastConfirm(sim, anna, ben)
		local a = dataOf(sim, anna)
		assert(a.PendingTrade and a.Pets[uids.Puppy] == nil and a.Pets[uids.Bunny] == nil)
		assert(not sim:Require("Services.InventoryService").TryRemove(anna, "toy_ball", 4), "escrow spent")
		assert(sim:Require("Services.InventoryService").TryRemove(anna, "toy_ball", 3))
		sim:Advance(2)
		assert(dataOf(sim, anna).Inventory.toy_ball == nil and dataOf(sim, ben).Inventory.toy_ball == 2)
		sim:AssertClean()
	end,

	-- Ending --------------------------------------------------------------------------------------

	["cancel, timeout and disconnect before the commit change nothing"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local before = liveDatas(sim, { anna, ben })
		standardOffer(sim, anna, ben, uids)
		local log = sim:Record(ben)
		call(sim, anna, "Trade_Cancel")
		assert(goneTexts(log, "Trade_Ended")[1].Result == "Cancelled")
		assert(stage(sim, ben) == nil and not sim:Require("Services.PetService").IsLocked(anna, uids.Puppy))
		sim:Advance(16)

		startTrade(sim, anna, ben)
		call(sim, anna, "Trade_SetPet", uids.Puppy, true)
		sim:Advance(118)
		assert(stage(sim, ben) == "Negotiating")
		sim:Advance(4)
		assert(stage(sim, ben) == nil, "no timeout")

		for _, state in { "Negotiating", "Confirming" } do
			startTrade(sim, anna, ben)
			call(sim, anna, "Trade_SetPet", uids.Puppy, true)
			if state == "Confirming" then
				bothAccept(sim, anna, ben)
				sim:Advance(5.2)
				call(sim, anna, "Trade_Confirm", revision(sim, anna))
			end
			sim:RemovePlayer(anna)
			sim:Advance(1)
			assert(stage(sim, ben) == nil, "still trading with nobody")
			sim:Advance(2)
			anna = addPlayer(sim, "Anna", ANNA)
		end
		assertSame(before, liveDatas(sim, { anna, ben }), "cancelled")
		sim:AssertClean()
	end,

	["three players: goods travel on and stay unique"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local cleo = addPlayer(sim, "Cleo", CLEO)
		givePet(sim, cleo, "duckling")
		local all = { anna, ben, cleo }
		local before = liveDatas(sim, all)
		local function hand(from, to)
			startTrade(sim, from, to)
			call(sim, from, "Trade_SetPet", uids.Puppy, true)
			call(sim, from, "Trade_SetItem", "toy_ball", 1)
			bothAccept(sim, from, to)
			bothConfirm(sim, from, to)
			sim:Advance(1)
			assertSame(before, liveDatas(sim, all), `{from.Name} -> {to.Name}`)
			assert(dataOf(sim, to).Pets[uids.Puppy])
		end
		hand(anna, ben)
		hand(ben, cleo)
		hand(cleo, anna)
		hand(anna, cleo)
		-- crash without another save: the stores already agree
		local final = newSim(Sim, sim.StoreData)
		local loaded = {}
		for i, player in all do
			loaded[i] = dataOf(final, final:AddPlayer(player.Name, player.UserId))
		end
		assertSame(before, loaded, "after crash")
		assert(loaded[3].Pets[uids.Puppy] and #loaded[3].TradeHistory == 3)
		sim:AssertClean()
	end,

	["history keeps the last 50 trades"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local history = dataOf(sim, anna).TradeHistory
		for i = 1, 50 do
			history[i] = { Time = i, PartnerId = 1, PartnerName = "X", Given = {}, Received = {} }
		end
		standardOffer(sim, anna, ben, uids)
		bothConfirm(sim, anna, ben)
		sim:Advance(2)
		history = dataOf(sim, anna).TradeHistory
		assert(#history == 50 and history[1].Time == 2 and history[50].PartnerName == "Ben")
	end,

	-- Failures ------------------------------------------------------------------------------------

	["crash at any moment of the commit: both or nobody"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		sim:Advance(130) -- autosave: both have a record with their original goods
		local before = liveDatas(sim, { anna, ben })
		standardOffer(sim, anna, ben, uids)
		fireLastConfirm(sim, anna, ben)
		local snapshots, seen = {}, {}
		for step = 0, 40 do
			local key = ""
			for _, id in { ANNA, BEN } do
				local pending = sim.StoreData[STORE]["player_" .. id].Data.PendingTrade
				key ..= if pending then "escrow " else "- "
			end
			key ..= tostring(next(sim.StoreData[LEDGER] or {}) ~= nil)
			if not seen[key] then
				seen[key] = true
				table.insert(snapshots, { Key = key, Step = step, Data = deepCopy(sim.StoreData) })
			end
			sim:Advance(0.01, 0.01)
		end
		assert(seen["- - false"] and seen["escrow escrow false"] and seen["escrow escrow true"], "phases missed")
		-- phases a real network can produce but the simulator does not: only one of the two saved
		for _, id in { ANNA, BEN } do
			local data = deepCopy(snapshots[1].Data)
			local later = snapshots[#snapshots].Data
			data[STORE]["player_" .. id] = deepCopy(later[STORE]["player_" .. id])
			data[LEDGER] = {}
			table.insert(snapshots, { Key = "only " .. id, Data = data })
		end
		for _, snapshot in snapshots do
			local result, a, b, sim2, anna2 = reload(Sim, snapshot.Data, uids, snapshot.Key)
			assertSame(before, { a, b }, snapshot.Key)
			assert(result == (if snapshot.Key == "escrow escrow true" then "swapped" else "original"), snapshot.Key .. ": " .. result)
			assert(#a.TradeHistory == (if result == "swapped" then 1 else 0))
			-- resolving twice must not hand out anything twice
			sim2:RemovePlayer(anna2)
			sim2:Advance(2)
			local again = dataOf(sim2, sim2:AddPlayer("Anna", ANNA))
			assertSame(before, { again, b }, snapshot.Key .. " again")
			sim2:AssertClean()
		end
		-- first server went on in the meantime
		sim:Advance(1)
		assert(outcome(dataOf(sim, anna), dataOf(sim, ben), uids, "first server") == "swapped")
		sim:AssertClean()
	end,

	["store outage at any moment of the commit: both or nobody"] = function(Sim)
		local results = {}
		for _, case in { { 0, 1.5 }, { 0, 12 }, { 0.07, 1.5 }, { 0.07, 60 }, { 0.12, 12 }, { 0.16, 12 }, { 0.3, 12 } } do
			local from, length = case[1], case[2]
			local label = `outage at {from}s for {length}s`
			local sim, anna, ben, uids = pair(Sim)
			local before = liveDatas(sim, { anna, ben })
			standardOffer(sim, anna, ben, uids)
			fireLastConfirm(sim, anna, ben)
			sim:Advance(from, 0.01)
			sim.StoreFail = true
			sim:Advance(length)
			assertSame(before, liveDatas(sim, { anna, ben }), label .. " (during)")
			sim.StoreFail = false
			sim:Advance(40)
			local result = outcome(dataOf(sim, anna), dataOf(sim, ben), uids, label)
			results[label] = result
			assertSame(before, liveDatas(sim, { anna, ben }), label)
			assert(stage(sim, anna) == nil, label .. ": trade did not end")
			-- the same truth on disk
			local crashed = reload(Sim, sim.StoreData, uids, label .. " + crash")
			assert(crashed == result, `{label}: memory {result}, disk {crashed}`)
			-- and everybody can trade again
			startTrade(sim, anna, ben)
			sim:AssertClean(STORE_WARNINGS)
		end
		assert(results["outage at 0s for 12s"] == "original", "failed save must roll back")
		assert(results["outage at 0.07s for 60s"] == "swapped", "in-doubt trade must be finished")
	end,

	["leaving at any moment of the commit: both or nobody"] = function(Sim)
		local seen = {}
		for _, at in { 0, 0.03, 0.06, 0.09, 0.12, 0.15, 0.18, 0.25 } do
			for _, rejoin in { false, true } do
				local label = `Anna leaves at {at}s, rejoin {rejoin}`
				local sim, anna, ben, uids = pair(Sim)
				local before = liveDatas(sim, { anna, ben })
				standardOffer(sim, anna, ben, uids)
				fireLastConfirm(sim, anna, ben)
				sim:Advance(at, 0.01)
				sim:RemovePlayer(anna)
				if rejoin then
					sim:Advance(0.12, 0.01) -- release save is through, the ledger may still be busy
				else
					sim:Advance(5)
				end
				anna = sim:AddPlayer("Anna", ANNA)
				sim:Advance(3)
				local result = outcome(dataOf(sim, anna), dataOf(sim, ben), uids, label)
				seen[result] = true
				assertSame(before, liveDatas(sim, { anna, ben }), label)
				assert(stage(sim, ben) == nil, label .. ": Ben is stuck")
				assert(reload(Sim, sim.StoreData, uids, label .. " + crash") == result, label .. ": disk differs")
				sim:AssertClean()
			end
		end
		assert(seen.swapped and seen.original, "phases missed")
	end,

	["both leave, outage in the ledger phase, server shutdown"] = function(Sim)
		-- both leave while the ledger is unreachable: their next login decides, together
		local sim, anna, ben, uids = pair(Sim)
		local before = liveDatas(sim, { anna, ben })
		standardOffer(sim, anna, ben, uids)
		fireLastConfirm(sim, anna, ben)
		sim:Advance(0.07, 0.01)
		sim.StoreFail = true
		sim:Advance(10)
		sim:RemovePlayer(anna)
		sim:RemovePlayer(ben)
		sim:Advance(60)
		sim.StoreFail = false
		local _, a, b = reload(Sim, sim.StoreData, uids, "both left")
		assertSame(before, { a, b }, "both left")

		for _, at in { 0, 0.07, 0.12, 0.2 } do
			sim, anna, ben, uids = pair(Sim)
			before = liveDatas(sim, { anna, ben })
			standardOffer(sim, anna, ben, uids)
			fireLastConfirm(sim, anna, ben)
			sim:Advance(at, 0.01)
			sim:Shutdown()
			_, a, b = reload(Sim, sim.StoreData, uids, "shutdown")
			assertSame(before, { a, b }, "shutdown at " .. at)
			sim:AssertClean()
		end
	end,

	["a late commit loses against a login that already rolled back"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		standardOffer(sim, anna, ben, uids)
		fireLastConfirm(sim, anna, ben)
		sim:Advance(0.08, 0.01)
		local txId = dataOf(sim, anna).PendingTrade.TxId
		sim.StoreData[LEDGER] = sim.StoreData[LEDGER] or {}
		sim.StoreData[LEDGER][txId] = { Verdict = "aborted", Time = 1 }
		sim:Advance(2)
		assert(outcome(dataOf(sim, anna), dataOf(sim, ben), uids, "late") == "original")
		assert(sim.StoreData[LEDGER][txId].Verdict == "aborted")
	end,

	["login is refused while the verdict of a trade is unknown"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		standardOffer(sim, anna, ben, uids)
		fireLastConfirm(sim, anna, ben)
		sim:Advance(0.07, 0.01)
		local data = deepCopy(sim.StoreData)
		local sim2 = newSim(Sim, data)
		local commit = sim2:Require("Trade.TradeLedger")
		local decide = commit.Decide
		commit.Decide = function()
			return nil
		end
		local anna2 = sim2:AddPlayer("Anna", ANNA)
		sim2:Advance(3)
		assert(sim2:KickMessage(anna2), "played with unresolved goods")
		assert(sim2.StoreData[STORE]["player_" .. ANNA].Data.PendingTrade, "escrow lost")
		commit.Decide = decide
		assert(reload(Sim, sim2.StoreData, uids, "later") == "original")
	end,

	["an error in PetService during the escrow step undoes everything"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local before = liveDatas(sim, { anna, ben })
		local PetService = sim:Require("Services.PetService")
		local remove = PetService.Remove
		PetService.Remove = function(player, uid)
			if player == ben then
				error("boom")
			end
			return remove(player, uid)
		end
		standardOffer(sim, anna, ben, uids)
		bothConfirm(sim, anna, ben)
		sim:Advance(1)
		assert(outcome(dataOf(sim, anna), dataOf(sim, ben), uids, "error") == "original")
		assertSame(before, liveDatas(sim, { anna, ben }), "error")
		assert(stage(sim, anna) == "Negotiating")
		sim:AssertClean({ "[Trade] taking the goods failed" })
	end,

	-- Interface -----------------------------------------------------------------------------------

	["interface: request, offer, accept, confirm, report and history by clicking"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		dataOf(sim, anna).Pets[uids.Kitten].Favorite = true
		local clientA, clientB = sim:StartClient(anna), sim:StartClient(ben)
		local menuA, menuB = clientA.Require("MenuController"), clientB.Require("MenuController")
		local function gui(player, ...)
			local node = player.PlayerGui
			for _, name in { ... } do
				node = assert(node:FindFirstChild(name, true), `{player.Name}: no {name}`)
			end
			return node
		end
		local function press(button)
			button.Activated:Fire()
			sim:Advance(0.4)
		end

		menuB.Open("TradeHistory") -- the request must reach a player who is in another menu
		menuA.Open("Trade")
		sim:Advance(1)
		sim:Click(anna, "Anfragen", gui(anna, "Menu_Trade", "Player_" .. BEN))
		assert(gui(anna, "Player_" .. BEN):FindFirstChildOfClass("TextButton").Text:find("Gefragt"))
		sim:Click(ben, "Annehmen", gui(ben, "TradeRequest"))
		sim:Advance(0.5)
		assert(menuA.Current() == "Trade" and menuB.Current() == "Trade", "window did not open")
		assert(not ben.PlayerGui:FindFirstChild("TradeRequest"), "popup left")

		local picker = gui(anna, "Picker")
		assert(not picker:FindFirstChild("Tile_" .. uids.Kitten, true), "favourite offered")
		press(gui(anna, "Picker", "Tile_" .. uids.Puppy))
		assert(gui(anna, "MyOffer", "Tile_" .. uids.Puppy) and gui(ben, "PartnerOffer", "Tile_" .. uids.Puppy))
		assert(not picker:FindFirstChild("Tile_" .. uids.Puppy, true), "offered pet still in the picker")
		assert(gui(anna, "Accept"):GetAttribute("Disabled"), "no lock after a change")
		sim:Click(anna, "🧸", picker)
		press(gui(anna, "Picker", "Tile_toy_ball"))
		sim:Click(anna, "+1", gui(anna, "Details"))
		sim:Click(anna, "Anbieten", gui(anna, "Details"))
		sim:Advance(0.3)
		local offer = call(sim, anna, "Trade_Get").You.Offer
		assert(#offer == 2 and offer[2].Count == 2, "amount")
		-- change the amount and take it out again
		press(gui(anna, "MyOffer", "Tile_toy_ball"))
		sim:Click(anna, "Herausnehmen", gui(anna, "Details"))
		sim:Advance(0.3)
		assert(#call(sim, anna, "Trade_Get").You.Offer == 1)
		assert(gui(ben, "Banner").Text:find("entfernt"), "partner not warned")
		-- details of the partner's pet
		press(gui(ben, "PartnerOffer", "Tile_" .. uids.Puppy))
		assert(gui(ben, "Details", "Facts").Text:find("Welpe"))
		sim:Click(ben, "✕", gui(ben, "Details"))
		press(gui(ben, "Picker", "Tile_" .. uids.Bunny))

		-- closing the window keeps the trade alive
		menuB.Close()
		assert(gui(ben, "Resume").Visible)
		press(gui(ben, "Resume"))
		assert(menuB.Current() == "Trade" and not gui(ben, "Resume").Visible)

		sim:Advance(3.5)
		press(gui(anna, "Accept"))
		assert(gui(ben, "PartnerOffer", "Status").Text:find("Angenommen"))
		press(gui(ben, "Accept"))
		assert(gui(anna, "Give", "Tile_" .. uids.Puppy) and gui(anna, "Get", "Tile_" .. uids.Bunny))
		assert(gui(anna, "Confirm"):GetAttribute("Disabled"), "no countdown")
		sim:Advance(5.5)
		press(gui(anna, "Confirm"))
		press(gui(ben, "Confirm"))
		sim:Advance(1)
		assert(dataOf(sim, anna).Pets[uids.Bunny] and dataOf(sim, ben).Pets[uids.Puppy], "not traded")
		assert(gui(anna, "Received", "Tile_" .. uids.Bunny), "no report")
		sim:Click(anna, "Verlauf", gui(anna, "Menu_Trade"))
		assert(menuA.Current() == "TradeHistory")
		assert(gui(anna, "Detail", "Received", "Tile_bunny") and gui(anna, "Detail", "Given", "Tile_puppy"))
		sim:Click(ben, "Super!")
		assert(menuB.Current() == nil)
		menuB.Open("Trade")
		sim:Advance(0.5)
		assert(gui(ben, "PlayerList"), "report shown twice")
		menuB.Close()
		sim:AssertClean()
	end,

	["conversation: phrases, wishes and changes reach both sides"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		refused(sim, anna, "Trade_Say", "hello") -- no trade yet
		call(sim, anna, "Trade_Request", BEN)
		call(sim, ben, "Trade_Respond", ANNA, true)
		sim:Advance(1)
		call(sim, anna, "Trade_Say", "hello")
		refused(sim, ben, "Trade_Say", "send me your password")
		call(sim, ben, "Trade_Wish", "puppy")
		sim:Advance(1)
		refused(sim, ben, "Trade_Wish", "egg_starter")
		sim:Advance(1)
		refused(sim, ben, "Trade_Wish", "house_castle")
		local before = call(sim, ben, "Trade_Get")
		assert(#before.You.Offer + #before.Partner.Offer == 0 and before.Revision == 1, "a wish must not change the offers")
		call(sim, anna, "Trade_SetPet", uids.Puppy, true)
		call(sim, anna, "Trade_SetItem", "toy_ball", 3)
		call(sim, anna, "Trade_SetItem", "toy_ball", 1)
		sim:Advance(1)
		local log = call(sim, ben, "Trade_Get").Log
		local text = {}
		for i, line in log do
			text[i] = `{if line.Mine then "B" else "A"} {line.Kind} {line.Id} {line.Count or 0}`
			assert(line.Number == i)
		end
		assert(table.concat(text, ";") == "A Say hello 0;B Wish puppy 0;A Add puppy 1;A Add toy_ball 3;A Remove toy_ball 2", table.concat(text, ";"))
		-- the other side may switch wishes off
		assert(sim:Call(anna, "Settings_Set", "TradeSuggestions", false))
		sim:Advance(1)
		refused(sim, ben, "Trade_Wish", "kitten")
		for i = 1, 40 do
			call(sim, anna, "Trade_Say", "think")
			sim:Advance(1)
		end
		assert(#call(sim, anna, "Trade_Get").Log == 30, "log grows without limit")
		sim:AssertClean()
	end,

	["interface: a wish can be fulfilled with one tap"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		sim:StartClient(anna)
		sim:StartClient(ben)
		call(sim, anna, "Trade_Request", BEN)
		call(sim, ben, "Trade_Respond", ANNA, true)
		sim:Advance(1)
		local chatA, chatB = anna.PlayerGui.Menu_Trade:FindFirstChild("Chat", true), ben.PlayerGui.Menu_Trade:FindFirstChild("Chat", true)
		sim:Click(ben, "Das hätte ich gern", chatB)
		sim:Advance(0.5)
		ben.PlayerGui.Menu_Trade:FindFirstChild("Pick", true).Panel.Search.Text = "welpe"
		sim:Advance(0.3)
		sim:Click(ben, "Welpe", ben.PlayerGui.Menu_Trade:FindFirstChild("Pick", true))
		sim:Advance(0.5)
		assert(ben.PlayerGui.Menu_Trade:FindFirstChild("Pick", true) == nil)
		sim:Click(anna, "Dazulegen", chatA)
		sim:Advance(0.5)
		assert(call(sim, ben, "Trade_Get").Partner.Offer[1].Uid == uids.Puppy)
		sim:Click(ben, "Das finde ich fair", chatB)
		sim:Advance(0.5)
		assert(#chatA.Log:GetChildren() >= 4)
		sim:AssertClean()
	end,

	["album: only own unprotected pets, limited, visible for others"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local data = dataOf(sim, anna)
		data.Pets[uids.Kitten].Favorite = true
		refused(sim, anna, "Album_Set", "Offer", uids.Kitten, true)
		refused(sim, anna, "Album_Set", "Offer", uids.Bunny, true) -- belongs to Ben
		refused(sim, anna, "Album_Set", "Want", "house_castle", true)
		sim:Advance(1)
		refused(sim, anna, "Album_Set", "Want", uids.Puppy, true)
		assert(not sim:Call(anna, "Album_Set", "Other", uids.Puppy, true))
		sim:Advance(1)
		call(sim, anna, "Album_Set", "Offer", uids.Puppy, true)
		call(sim, anna, "Album_Set", "Maybe", uids.Puppy, true)
		assert(not data.Album.Offer[uids.Puppy] and data.Album.Maybe[uids.Puppy], "on two pages")
		call(sim, anna, "Album_Set", "Want", "bunny", true)
		local view = call(sim, ben, "Album_Get", ANNA)
		assert(#view.Offer == 0 and view.Maybe[1].Uid == uids.Puppy and view.Want[1] == "bunny" and view.Cash == nil)
		-- a pet that is gone or protected disappears by itself
		data.Pets[uids.Puppy].Favorite = true
		assert(#call(sim, ben, "Album_Get", ANNA).Maybe == 0)
		refused(sim, ben, "Album_Get", 999)
		local species = 0
		for id in sim:Require("Shared.Config.Pets") do
			if id ~= "bunny" then
				sim:Advance(0.5)
				species += if sim:Call(anna, "Album_Set", "Want", id, true) then 1 else 0
			end
		end
		assert(species == 11, "limit: " .. species)
		sim:AssertClean()
	end,

	["interface: fill the own album and look at another one"] = function(Sim)
		local sim, anna, ben, uids = pair(Sim)
		local client = sim:StartClient(anna)
		call(sim, ben, "Album_Set", "Offer", uids.Bunny, true)
		local Menus = client.Require("MenuController")
		Menus.Open("Album")
		local function content()
			return anna.PlayerGui.Menu_Album.Root.Window.Content
		end
		for _, case in { { "Offer", "Welpe" }, { "Want", "Häschen" } } do
			content()["Page_" .. case[1]].Row.Add.Activated:Fire()
			sim:Advance(0.3)
			content().Pick.Panel.Search.Text = case[2]
			sim:Advance(0.3)
			sim:Click(anna, case[2], content().Pick)
			sim:Advance(0.5)
		end
		local album = dataOf(sim, anna).Album
		assert(album.Offer[uids.Puppy] and next(album.Want))
		content().Page_Offer.Row["Tile_" .. uids.Puppy].Activated:Fire()
		sim:Advance(0.2)
		sim:Click(anna, "Herausnehmen", content())
		sim:Advance(0.5)
		assert(not album.Offer[uids.Puppy])
		sim.task.spawn(Menus.Open, "Album", { UserId = BEN })
		sim:Advance(1)
		assert(content().Page_Offer.Row:FindFirstChild("Tile_" .. uids.Bunny) and not content().Page_Offer.Row:FindFirstChild("Add"))
		sim:Click(anna, "Anfragen", content())
		sim:Advance(0.5)
		assert(sim:Call(ben, "Trade_Respond", ANNA, true), "request did not arrive")
		sim:AssertClean()
	end,

	["interface: decline, cancel, empty states"] = function(Sim)
		local sim, anna, ben = pair(Sim)
		local client = sim:StartClient(anna)
		local menu = client.Require("MenuController")
		menu.Open("TradeHistory")
		assert(anna.PlayerGui:FindFirstChild("Menu_TradeHistory"):FindFirstChild("Empty", true).Visible)
		call(sim, ben, "Trade_Request", ANNA)
		sim:Click(anna, "Ablehnen")
		assert(not anna.PlayerGui:FindFirstChild("TradeRequest"))
		sim:Advance(16)
		call(sim, ben, "Trade_Request", ANNA)
		assert(anna.PlayerGui:FindFirstChild("TradeRequest"))
		sim:Advance(22)
		assert(not anna.PlayerGui:FindFirstChild("TradeRequest"), "expired popup left")
		startTrade(sim, anna, ben)
		sim:Advance(0.5)
		for _, tab in { "🥚", "🧸", "🛋️", "🐾 Tiere", "Alle" } do
			sim:Click(anna, tab, anna.PlayerGui:FindFirstChild("Picker", true))
		end
		sim:Click(anna, "Handel abbrechen")
		sim:Advance(0.5)
		assert(stage(sim, ben) == nil and anna.PlayerGui:FindFirstChild("PlayerList", true))
		sim:RemovePlayer(ben)
		sim:Advance(3)
		assert(anna.PlayerGui:FindFirstChild("Menu_Trade"):FindFirstChild("Empty", true).Visible, "no empty state")
		sim:AssertClean()
	end,

	-- Rules ---------------------------------------------------------------------------------------

	["value estimate warns only the side that loses"] = function(Sim)
		local sim = Sim.new()
		local Rules = sim:Require("Shared.Config.TradeRules")
		local function pet(rarity, kind, level)
			return { Type = "Pet", Id = "puppy", Rarity = rarity, Kind = kind, Level = level, Count = 1 }
		end
		local mega, common = Rules.TotalValue({ pet("Legendary", "Mega", 30) }), Rules.TotalValue({ pet("Common", "Normal", 1) })
		assert(Rules.UnevenLevel(mega, common) == 2 and Rules.UnevenLevel(common, mega) == 0)
		assert(Rules.UnevenLevel(common, 0) == 0, "small gifts do not need a warning")
		assert(Rules.UnevenLevel(1000, 450) == 1 and Rules.UnevenLevel(1000, 900) == 0)
		assert(Rules.Value(pet("Rare", "Neon", 1)) > 4 * Rules.Value(pet("Rare", "Normal", 1)))
		assert(not Rules.IsTradeableItem("puppy") and not Rules.IsTradeableItem("egg_starter") and Rules.IsTradeableItem("toy_ball"))
	end,
}
