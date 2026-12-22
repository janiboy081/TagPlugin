--!strict
-- Pure pet rules, shared by the server (authoritative) and the UI (hints, disabled buttons).
local Eggs = require(script.Parent.Config.Eggs)
local PetMath = require(script.Parent.PetMath)
local Pets = require(script.Parent.Config.Pets)
local Types = require(script.Parent.Types)

type PetData = Types.PetData

local PetRules = {}

PetRules.InventoryLimit = 500
PetRules.MaxEquipped = 2
PetRules.MaxNameLength = 20
PetRules.FusionCount = 4

PetRules.KindNames = { Normal = "Normal", Neon = "Neon", Mega = "Mega-Neon" } :: { [string]: string }
PetRules.NextKind = { Normal = "Neon", Neon = "Mega" } :: { [string]: Types.PetKind }

-- Pity: the n-th egg of the same type is guaranteed to be Legendary if none of the n-1 eggs before was.
-- The misses are counted in data.Flags["Pity_<eggId>"]. Shown to the player next to the drop chances.
PetRules.Pity = {
	egg_basic = 90,
	egg_forest = 60,
	egg_pixel = 55,
	egg_ocean = 50,
	egg_royal = 30,
	egg_legendary = 6,
} :: { [string]: number }

function PetRules.PityFlag(eggId: string): string
	return "Pity_" .. eggId
end

-- Custom name or species name.
function PetRules.DisplayName(pet: PetData): string
	local def = Pets[pet.Id]
	return pet.Name or (if def then def.Name else pet.Id)
end

-- Species including the kind, e.g. "Fuchs", "Neon Fuchs".
function PetRules.SpeciesName(petId: string, kind: string?): string
	local def = Pets[petId]
	local name = if def then def.Name else petId
	return if kind and kind ~= "Normal" then `{PetRules.KindNames[kind] or kind} {name}` else name
end

-- Whether these pets can be fused into the next kind. Checks everything except ownership and trade locks.
function PetRules.CanFuse(pets: { PetData }): (boolean, string?)
	if #pets ~= PetRules.FusionCount then
		return false, `Du brauchst genau {PetRules.FusionCount} Tiere.`
	end
	local first = pets[1]
	if not PetRules.NextKind[first.Kind] then
		return false, "Mega-Neon-Tiere lassen sich nicht weiter verschmelzen."
	end
	local seen: { [string]: boolean } = {}
	for _, pet in pets do
		if seen[pet.Uid] then
			return false, "Du hast ein Tier doppelt ausgewählt."
		end
		seen[pet.Uid] = true
		if pet.Id ~= first.Id or pet.Kind ~= first.Kind then
			return false, "Alle vier Tiere müssen gleich sein."
		elseif not PetMath.IsFullGrown(pet.Xp) then
			return false, "Alle vier Tiere müssen ausgewachsen sein."
		elseif pet.Favorite then
			return false, "Favoriten können nicht verschmolzen werden."
		end
	end
	return true, nil
end

-- Incubator.Progress counts fulfilled tasks (0..HatchTasks, may be fractional). Returns 0..1.
function PetRules.EggProgress(incubator: { EggId: string, Progress: number }): number
	local egg = Eggs[incubator.EggId]
	return if egg then math.clamp(incubator.Progress / egg.HatchTasks, 0, 1) else 0
end

return PetRules
