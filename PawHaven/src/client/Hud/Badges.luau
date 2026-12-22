--!strict
-- How many things are waiting for the player. Pure functions over the client data, used for the red badges.
-- data.Quests / data.Daily belong to other modules, so a changed format must never break the HUD.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage.Shared.Config

local Badges = {}

local function safe(count: () -> number): number
	local ok, result = pcall(count)
	return if ok then result else 0
end

local function config(name: string): any
	return (require :: any)(Config:FindFirstChild(name))
end

-- Quests, guide step and achievement tiers that can be claimed right now.
function Badges.Tasks(data: any): number
	local quests = safe(function()
		local Quests = config("Quests")
		local n, daily, claimed = 0, 0, 0
		for _, period in { "Daily", "Weekly" } do
			for _, entry in data.Quests[period] or {} do
				local template = Quests[period][entry.Id]
				if template and not entry.Claimed and entry.Progress >= template.Goal then
					n += 1
				end
				if period == "Daily" then
					daily += 1
					claimed += if entry.Claimed then 1 else 0
				end
			end
		end
		if daily > 0 and claimed >= config("Quests").DailyBonusGoal and data.Quests.BonusDay ~= data.Quests.Day then
			n += 1
		end
		return n
	end)
	local guide = safe(function()
		local step = config("Quests").Guide[data.Quests.Guide or 1]
		return if step and config("Achievements").Value(data, step.Metric) >= step.Goal then 1 else 0
	end)
	local achievements = safe(function()
		local Achievements = config("Achievements")
		local n = 0
		for id, achievement in Achievements.List do
			n += math.max(0, Achievements.Reached(data, achievement) - (data.Achievements[id] or 0))
		end
		return n
	end)
	return quests + guide + achievements
end

-- Daily login reward and playtime rewards.
function Badges.Daily(data: any, now: number): number
	return safe(function()
		local Economy = config("Economy")
		local n = if Economy.DailyStatus(data.Daily, now).Claimable then 1 else 0
		local seconds = Economy.PlaySeconds(data.Daily, now)
		for i, reward in Economy.PlaytimeRewards do
			if seconds >= reward.Minutes * 60 and not (data.Daily.PlayClaimed or {})[tostring(i)] then
				n += 1
			end
		end
		return n
	end)
end

return Badges
