--!strict
--[[
	Income, daily rewards, gifts and the gem exchange. The functions are pure and used by server and client.

	BALANCE (Cash, active new player with one or two pets)
	  Needs          ~30 per need, about one need every 90 s         -> ~20 / min
	  Paycheck       every 3 min: 12 + 5 per activity (max. 6)       -> ~7 / min (idle 4, very active 14)
	  Food and toys  a handful of cheap items                        -> ~-5 / min
	  Net            ~22 / min, plus ~80 once from day 1 and the 5 min playtime reward
	  => a Basic egg (350) takes ~12 min of earned money, a Forest egg (900) ~40 min, an Ocean egg (1.400) ~1 h,
	     a Royal egg (3.200) 2-2.5 h. Quests and achievements shorten this.
	Daily  (7-day cycle)  ~530 Cash, 22 Gems, 1 Basic egg, 3 gifts; +20 % Cash/Gems per finished week, max. +100 %
	Playtime (per day)    410 Cash, 5 Gems and small items for one hour
	Gems   only from daily/playtime/gifts/quests or Robux; ~60 per week for a daily player before quests.
	Gifts  the average Cash value of a gift is always below its price (checked by economy.spec), so opening bought
	       gifts can never be a money machine. The same holds for the gem exchange: there is no way back to Gems.
]]
local Catalog = require(script.Parent.Catalog)
local Format = require(script.Parent.Parent.Util.Format)

export type Reward = {
	Cash: number?,
	Gems: number?,
	Items: { [string]: number }?,
	Pet: string?,
	Vehicle: string?,
}
export type GiftEntry = { Id: string, Weight: number, Reward: Reward }

local DAY = 86400

local Economy = {}

Economy.MAX_STACK = 9999 -- same limit as InventoryService
Economy.MAX_BUY = 99

-- Paycheck ----------------------------------------------------------------------------------------
Economy.Paycheck = {
	Interval = 180,
	Base = 12,
	PerActivity = 5,
	MaxActivity = 6,
}

-- Daily login reward ------------------------------------------------------------------------------
Economy.DailyRewards = {
	{ Cash = 50, Items = { food_apple = 3 } },
	{ Cash = 80, Items = { food_juice = 2 } },
	{ Gems = 2, Items = { gift_small = 1 } },
	{ Cash = 150, Items = { toy_ball = 1 } },
	{ Gems = 5, Items = { food_cake = 1 } },
	{ Cash = 250, Items = { gift_small = 1 } },
	{ Gems = 15, Items = { egg_basic = 1, gift_big = 1 } },
} :: { Reward }
Economy.WeekBonus = 0.2 -- per finished week, on Cash and Gems
Economy.MaxWeekBonus = 1
Economy.GraceCooldown = 7 -- one missed day is forgiven, but only once in this many days

-- Playtime rewards (per UTC day) ------------------------------------------------------------------
Economy.PlaytimeRewards = {
	{ Minutes = 5, Reward = { Cash = 30, Items = { food_water = 2 } } },
	{ Minutes = 15, Reward = { Cash = 80, Items = { food_berries = 2 } } },
	{ Minutes = 30, Reward = { Cash = 100, Items = { gift_small = 1 } } },
	{ Minutes = 60, Reward = { Cash = 200, Gems = 5 } },
} :: { { Minutes: number, Reward: Reward } }

-- Gem exchange. One direction only ----------------------------------------------------------------
Economy.Exchange = {
	{ Id = "exchange_small", Gems = 25, Cash = 250 },
	{ Id = "exchange_medium", Gems = 100, Cash = 1100 },
	{ Id = "exchange_large", Gems = 400, Cash = 4800 },
}

-- Gift loot. Weights are shown to the player as chances -------------------------------------------
Economy.Gifts = {
	gift_small = {
		{ Id = "cash_small", Weight = 26, Reward = { Cash = 40 } },
		{ Id = "snacks", Weight = 24, Reward = { Items = { food_sandwich = 2, food_milk = 2 } } },
		{ Id = "berries", Weight = 18, Reward = { Items = { food_berries = 3 } } },
		{ Id = "ball", Weight = 14, Reward = { Items = { toy_yarn = 1, toy_ball = 1 } } },
		{ Id = "cash_big", Weight = 9, Reward = { Cash = 150 } },
		{ Id = "gems", Weight = 6, Reward = { Gems = 4 } },
		{ Id = "cookie", Weight = 3, Reward = { Items = { food_star_cookie = 1 } } },
	},
	gift_big = {
		{ Id = "cash_small", Weight = 24, Reward = { Cash = 120 } },
		{ Id = "feast", Weight = 22, Reward = { Items = { food_steak = 2, food_cake = 2, food_cocoa = 1 } } },
		{ Id = "toys", Weight = 20, Reward = { Items = { toy_plush = 1, toy_frisbee = 1 } } },
		{ Id = "cookies", Weight = 12, Reward = { Items = { food_star_cookie = 2 } } },
		{ Id = "gems", Weight = 9, Reward = { Gems = 12 } },
		{ Id = "egg", Weight = 8, Reward = { Items = { egg_basic = 1 } } },
		{ Id = "jackpot", Weight = 4, Reward = { Cash = 700 } },
		{ Id = "forest_egg", Weight = 1, Reward = { Items = { egg_forest = 1 } } },
	},
} :: { [string]: { GiftEntry } }

-- Functions ---------------------------------------------------------------------------------------

function Economy.DayOf(unixTime: number): number
	return math.floor(unixTime / DAY)
end

-- Seconds until the next UTC day.
function Economy.SecondsToNextDay(unixTime: number): number
	return DAY - unixTime % DAY
end

--[[
	State of the login streak for data.Daily = { LastDay, Streak, GraceDay, ... }.
	Claimable: today's reward is still open. Streak: value after the next claim (or the current one if claimed).
	Grace: the claim would use the free pass for one missed day. Lost: the old streak has ended.
]]
function Economy.DailyStatus(
	daily: any,
	unixTime: number
): { Claimable: boolean, Streak: number, Day: number, Bonus: number, Grace: boolean, Lost: boolean }
	local today = Economy.DayOf(unixTime)
	local last, streak = daily.LastDay, daily.Streak or 0
	local claimable, grace, lost = true, false, false
	if last == nil then
		streak = 1
	elseif today <= last then
		claimable = false
		streak = math.max(1, streak)
	elseif today == last + 1 then
		streak += 1
	elseif today == last + 2 and today - (daily.GraceDay or -math.huge) >= Economy.GraceCooldown then
		streak += 1
		grace = true
	else
		lost = streak > 1
		streak = 1
	end
	return {
		Claimable = claimable,
		Streak = streak,
		Day = (streak - 1) % #Economy.DailyRewards + 1,
		Bonus = math.min(Economy.MaxWeekBonus, (streak - 1) // #Economy.DailyRewards * Economy.WeekBonus),
		Grace = grace,
		Lost = lost,
	}
end

-- Seconds played today. PlaySeconds was measured at PlayAt; the time since then is added.
function Economy.PlaySeconds(daily: any, unixTime: number): number
	if daily.PlayDay ~= Economy.DayOf(unixTime) then
		return 0
	end
	return (daily.PlaySeconds or 0) + math.max(0, unixTime - (daily.PlayAt or unixTime))
end

function Economy.ScaleReward(reward: Reward, factor: number): Reward
	local out = table.clone(reward)
	out.Cash = if reward.Cash then math.floor(reward.Cash * factor + 0.5) else nil
	out.Gems = if reward.Gems then math.floor(reward.Gems * factor + 0.5) else nil
	return out
end

-- Plain German text per reward part, in a stable order: { "💵 50 Cash", "🍎 3x Apfel" }
function Economy.Describe(reward: Reward): { string }
	local out: { string } = {}
	if (reward.Cash or 0) > 0 then
		table.insert(out, `💵 {Format.Number(reward.Cash :: number)} Cash`)
	end
	if (reward.Gems or 0) > 0 then
		table.insert(out, `💎 {Format.Number(reward.Gems :: number)} Gems`)
	end
	local ids: { string } = {}
	for id in reward.Items or {} do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local entry = Catalog.Get(id)
		if entry then
			table.insert(out, `{entry.Icon} {(reward.Items :: any)[id]}x {entry.Name}`)
		end
	end
	for _, id in { reward.Pet or "", reward.Vehicle or "" } do
		local entry = Catalog.Get(id)
		if entry then
			table.insert(out, `{entry.Icon} {entry.Name}`)
		end
	end
	return out
end

return Economy
