--!strict
-- Rules of the hotbar (five quick slots next to the backpack), shared by server and client.
local Catalog = require(script.Parent.Config.Catalog)
local Types = require(script.Parent.Types)

export type Slot = Types.HotbarSlot

local HotbarRules = {
	Slots = 5,
	Kinds = { "Pet", "Vehicle", "Item" },
}

-- Furniture is placed in the house and has nothing to do on the hotbar.
local ITEM_CATEGORIES: { [string]: boolean } = { Egg = true, Food = true, Toy = true, Gift = true }

function HotbarRules.IsHotbarItem(id: string): boolean
	local entry = Catalog.Get(id)
	return entry ~= nil and ITEM_CATEGORIES[entry.Category] == true
end

-- May a slot hold this? Used-up items keep their slot (shown as x0), sold or traded pets and vehicles do not.
function HotbarRules.IsValid(data: Types.PlayerData, slot: Slot?): boolean
	if not slot then
		return false
	elseif slot.Kind == "Pet" then
		return data.Pets[slot.Id] ~= nil
	elseif slot.Kind == "Vehicle" then
		return data.Vehicles[slot.Id] ~= nil
	end
	return slot.Kind == "Item" and HotbarRules.IsHotbarItem(slot.Id)
end

-- First slot without a valid entry, or nil.
function HotbarRules.FreeSlot(data: Types.PlayerData): number?
	for i = 1, HotbarRules.Slots do
		if not HotbarRules.IsValid(data, data.Hotbar[tostring(i)]) then
			return i
		end
	end
	return nil
end

function HotbarRules.Find(data: Types.PlayerData, kind: string, id: string): number?
	for i = 1, HotbarRules.Slots do
		local slot = data.Hotbar[tostring(i)]
		if slot and slot.Kind == kind and slot.Id == id then
			return i
		end
	end
	return nil
end

return HotbarRules
