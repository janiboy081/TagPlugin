--!strict
-- Validates and stores player settings (data.Settings). Rules: Shared/Config/Settings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local DataService = require(script.Parent.DataService)

local SettingsService = {}
SettingsService.Changed = Signal.new() -- (player, key, value)

-- Validated value or the default. Safe while the data is still loading.
function SettingsService.Get(player: Player, key: string): any
	local data = DataService.Get(player)
	return Settings.Read(if data then data.Settings else nil, key)
end

function SettingsService.Set(player: Player, key: string, value: any): (boolean, any)
	local clean = Settings.Validate(key, value)
	if clean == nil then
		return false, "Diese Einstellung gibt es nicht."
	end
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	if data.Settings[key] ~= clean then
		data.Settings[key] = clean
		DataService.MarkDirty(player, "Settings", key)
		SettingsService.Changed:Fire(player, key, clean)
	end
	return true, clean
end

function SettingsService.Init()
	Net.OnFunction("Settings_Set", SettingsService.Set)
end

return SettingsService
