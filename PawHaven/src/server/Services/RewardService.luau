--!strict
-- Pays out reward tables: { Cash?, Gems?, Items = { [catalogId] = n }?, Pet = petId?, Vehicle = vehicleId? }.
-- Callers must mark the reward as claimed BEFORE granting, so an error can never lead to a double payout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)

export type Reward = Economy.Reward

-- Paid instead of a pet or vehicle that cannot be granted (e.g. vehicle already owned).
local REPLACEMENT_CASH: { [string]: number } =
	{ Common = 150, Uncommon = 300, Rare = 700, UltraRare = 1500, Legendary = 4000 }

local RewardService = {}

-- Lazy require: these services sit beside this one in the layer model and may listen to rewards.
local function grantUnique(player: Player, id: string, reason: string): boolean
	local entry = Catalog.Get(id)
	if not entry then
		return false
	end
	local ok, result = pcall(function(): any
		if entry.Category == "Pet" then
			return (require :: any)((script.Parent :: any).PetService).Create(player, id, { Origin = reason })
		elseif entry.Category == "Vehicle" then
			return (require :: any)((script.Parent :: any).VehicleService).Grant(player, id)
		end
		return nil
	end)
	if not ok then
		warn(`[Reward] {id} ({reason}): {result}`)
	end
	return ok and result ~= nil and result ~= false
end

-- Grants everything and returns a plain-text list for the UI. {} if the player's data is not loaded.
function RewardService.Grant(player: Player, reward: Reward, reason: string): { string }
	if not DataService.Get(player) then
		return {}
	end
	local cash = reward.Cash or 0
	local granted: Reward = { Items = {} }
	if (reward.Gems or 0) > 0 and EconomyService.Add(player, "Gems", reward.Gems :: number, reason) then
		granted.Gems = reward.Gems
	end
	for id, count in reward.Items or {} do
		if count > 0 and Catalog.IsStackable(id) then
			if InventoryService.Add(player, id, count) then
				(granted.Items :: any)[id] = count
			end
		else
			warn(`[Reward] invalid item {id} ({reason})`)
		end
	end
	for key, id in { Pet = reward.Pet, Vehicle = reward.Vehicle } :: { [string]: string } do
		if grantUnique(player, id, reason) then
			(granted :: any)[key] = id
		else
			local entry = Catalog.Get(id)
			cash += if entry then REPLACEMENT_CASH[entry.Rarity] or 0 else 0
		end
	end
	if cash > 0 and EconomyService.Add(player, "Cash", cash, reason) then
		granted.Cash = cash
	end
	return Economy.Describe(granted)
end

return RewardService
