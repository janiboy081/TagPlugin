--!strict
--[[
	PetService - owner of data.Pets, data.EquippedPets, data.Journal and the replicated PetState folder.

	None of the functions below yields (except the rename remote), so callers can combine them atomically.
	Additions to the contract in ARCHITECTURE.md:
	  Equip / Unequip(player, uid) -> (ok, message?)
	  Count(player), HasSpace(player, extra?) - Create returns nil when the pet inventory is full
	  SetLocked / IsLocked(player, uid)  - pet is part of an open trade. Release, fusion, equip, rename and
	                                       favourite are refused. Remove ignores the lock and clears it.
	  SetAction(player, uid, action, duration?, itemId?) - itemId: food or toy shown with the action. With a duration the action ends by itself and an open-ended
	                                       action (e.g. "Sleep") that was running before is shown again
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local Items = require(Shared.Config.Items)
local Net = require(Shared.Net)
local PetMath = require(Shared.PetMath)
local PetRules = require(Shared.PetRules)
local Pets = require(Shared.Config.Pets)
local Types = require(Shared.Types)

local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)

type PetData = Types.PetData
type PlayerData = Types.PlayerData
type Slots = { [number]: string? }

local FEED_COOLDOWN = 15 -- per pet, while the pet does not need the item: XP cannot be bought by clicking fast
local NEED_COOLDOWN = 2 -- per pet, when the item fulfils an active need
local TICK = 0.5
local DEFAULT_TRICK_TIME = 3
local STROKE_TIME = 4
local STROKE_RANGE = 26 -- between the characters; pets trail behind their owner
local STROKE_XP = 2
local STROKE_XP_COOLDOWN = 60 -- per pet
local LOCKED_MESSAGE = "Dieses Tier ist gerade Teil eines Handels."
local NOT_OWNED_MESSAGE = "Dieses Tier gehört dir nicht."

local PetService = {}

local stateFolder = Instance.new("Folder")
stateFolder.Name = "PetState"
stateFolder.Parent = ReplicatedStorage
PetService.StateFolder = stateFolder

local slots: { [Player]: Slots } = {}
local releasing: { [Player]: boolean } = {}
local states: { [string]: Configuration } = {} -- uid -> replicated entry
local baseActions: { [string]: string } = {} -- uid -> open-ended action
local timedActions: { [string]: number } = {} -- uid -> end time
local locks: { [Player]: { [string]: boolean } } = {}
local lastItemUse: { [string]: number } = {} -- uid -> os.clock()
local lastStroke: { [string]: number } = {} -- uid -> os.clock() of the last stroke that gave XP

-- Replicated state --------------------------------------------------------------------------------

local function buildState(player: Player, pet: PetData, slot: number)
	local state = states[pet.Uid]
	if not state then
		state = Instance.new("Configuration")
		state.Name = pet.Uid
		state:SetAttribute("Action", "")
		state:SetAttribute("ActionUntil", 0)
		states[pet.Uid] = state
	end
	state:SetAttribute("OwnerId", player.UserId)
	state:SetAttribute("PetId", pet.Id)
	state:SetAttribute("Kind", pet.Kind)
	state:SetAttribute("Age", PetMath.Age(pet.Xp))
	state:SetAttribute("DisplayName", PetRules.DisplayName(pet))
	state:SetAttribute("Slot", slot)
	state.Parent = stateFolder -- last, so that clients see a complete entry
end

local function destroyState(uid: string)
	local state = states[uid]
	if state then
		states[uid] = nil
		state:Destroy()
	end
	baseActions[uid] = nil
	timedActions[uid] = nil
end

-- Slots are not saved; they are assigned on first access after loading. Lazy, because PlayerLoaded handlers
-- of other services may ask for the equipped pets before ours ran.
local function getSlots(player: Player, data: PlayerData): Slots
	local own: Slots? = slots[player]
	if not own then
		local fresh: Slots = {}
		local uids: { string } = {}
		for uid in data.EquippedPets do
			if data.Pets[uid] then
				table.insert(uids, uid)
			end
		end
		table.sort(uids)
		for slot = 1, PetRules.MaxEquipped do
			fresh[slot] = uids[slot]
		end
		slots[player] = fresh
		if not releasing[player] then
			for slot, uid in fresh do
				buildState(player, data.Pets[uid :: string], slot)
			end
		end
		return fresh
	end
	return own
end

local function slotOf(own: Slots, uid: string): number?
	for slot, other in own do
		if other == uid then
			return slot
		end
	end
	return nil
end

-- After changes of name, age, ...
local function refresh(player: Player, data: PlayerData, pet: PetData)
	DataService.MarkDirty(player, "Pets", pet.Uid)
	local slot = slotOf(getSlots(player, data), pet.Uid)
	if slot and not releasing[player] then
		buildState(player, pet, slot)
	end
end

local function addToJournal(player: Player, data: PlayerData, petId: string, kind: string)
	local kinds = data.Journal[petId]
	if not kinds then
		kinds = {}
		data.Journal[petId] = kinds
	end
	if not kinds[kind] then
		kinds[kind] = true
		DataService.MarkDirty(player, "Journal", petId)
	end
end

-- Ownership ---------------------------------------------------------------------------------------

function PetService.Get(player: Player, uid: string): PetData?
	local data = DataService.Get(player)
	return if data then data.Pets[uid] else nil
end

function PetService.Count(player: Player): number
	local data = DataService.Get(player)
	local count = 0
	if data then
		for _ in data.Pets do
			count += 1
		end
	end
	return count
end

-- Room for `extra` (default 1) more pets?
function PetService.HasSpace(player: Player, extra: number?): boolean
	return DataService.Get(player) ~= nil and PetService.Count(player) + (extra or 1) <= PetRules.InventoryLimit
end

function PetService.Create(
	player: Player,
	petId: string,
	options: { Kind: Types.PetKind?, Xp: number?, Origin: string }
): PetData?
	local data = DataService.Get(player)
	if not data or not Pets[petId] or not PetService.HasSpace(player) then
		return nil
	end
	local uid = DataService.NewUid()
	while data.Pets[uid] do
		uid = DataService.NewUid()
	end
	local pet: PetData = {
		Uid = uid,
		Id = petId,
		Kind = options.Kind or "Normal",
		Xp = math.clamp(options.Xp or 0, 0, PetMath.MAX_XP),
		ObtainedAt = os.time(),
		Origin = options.Origin,
	}
	data.Pets[uid] = pet
	DataService.MarkDirty(player, "Pets", uid)
	addToJournal(player, data, petId, pet.Kind)
	Bus.Fire("PetObtained", player, { Uid = uid, PetId = petId, Kind = pet.Kind, Origin = pet.Origin })
	return pet
end

-- Adds an existing pet. Ignores the inventory limit (nothing may get lost): check HasSpace before a trade.
-- Returns false if the player has no loaded data.
function PetService.Insert(player: Player, pet: PetData): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local copy = table.clone(pet)
	copy.Favorite = nil -- a choice of the previous owner
	data.Pets[copy.Uid] = copy
	addToJournal(player, data, copy.Id, copy.Kind)
	refresh(player, data, copy)
	return true
end

function PetService.Remove(player: Player, uid: string): PetData?
	local data = DataService.Get(player)
	local pet = if data then data.Pets[uid] else nil
	if not data or not pet then
		return nil
	end
	PetService.Unequip(player, uid)
	data.Pets[uid] = nil
	DataService.MarkDirty(player, "Pets", uid)
	if data.Needs[uid] then
		data.Needs[uid] = nil
		DataService.MarkDirty(player, "Needs", uid)
	end
	PetService.SetLocked(player, uid, false)
	return pet
end

function PetService.SetLocked(player: Player, uid: string, locked: boolean)
	local own = locks[player]
	if locked then
		if PetService.Get(player, uid) then
			own = own or {}
			own[uid] = true
			locks[player] = own
		end
	elseif own then
		own[uid] = nil
		if next(own) == nil then
			locks[player] = nil
		end
	end
end

function PetService.IsLocked(player: Player, uid: string): boolean
	local own = locks[player]
	return own ~= nil and own[uid] == true
end

-- Equipping ---------------------------------------------------------------------------------------

function PetService.GetEquipped(player: Player): { string }
	local out: { string } = {}
	local data = DataService.Get(player)
	if data then
		local own = getSlots(player, data)
		for slot = 1, PetRules.MaxEquipped do
			local uid = own[slot]
			if uid then
				table.insert(out, uid)
			end
		end
	end
	return out
end

function PetService.Equip(player: Player, uid: string): (boolean, string?)
	local data = DataService.Get(player)
	local pet = if data then data.Pets[uid] else nil
	if not data or not pet then
		return false, NOT_OWNED_MESSAGE
	end
	local own = getSlots(player, data)
	if slotOf(own, uid) then
		return true, nil
	elseif PetService.IsLocked(player, uid) then
		return false, LOCKED_MESSAGE
	end
	for slot = 1, PetRules.MaxEquipped do
		if own[slot] == nil then
			own[slot] = uid
			data.EquippedPets[uid] = true
			DataService.MarkDirty(player, "EquippedPets")
			buildState(player, pet, slot)
			Bus.Fire("PetEquipped", player, { Uid = uid })
			return true, nil
		end
	end
	return false, `Du kannst nur {PetRules.MaxEquipped} Tiere gleichzeitig mitnehmen.`
end

function PetService.Unequip(player: Player, uid: string): (boolean, string?)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	local own = getSlots(player, data)
	local slot = slotOf(own, uid)
	if not slot then
		return false, "Dieses Tier ist gerade nicht dabei."
	end
	own[slot] = nil
	data.EquippedPets[uid] = nil
	DataService.MarkDirty(player, "EquippedPets")
	destroyState(uid)
	Bus.Fire("PetUnequipped", player, { Uid = uid })
	return true, nil
end

local function writeAction(uid: string, action: string?, untilTime: number, itemId: string?, strokeBy: number?)
	local state = states[uid]
	if state then
		state:SetAttribute("ActionItem", itemId)
		state:SetAttribute("StrokeBy", strokeBy)
		state:SetAttribute("ActionUntil", untilTime)
		state:SetAttribute("Action", action or "")
	end
end

function PetService.SetAction(player: Player, uid: string, action: string?, duration: number?, itemId: string?)
	local data = DataService.Get(player)
	if not data or not slotOf(getSlots(player, data), uid) or not states[uid] then
		return
	end
	if action and action ~= "" and duration then
		local untilTime = workspace:GetServerTimeNow() + duration
		timedActions[uid] = untilTime
		writeAction(uid, action, untilTime, itemId)
	else
		timedActions[uid] = nil
		baseActions[uid] = if action == "" then nil :: any else action
		writeAction(uid, action, 0)
	end
end

-- Experience --------------------------------------------------------------------------------------

local function ageAtLevel(level: number): number
	for age = #PetMath.Ages, 1, -1 do
		if level >= PetMath.Ages[age].Level then
			return age
		end
	end
	return 1
end

function PetService.AddXp(player: Player, uid: string, amount: number)
	local data = DataService.Get(player)
	local pet = if data then data.Pets[uid] else nil
	local def = if pet then Pets[pet.Id] else nil
	-- "not (amount > 0)" also catches NaN
	if not data or not pet or not def or not (amount > 0) or pet.Xp >= PetMath.MAX_XP then
		return
	end
	local oldLevel = PetMath.Level(pet.Xp)
	pet.Xp = math.min(PetMath.MAX_XP, pet.Xp + math.max(1, math.floor(amount * def.XpRate + 0.5)))
	local newLevel = PetMath.Level(pet.Xp)
	refresh(player, data, pet)

	local newAge = ageAtLevel(newLevel)
	if newAge > ageAtLevel(oldLevel) then
		local name = PetRules.DisplayName(pet)
		NotifyService.Send(
			player,
			if newAge == #PetMath.Ages
				then `{name} ist jetzt ausgewachsen! 🎉`
				else `{name} ist gewachsen! Neue Stufe: {PetMath.Ages[newAge].Name}`,
			"reward"
		)
	end
	-- One event per level, so that "gain n levels" quests count correctly.
	for level = oldLevel + 1, newLevel do
		local age = ageAtLevel(level)
		Bus.Fire("PetLevelUp", player, {
			Uid = uid,
			Level = level,
			Age = age,
			AgedUp = age > ageAtLevel(level - 1),
		})
	end
end

-- Remotes -----------------------------------------------------------------------------------------

-- Trims, collapses white space and removes control, invisible and rich text characters.
local function cleanName(raw: string): string
	local name = raw:gsub("[<>]", "")
	name = name:gsub("\226\128[\139-\143\168-\174]", ""):gsub("\226\129\160", ""):gsub("\239\187\191", "")
	name = name:gsub("%c", " "):gsub("%s+", " ")
	return name:match("^%s*(.-)%s*$") or ""
end

local function filterName(player: Player, name: string): string?
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(name, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok and type(filtered) == "string" then filtered else nil
end

local function rename(player: Player, uid: string, rawName: string): (boolean, string?)
	local function check(): (PetData?, string?)
		local pet = PetService.Get(player, uid)
		if not pet then
			return nil, NOT_OWNED_MESSAGE
		elseif PetService.IsLocked(player, uid) then
			return nil, LOCKED_MESSAGE
		end
		return pet, nil
	end

	local pet, problem = check()
	if not pet then
		return false, problem
	end
	local name: string? = cleanName(rawName)
	if name == "" then
		name = nil
	elseif (utf8.len(name :: string) or math.huge) > PetRules.MaxNameLength then
		return false, `Der Name darf höchstens {PetRules.MaxNameLength} Zeichen haben.`
	else
		local filtered = filterName(player, name :: string)
		if not filtered then
			return false, "Der Name konnte gerade nicht geprüft werden. Versuche es gleich nochmal."
		elseif filtered ~= name then
			return false, "Dieser Name ist leider nicht erlaubt."
		end
		-- The filter yielded: the pet may be gone or in a trade by now.
		pet, problem = check()
	end
	local data = DataService.Get(player)
	if not pet or not data then
		return false, problem or NOT_OWNED_MESSAGE
	end
	pet.Name = name
	refresh(player, data, pet)
	return true, PetRules.DisplayName(pet)
end

local function favorite(player: Player, uid: string, value: boolean): (boolean, string?)
	local pet = PetService.Get(player, uid)
	if not pet then
		return false, NOT_OWNED_MESSAGE
	elseif PetService.IsLocked(player, uid) then
		return false, LOCKED_MESSAGE
	end
	pet.Favorite = if value then true else nil
	DataService.MarkDirty(player, "Pets", uid)
	return true, nil
end

local function ownsEgg(data: PlayerData): boolean
	if data.Incubator then
		return true
	end
	for id, count in data.Inventory do
		if Eggs[id] and count > 0 then
			return true
		end
	end
	return false
end

local function release(player: Player, uid: string): (boolean, string?)
	local data = DataService.Get(player)
	local pet = if data then data.Pets[uid] else nil
	if not data or not pet then
		return false, NOT_OWNED_MESSAGE
	elseif PetService.IsLocked(player, uid) then
		return false, LOCKED_MESSAGE
	elseif pet.Favorite then
		return false, "Favoriten können nicht freigelassen werden."
	elseif PetService.Count(player) <= 1 and not ownsEgg(data) then
		return false, "Dein letztes Tier möchte bei dir bleiben."
	end
	PetService.Remove(player, uid)
	return true, `{PetRules.DisplayName(pet)} wurde freigelassen.`
end

local ITEM_ACTIONS: { [string]: { Action: string, Duration: number } } = {
	hungry = { Action = "Eat", Duration = 4.4 },
	thirsty = { Action = "Drink", Duration = 4.4 },
	play = { Action = "Play", Duration = 10 },
	sick = { Action = "Sit", Duration = 3 },
}

local function useItem(player: Player, uid: string, itemId: string): (boolean, any)
	local data = DataService.Get(player)
	local pet = if data then data.Pets[uid] else nil
	if not data or not pet then
		return false, NOT_OWNED_MESSAGE
	end
	local item = Items[itemId]
	local def = Pets[pet.Id]
	if not item or not def or (item.Category ~= "Food" and item.Category ~= "Toy") then
		return false, "Damit kann dein Tier nichts anfangen."
	elseif not data.EquippedPets[uid] then
		return false, "Nimm dein Tier zuerst mit."
	end

	local needId = item.Restores
	local needs = data.Needs[uid]
	local needed = needId ~= nil and needs ~= nil and needs[needId] ~= nil
	if needId == "sick" and not needed then
		return false, "Dein Tier ist kerngesund."
	end
	local remaining = (lastItemUse[uid] or -math.huge) + (if needed then NEED_COOLDOWN else FEED_COOLDOWN) - os.clock()
	if remaining > 0 then
		return false, `{PetRules.DisplayName(pet)} braucht noch {math.ceil(remaining)} s Pause.`
	end
	if not InventoryService.TryRemove(player, itemId, 1) then
		return false, `Du hast keinen Vorrat mehr: {item.Name}`
	end
	lastItemUse[uid] = os.clock()

	local isFavorite = def.FavoriteFood == itemId
	PetService.AddXp(player, uid, item.PetXp * (if isFavorite then 2 else 1))
	if needId and needed then
		local ok, err = pcall(function()
			(require :: any)(script.Parent:FindFirstChild("NeedsService")).UseItem(player, needId, uid)
		end)
		if not ok then
			warn(`[PetService] NeedsService.UseItem failed: {err}`)
		end
	end
	local visual = ITEM_ACTIONS[needId or ""] or ITEM_ACTIONS.hungry
	PetService.SetAction(player, uid, visual.Action, visual.Duration, itemId)
	return true, if isFavorite then "Leibspeise! Doppelte Erfahrung." else nil
end

local function findTrick(trickId: string): any
	local module = Shared.Config:FindFirstChild("Tricks")
	for _, trick in if module then (require :: any)(module).List else {} do
		if trick.Id == trickId then
			return trick
		end
	end
	return nil
end

local function trick(player: Player, uid: string, trickId: string): (boolean, string?)
	local def = findTrick(trickId)
	local data = DataService.Get(player)
	local pet = if data then data.Pets[uid] else nil
	if not data or not pet then
		return false, NOT_OWNED_MESSAGE
	elseif not def then
		return false, "Diesen Trick gibt es nicht."
	elseif not data.EquippedPets[uid] then
		return false, "Nimm dein Tier zuerst mit."
	elseif PetMath.Age(pet.Xp) < def.MinAge then
		return false, `Diesen Trick lernt dein Tier erst später: {PetMath.Ages[def.MinAge].Name}`
	end
	PetService.SetAction(player, uid, "Trick_" .. trickId, def.Duration or DEFAULT_TRICK_TIME)
	return true, nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Everybody may stroke every pet that is out with its owner. A little XP now and then, so clicking fast is pointless.
local function stroke(player: Player, uid: string): (boolean, string?)
	local state = states[uid]
	local owner = if state then Players:GetPlayerByUserId(state:GetAttribute("OwnerId") :: number) else nil
	if not state or not owner then
		return false, "Dieses Tier ist gerade nicht dabei."
	end
	local a, b = rootOf(player), rootOf(owner)
	if not a or not b or (a.Position - b.Position).Magnitude > STROKE_RANGE then
		return false, "Geh näher heran, um das Tier zu streicheln."
	elseif timedActions[uid] then
		return false, `{state:GetAttribute("DisplayName")} ist gerade beschäftigt.`
	end
	local untilTime = workspace:GetServerTimeNow() + STROKE_TIME
	timedActions[uid] = untilTime
	writeAction(uid, "Stroke", untilTime, nil, player.UserId)
	local now = os.clock()
	if now - (lastStroke[uid] or -math.huge) >= STROKE_XP_COOLDOWN then
		lastStroke[uid] = now
		PetService.AddXp(owner, uid, STROKE_XP)
	end
	return true, nil
end

-- Lifecycle ---------------------------------------------------------------------------------------

-- Repairs saved data: at most two equipped pets, all of them owned and known.
local function onLoad(_player: Player, data: PlayerData)
	local uids: { string } = {}
	for uid, equipped in data.EquippedPets do
		local pet = data.Pets[uid]
		if equipped == true and pet and Pets[pet.Id] then
			table.insert(uids, uid)
		end
	end
	table.sort(uids)
	data.EquippedPets = {}
	for i = 1, math.min(#uids, PetRules.MaxEquipped) do
		data.EquippedPets[uids[i]] = true
	end
	for _, pet in data.Pets do
		pet.Xp = math.clamp(pet.Xp, 0, PetMath.MAX_XP)
	end
end

local function onReleasing(player: Player)
	for _, uid in PetService.GetEquipped(player) do
		destroyState(uid)
	end
	releasing[player] = true
	-- Release hooks of other services still run in this resumption and may call GetEquipped.
	task.defer(function()
		slots[player] = nil
		locks[player] = nil
		releasing[player] = nil
	end)
end

local function step()
	local now = workspace:GetServerTimeNow()
	for uid, untilTime in timedActions do
		if now >= untilTime then
			timedActions[uid] = nil
			writeAction(uid, baseActions[uid], 0)
		end
	end
	local clock = os.clock()
	for uid, last in lastItemUse do
		if clock - last > FEED_COOLDOWN then
			lastItemUse[uid] = nil
		end
	end
	for uid, last in lastStroke do
		if clock - last > STROKE_XP_COOLDOWN then
			lastStroke[uid] = nil
		end
	end
end

function PetService.Init()
	DataService.AddLoadHook(onLoad)
	DataService.PlayerLoaded:Connect(function(player: Player, data: PlayerData)
		getSlots(player, data)
	end)
	DataService.PlayerReleasing:Connect(onReleasing)

	Net.OnFunction("Pet_Equip", PetService.Equip)
	Net.OnFunction("Pet_Unequip", PetService.Unequip)
	Net.OnFunction("Pet_Rename", rename)
	Net.OnFunction("Pet_Favorite", favorite)
	Net.OnFunction("Pet_Release", release)
	Net.OnFunction("Pet_UseItem", useItem)
	Net.OnFunction("Pet_Trick", trick)
	Net.OnFunction("Pet_Stroke", stroke)
end

function PetService.Start()
	task.spawn(function()
		while true do
			task.wait(TICK)
			step()
		end
	end)
end

return PetService
