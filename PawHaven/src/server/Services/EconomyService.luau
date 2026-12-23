--!strict
-- The only code that changes Cash and Gems. Amounts always come from server configs, never from a client.
local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)

export type Currency = "Cash" | "Gems"

local MAX_BALANCE = 1e12

local EconomyService = {}

local function validAmount(amount: number): boolean
	return type(amount) == "number" and amount == amount and amount >= 0 and amount < MAX_BALANCE and amount % 1 == 0
end

function EconomyService.Balance(player: Player, currency: Currency): number
	local data = DataService.Get(player) :: any
	return if data then data[currency] else 0
end

function EconomyService.Add(player: Player, currency: Currency, amount: number, reason: string): boolean
	assert(validAmount(amount), "invalid amount: " .. tostring(amount))
	local data = DataService.Get(player) :: any
	if not data then
		return false
	end
	data[currency] = math.min(MAX_BALANCE, data[currency] + amount)
	DataService.MarkDirty(player, currency)
	if currency == "Cash" and amount > 0 then
		DataService.AddStat(player, "CashEarned", amount)
		Bus.Fire("CashEarned", player, { Amount = amount, Reason = reason })
	end
	return true
end

-- Atomic check-and-subtract. False (and nothing changed) if the balance is too low.
function EconomyService.TrySpend(player: Player, currency: Currency, amount: number, reason: string): boolean
	assert(validAmount(amount), "invalid amount: " .. tostring(amount))
	local data = DataService.Get(player) :: any
	if not data or data[currency] < amount then
		return false
	end
	data[currency] -= amount
	DataService.MarkDirty(player, currency)
	if currency == "Cash" and amount > 0 then
		Bus.Fire("CashSpent", player, { Amount = amount, Reason = reason })
	end
	return true
end

return EconomyService
