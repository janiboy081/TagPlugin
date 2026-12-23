--!strict
--[[
	TradeCommit - moves the goods of an agreed trade so that they can neither be duplicated nor lost.

	Idea: ESCROW + LEDGER. Two player records cannot be written atomically, so one single record decides.
	  1 Escrow   One synchronous block re-checks both offers, takes the goods out of both inventories and stores them
	             in data.PendingTrade = { TxId, Give, Receive, History }. From here on nobody can spend, fuse or sell
	             them, because they are in nobody's inventory; a rollback can therefore never fail. (The pet locks of
	             PetService only protect the offers before this point.)
	  2 Prepare  DataService.SaveNow for both. Both records on disk now contain the escrow.
	  3 Decide   TradeLedger: "committed" is written, unless somebody already wrote "aborted". THE commit point.
	  4 Resolve  committed -> add Receive, aborted -> add Give; PendingTrade = nil in the same synchronous step.
	Whoever loads a record that still has a PendingTrade resolves it with the same rule before the player can play.
	The load hook asks the ledger with "aborted": if there is no verdict yet, a late commit becomes impossible.

	Rule for step 3: it only starts if both saves succeeded and both players are still in the session in which the
	goods were taken. Otherwise nobody will ever write "committed" for this TxId and both sides roll back.

	What can go wrong                             Disk A       Disk B       Ledger     Result
	--------------------------------------------  -----------  -----------  ---------  -----------------------------------
	crash after 1, before any save                old          old          -          both keep the originals (old record)
	crash / failure after only A was saved        escrow       old          -          A: load -> aborted -> originals back
	save of A or B fails (all retries)            old/escrow   old/escrow   -          rollback in memory at once; a record
	                                                                                   that holds the escrow aborts on load
	SaveNow says "failed" but had written         escrow       any          -          same as above
	crash between 2 and 3                         escrow       escrow       -          both abort on load
	A leaves during 1-2                           escrow (*)   any          -          3 is not started; B gets the originals
	                                                                                   back, A gets them on the next load
	A leaves during 3                             escrow       escrow       written    A gets the received goods on load
	A leaves during 3 and rejoins before the      escrow       escrow       aborted    A's load hook was first: A has the
	  ledger answers                                or committed               or c.   originals, the commit reads "aborted"
	                                                                                   and B rolls back - or the reverse
	ledger does not answer (verdict unknown!)     escrow       escrow       ?          goods stay in escrow, retry until there
	                                                                                   is a verdict; nothing is guessed
	crash after 3, before the next save           escrow       escrow       committed  both receive on load
	crash after 4 and the next autosave of A      new          escrow       committed  B receives on load, A is done
	load while the ledger is down                 escrow       -            ?          login refused, data untouched
	server shutdown                               like "leaves": the release save contains the escrow
	(*) or old, if that save fails as well: then the goods are simply still in A's inventory on disk.

	Two trades in a row: a record on disk may still show the resolved trade 1 while trade 2 begins. Step 2 of trade 2
	replaces it by the resolved state, and without this save trade 2 is aborted.
	Autosaves in between are harmless: they write either the escrow or a resolved state, never something in the middle,
	because 1 and 4 do not yield.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Parent.Services

local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local TradeRules = require(ReplicatedStorage.Shared.Config.TradeRules)
local Types = require(ReplicatedStorage.Shared.Types)
local DataService = require(Services.DataService)
local TradeGoods = require(script.Parent.TradeGoods)
local TradeLedger = require(script.Parent.TradeLedger)

type PlayerData = Types.PlayerData
export type Pending = { TxId: string, Give: TradeGoods.Goods, Receive: TradeGoods.Goods, History: any }
export type Side = { Player: Player, Data: PlayerData }
export type Transaction = { TxId: string, Sides: { Side } }
-- "Left": both players are gone before there was a verdict; their load hooks finish the job.
export type Result = "Committed" | "Aborted" | "Left"

local LEDGER_ATTEMPTS = 4
local MAX_RETRY_DELAY = 30

local TradeCommit = {}

local function historyItems(data: PlayerData, offer: { TradeGoods.Slot }): { any }
	local out = {}
	for _, slot in offer do
		local item: any = TradeGoods.Describe(data, slot)
		item.Uid = nil
		table.insert(out, item)
	end
	return out
end

-- Turns the escrow into normal goods. No yields. `player` is nil while loading.
local function resolve(player: Player?, data: PlayerData, committed: boolean)
	local pending = data.PendingTrade :: Pending
	data.PendingTrade = nil
	if not committed then
		TradeGoods.Give(player, data, pending.Give)
		return
	end
	TradeGoods.Give(player, data, pending.Receive)
	table.insert(data.TradeHistory, pending.History)
	while #data.TradeHistory > TradeRules.HistoryLimit do
		table.remove(data.TradeHistory, 1)
	end
	if player then
		DataService.MarkDirty(player, "TradeHistory")
		DataService.AddStat(player, "TradesCompleted", 1)
	else
		data.Stats.TradesCompleted = (data.Stats.TradesCompleted or 0) + 1
	end
end

-- Is this player still in the very session whose data is in escrow for txId?
local function isLive(side: Side, txId: string): boolean
	local data = DataService.Get(side.Player)
	return data ~= nil and data == side.Data and data.PendingTrade ~= nil and data.PendingTrade.TxId == txId
end

--[[
	Step 1. Does not yield and changes either both players or nobody.
	Returns the transaction or nil and a message for the players.
]]
function TradeCommit.Begin(
	playerA: Player,
	offerA: { TradeGoods.Slot },
	playerB: Player,
	offerB: { TradeGoods.Slot }
): (Transaction?, string?)
	local dataA, dataB = DataService.Get(playerA), DataService.Get(playerB)
	if not dataA or not dataB or playerA == playerB then
		return nil, "Der Handel ist nicht mehr möglich."
	elseif dataA.PendingTrade or dataB.PendingTrade then
		return nil, "Ein früherer Handel wird noch abgeschlossen."
	end
	local goodsA, goodsB = TradeGoods.Collect(dataA, offerA), TradeGoods.Collect(dataB, offerB)
	if not goodsA or not goodsB then
		return nil, "Ein Angebot ist nicht mehr gültig."
	elseif not TradeGoods.HasRoom(dataA, goodsA, goodsB) or not TradeGoods.HasRoom(dataB, goodsB, goodsA) then
		return nil, "Bei einem von euch ist das Inventar dafür zu voll."
	end

	local txId = DataService.NewUid()
	local itemsA, itemsB = historyItems(dataA, offerA), historyItems(dataB, offerB)
	local now = os.time()
	local function pending(give: TradeGoods.Goods, receive: TradeGoods.Goods, partner: Player, given: any, received: any): Pending
		return {
			TxId = txId,
			Give = give,
			Receive = TradeGoods.ForReceiver(receive),
			History = {
				Time = now,
				PartnerId = partner.UserId,
				PartnerName = partner.DisplayName,
				Given = TableUtil.DeepCopy(given),
				Received = TableUtil.DeepCopy(received),
			},
		}
	end
	local pendingA = pending(goodsA, goodsB, playerB, itemsA, itemsB)
	local pendingB = pending(goodsB, goodsA, playerA, itemsB, itemsA)

	-- Remember the counts so that an unexpected error in PetService cannot leave a half-taken offer.
	local countsA, countsB = table.clone(dataA.Inventory), table.clone(dataB.Inventory)
	local ok, err = pcall(function()
		TradeGoods.Take(playerA, dataA, goodsA)
		TradeGoods.Take(playerB, dataB, goodsB)
	end)
	if not ok then
		warn(`[Trade] taking the goods failed, undoing: {err}`)
		TradeGoods.Give(playerA, dataA, { Pets = goodsA.Pets, Items = {} })
		TradeGoods.Give(playerB, dataB, { Pets = goodsB.Pets, Items = {} })
		for id in goodsA.Items do
			dataA.Inventory[id] = countsA[id]
			DataService.MarkDirty(playerA, "Inventory", id)
		end
		for id in goodsB.Items do
			dataB.Inventory[id] = countsB[id]
			DataService.MarkDirty(playerB, "Inventory", id)
		end
		return nil, "Da ist etwas schiefgelaufen. Niemand hat etwas verloren."
	end
	dataA.PendingTrade = pendingA
	dataB.PendingTrade = pendingB
	return { TxId = txId, Sides = { { Player = playerA, Data = dataA }, { Player = playerB, Data = dataB } } }, nil
end

--[[
	Steps 2-4. Yields until there is a verdict. onResolved(player, committed) runs for every player that is still
	here, in the same step in which their goods arrive. onDelay runs once if the ledger does not answer.
]]
function TradeCommit.Finish(
	tx: Transaction,
	onResolved: (player: Player, committed: boolean) -> (),
	onDelay: () -> ()
): Result
	local saved, waiting = 0, #tx.Sides
	for _, side in tx.Sides do
		task.spawn(function()
			local ok, result = pcall(DataService.SaveNow, side.Player)
			if ok and result then
				saved += 1
			end
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait(0.05)
	end

	local a, b = tx.Sides[1], tx.Sides[2]
	local verdict: TradeLedger.Verdict? = nil
	if saved == #tx.Sides and isLive(a, tx.TxId) and isLive(b, tx.TxId) then
		verdict = TradeLedger.Decide(tx.TxId, "committed", LEDGER_ATTEMPTS)
		if not verdict then
			onDelay()
			local delay = 5
			while not verdict do
				task.wait(delay)
				delay = math.min(delay * 1.5, MAX_RETRY_DELAY)
				if not isLive(a, tx.TxId) and not isLive(b, tx.TxId) then
					return "Left"
				end
				verdict = TradeLedger.Decide(tx.TxId, "committed", 1)
			end
		end
	else
		verdict = "aborted" -- no ledger entry needed: a missing one already means "not committed"
	end

	local committed = verdict == "committed"
	local resolved = {}
	for _, side in tx.Sides do
		if isLive(side, tx.TxId) then
			resolve(side.Player, side.Data, committed)
			table.insert(resolved, side.Player)
		end
	end
	for _, player in resolved do
		onResolved(player, committed)
	end
	return if committed then "Committed" else "Aborted"
end

-- DataService load hook. Raises (= login refused, nothing saved) if the ledger cannot be asked.
function TradeCommit.OnLoad(player: Player, data: PlayerData)
	local pending = data.PendingTrade :: Pending?
	if not pending then
		return
	end
	local verdict = TradeLedger.Decide(pending.TxId, "aborted", LEDGER_ATTEMPTS)
	if not verdict then
		error(`trade {pending.TxId} of {player.UserId} has no verdict`)
	end
	resolve(nil, data, verdict == "committed")
end

return TradeCommit
