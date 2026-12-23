--!strict
-- Four identical, full grown pets become one Neon (from Normal) or Mega (from Neon) baby of the same species.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local PetRules = require(Shared.PetRules)
local Types = require(Shared.Types)

local Bus = require(script.Parent.Parent.Bus)
local PetService = require(script.Parent.PetService)

local FusionService = {}

-- Never yields: the four pets disappear and the new one appears in the same data state.
local function fuse(player: Player, uids: { string }): (boolean, any)
	local pets: { Types.PetData } = {}
	local wasEquipped = false
	local equipped = PetService.GetEquipped(player)
	for _, uid in uids do
		local pet = PetService.Get(player, uid)
		if not pet then
			return false, "Dieses Tier gehört dir nicht."
		elseif PetService.IsLocked(player, uid) then
			return false, "Eines der Tiere ist gerade Teil eines Handels."
		end
		wasEquipped = wasEquipped or table.find(equipped, uid) ~= nil
		table.insert(pets, pet)
	end
	local ok, reason = PetRules.CanFuse(pets) -- also refuses the same uid twice
	if not ok then
		return false, reason
	end
	-- Trades may push the inventory above the limit; Create would then refuse after the removal.
	if not PetService.HasSpace(player, 1 - #pets) then
		return false, "Dein Tierinventar ist voll."
	end

	local petId, kind = pets[1].Id, PetRules.NextKind[pets[1].Kind]
	for _, uid in uids do
		PetService.Remove(player, uid)
	end
	local result = PetService.Create(player, petId, { Kind = kind, Origin = "fusion" })
	assert(result, "fusion result could not be created")
	if wasEquipped then
		PetService.Equip(player, result.Uid)
	end
	Bus.Fire("PetFused", player, { PetId = petId, Kind = kind })
	return true, result
end

function FusionService.Init()
	Net.OnFunction("Pet_Fuse", fuse)
end

return FusionService
