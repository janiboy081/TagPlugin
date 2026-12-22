--!strict
-- Player intentions shared by several pet interfaces. All functions yield and return success.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ClientData = require(script.Parent.Parent.Parent.ClientData)
local PetInfo = require(script.Parent.PetInfo)
local PetRules = require(ReplicatedStorage.Shared.PetRules)
local Toast = require(script.Parent.Parent.Parent.Toast)
local UIKit = require(script.Parent.Parent.UIKit)

local PetActions = {}

-- Takes a pet along. If both places are taken, the pet that has been owned longest makes room.
function PetActions.Equip(uid: string): boolean
	local data = ClientData.Get()
	if data.EquippedPets[uid] then
		return true
	end
	local equipped = PetInfo.Equipped(data)
	local replaced = if #equipped >= PetRules.MaxEquipped then equipped[1] else nil
	if replaced and not Toast.Call("Pet_Unequip", replaced.Uid) then
		return false
	end
	local ok = Toast.Call("Pet_Equip", uid)
	if replaced then
		if ok then
			Toast.Show(`{PetInfo.DisplayName(replaced)} ruht sich jetzt aus.`, "info")
		else
			Toast.Call("Pet_Equip", replaced.Uid)
		end
	end
	return ok
end

function PetActions.Unequip(uid: string): boolean
	return (Toast.Call("Pet_Unequip", uid))
end

function PetActions.CancelEgg(): boolean
	local incubator = PetInfo.Incubator(ClientData.Get())
	if not incubator then
		return false
	end
	if
		incubator.Fraction > 0
		and not UIKit.Confirm(
			"Ei herausnehmen?",
			"Das Ei kommt zurück in dein Inventar. Der bisherige Fortschritt geht dabei verloren.",
			"Herausnehmen",
			true
		)
	then
		return false
	end
	return (Toast.Call("Egg_Cancel"))
end

return PetActions
