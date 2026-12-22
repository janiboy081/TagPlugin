--!strict
--[[
	DataService - owns all persistent player data.

	* Session lock: only the session whose id is stored in the record may write it. This prevents the classic
	  "join a second server before the first one saved" duplication. Ids are per session, not per server, so a
	  quick rejoin on the same server also waits for the final save of the previous session.
	* A profile whose load failed is never saved (the player is kicked instead of losing data).
	* Saves of one profile are serialized; every DataStore call is retried with backoff.
	* Mutate the table returned by Get() synchronously, then call MarkDirty to replicate it to the client.
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local Types = require(ReplicatedStorage.Shared.Types)
local DataTemplate = require(script.Parent.Parent.DataTemplate)

export type PlayerData = Types.PlayerData
type Session = { LockId: string, Data: PlayerData, Saving: boolean, Released: boolean, LastSave: number }

local STORE_NAME = "PlayerData_v1"
local AUTOSAVE_INTERVAL = 120
local LOCK_TIMEOUT = 600 -- a lock not refreshed for this long belongs to a crashed server
local LOAD_ATTEMPTS = 11 -- waiting for the previous session to release the lock (about 40 s in total)
local MAX_LOCK_DELAY = 5
local MAX_RETRIES = 4
-- Server-only keys that are never sent to the client.
local PRIVATE_KEYS = { Receipts = true, PendingTrade = true }

local DataService = {}
DataService.PlayerLoaded = Signal.new() -- (player, data)
DataService.PlayerReleasing = Signal.new() -- (player) informational; use AddReleaseHook to change data

local sessions: { [Player]: Session } = {}
local loadHooks: { (player: Player, data: PlayerData) -> () } = {}
local releaseHooks: { (player: Player, data: PlayerData) -> () } = {}
local dirty: { [Player]: { [string]: { [string]: boolean } | boolean } } = {}
local flushScheduled = false
local closing = false

-- Store access ------------------------------------------------------------------------------------

-- Fallback for Studio sessions without "Enable Studio Access to API Services".
local memoryStore = {
	_data = {} :: { [string]: any },
	UpdateAsync = function(self: any, key: string, transform: (any) -> any)
		local new = transform(TableUtil.DeepCopy(self._data[key]))
		if new ~= nil then
			self._data[key] = TableUtil.DeepCopy(new)
		end
		return new
	end,
}

local store: any = nil

local function getStore(): any
	if store then
		return store
	end
	local ok, result = pcall(function()
		local dataStore = DataStoreService:GetDataStore(STORE_NAME)
		if RunService:IsStudio() then
			dataStore:GetAsync("__probe") -- errors when API access is disabled
		end
		return dataStore
	end)
	if ok then
		store = result
	elseif RunService:IsStudio() then
		warn("[DataService] DataStores nicht verfügbar - Daten bleiben nur in dieser Sitzung erhalten.", result)
		store = memoryStore
	else
		error(result)
	end
	return store
end

local function withRetries(label: string, fn: () -> any): (boolean, any)
	local lastErr: any
	for attempt = 1, MAX_RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		warn(`[DataService] {label} attempt {attempt}/{MAX_RETRIES} failed: {result}`)
		if attempt < MAX_RETRIES then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return false, lastErr
end

local function keyFor(userId: number): string
	return "player_" .. userId
end

-- Loading -----------------------------------------------------------------------------------------

local function acquire(player: Player, lockId: string): (PlayerData?, string?)
	for attempt = 1, LOAD_ATTEMPTS do
		local locked = false
		local loaded: any = nil
		local ok, err = withRetries("load " .. player.UserId, function()
			locked = false
			loaded = nil
			return getStore():UpdateAsync(keyFor(player.UserId), function(record: any): any
				record = record or {}
				local lock = record.Lock
				if lock and lock.Id ~= lockId and os.time() - lock.Time < LOCK_TIMEOUT then
					locked = true
					return nil -- cancels the write
				end
				locked = false
				record.Lock = { Id = lockId, Time = os.time() }
				record.Data = record.Data or TableUtil.DeepCopy(DataTemplate)
				loaded = record.Data
				return record
			end)
		end)
		if not ok then
			return nil, tostring(err)
		end
		if loaded and not locked then
			return loaded, nil
		end
		if not player.Parent then
			return nil, "left"
		end
		task.wait(math.min(attempt, MAX_LOCK_DELAY))
	end
	return nil, "locked"
end

-- Gives the lock back without touching the stored data.
local function unlock(userId: number, lockId: string)
	withRetries("unlock " .. userId, function()
		return getStore():UpdateAsync(keyFor(userId), function(record: any): any
			if not record or not record.Lock or record.Lock.Id ~= lockId then
				return nil
			end
			record.Lock = nil
			return record
		end)
	end)
end

-- Writes the profile. With release=true the lock is given up as well.
local function save(player: Player, session: Session, release: boolean): boolean
	while session.Saving do
		task.wait(0.1)
	end
	if session.Released then
		return false
	end
	session.Saving = true
	local lostLock = false
	local ok = withRetries("save " .. player.UserId, function()
		return getStore():UpdateAsync(keyFor(player.UserId), function(record: any): any
			record = record or {}
			if not record.Lock or record.Lock.Id ~= session.LockId then
				lostLock = true
				return nil
			end
			lostLock = false
			record.Data = session.Data
			record.Lock = if release then nil else { Id = session.LockId, Time = os.time() }
			return record
		end)
	end)
	session.Saving = false
	if lostLock then
		session.Released = true
		warn(`[DataService] lost session lock of {player.UserId}`)
		if player.Parent then
			player:Kick("Deine Spieldaten wurden auf einem anderen Server geöffnet. Bitte tritt erneut bei.")
		end
		return false
	end
	if ok then
		session.LastSave = os.clock()
		if release then
			session.Released = true
		end
	end
	return ok
end

local function onPlayerAdded(player: Player)
	if sessions[player] or closing then
		return
	end
	local lockId = HttpService:GenerateGUID(false)
	local data, reason = acquire(player, lockId)
	if not data then
		if player.Parent then
			player:Kick(
				if reason == "locked"
					then "Deine Daten werden noch auf einem anderen Server gespeichert. Versuche es gleich nochmal."
					else "Deine Spieldaten konnten nicht geladen werden. Bitte versuche es später nochmal."
			)
		end
		return
	end
	-- A used-up stack is a missing key. Reconciling it would hand out the starter items on every join.
	local inventory = if type(data.Inventory) == "table" then table.clone(data.Inventory) else nil
	TableUtil.Reconcile(data, DataTemplate)
	if inventory then
		data.Inventory = inventory
	end
	local session: Session = { LockId = lockId, Data = data, Saving = false, Released = false, LastSave = os.clock() }
	for _, hook in loadHooks do
		local ok, err = pcall(hook, player, data)
		if not ok then
			-- A failed hook could leave half-migrated data. Refuse to run (and to save) with it.
			warn(`[DataService] load hook failed for {player.UserId}: {err}`)
			session.Data = nil :: any
			break
		end
	end
	if session.Data == nil then
		player:Kick("Deine Spieldaten konnten nicht vorbereitet werden. Bitte versuche es später nochmal.")
		unlock(player.UserId, lockId)
		return
	end
	if not player.Parent then
		save(player, session, true) -- left while loading: store what the hooks resolved, give the lock back
		return
	end
	sessions[player] = session
	DataService.PlayerLoaded:Fire(player, data)
end

local function releasePlayer(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	DataService.PlayerReleasing:Fire(player)
	for _, hook in releaseHooks do
		local ok, err = pcall(hook, player, session.Data)
		if not ok then
			warn(`[DataService] release hook failed: {err}`)
		end
	end
	sessions[player] = nil
	dirty[player] = nil
	save(player, session, true)
end

-- Public API --------------------------------------------------------------------------------------

-- Current data or nil while loading / after leaving. Never keep the table across yields.
function DataService.Get(player: Player): PlayerData?
	local session = sessions[player]
	return if session then session.Data else nil
end

-- Yields until the data is loaded; nil when the player left.
function DataService.WaitFor(player: Player): PlayerData?
	while player.Parent and not sessions[player] do
		task.wait(0.1)
	end
	return DataService.Get(player)
end

-- Schedules replication of data[key] (or only data[key][subKey]) to the owning client at the end of the frame.
function DataService.MarkDirty(player: Player, key: string, subKey: string?)
	if not sessions[player] or PRIVATE_KEYS[key] then
		return
	end
	local keys = dirty[player]
	if not keys then
		keys = {}
		dirty[player] = keys
	end
	if subKey == nil then
		keys[key] = true
	elseif keys[key] ~= true then
		local subs = (keys[key] or {}) :: { [string]: boolean }
		subs[subKey] = true
		keys[key] = subs
	end
	if not flushScheduled then
		flushScheduled = true
		task.defer(DataService._flush)
	end
end

function DataService._flush()
	flushScheduled = false
	local work = dirty
	dirty = {}
	for player, keys in work do
		local data = DataService.Get(player) :: any
		if data then
			for key, subs in keys do
				if subs == true then
					Net.FireClient(player, "Data_Sync", key, nil, data[key], data[key] == nil)
				else
					for subKey in subs :: any do
						local container = data[key]
						local value = if container then container[subKey] else nil
						Net.FireClient(player, "Data_Sync", key, subKey, value, value == nil)
					end
				end
			end
		end
	end
end

-- Saves immediately. Yields. True only if the data is really stored.
function DataService.SaveNow(player: Player): boolean
	local session = sessions[player]
	return if session then save(player, session, false) else false
end

-- Runs (may yield) after loading and before anyone else sees the data. An error refuses the login.
function DataService.AddLoadHook(hook: (player: Player, data: PlayerData) -> ())
	table.insert(loadHooks, hook)
end

-- Runs right before the final save of a leaving player. Must not yield.
function DataService.AddReleaseHook(hook: (player: Player, data: PlayerData) -> ())
	table.insert(releaseHooks, hook)
end

-- Increments a counter in data.Stats.
function DataService.AddStat(player: Player, stat: string, amount: number)
	local data = DataService.Get(player)
	if data then
		data.Stats[stat] = (data.Stats[stat] or 0) + amount
		DataService.MarkDirty(player, "Stats", stat)
	end
end

function DataService.NewUid(): string
	return (HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 20):lower())
end

function DataService.Init()
	Net.OnFunction("Data_Get", function(player)
		local data = DataService.WaitFor(player)
		if not data then
			return false, "Keine Daten."
		end
		local copy: any = table.clone(data :: any)
		for key in PRIVATE_KEYS do
			copy[key] = nil
		end
		return true, copy
	end)
end

-- Runs in LateStart, so that every service has registered its hooks before the first load.
function DataService.LateStart()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(releasePlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.spawn(function()
		while not closing do
			task.wait(10)
			for player, session in sessions do
				if os.clock() - session.LastSave > AUTOSAVE_INTERVAL and not session.Saving then
					task.spawn(save, player, session, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		closing = true
		local pending = 0
		for player in table.clone(sessions) do
			pending += 1
			task.spawn(function()
				pcall(releasePlayer, player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
