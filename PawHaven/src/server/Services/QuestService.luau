--!strict
--[[
	QuestService - daily quests, weekly quests and the beginner guide (Config/Quests).

	data.Quests = {
		Day, Week: number,                       -- period the quests below belong to
		Daily, Weekly: { ["1"] = { Id, Progress, Claimed?, Seen? } },
		BonusDay: number?,                       -- day of the last claimed daily bonus
		Guide: number,                           -- current step, #Guide + 1 = finished
	}
	The selection is seeded with user id and period, so rejoining never rerolls it.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Achievements = require(ReplicatedStorage.Shared.Config.Achievements)
local Net = require(ReplicatedStorage.Shared.Net)
local Quests = require(ReplicatedStorage.Shared.Config.Quests)
local Roles = require(ReplicatedStorage.Shared.Config.Roles)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local Bus = require(script.Parent.Parent.Bus)
local AchievementService = require(script.Parent.AchievementService)
local DataService = require(script.Parent.DataService)
local NotifyService = require(script.Parent.NotifyService)

type Entry = { Id: string, Progress: number, Claimed: boolean?, Seen: { [string]: boolean }? }

local LOOP_INTERVAL = 1

local QuestService = {}
local guideAnnounced: { [Player]: number } = {}

local function available(data: any, template: Quests.Template): boolean
	if template.Requires == "Pet" then
		return next(data.Pets) ~= nil
	elseif template.Requires == "Vehicle" then
		return next(data.Vehicles) ~= nil
	elseif template.Requires == "OwnNeeds" then
		return Roles.Get(data.Settings.Role).HasNeeds
	end
	return true
end

-- Deterministic choice of `count` templates with different groups.
function QuestService._roll(data: any, pool: { [string]: Quests.Template }, count: number, seed: number): { [string]: Entry }
	local ids: { string } = {}
	for id, template in pool do
		if available(data, template) then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local rng = Random.new(seed)
	local usedGroups: { [string]: boolean } = {}
	local out: { [string]: Entry } = {}
	local n = 0
	while n < count and #ids > 0 do
		local id = table.remove(ids, rng:NextInteger(1, #ids)) :: string
		local group = pool[id].Group
		if not usedGroups[group] then
			usedGroups[group] = true
			n += 1
			out[tostring(n)] = { Id = id, Progress = 0 }
		end
	end
	return out
end

local function removeUnknown(entries: any, pool: { [string]: Quests.Template })
	for slot, entry in entries do
		if not pool[entry.Id] then
			entries[slot] = nil
		end
	end
end

-- Creates or renews the quests if the day or week changed. Returns true if something changed.
function QuestService._refresh(player: Player): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local quests = data.Quests
	local now = os.time()
	local day, week = Quests.Day(now), Quests.Week(now)
	local changed = false
	if type(quests.Guide) ~= "number" then
		quests.Guide = 1
		changed = true
	end
	-- "~=" would hand out new quests when a server clock lags behind; time only moves forward.
	if type(quests.Daily) ~= "table" or (quests.Day or 0) < day then
		quests.Day = day
		quests.Daily = QuestService._roll(data, Quests.Daily, Quests.DailyCount, (day * 7919 + player.UserId) % 2147483647)
		changed = true
	end
	if type(quests.Weekly) ~= "table" or (quests.Week or 0) < week then
		quests.Week = week
		quests.Weekly = QuestService._roll(data, Quests.Weekly, Quests.WeeklyCount, (week * 104729 + player.UserId) % 2147483647)
		changed = true
	end
	-- the player became a parent: own needs can no longer be fulfilled, those of the pets count instead
	for _, entry in quests.Daily :: { [string]: Entry } do
		if entry.Id == "needs_self" and entry.Progress < Quests.Daily.needs_self.Goal and not available(data, Quests.Daily.needs_self) then
			entry.Id = "needs_any"
			changed = true
		end
	end
	if changed then
		DataService.MarkDirty(player, "Quests")
	end
	return changed
end

local function matches(template: Quests.Template, info: { [string]: any }): boolean
	for key, value in template.Match or {} do
		if info[key] ~= value then
			return false
		end
	end
	return true
end

local function advance(player: Player, scope: string, pool: { [string]: Quests.Template }, event: string, info: any)
	local data = DataService.Get(player)
	local entries = data and data.Quests[scope]
	if not entries then
		return
	end
	local changed = false
	for _, entry in entries :: { [string]: Entry } do
		local template = pool[entry.Id]
		if template and template.Event == event and entry.Progress < template.Goal and matches(template, info) then
			local amount = 1
			if template.Sum then
				amount = info[template.Sum] or 1
			elseif template.Distinct then
				local key = tostring(info[template.Distinct])
				local seen = entry.Seen or {}
				entry.Seen = seen
				amount = if seen[key] then 0 else 1
				seen[key] = true
			end
			if amount > 0 then
				changed = true
				entry.Progress = math.min(template.Goal, entry.Progress + amount)
				if entry.Progress >= template.Goal then
					NotifyService.Send(player, `Aufgabe geschafft: {template.Icon} {string.format(template.Text, tostring(template.Goal))}`, "success")
				end
			end
		end
	end
	if changed then
		DataService.MarkDirty(player, "Quests", scope)
	end
end

local function onEvent(event: string, player: Player, info: any)
	if (event == "CashEarned" or event == "CashSpent") and not AchievementService.IsEarned(info.Reason) then
		return
	end
	if event == "HouseVisited" and info.OwnerId == player.UserId then
		return
	end
	QuestService._refresh(player) -- never book progress on yesterday's quests
	advance(player, "Daily", Quests.Daily, event, info)
	advance(player, "Weekly", Quests.Weekly, event, info)
end

-- Checks the claim and marks it as paid. Returns the reward or an error message. Must not yield.
local function take(player: Player, data: any, scope: string, slot: string): (any, string?)
	local quests = data.Quests
	if scope == "Guide" then
		local step = Quests.Guide[quests.Guide]
		if not step or tostring(quests.Guide) ~= slot then
			return nil, "Dieser Schritt ist nicht aktiv."
		end
		if Achievements.Value(data, step.Metric) < step.Goal then
			return nil, "Diesen Schritt hast du noch nicht geschafft."
		end
		quests.Guide += 1
		DataService.MarkDirty(player, "Quests", "Guide")
		return step.Reward, nil
	elseif scope == "Bonus" then
		if quests.BonusDay == quests.Day then
			return nil, "Den Tagesbonus hast du schon abgeholt."
		end
		local claimed = 0
		for _, entry in quests.Daily do
			claimed += if entry.Claimed then 1 else 0
		end
		if claimed < Quests.DailyBonusGoal then
			return nil, `Schließe zuerst {Quests.DailyBonusGoal} tägliche Aufgaben ab.`
		end
		quests.BonusDay = quests.Day
		DataService.MarkDirty(player, "Quests", "BonusDay")
		return Quests.DailyBonus, nil
	end
	local pool: { [string]: Quests.Template } = if scope == "Daily" then Quests.Daily else Quests.Weekly
	local entry: Entry? = quests[scope][slot]
	local template = entry and pool[entry.Id]
	if not entry or not template then
		return nil, "Diese Aufgabe gibt es nicht mehr."
	end
	if entry.Claimed then
		return nil, "Die Belohnung hast du schon abgeholt."
	end
	if entry.Progress < template.Goal then
		return nil, "Diese Aufgabe ist noch nicht geschafft."
	end
	entry.Claimed = true
	DataService.MarkDirty(player, "Quests", scope)
	return template.Reward, nil
end

local function claim(player: Player, scope: string, slot: string): (boolean, any)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	if QuestService._refresh(player) then
		return false, "Es gibt neue Aufgaben!"
	end
	local rewards = AchievementService.RewardService()
	if not rewards then
		return false, "Belohnungen sind gerade nicht verfügbar."
	end
	local reward, message = take(player, data, scope, slot)
	if not reward then
		return false, message
	end
	if scope == "Daily" or scope == "Weekly" then
		DataService.AddStat(player, "QuestsClaimed", 1)
	end
	return true, rewards.Grant(player, reward, "quest_" .. string.lower(scope))
end

function QuestService._checkGuide(player: Player)
	local data = DataService.Get(player)
	local step = data and Quests.Guide[data.Quests.Guide]
	if data and step and guideAnnounced[player] ~= data.Quests.Guide and Achievements.Value(data, step.Metric) >= step.Goal then
		guideAnnounced[player] = data.Quests.Guide
		NotifyService.Send(player, `Geschafft: {step.Title}! Deine Belohnung wartet bei den Aufgaben.`, "success")
	end
end

function QuestService.Init()
	Net.OnFunction("Quest_Claim", claim)
	DataService.AddLoadHook(function(_, data)
		-- templates that were removed in an update
		if type(data.Quests.Daily) == "table" then
			removeUnknown(data.Quests.Daily, Quests.Daily)
		end
		if type(data.Quests.Weekly) == "table" then
			removeUnknown(data.Quests.Weekly, Quests.Weekly)
		end
	end)
	DataService.PlayerLoaded:Connect(function(player: Player)
		QuestService._refresh(player)
	end)

	local events: { [string]: boolean } = {}
	for _, pool in { Quests.Daily, Quests.Weekly } do
		for _, template in pool do
			events[template.Event] = true
		end
	end
	for _, event in TableUtil.Keys(events) do
		Bus.On(event :: any, function(player, info)
			onEvent(event, player, info)
		end)
	end
end

function QuestService.Start()
	Players.PlayerRemoving:Connect(function(player)
		guideAnnounced[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(LOOP_INTERVAL)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(function()
					QuestService._refresh(player)
					QuestService._checkGuide(player)
				end)
				if not ok then
					warn("[Quests]", err)
				end
			end
		end
	end)
end

return QuestService
