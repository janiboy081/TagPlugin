--!strict
-- Pure helpers for all pet interfaces: names, sorting, filtering, drop chances. No instances here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Catalog = require(Shared.Config.Catalog)
local Eggs = require(Shared.Config.Eggs)
local PetMath = require(Shared.PetMath)
local PetRules = require(Shared.PetRules)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(Shared.Types)

type PetData = Types.PetData
type PlayerData = Types.PlayerData

export type Filter = { Search: string?, Rarity: string?, Sort: string? }
export type Chance = { Id: string, Name: string, Rarity: string, Chance: number }

local PetInfo = {}

PetInfo.Sorts = { "Rarity", "Level", "Newest", "Name" }
PetInfo.SortNames = { Rarity = "Seltenheit", Level = "Level", Newest = "Neueste", Name = "Name" } :: { [string]: string }
PetInfo.KindNames = PetRules.KindNames
PetInfo.KindColors = {
	Normal = Theme.Colors.TextSoft,
	Neon = Theme.Colors.Neon:Lerp(Theme.Colors.Shade, 0.25),
	Mega = Theme.Colors.Mega,
} :: { [string]: Color3 }
PetInfo.Origins = {
	{ Id = "starter", Name = "Starter", Icon = "🐣" },
	{ Id = "basic", Name = "Stadt", Icon = "🏘️" },
	{ Id = "forest", Name = "Wald", Icon = "🌲" },
	{ Id = "pixel", Name = "Pixel", Icon = "🟧" },
	{ Id = "ocean", Name = "Ozean", Icon = "🌊" },
	{ Id = "royal", Name = "Königlich", Icon = "👑" },
	{ Id = "legendary", Name = "Legendär", Icon = "⚡" },
	{ Id = "shop", Name = "Laden", Icon = "🏪" },
}
local KIND_RANK: { [string]: number } = { Normal = 1, Neon = 2, Mega = 3 }

function PetInfo.KindRank(kind: string): number
	return KIND_RANK[kind] or 0
end

function PetInfo.Species(petId: string): Pets.Pet
	return Pets[petId]
end

function PetInfo.DisplayName(pet: PetData): string
	return PetRules.DisplayName(pet)
end

function PetInfo.Rarity(petId: string): { Name: string, Color: Color3, Rank: number }
	local def = Pets[petId]
	return Rarities.Info[if def then def.Rarity else "Common"] or Rarities.Info.Common
end

-- string.lower ignores umlauts
function PetInfo.Lower(text: string): string
	return (text:lower():gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"))
end

-- Filtered and sorted list; favourites always come first. Pets of unknown species are skipped.
function PetInfo.List(data: PlayerData, filter: Filter?): { PetData }
	local f: Filter = filter or {}
	local search = PetInfo.Lower((f.Search or ""):match("^%s*(.-)%s*$") or "")
	local out: { PetData } = {}
	local names: { [string]: string } = {}
	for uid, pet in data.Pets do
		local def = Pets[pet.Id]
		if def and (f.Rarity == nil or def.Rarity == f.Rarity) then
			local name = PetInfo.Lower(PetInfo.DisplayName(pet))
			if
				search == ""
				or name:find(search, 1, true)
				or PetInfo.Lower(def.Name):find(search, 1, true)
			then
				names[uid] = name
				table.insert(out, pet)
			end
		end
	end
	local sort = f.Sort or "Rarity"
	table.sort(out, function(a: PetData, b: PetData): boolean
		local fa, fb = a.Favorite == true, b.Favorite == true
		if fa ~= fb then
			return fa
		end
		if sort == "Rarity" then
			local ra, rb = PetInfo.Rarity(a.Id).Rank, PetInfo.Rarity(b.Id).Rank
			if ra ~= rb then
				return ra > rb
			end
		elseif sort == "Newest" and a.ObtainedAt ~= b.ObtainedAt then
			return a.ObtainedAt > b.ObtainedAt
		elseif sort == "Name" and names[a.Uid] ~= names[b.Uid] then
			return names[a.Uid] < names[b.Uid]
		end
		if sort ~= "Level" and KIND_RANK[a.Kind] ~= KIND_RANK[b.Kind] then
			return (KIND_RANK[a.Kind] or 0) > (KIND_RANK[b.Kind] or 0)
		end
		if a.Xp ~= b.Xp then
			return a.Xp > b.Xp
		end
		if a.Id ~= b.Id then
			return a.Id < b.Id
		end
		return a.Uid < b.Uid
	end)
	return out
end

-- Equipped pets in a stable order.
function PetInfo.Equipped(data: PlayerData): { PetData }
	local out: { PetData } = {}
	for uid in data.EquippedPets do
		local pet = data.Pets[uid]
		if pet and Pets[pet.Id] then
			table.insert(out, pet)
		end
	end
	table.sort(out, function(a: PetData, b: PetData): boolean
		if a.ObtainedAt ~= b.ObtainedAt then
			return a.ObtainedAt < b.ObtainedAt
		end
		return a.Uid < b.Uid
	end)
	return out
end

-- Owned stackable items of the given categories, in catalog order.
function PetInfo.Items(data: PlayerData, categories: { string }): { { Entry: Catalog.Entry, Count: number } }
	local out = {}
	for _, category in categories do
		for _, entry in Catalog.List(category) do
			local count = data.Inventory[entry.Id] or 0
			if count > 0 then
				table.insert(out, { Entry = entry, Count = count })
			end
		end
	end
	return out
end

-- Everything that changes the look of a pet card.
function PetInfo.Signature(pet: PetData, equipped: boolean): string
	return table.concat({
		pet.Id, pet.Kind, tostring(PetMath.Level(pet.Xp)), pet.Name or "", tostring(pet.Favorite == true), tostring(equipped),
	}, "|")
end

-- Egg in the incubator: tasks done / needed and fraction 0..1
function PetInfo.Incubator(data: PlayerData): { EggId: string, Done: number, Total: number, Fraction: number, Ready: boolean }?
	local inc = data.Incubator
	local egg = inc and Eggs[inc.EggId]
	if not inc or not egg then
		return nil
	end
	return {
		EggId = inc.EggId,
		Done = math.min(egg.HatchTasks, math.floor(inc.Progress + 1e-6)),
		Total = egg.HatchTasks,
		Fraction = PetRules.EggProgress(inc),
		Ready = inc.Progress >= egg.HatchTasks,
	}
end

-- Eggs of this type until a guaranteed Legendary (1 = the next one), nil if the egg has no guarantee.
function PetInfo.PityLeft(data: PlayerData, eggId: string): number?
	local limit = PetRules.Pity[eggId]
	if not limit then
		return nil
	end
	local misses: number = data.Flags[PetRules.PityFlag(eggId)] or 0
	return math.max(1, limit - misses)
end

-- Exact chances from the config, normalised: per pet (rarest first) and per rarity.
function PetInfo.EggChances(eggId: string): ({ Chance }, { [string]: number })
	local egg = Eggs[eggId]
	local total = 0
	for _, drop in egg.Drops do
		total += drop.Weight
	end
	local list: { Chance } = {}
	local byRarity: { [string]: number } = {}
	for _, drop in egg.Drops do
		local def = Pets[drop.Id]
		local chance = drop.Weight / total
		table.insert(list, { Id = drop.Id, Name = def.Name, Rarity = def.Rarity, Chance = chance })
		byRarity[def.Rarity] = (byRarity[def.Rarity] or 0) + chance
	end
	table.sort(list, function(a: Chance, b: Chance): boolean
		local ra, rb = Rarities.Info[a.Rarity].Rank, Rarities.Info[b.Rarity].Rank
		if ra ~= rb then
			return ra > rb
		elseif a.Chance ~= b.Chance then
			return a.Chance < b.Chance
		end
		return a.Name < b.Name
	end)
	return list, byRarity
end

-- 0.015 -> "1,5 %", 0.33333 -> "33,33 %"
function PetInfo.Percent(chance: number): string
	local text = string.format("%.2f", chance * 100):gsub("0+$", ""):gsub("%.$", "")
	return (text:gsub("%.", ",")) .. " %"
end

return PetInfo
