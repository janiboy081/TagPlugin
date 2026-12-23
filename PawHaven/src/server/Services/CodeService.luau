--!strict
-- Promo codes. The list stays in this server script: clients cannot read ServerScriptService.
-- Redeemed codes are stored as data.Flags["code_<CODE>"], so never recycle a code for a new promotion.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local RewardService = require(script.Parent.RewardService)

type Code = { Reward: RewardService.Reward, Expires: number? } -- Expires: unix time

-- Keys: upper case letters and digits only.
local CODES: { [string]: Code } = {
	WILLKOMMEN = { Reward = { Cash = 150, Items = { gift_small = 1 } } },
	PFOTENPARTY = { Reward = { Gems = 10, Items = { food_cake = 2 } } },
	KUSCHELZEIT = { Reward = { Items = { toy_plush = 1, food_honey = 3 } } },
	STERNENHIMMEL = { Reward = { Items = { food_star_cookie = 2 } } },
}
local MAX_FAILURES = 8
local LOCKOUT = 60

local CodeService = {}
CodeService._codes = CODES -- for tests

local failures: { [Player]: { Count: number, Until: number } } = setmetatable({}, { __mode = "k" }) :: any

function CodeService.Redeem(player: Player, input: string): (boolean, any)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	local state = failures[player] or { Count = 0, Until = 0 }
	failures[player] = state
	if os.clock() < state.Until then
		return false, "Zu viele falsche Codes. Warte kurz und versuche es nochmal."
	end
	local key = input:upper():gsub("[%s%-_]", "")
	if key == "" then
		return false, "Gib zuerst einen Code ein."
	end
	local code = CODES[key]
	if not code then
		state.Count += 1
		if state.Count >= MAX_FAILURES then
			state.Count = 0
			state.Until = os.clock() + LOCKOUT
		end
		return false, "Diesen Code gibt es nicht."
	end
	local flag = "code_" .. key
	if data.Flags[flag] then
		return false, "Diesen Code hast du schon eingelöst."
	end
	if code.Expires and os.time() > code.Expires then
		return false, "Dieser Code ist leider abgelaufen."
	end
	data.Flags[flag] = true
	DataService.MarkDirty(player, "Flags", flag)
	return true, { Rewards = RewardService.Grant(player, code.Reward, "code") }
end

function CodeService.Init()
	Net.OnFunction("Code_Redeem", CodeService.Redeem)
end

return CodeService
