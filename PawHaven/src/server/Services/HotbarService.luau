--!strict
-- Stores what a player put on the hotbar. The bar is only a shortcut: using a slot goes through the normal remotes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HotbarRules = require(ReplicatedStorage.Shared.HotbarRules)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)

local HotbarService = {}

local function clear(player: Player, data: any, key: string)
	if data.Hotbar[key] ~= nil then
		data.Hotbar[key] = nil
		DataService.MarkDirty(player, "Hotbar", key)
	end
end

function HotbarService.Set(player: Player, slot: number, kind: string, id: string): (boolean, string?)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	local entry = { Kind = kind, Id = id }
	if not HotbarRules.IsValid(data, entry) or (kind == "Item" and (data.Inventory[id] or 0) <= 0) then
		return false, "Das kannst du nicht in die Schnellleiste legen."
	end
	local before = HotbarRules.Find(data, kind, id)
	if before == slot then
		return true, nil
	elseif before then
		clear(player, data, tostring(before))
	end
	data.Hotbar[tostring(slot)] = entry
	DataService.MarkDirty(player, "Hotbar", tostring(slot))
	return true, nil
end

function HotbarService.Clear(player: Player, slot: number): (boolean, string?)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	clear(player, data, tostring(slot))
	return true, nil
end

function HotbarService.Init()
	Net.OnFunction("Hotbar_Set", HotbarService.Set)
	Net.OnFunction("Hotbar_Clear", HotbarService.Clear)
	DataService.AddLoadHook(function(_, data)
		for key, entry in data.Hotbar do
			if not HotbarRules.IsValid(data, entry) then
				data.Hotbar[key] = nil
			end
		end
	end)
end

return HotbarService
