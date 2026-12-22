--!strict
-- Effective vehicle values. Shared by server checks, client driving and UI.
local Vehicles = require(script.Parent.Config.Vehicles)
local VehicleUpgrades = require(script.Parent.Config.VehicleUpgrades)

export type Values = { Speed: number, Acceleration: number, Handling: number }

local VehicleMath = {}

VehicleMath.FACTORY = "factory"
VehicleMath.MAX_LEVEL = VehicleUpgrades.MaxLevel

-- Upper end of the stat bars: a bit above the best fully upgraded vehicle.
local BAR_MAX = { Speed = 108, Acceleration = 108, Handling = 14 } :: { [string]: number }

function VehicleMath.Level(upgrades: { [string]: number }?, stat: string): number
	local level = if upgrades then upgrades[stat] else nil
	if type(level) ~= "number" then
		return 0
	end
	return math.clamp(math.floor(level), 0, VehicleMath.MAX_LEVEL)
end

function VehicleMath.Value(vehicleId: string, stat: string, level: number): number
	local def = Vehicles[vehicleId] :: any
	return def[stat] * (1 + VehicleUpgrades.Stats[stat].PerLevel * level)
end

function VehicleMath.Effective(vehicleId: string, upgrades: { [string]: number }?): Values
	local function value(stat: string): number
		return VehicleMath.Value(vehicleId, stat, VehicleMath.Level(upgrades, stat))
	end
	return { Speed = value("Speed"), Acceleration = value("Acceleration"), Handling = value("Handling") }
end

-- 0..1 for stat bars
function VehicleMath.BarFraction(stat: string, value: number): number
	return math.clamp(value / BAR_MAX[stat], 0, 1)
end

-- Cash price for reaching `level` (1..MAX_LEVEL); nil if there is no such level.
function VehicleMath.UpgradePrice(vehicleId: string, level: number): number?
	local def, base = Vehicles[vehicleId], VehicleUpgrades.Prices[level]
	if not def or not base then
		return nil
	end
	return math.floor(base * (VehicleUpgrades.RarityFactor[def.Rarity] or 1) / 10 + 0.5) * 10
end

-- Body colour of a paint id; nil = factory colour.
function VehicleMath.PaintColor(paintId: string?): Color3?
	local paint = if paintId then VehicleUpgrades.Paints[paintId] else nil
	return if paint then paint.Color else nil
end

-- studs/s -> "km/h" of the speedometer (purely cosmetic)
function VehicleMath.ToKmh(studsPerSecond: number): number
	return math.floor(math.abs(studsPerSecond) * 1.5 + 0.5)
end

return VehicleMath
