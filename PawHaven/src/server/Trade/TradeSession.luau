--!strict
--[[
	TradeSession - state machine of one trade between two players. Pure logic without remotes, no yields.

	  Negotiating --both accept--> Confirming --both confirm--> Committing --> (TradeService finishes)
	       ^------ offer changed / back -----'
	Every change of an offer raises Revision, clears all accepts and locks accepting for ChangeLock seconds, so a
	last-second swap can never slip under an accept that is already on its way.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Parent.Services

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local TradeRules = require(ReplicatedStorage.Shared.Config.TradeRules)
local DataService = require(Services.DataService)
local TradeGoods = require(script.Parent.TradeGoods)

export type Party = {
	Player: Player,
	UserId: number,
	Name: string,
	DisplayName: string,
	Offer: { TradeGoods.Slot },
	Accepted: boolean,
	Confirmed: boolean,
}
type LogEntry = { Number: number, By: Party, Kind: string, Id: string?, Count: number? }
export type Session = {
	Id: string,
	Stage: "Negotiating" | "Confirming" | "Committing",
	Revision: number,
	LockUntil: number,
	ConfirmFrom: number,
	LastActivity: number,
	Notice: string?,
	Parties: { Party },
	Log: { LogEntry },
	LogCount: number,
	Frozen: { { TradeRules.TradeItem } }?, -- descriptions of both offers once the goods are in escrow
}

local TradeSession = {}

local function newParty(player: Player): Party
	return {
		Player = player,
		UserId = player.UserId,
		Name = player.Name,
		DisplayName = player.DisplayName,
		Offer = {},
		Accepted = false,
		Confirmed = false,
	}
end

function TradeSession.new(a: Player, b: Player): Session
	return {
		Id = DataService.NewUid(),
		Stage = "Negotiating",
		Revision = 1,
		LockUntil = 0,
		ConfirmFrom = 0,
		LastActivity = os.clock(),
		Notice = nil,
		Parties = { newParty(a), newParty(b) },
		Log = {},
		LogCount = 0,
		Frozen = nil,
	}
end

function TradeSession.Party(session: Session, player: Player): (Party, Party)
	local a, b = session.Parties[1], session.Parties[2]
	if a.Player == player then
		return a, b
	end
	return b, a
end

function TradeSession.BackToNegotiation(session: Session)
	session.Stage = "Negotiating"
	for _, party in session.Parties do
		party.Accepted = false
		party.Confirmed = false
	end
end

local function changed(session: Session, notice: string?)
	TradeSession.BackToNegotiation(session)
	session.Revision += 1
	session.LockUntil = os.clock() + TradeRules.ChangeLock
	session.Notice = notice
end

-- Kind: "Add" | "Remove" | "Accept" | "Say" | "Wish"
local function log(session: Session, party: Party, kind: string, id: string?, count: number?)
	session.LogCount += 1
	table.insert(session.Log, { Number = session.LogCount, By = party, Kind = kind, Id = id, Count = count })
	if #session.Log > TradeRules.LogLimit then
		table.remove(session.Log, 1)
	end
end

function TradeSession.Say(session: Session, player: Player, phraseId: string): (boolean, string?)
	if not TradeRules.Phrase(phraseId) then
		return false, "Diesen Satz gibt es nicht."
	end
	log(session, (TradeSession.Party(session, player)), "Say", phraseId)
	return true, nil
end

function TradeSession.Wish(session: Session, player: Player, id: string): (boolean, string?)
	if session.Stage ~= "Negotiating" then
		return false, "Dafür ist es jetzt zu spät."
	elseif not TradeRules.CanWish(id) then
		return false, "Das kann man nicht tauschen."
	end
	log(session, (TradeSession.Party(session, player)), "Wish", id)
	return true, nil
end

local function slotName(party: Party, slot: TradeGoods.Slot): string
	local id = slot.Id
	if slot.Type == "Pet" then
		local data = DataService.Get(party.Player)
		local pet = data and data.Pets[id]
		if not pet then
			return "ein Haustier"
		end
		id = pet.Id
	end
	local entry = Catalog.Get(id)
	return if entry then entry.Name else "etwas"
end

local function findSlot(party: Party, kind: string, id: string): number?
	for i, slot in party.Offer do
		if slot.Type == kind and slot.Id == id then
			return i
		end
	end
	return nil
end

--[[
	Drops everything from the offers that its owner cannot give any more (released, fused, eaten, sold, marked as
	favourite, ...). Returns true if something changed; all accepts are gone then.
]]
function TradeSession.Refresh(session: Session): boolean
	if session.Stage == "Committing" then
		return false
	end
	local notice: string? = nil
	for _, party in session.Parties do
		local data = DataService.Get(party.Player)
		for i = #party.Offer, 1, -1 do
			local slot = party.Offer[i]
			local ok = data ~= nil
			if data and slot.Type == "Pet" then
				ok = TradeGoods.PetProblem(data, slot.Id) == nil
			elseif data then
				ok = (data.Inventory[slot.Id] or 0) >= slot.Count
			end
			if not ok then
				notice = `Bei {party.DisplayName} ist {slotName(party, slot)} nicht mehr verfügbar.`
				table.remove(party.Offer, i)
				if slot.Type == "Pet" then
					TradeGoods.SetLocked(party.Player, slot.Id, false)
				end
			end
		end
	end
	if notice then
		changed(session, notice)
	end
	return notice ~= nil
end

-- Gives the offered pets free again. Call when the session ends.
function TradeSession.Unlock(session: Session)
	for _, party in session.Parties do
		for _, slot in party.Offer do
			if slot.Type == "Pet" then
				TradeGoods.SetLocked(party.Player, slot.Id, false)
			end
		end
	end
end

-- Would both inventories survive this trade? The commit checks it again.
local function roomProblem(session: Session): string?
	local a, b = session.Parties[1], session.Parties[2]
	local dataA, dataB = DataService.Get(a.Player), DataService.Get(b.Player)
	local goodsA = if dataA then TradeGoods.Collect(dataA, a.Offer) else nil
	local goodsB = if dataB then TradeGoods.Collect(dataB, b.Offer) else nil
	if not dataA or not dataB or not goodsA or not goodsB then
		return "Ein Angebot ist nicht mehr gültig."
	elseif not TradeGoods.HasRoom(dataA, goodsA, goodsB) then
		return `{a.DisplayName} hat dafür nicht genug Platz im Inventar.`
	elseif not TradeGoods.HasRoom(dataB, goodsB, goodsA) then
		return `{b.DisplayName} hat dafür nicht genug Platz im Inventar.`
	end
	return nil
end

local function mayChange(session: Session): (boolean, string?)
	if session.Stage == "Confirming" then
		return false, "Geh erst zurück, um dein Angebot zu ändern."
	elseif session.Stage ~= "Negotiating" then
		return false, "Der Handel wird gerade abgeschlossen."
	end
	return true, nil
end

function TradeSession.SetPet(session: Session, player: Player, uid: string, offered: boolean): (boolean, string?)
	local may, message = mayChange(session)
	if not may then
		return false, message
	end
	local party = TradeSession.Party(session, player)
	local index = findSlot(party, "Pet", uid)
	if (index ~= nil) == offered then
		return true, nil
	end
	local notice: string? = nil
	if index then
		notice = `{party.DisplayName} hat {slotName(party, party.Offer[index])} entfernt!`
		local data = DataService.Get(player)
		local pet = data and data.Pets[uid]
		log(session, party, "Remove", if pet then pet.Id else nil, 1)
		table.remove(party.Offer, index)
	else
		local data = DataService.Get(player)
		if not data then
			return false, "Deine Daten sind noch nicht geladen."
		end
		local problem = TradeGoods.PetProblem(data, uid)
		if problem then
			return false, problem
		elseif TradeGoods.IsLocked(player, uid) then
			return false, "Dieses Haustier ist gerade beschäftigt."
		elseif #party.Offer >= TradeRules.MaxSlots then
			return false, `Mehr als {TradeRules.MaxSlots} Plätze gibt es nicht.`
		end
		table.insert(party.Offer, { Type = "Pet" :: "Pet", Id = uid, Count = 1 })
		log(session, party, "Add", data.Pets[uid].Id, 1)
	end
	TradeGoods.SetLocked(player, uid, offered)
	session.LastActivity = os.clock()
	changed(session, notice)
	return true, nil
end

function TradeSession.SetItem(session: Session, player: Player, id: string, count: number): (boolean, string?)
	local may, message = mayChange(session)
	if not may then
		return false, message
	end
	local party = TradeSession.Party(session, player)
	local index = findSlot(party, "Item", id)
	local before = if index then party.Offer[index].Count else 0
	if before == count then
		return true, nil
	end
	if count > 0 then
		local data = DataService.Get(player)
		if not TradeRules.IsTradeableItem(id) then
			return false, "Das kann man nicht tauschen."
		elseif not data or (data.Inventory[id] or 0) < count then
			return false, "So viel hast du davon nicht."
		elseif not index and #party.Offer >= TradeRules.MaxSlots then
			return false, `Mehr als {TradeRules.MaxSlots} Plätze gibt es nicht.`
		end
	end
	local notice: string? = nil
	if count < before then
		local name = (Catalog.Get(id) :: Catalog.Entry).Name
		notice = if count == 0
			then `{party.DisplayName} hat {name} entfernt!`
			else `{party.DisplayName} bietet nur noch {count}x {name} an!`
	end
	if count == 0 then
		table.remove(party.Offer, index :: number)
	elseif index then
		party.Offer[index].Count = count
	else
		table.insert(party.Offer, { Type = "Item" :: "Item", Id = id, Count = count })
	end
	log(session, party, if count > before then "Add" else "Remove", id, math.abs(count - before))
	session.LastActivity = os.clock()
	changed(session, notice)
	return true, nil
end

function TradeSession.SetAccepted(session: Session, player: Player, revision: number, accepted: boolean): (boolean, string?)
	if session.Stage == "Committing" then
		return false, "Der Handel wird gerade abgeschlossen."
	end
	local party, partner = TradeSession.Party(session, player)
	if not accepted then
		session.LastActivity = os.clock()
		if session.Stage == "Confirming" then
			TradeSession.BackToNegotiation(session)
			session.Notice = `{party.DisplayName} möchte noch etwas ändern.`
		else
			party.Accepted = false
		end
		return true, nil
	end
	if session.Stage ~= "Negotiating" or party.Accepted then
		return true, nil
	elseif TradeSession.Refresh(session) or revision ~= session.Revision then
		return false, "Das Angebot hat sich geändert. Schau es dir nochmal an."
	elseif os.clock() < session.LockUntil then
		return false, "Moment noch - das Angebot wurde gerade geändert."
	elseif #party.Offer + #partner.Offer == 0 then
		return false, "Legt erst etwas in den Handel."
	end
	local problem = roomProblem(session)
	if problem then
		return false, problem
	end
	session.LastActivity = os.clock()
	party.Accepted = true
	log(session, party, "Accept")
	if partner.Accepted then
		session.Stage = "Confirming"
		session.ConfirmFrom = os.clock() + TradeRules.ConfirmDelay
		session.Notice = nil
	end
	return true, nil
end

-- Third result: true exactly once, when both confirmed. The stage is Committing from then on.
function TradeSession.Confirm(session: Session, player: Player, revision: number): (boolean, string?, boolean)
	if session.Stage == "Committing" then
		return true, nil, false
	elseif session.Stage ~= "Confirming" then
		return false, "Ihr müsst beide zuerst annehmen.", false
	elseif TradeSession.Refresh(session) or revision ~= session.Revision then
		return false, "Das Angebot hat sich geändert. Schau es dir nochmal an.", false
	elseif os.clock() < session.ConfirmFrom then
		return false, "Lies dir den Handel erst in Ruhe durch.", false
	end
	session.LastActivity = os.clock()
	local party, partner = TradeSession.Party(session, player)
	party.Confirmed = true
	if partner.Confirmed then
		session.Stage = "Committing"
		return true, nil, true
	end
	return true, nil, false
end

local function describeOffer(party: Party): { TradeRules.TradeItem }
	local out = {}
	local data = DataService.Get(party.Player)
	if data then
		for _, slot in party.Offer do
			if slot.Type == "Item" or data.Pets[slot.Id] then
				table.insert(out, TradeGoods.Describe(data, slot))
			end
		end
	end
	return out
end

-- Both offers as the players see them, in the order of session.Parties.
function TradeSession.Offers(session: Session): { { TradeRules.TradeItem } }
	return session.Frozen or { describeOffer(session.Parties[1]), describeOffer(session.Parties[2]) }
end

function TradeSession.View(session: Session, player: Player, offers: { { TradeRules.TradeItem } }): any
	local now = os.clock()
	local function side(index: number)
		local party = session.Parties[index]
		return {
			UserId = party.UserId,
			Name = party.Name,
			DisplayName = party.DisplayName,
			Offer = offers[index],
			Value = TradeRules.TotalValue(offers[index]),
			Accepted = party.Accepted,
			Confirmed = party.Confirmed,
		}
	end
	local own = if session.Parties[1].Player == player then 1 else 2
	local lines: { TradeRules.LogLine } = {}
	for i, entry in session.Log do
		lines[i] = { Number = entry.Number, Mine = entry.By == session.Parties[own], Kind = entry.Kind, Id = entry.Id, Count = entry.Count }
	end
	return {
		Id = session.Id,
		Stage = session.Stage,
		Revision = session.Revision,
		LockLeft = math.max(0, session.LockUntil - now),
		ConfirmLeft = math.max(0, session.ConfirmFrom - now),
		TimeoutLeft = math.max(0, session.LastActivity + TradeRules.InactivityTimeout - now),
		Notice = session.Notice,
		Log = lines,
		You = side(own),
		Partner = side(3 - own),
	}
end

return TradeSession
