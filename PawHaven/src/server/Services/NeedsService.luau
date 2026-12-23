--!strict
--[[
	NeedsService - needs of the player and the equipped pets (definitions in Config/Needs).

	data.Needs["player" | petUid][needId] = { StartedAt, Progress }. One shared loop
	  * lets new needs appear (countdown per owner, runs only while the pet is equipped),
	  * grows Progress of zone needs and of the running station session for player and pets at once,
	  * makes owners sick whose needs were ignored for a long time. Ignoring never harms a pet permanently.
	Only children have needs of their own (Config/Roles); pets have them with every role.
	Rewards are only paid in complete(), which requires and removes an active need.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Config.Items)
local Needs = require(ReplicatedStorage.Shared.Config.Needs)
local Net = require(ReplicatedStorage.Shared.Net)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Roles = require(ReplicatedStorage.Shared.Config.Roles)
local Types = require(ReplicatedStorage.Shared.Types)
local Weighted = require(ReplicatedStorage.Shared.Util.Weighted)
local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InteractionService = require(script.Parent.InteractionService)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)
local ZoneService = require(script.Parent.ZoneService)

type PlayerData = Types.PlayerData
type Session = { NeedId: string, Owner: string?, Position: Vector3, Radius: number, Pets: { string } }
type Runtime = {
	Timer: { [string]: number }, -- seconds until the next need of an owner
	Last: { [string]: string }, -- previous need of an owner
	Ignored: { [string]: number }, -- seconds with open needs but without fulfilling any
	Session: Session?,
}

local PLAYER = "player"
local TICK = 1
local STATION_RADIUS = 14
local MAX_PET, MAX_PLAYER = 3, 2
local PET_INTERVAL = NumberRange.new(40, 80)
local PLAYER_INTERVAL = NumberRange.new(60, 110)
local IDLE_INTERVAL = NumberRange.new(12, 25) -- after the last open need was fulfilled
local FIRST_INTERVAL = NumberRange.new(8, 18)
-- New players need something to do at once: quick, easy needs until the starter egg can hatch.
local BEGINNER_NEEDS = { "hungry", "thirsty", "playground" }
local BEGINNER_COUNT = 5
local BEGINNER_FIRST, BEGINNER_NEXT = 4, 8
local SICK_AFTER = 900
local FAVORITE_BONUS = 1.5
local PET_SHARE = 0.4 -- of a player need's PetXp, for every equipped pet

local WEIGHTS: { [string]: number } = {
	hungry = 14, thirsty = 14, sleep = 10, shower = 10, play = 12,
	school = 7, camping = 6, playground = 8, beach = 6, park = 8,
	sick = 0, -- only through neglect
}
local ACTIONS: { [string]: string } = {
	hungry = "Eat", thirsty = "Drink", sleep = "Sleep", shower = "Shower", play = "Play",
}

local NeedsService = {}
local runtimes: { [Player]: Runtime } = {}
local rng = Random.new()

local function petService(): any
	local module = script.Parent:FindFirstChild("PetService")
	return if module then (require :: any)(module) else nil
end

local function equippedPets(player: Player, data: PlayerData): { string }
	local out: { string } = {}
	local service = petService()
	for _, uid in (if service then service.GetEquipped(player) else {}) :: { string } do
		if data.Pets[uid] then
			table.insert(out, uid)
		end
	end
	return out
end

local function setAction(player: Player, uid: string, action: string?)
	local service = petService()
	if service then
		service.SetAction(player, uid, action)
	end
end

local function getRuntime(player: Player): Runtime
	local existing = runtimes[player]
	if existing then
		return existing
	end
	local rt: Runtime = { Timer = {}, Last = {}, Ignored = {}, Session = nil }
	runtimes[player] = rt
	return rt
end

local function isBeginner(data: PlayerData): boolean
	return (data.Stats.NeedsCompleted or 0) < BEGINNER_COUNT
end

local function roll(range: NumberRange): number
	return rng:NextNumber(range.Min, range.Max)
end

local function countActive(data: PlayerData, ownerKey: string): number
	local n = 0
	for _ in data.Needs[ownerKey] or {} do
		n += 1
	end
	return n
end

local function appliesTo(needId: string, ownerKey: string): boolean
	local need = Needs[needId]
	return need ~= nil and table.find(need.For, if ownerKey == PLAYER then "Player" else "Pet") ~= nil
end

local function playerHasNeeds(data: PlayerData): boolean
	return Roles.Get(data.Settings.Role).HasNeeds
end

-- Creating needs ----------------------------------------------------------------------------------

-- Next need for an owner, never one that is active or was the previous one.
function NeedsService._pick(data: PlayerData, ownerKey: string, last: string?): string?
	local active = data.Needs[ownerKey] or {}
	if ownerKey == PLAYER and isBeginner(data) then
		local start = data.Stats.NeedsCompleted or 0
		for i = 0, #BEGINNER_NEEDS - 1 do
			local id = BEGINNER_NEEDS[(start + i) % #BEGINNER_NEEDS + 1]
			if not active[id] and id ~= last then
				return id
			end
		end
	end
	local pet = data.Pets[ownerKey]
	local favorite = if pet and Pets[pet.Id] then Pets[pet.Id].FavoriteNeed else nil
	local entries: { Weighted.Entry } = {}
	for id, need in Needs do
		local weight = WEIGHTS[id] or 8
		if weight > 0 and not active[id] and id ~= last and appliesTo(id, ownerKey) then
			if id == favorite then
				weight *= 1.5
			end
			-- Trips are more fun together: prefer places another owner wants to visit anyway.
			if #need.Zones > 0 then
				for otherKey, others in data.Needs do
					if otherKey ~= ownerKey and others[id] and (otherKey == PLAYER or data.EquippedPets[otherKey]) then
						weight *= 3
						break
					end
				end
			end
			table.insert(entries, { Id = id, Weight = weight })
		end
	end
	return if #entries > 0 then Weighted.Pick(entries, rng) else nil
end

-- Activates a need. False if it does not fit the owner or is already active.
function NeedsService._add(player: Player, ownerKey: string, needId: string): boolean
	local data = DataService.Get(player)
	if not data or not appliesTo(needId, ownerKey) then
		return false
	end
	if not (if ownerKey == PLAYER then playerHasNeeds(data) else data.Pets[ownerKey] ~= nil) then
		return false
	end
	local needs = data.Needs[ownerKey]
	if not needs then
		needs = {}
		data.Needs[ownerKey] = needs
	end
	if needs[needId] then
		return false
	end
	needs[needId] = { StartedAt = os.time(), Progress = 0 }
	getRuntime(player).Last[ownerKey] = needId
	DataService.MarkDirty(player, "Needs", ownerKey)
	return true
end

local function makeSick(player: Player, data: PlayerData, ownerKey: string)
	local needs = data.Needs[ownerKey]
	if needs and countActive(data, ownerKey) >= (if ownerKey == PLAYER then MAX_PLAYER else MAX_PET) then
		-- replaces the oldest need, so the limit holds
		local oldest: string? = nil
		for id, state in needs do
			if not oldest or state.StartedAt < needs[oldest].StartedAt then
				oldest = id
			end
		end
		if oldest then
			needs[oldest] = nil
		end
	end
	if NeedsService._add(player, ownerKey, "sick") then
		NotifyService.Send(player, "🤒 Da fühlt sich jemand krank. Auf ins Krankenhaus!", "info")
	end
end

local function updateOwner(player: Player, data: PlayerData, rt: Runtime, ownerKey: string, dt: number)
	local active = countActive(data, ownerKey)
	local beginner = ownerKey == PLAYER and isBeginner(data)
	local timer = rt.Timer[ownerKey]
	if not timer then
		timer = if beginner then BEGINNER_FIRST else roll(FIRST_INTERVAL)
	elseif active == 0 then
		timer = math.min(timer, if beginner then BEGINNER_NEXT else IDLE_INTERVAL.Max)
	end
	timer -= dt
	if timer <= 0 then
		if active < (if ownerKey == PLAYER then MAX_PLAYER else MAX_PET) then
			local id = NeedsService._pick(data, ownerKey, rt.Last[ownerKey])
			if id then
				NeedsService._add(player, ownerKey, id)
			end
		end
		timer = if beginner
			then BEGINNER_NEXT
			else roll(if ownerKey == PLAYER then PLAYER_INTERVAL else PET_INTERVAL)
	end
	rt.Timer[ownerKey] = timer

	local needs = data.Needs[ownerKey]
	if active > 0 and needs and not needs.sick then
		local ignored = (rt.Ignored[ownerKey] or 0) + dt
		if ignored >= SICK_AFTER then
			ignored = 0
			makeSick(player, data, ownerKey)
		end
		rt.Ignored[ownerKey] = ignored
	else
		rt.Ignored[ownerKey] = 0
	end
end

-- Fulfilling needs --------------------------------------------------------------------------------

-- Pays and removes an active need. Returns the cash reward or nil when the need is not active.
local function complete(player: Player, data: PlayerData, ownerKey: string, needId: string): number?
	local needs = data.Needs[ownerKey]
	local need = Needs[needId]
	if not need or not needs or not needs[needId] then
		return nil
	end
	needs[needId] = nil
	DataService.MarkDirty(player, "Needs", ownerKey)

	local rt = getRuntime(player)
	rt.Ignored[ownerKey] = 0
	rt.Last[ownerKey] = needId
	if next(needs) == nil then
		rt.Timer[ownerKey] = math.min(rt.Timer[ownerKey] or math.huge, roll(IDLE_INTERVAL))
	end

	local cash, xp = need.Cash, need.PetXp
	local pet = data.Pets[ownerKey]
	if pet and Pets[pet.Id] and Pets[pet.Id].FavoriteNeed == needId then
		cash = math.floor(cash * FAVORITE_BONUS + 0.5)
		xp = math.floor(xp * FAVORITE_BONUS + 0.5)
	end
	EconomyService.Add(player, "Cash", cash, "need")
	local service = petService()
	if service then
		if pet then
			service.AddXp(player, ownerKey, xp)
		else
			for _, uid in equippedPets(player, data) do
				service.AddXp(player, uid, math.floor(xp * PET_SHARE + 0.5))
			end
		end
	end
	Net.FireClient(player, "Need_Done", ownerKey, needId, cash, if pet then xp else 0)
	Bus.Fire("NeedCompleted", player, { NeedId = needId, OwnerKey = ownerKey })
	return cash
end

local function notifyDone(player: Player, needId: string, cash: number)
	local need = Needs[needId]
	NotifyService.Send(player, `{need.Icon} {need.Name} erledigt! +{cash} 💵`, "reward")
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function endSession(player: Player, rt: Runtime)
	local session = rt.Session
	if session then
		rt.Session = nil
		for _, uid in session.Pets do
			setAction(player, uid, nil)
		end
	end
end

local function sessionCovers(session: Session?, ownerKey: string, needId: string): boolean
	return session ~= nil and session.NeedId == needId and (session.Owner == nil or session.Owner == ownerKey)
end

local function startSession(player: Player, needId: string, ownerKey: string?, position: Vector3, radius: number): boolean
	local data = DataService.Get(player)
	if not data or not Needs[needId] then
		return false
	end
	local rt = getRuntime(player)
	local current = rt.Session
	if current and current.NeedId == needId and current.Owner == ownerKey and (current.Position - position).Magnitude < 1 then
		return true -- same station again
	end
	local session: Session = { NeedId = needId, Owner = ownerKey, Position = position, Radius = radius, Pets = {} }
	local found = false
	local playerNeeds = data.Needs[PLAYER]
	if playerNeeds and playerNeeds[needId] and sessionCovers(session, PLAYER, needId) then
		found = true
	end
	for _, uid in equippedPets(player, data) do
		local needs = data.Needs[uid]
		if needs and needs[needId] and sessionCovers(session, uid, needId) then
			found = true
			table.insert(session.Pets, uid)
		end
	end
	if not found then
		return false
	end
	endSession(player, rt)
	rt.Session = session
	if ACTIONS[needId] then
		for _, uid in session.Pets do
			setAction(player, uid, ACTIONS[needId])
		end
	end
	return true
end

local function inAnyZone(player: Player, zones: { string }): boolean
	for _, zoneId in zones do
		if ZoneService.IsIn(player, zoneId) then
			return true
		end
	end
	return false
end

local function updateProgress(player: Player, data: PlayerData, rt: Runtime, owners: { string }, dt: number)
	local session = rt.Session
	if session then
		local position = rootPosition(player)
		if not position or (position - session.Position).Magnitude > session.Radius then
			endSession(player, rt)
			session = nil
		end
	end
	local sessionBusy = false
	local earned: { [string]: number } = {}
	for _, ownerKey in owners do
		-- clone: complete() removes entries
		for needId, state in table.clone(data.Needs[ownerKey] or {}) do
			local need = Needs[needId]
			local atStation = sessionCovers(session, ownerKey, needId)
			if atStation or inAnyZone(player, need.Zones) then
				state.Progress = math.min(1, state.Progress + dt / need.Duration)
				DataService.MarkDirty(player, "Needs", ownerKey)
				if state.Progress >= 0.999 then
					earned[needId] = (earned[needId] or 0) + (complete(player, data, ownerKey, needId) or 0)
				elseif atStation then
					sessionBusy = true
				end
			end
		end
	end
	if session and not sessionBusy then
		endSession(player, rt)
	end
	for needId, cash in earned do
		notifyDone(player, needId, cash)
	end
end

-- Removes needs of pets that were traded, fused or released, and those of players who are parents now.
local function cleanup(player: Player, data: PlayerData, rt: Runtime)
	for ownerKey in data.Needs do
		if not (if ownerKey == PLAYER then playerHasNeeds(data) else data.Pets[ownerKey] ~= nil) then
			data.Needs[ownerKey] = nil
			rt.Timer[ownerKey], rt.Last[ownerKey], rt.Ignored[ownerKey] = nil, nil, nil
			DataService.MarkDirty(player, "Needs", ownerKey)
		end
	end
end

function NeedsService._update(player: Player, dt: number)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local rt = getRuntime(player)
	cleanup(player, data, rt)
	local owners = equippedPets(player, data)
	if playerHasNeeds(data) then
		table.insert(owners, 1, PLAYER)
	end
	updateProgress(player, data, rt, owners, dt)
	for _, ownerKey in owners do
		updateOwner(player, data, rt, ownerKey, dt)
	end
end

-- Public API --------------------------------------------------------------------------------------

-- Starts a timed session for an active need at the player's current position. Without ownerKey it counts for
-- the player and all equipped pets that have the need. False if nobody has it.
function NeedsService.Progress(player: Player, needId: string, ownerKey: string?): boolean
	local position = rootPosition(player)
	return position ~= nil and startSession(player, needId, ownerKey, position, STATION_RADIUS)
end

-- Fulfils an active need at once (food, toy, medicine). The caller has already checked and paid the item;
-- false = nothing happened, the item must not be consumed.
function NeedsService.UseItem(player: Player, needId: string, ownerKey: string): boolean
	local data = DataService.Get(player)
	local need = Needs[needId]
	if not data or not need or not need.Item or (ownerKey ~= PLAYER and not data.Pets[ownerKey]) then
		return false
	end
	local cash = complete(player, data, ownerKey, needId)
	if not cash then
		return false
	end
	notifyDone(player, needId, cash)
	return true
end

function NeedsService.Init()
	InteractionService.Register("Need", function(player, part, needId)
		local need = Needs[needId]
		if not need then
			warn("[Needs] station with unknown need", needId, part:GetFullName())
			return
		end
		local radius = STATION_RADIUS + part.Size.Magnitude / 2
		if not startSession(player, needId, nil, part.Position, radius) then
			NotifyService.Send(player, `{need.Icon} Das braucht gerade niemand.`, "info")
		end
	end)

	Net.OnFunction("Need_UseItem", function(player, itemId): (boolean, any)
		local item = Items[itemId]
		local needId = item and item.Restores
		local data = DataService.Get(player)
		if not data or not needId or not appliesTo(needId, PLAYER) then
			return false, "Das kannst du nicht benutzen."
		end
		local needs = data.Needs[PLAYER]
		if not needs or not needs[needId] or not Needs[needId].Item then
			return false, "Das brauchst du gerade nicht."
		end
		if not InventoryService.TryRemove(player, itemId, 1) then
			return false, "Davon hast du nichts mehr."
		end
		return NeedsService.UseItem(player, needId, PLAYER), nil
	end)

	DataService.AddLoadHook(function(_, data)
		for ownerKey, needs in data.Needs do
			for needId in needs do
				if not appliesTo(needId, ownerKey) then
					needs[needId] = nil -- removed or changed in an update
				end
			end
		end
	end)
end

function NeedsService.Start()
	Players.PlayerRemoving:Connect(function(player)
		runtimes[player] = nil
	end)
	task.spawn(function()
		while true do
			local dt = math.min(task.wait(TICK), 3)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(NeedsService._update, player, dt)
				if not ok then
					warn("[Needs]", err)
				end
			end
		end
	end)
end

return NeedsService
