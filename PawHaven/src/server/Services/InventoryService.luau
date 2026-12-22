--!strict
-- Stackable items (eggs, food, toys, furniture, gifts): data.Inventory[catalogId] = count.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local DataService = require(script.Parent.DataService)

local MAX_STACK = 9999

local InventoryService = {}

function InventoryService.Count(player: Player, id: string): number
	local data = DataService.Get(player)
	return if data then data.Inventory[id] or 0 else 0
end

function InventoryService.Add(player: Player, id: string, count: number): boolean
	assert(count >= 1 and count % 1 == 0, "invalid count")
	assert(Catalog.IsStackable(id), "not a stackable item: " .. tostring(id))
	local data = DataService.Get(player)
	if not data then
		return false
	end
	data.Inventory[id] = math.min(MAX_STACK, (data.Inventory[id] or 0) + count)
	DataService.MarkDirty(player, "Inventory", id)
	return true
end

-- Removes exactly `count` or nothing.
function InventoryService.TryRemove(player: Player, id: string, count: number): boolean
	assert(count >= 1 and count % 1 == 0, "invalid count")
	local data = DataService.Get(player)
	if not data then
		return false
	end
	local have = data.Inventory[id] or 0
	if have < count then
		return false
	end
	data.Inventory[id] = if have == count then nil :: any else have - count
	DataService.MarkDirty(player, "Inventory", id)
	return true
end

return InventoryService
