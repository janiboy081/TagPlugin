--!strict
--[[
	Bus - server-side game events. Lets quests, achievements, eggs etc. react without service dependencies.
	Payload is always (player, info: table).

	NeedCompleted    { NeedId, OwnerKey: "player" | petUid }
	EggHatched       { EggId, PetId, Rarity }
	PetObtained      { Uid, PetId, Kind, Origin }
	PetLevelUp       { Uid, Level, Age, AgedUp: boolean }
	PetFused         { PetId, Kind }
	PetEquipped      { Uid } / PetUnequipped { Uid }
	Purchased        { Id, Category, Count, Price, Currency }
	CashEarned       { Amount, Reason }
	CashSpent        { Amount, Reason }
	TradeCompleted   { PartnerId }
	FurniturePlaced  { Id }
	HouseVisited     { OwnerId }
	VehicleSpawned   { Id }
	ZoneEntered      { ZoneId }
	SecretFound      { SecretId }
	DailyClaimed     { Day }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

export type EventName =
	"NeedCompleted" | "EggHatched" | "PetObtained" | "PetLevelUp" | "PetFused" | "PetEquipped" | "PetUnequipped"
	| "Purchased" | "CashEarned" | "CashSpent" | "TradeCompleted" | "FurniturePlaced" | "HouseVisited"
	| "VehicleSpawned" | "ZoneEntered" | "SecretFound" | "DailyClaimed"

local Bus = {}
local signals: { [string]: Signal.Signal } = {}

local function get(name: string): Signal.Signal
	local signal = signals[name]
	if not signal then
		signal = Signal.new()
		signals[name] = signal
	end
	return signal
end

function Bus.Fire(name: EventName, player: Player, info: { [string]: any })
	get(name):Fire(player, info)
end

function Bus.On(name: EventName, fn: (player: Player, info: { [string]: any }) -> ()): Signal.Connection
	return get(name):Connect(fn)
end

return Bus
