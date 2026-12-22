--!strict
--[[
	Login streak, playtime rewards and the regular paycheck. All days are UTC days of the server clock.
	data.Daily = {
		LastDay, Streak, BestStreak, GraceDay,          -- login streak (day numbers)
		PlayDay, PlaySeconds, PlayAt, PlayClaimed = { ["1"] = true },  -- playtime of the current day
	}
	PlaySeconds was measured at PlayAt (unix time), so the client can count on by itself without extra traffic.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MonetizationService = require(script.Parent.MonetizationService)
local NotifyService = require(script.Parent.NotifyService)
local RewardService = require(script.Parent.RewardService)

local TICK = 5
-- Events that make the next paycheck larger.
local ACTIVITY: { Bus.EventName } = { "NeedCompleted", "EggHatched", "PetLevelUp", "TradeCompleted", "HouseVisited", "SecretFound" }

local DailyRewardService = {}
local paychecks: { [Player]: { Next: number, Activity: number } } = {}

-- Adds the time since the last call; starts over on a new UTC day. True if a new day began.
local function accrue(daily: any): boolean
	local now = os.time()
	local today = Economy.DayOf(now)
	local newDay = daily.PlayDay ~= today
	daily.PlaySeconds = Economy.PlaySeconds(daily, now)
	daily.PlayAt = now
	if newDay then
		daily.PlayDay = today
		daily.PlayClaimed = {}
	end
	return newDay
end

local function onLoad(_: Player, data: Types.PlayerData)
	data.Daily.PlayAt = os.time() -- time spent offline does not count
	data.Daily.PlayClaimed = data.Daily.PlayClaimed or {}
	accrue(data.Daily)
end

function DailyRewardService.Claim(player: Player): (boolean, any)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	local now = os.time()
	local daily = data.Daily
	local status = Economy.DailyStatus(daily, now)
	if not status.Claimable then
		return false, "Du hast deine Belohnung heute schon abgeholt."
	end
	daily.LastDay = Economy.DayOf(now)
	daily.Streak = status.Streak
	daily.BestStreak = math.max(daily.BestStreak or 0, status.Streak)
	if status.Grace then
		daily.GraceDay = daily.LastDay
	end
	DataService.MarkDirty(player, "Daily")
	local factor = (1 + status.Bonus) * MonetizationService.Multiplier(player, "DailyMultiplier")
	local reward = Economy.ScaleReward(Economy.DailyRewards[status.Day], factor)
	local list = RewardService.Grant(player, reward, "daily")
	Bus.Fire("DailyClaimed", player, { Day = status.Day, Streak = status.Streak })
	return true, { Day = status.Day, Streak = status.Streak, Rewards = list }
end

function DailyRewardService.ClaimPlaytime(player: Player, index: number): (boolean, any)
	local data = DataService.Get(player)
	local def = Economy.PlaytimeRewards[index]
	if not data or not def then
		return false, "Diese Belohnung gibt es nicht."
	end
	local daily = data.Daily
	if accrue(daily) then
		DataService.MarkDirty(player, "Daily")
	end
	local key = tostring(index)
	if daily.PlayClaimed[key] then
		return false, "Diese Belohnung hast du heute schon abgeholt."
	end
	if daily.PlaySeconds < def.Minutes * 60 then
		return false, "Spiel noch ein bisschen weiter, dann ist sie bereit."
	end
	daily.PlayClaimed[key] = true
	DataService.MarkDirty(player, "Daily")
	return true, { Rewards = RewardService.Grant(player, def.Reward, "playtime") }
end

local function payPlayer(player: Player, state: { Next: number, Activity: number })
	local config = Economy.Paycheck
	local amount = config.Base + config.PerActivity * math.min(state.Activity, config.MaxActivity)
	amount = math.floor(amount * MonetizationService.Multiplier(player, "PaycheckMultiplier"))
	state.Next = os.clock() + config.Interval
	state.Activity = 0
	if EconomyService.Add(player, "Cash", amount, "paycheck") then
		NotifyService.Send(player, `Taschengeld: +{amount} Cash`, "reward")
	end
end

function DailyRewardService._tick()
	for player, state in paychecks do
		local data = DataService.Get(player)
		if data then
			if accrue(data.Daily) then
				DataService.MarkDirty(player, "Daily")
			end
			if os.clock() >= state.Next then
				payPlayer(player, state)
			end
		end
	end
end

function DailyRewardService.Init()
	DataService.AddLoadHook(onLoad)
	DataService.AddReleaseHook(function(_, data)
		accrue(data.Daily)
	end)
	DataService.PlayerLoaded:Connect(function(player: Player)
		paychecks[player] = { Next = os.clock() + Economy.Paycheck.Interval, Activity = 0 }
	end)
	Players.PlayerRemoving:Connect(function(player)
		paychecks[player] = nil
	end)
	for _, event in ACTIVITY do
		Bus.On(event, function(player)
			local state = paychecks[player]
			if state then
				state.Activity += 1
			end
		end)
	end
	Net.OnFunction("Daily_Claim", DailyRewardService.Claim)
	Net.OnFunction("Daily_Playtime", DailyRewardService.ClaimPlaytime)
end

function DailyRewardService.Start()
	task.spawn(function()
		while true do
			task.wait(TICK)
			DailyRewardService._tick()
		end
	end)
end

return DailyRewardService
