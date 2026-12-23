--!strict
--[[
	TradeService - trade requests, running trades and their remotes.
	Logic of one trade: Trade/TradeSession. Moving the goods safely: Trade/TradeCommit.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local TradeRules = require(ReplicatedStorage.Shared.Config.TradeRules)
local Bus = require(script.Parent.Parent.Bus)
local TradeCommit = require(script.Parent.Parent.Trade.TradeCommit)
local TradeSession = require(script.Parent.Parent.Trade.TradeSession)
local DataService = require(script.Parent.DataService)

type Session = TradeSession.Session
type Request = { From: Player, To: Player, Expires: number }

local PLAYTIME_KEY = "TradePlaytime" -- data.Flags: seconds played, only counted up to MinPlaytime
local FRIEND_CACHE = 120

local TradeService = {}

local active: { [Player]: Session } = {}
local requests: { Request } = {}
local cooldowns: { [Player]: { [number]: number } } = {} -- sender -> target user id -> clock
local friends: { [Player]: { [number]: { Value: boolean, Until: number } } } = {}

-- Helpers -----------------------------------------------------------------------------------------

-- May yield (web call), cached.
local function areFriends(player: Player, otherId: number): boolean
	local cache = friends[player]
	if not cache then
		cache = {}
		friends[player] = cache
	end
	local entry = cache[otherId]
	if entry and entry.Until > os.clock() then
		return entry.Value
	end
	local ok, result = pcall(function()
		return player:IsFriendsWithAsync(otherId)
	end)
	if ok and player.Parent then
		cache[otherId] = { Value = result, Until = os.clock() + FRIEND_CACHE }
	end
	return ok and result
end

local function playedEnough(player: Player): boolean
	local data = DataService.Get(player)
	return data ~= nil and (data.Flags[PLAYTIME_KEY] or 0) >= TradeRules.MinPlaytime
end

-- May yield. Does the target accept requests from this player?
local function acceptsFrom(target: Player, from: Player): boolean
	local data = DataService.Get(target)
	local setting = data and data.Settings.TradeRequests
	if setting == "Nobody" then
		return false
	elseif setting == "Friends" then
		return areFriends(target, from.UserId)
	end
	return data ~= nil
end

local function push(session: Session)
	local offers = TradeSession.Offers(session)
	for _, party in session.Parties do
		if party.Player.Parent then
			Net.FireClient(party.Player, "Trade_State", TradeSession.View(session, party.Player, offers))
		end
	end
end

local function finish(session: Session)
	TradeSession.Unlock(session)
	for _, party in session.Parties do
		if active[party.Player] == session then
			active[party.Player] = nil
		end
	end
end

local function sendEnd(player: Player, partnerName: string, result: string, message: string, given: any?, received: any?)
	if player.Parent then
		Net.FireClient(player, "Trade_Ended", {
			Result = result,
			Message = message,
			PartnerName = partnerName,
			Given = given,
			Received = received,
		})
	end
end

-- own: text for the causer, other: text for everybody else
local function cancel(session: Session, causer: Player?, own: string, other: string)
	finish(session)
	for _, party in session.Parties do
		local _, partner = TradeSession.Party(session, party.Player)
		sendEnd(party.Player, partner.DisplayName, "Cancelled", if party.Player == causer then own else other)
	end
end

local function removeRequest(index: number)
	local request = table.remove(requests, index)
	if request and request.To.Parent then
		Net.FireClient(request.To, "Trade_RequestGone", request.From.UserId)
	end
end

local function dropRequestsOf(player: Player)
	for i = #requests, 1, -1 do
		if requests[i].From == player or requests[i].To == player then
			removeRequest(i)
		end
	end
end

local function findRequest(from: Player, to: Player): number?
	for i, request in requests do
		if request.From == from and request.To == to and request.Expires > os.clock() then
			return i
		end
	end
	return nil
end

-- Conditions both players must meet at the moment a trade starts. No yield.
local function startProblem(player: Player, other: Player): string?
	local data, otherData = DataService.Get(player), DataService.Get(other)
	if not data then
		return "Deine Daten sind noch nicht geladen."
	elseif not otherData then
		return `{other.DisplayName} ist noch nicht bereit.`
	elseif active[player] then
		return "Du handelst gerade schon."
	elseif active[other] then
		return `{other.DisplayName} handelt gerade mit jemand anderem.`
	elseif data.PendingTrade then
		return "Dein letzter Handel wird noch abgeschlossen."
	elseif otherData.PendingTrade then
		return `{other.DisplayName} schließt noch einen Handel ab.`
	elseif not playedEnough(player) then
		local left = TradeRules.MinPlaytime - (data.Flags[PLAYTIME_KEY] or 0)
		return `Spiel noch etwa {math.ceil(left / 60)} Min., dann kannst du handeln.`
	elseif not playedEnough(other) then
		return `{other.DisplayName} ist noch zu neu zum Handeln.`
	end
	return nil
end

local function start(a: Player, b: Player)
	local session = TradeSession.new(a, b)
	active[a] = session
	active[b] = session
	dropRequestsOf(a)
	dropRequestsOf(b)
	push(session)
end

-- Requests ----------------------------------------------------------------------------------------

local function listPlayers(player: Player): (boolean, any)
	local character = player.Character
	local root = character and character.PrimaryPart
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local otherCharacter = other.Character
			local otherRoot = otherCharacter and otherCharacter.PrimaryPart
			local status = "Ok"
			if not DataService.Get(other) then
				status = "Loading"
			elseif active[other] then
				status = "Busy"
			elseif not playedEnough(other) then
				status = "New"
			elseif not acceptsFrom(other, player) then
				status = "Closed"
			end
			table.insert(list, {
				UserId = other.UserId,
				Name = other.Name,
				DisplayName = other.DisplayName,
				Distance = if root and otherRoot
					then math.floor((root.Position - otherRoot.Position).Magnitude)
					else nil,
				Status = status,
			})
		end
	end
	return true, list
end

local function request(player: Player, targetId: number): (boolean, any)
	local target = Players:GetPlayerByUserId(targetId)
	if not target then
		return false, "Dieser Spieler ist nicht mehr da."
	elseif target == player then
		return false, "Mit dir selbst handeln? Das wäre zu einfach."
	end
	local problem = startProblem(player, target)
	if problem then
		return false, problem
	end
	if findRequest(target, player) then
		start(target, player) -- both want to trade: no second question
		return true, "started"
	end
	local mine = cooldowns[player]
	if mine and (mine[targetId] or 0) > os.clock() then
		return false, `Warte noch {math.ceil(mine[targetId] - os.clock())} s, bevor du nochmal fragst.`
	end
	if not acceptsFrom(target, player) then
		return false, `{target.DisplayName} möchte keine Handelsanfragen.`
	end

	-- acceptsFrom may have yielded
	if not player.Parent or not target.Parent then
		return false, "Dieser Spieler ist nicht mehr da."
	end
	problem = startProblem(player, target)
	if problem then
		return false, problem
	end
	local incoming = 0
	for i = #requests, 1, -1 do
		if requests[i].From == player then
			removeRequest(i) -- one outgoing request at a time: the newest counts
		elseif requests[i].To == target then
			incoming += 1
		end
	end
	if incoming >= TradeRules.MaxIncoming then
		return false, `{target.DisplayName} hat gerade zu viele Anfragen.`
	end
	mine = cooldowns[player] or {}
	mine[targetId] = os.clock() + TradeRules.RequestCooldown
	cooldowns[player] = mine
	table.insert(requests, { From = player, To = target, Expires = os.clock() + TradeRules.RequestLifetime })
	Net.FireClient(target, "Trade_Incoming", {
		UserId = player.UserId,
		Name = player.Name,
		DisplayName = player.DisplayName,
		Lifetime = TradeRules.RequestLifetime,
	})
	return true, "sent"
end

local function respond(player: Player, fromId: number, accept: boolean): (boolean, any)
	local from = Players:GetPlayerByUserId(fromId)
	local index = from and findRequest(from, player)
	if not from or not index then
		return false, "Die Anfrage ist abgelaufen."
	end
	if not accept then
		removeRequest(index)
		Net.FireClient(from, "Notify", `{player.DisplayName} möchte gerade nicht handeln.`, "info")
		return true, nil
	end
	local problem = startProblem(player, from)
	if problem then
		return false, problem
	end
	start(from, player)
	return true, nil
end

-- Finishing ---------------------------------------------------------------------------------------

local function commit(session: Session)
	local a, b = session.Parties[1], session.Parties[2]
	local offers = TradeSession.Offers(session)
	session.Frozen = offers
	local tx, message = TradeCommit.Begin(a.Player, a.Offer, b.Player, b.Offer)
	if not tx then
		session.Frozen = nil
		TradeSession.BackToNegotiation(session)
		session.Notice = message
		push(session)
		return
	end
	push(session)

	local ok, err = pcall(TradeCommit.Finish, tx, function(player: Player, committed: boolean)
		local party, partner = TradeSession.Party(session, player)
		finish(session)
		if committed then
			local own = if party == a then 1 else 2
			sendEnd(player, partner.DisplayName, "Done", "Handel abgeschlossen!", offers[own], offers[3 - own])
			Bus.Fire("TradeCompleted", player, { PartnerId = partner.UserId })
		else
			sendEnd(
				player,
				partner.DisplayName,
				"Failed",
				"Der Handel hat nicht geklappt. Deine Sachen sind wieder in deinem Inventar."
			)
		end
	end, function()
		session.Notice = "Die Bestätigung dauert länger als sonst. Deine Sachen sind sicher."
		push(session)
	end)
	if not ok then
		-- The goods are still in PendingTrade; the load hook brings them back.
		warn(`[Trade] {tx.TxId} failed: {err}`)
	end
	finish(session)
end

-- Remotes -----------------------------------------------------------------------------------------

local function onSession(name: string, handler: (player: Player, session: Session, ...any) -> (boolean, any?))
	Net.OnFunction(name, function(player, ...)
		local session = active[player]
		if not session then
			return false, "Du handelst gerade mit niemandem."
		end
		return handler(player, session, ...)
	end)
end

function TradeService.Init()
	DataService.AddLoadHook(TradeCommit.OnLoad)
	DataService.AddReleaseHook(function(player)
		local session = active[player]
		-- While committing, TradeCommit notices the missing player itself.
		if session and session.Stage ~= "Committing" then
			cancel(session, player, "", `{player.DisplayName} hat das Spiel verlassen.`)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		dropRequestsOf(player)
		cooldowns[player] = nil
		friends[player] = nil
	end)

	Net.OnFunction("Trade_Players", listPlayers)
	Net.OnFunction("Trade_Request", request)
	Net.OnFunction("Trade_Respond", respond)
	Net.OnFunction("Trade_Get", function(player)
		local session = active[player]
		if not session then
			return true, nil
		end
		return true, TradeSession.View(session, player, TradeSession.Offers(session))
	end)
	onSession("Trade_SetPet", function(player, session, uid, offered)
		local ok, message = TradeSession.SetPet(session, player, uid, offered)
		if ok then
			push(session)
		end
		return ok, message
	end)
	onSession("Trade_SetItem", function(player, session, id, count)
		local ok, message = TradeSession.SetItem(session, player, id, count)
		if ok then
			push(session)
		end
		return ok, message
	end)
	onSession("Trade_Accept", function(player, session, revision, accepted)
		local ok, message = TradeSession.SetAccepted(session, player, revision, accepted)
		push(session) -- also after a refusal: the client was probably out of date
		return ok, message
	end)
	onSession("Trade_Confirm", function(player, session, revision)
		local ok, message, both = TradeSession.Confirm(session, player, revision)
		if both then
			task.spawn(commit, session)
		elseif session.Stage ~= "Committing" then
			push(session)
		end
		return ok, message
	end)
	onSession("Trade_Say", function(player, session, phraseId)
		local ok, message = TradeSession.Say(session, player, phraseId)
		if ok then
			push(session)
		end
		return ok, message
	end)
	onSession("Trade_Wish", function(player, session, id)
		local _, partner = TradeSession.Party(session, player)
		local data = DataService.Get(partner.Player)
		if not Settings.Read(if data then data.Settings else nil, "TradeSuggestions") then
			return false, `{partner.DisplayName} möchte keine Wünsche bekommen.`
		end
		local ok, message = TradeSession.Wish(session, player, id)
		if ok then
			push(session)
		end
		return ok, message
	end)
	onSession("Trade_Cancel", function(player, session)
		if session.Stage == "Committing" then
			return false, "Der Handel wird gerade abgeschlossen."
		end
		cancel(session, player, "Du hast den Handel abgebrochen.", `{player.DisplayName} hat den Handel abgebrochen.`)
		return true, nil
	end)
end

-- One loop for everything that runs out: requests, idle trades, vanished goods, minimum playtime.
function TradeService.Start()
	task.spawn(function()
		while true do
			local dt = task.wait(1)
			local now = os.clock()
			for i = #requests, 1, -1 do
				local entry = requests[i]
				if entry.Expires <= now then
					removeRequest(i)
					if entry.From.Parent then
						Net.FireClient(entry.From, "Notify", `{entry.To.DisplayName} hat nicht geantwortet.`, "info")
					end
				end
			end
			local seen: { [Session]: boolean } = {}
			for _, session in table.clone(active) do
				if not seen[session] and session.Stage ~= "Committing" then
					seen[session] = true
					if now - session.LastActivity > TradeRules.InactivityTimeout then
						local text = "Der Handel wurde beendet, weil zu lange nichts passiert ist."
						cancel(session, nil, text, text)
					elseif TradeSession.Refresh(session) then
						push(session)
					end
				end
			end
			for _, player in Players:GetPlayers() do
				local data = DataService.Get(player)
				if data then
					local played = data.Flags[PLAYTIME_KEY] or 0
					if played < TradeRules.MinPlaytime then
						data.Flags[PLAYTIME_KEY] = math.min(TradeRules.MinPlaytime, played + dt)
					end
				end
			end
		end
	end)
end

-- For other services: is this player in a trade right now?
function TradeService.IsTrading(player: Player): boolean
	return active[player] ~= nil
end

return TradeService
