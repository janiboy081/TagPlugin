--!strict
-- Uniform view on everything that can be owned. Ids are globally unique across all configs.
local Eggs = require(script.Parent.Eggs)
local Furniture = require(script.Parent.Furniture)
local Houses = require(script.Parent.Houses)
local Items = require(script.Parent.Items)
local Pets = require(script.Parent.Pets)
local Vehicles = require(script.Parent.Vehicles)

export type Entry = {
	Id: string,
	Name: string,
	Category: string, -- "Egg" | "Food" | "Toy" | "Gift" | "Furniture" | "Pet" | "House" | "Vehicle"
	Rarity: string,
	Price: number?, -- nil = cannot be bought
	Currency: string, -- "Cash" | "Gems"
	Icon: string,
	Description: string,
	Def: any, -- the original config table
}

local entries: { [string]: Entry } = {}

local function addAll(source: any, category: string?, icon: string)
	for id, def in source do
		assert(entries[id] == nil, "duplicate catalog id: " .. id)
		entries[id] = {
			Id = id,
			Name = def.Name,
			Category = category or def.Category,
			Rarity = def.Rarity,
			Price = def.Price,
			Currency = def.Currency or "Cash",
			Icon = def.Icon or icon,
			Description = def.Description or "",
			Def = def,
		}
	end
end

addAll(Eggs, "Egg", "🥚")
addAll(Items, nil, "📦")
addAll(Furniture, "Furniture", "🛋️")
addAll(Houses, "House", "🏠")
addAll(Vehicles, "Vehicle", "🚗")
addAll(Pets, "Pet", "🐾")

local STACKABLE = { Egg = true, Food = true, Toy = true, Gift = true, Furniture = true }

local Catalog = {}

function Catalog.Get(id: string): Entry?
	return entries[id]
end

function Catalog.IsStackable(id: string): boolean
	local entry = entries[id]
	return entry ~= nil and STACKABLE[entry.Category] == true
end

-- All entries of a category, cheapest first (entries without price last).
function Catalog.List(category: string): { Entry }
	local out: { Entry } = {}
	for _, entry in entries do
		if entry.Category == category then
			table.insert(out, entry)
		end
	end
	table.sort(out, function(a: Entry, b: Entry)
		local pa, pb = a.Price or math.huge, b.Price or math.huge
		if a.Currency ~= b.Currency then
			return a.Currency == "Cash"
		elseif pa ~= pb then
			return pa < pb
		end
		return a.Id < b.Id
	end)
	return out
end

return Catalog
