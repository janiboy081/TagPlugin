--!strict
--[[
	EggService - one incubator per player (data.Incubator), server-side hatching.

	Incubator.Progress counts tasks: +1 per fulfilled need (player or pet) and a slow passive gain while online
	(fast for parents without a pet, who could not do anything for it).
	The egg can be hatched at Eggs[id].HatchTasks. The result is rolled in the moment of hatching, so nothing
	about it is ever visible to the client beforehand.

	Pity: data.Flags["Pity_<eggId>"] counts hatches of that egg type without a Legendary; see PetRules.Pity.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local Net = require(Shared.Net)
local PetRules = require(Shared.PetRules)
local Pets = require(Shared.Config.Pets)
local Roles = require(Shared.Config.Roles)
local Types = require(Shared.Types)
local Weighted = require(Shared.Util.Weighted)

local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)
local PetService = require(script.Parent.PetService)

type PlayerData = Types.PlayerData

local PASSIVE_INTERVAL = 10
local PASSIVE_SECONDS_PER_TASK = 240
local FIRST_PET_SECONDS_PER_TASK = 20 -- parents without a pet: nobody has needs that could warm the egg
local STARTER_EGG = "egg_starter"
local STARTER_FLAG = "StarterEggPlaced"
local NOT_LOADED = "Deine Daten werden noch geladen."

local EggService = {}

local rng = Random.new() -- lives only on the server
local states: { [Player]: Configuration } = {}

-- Creates, updates or removes the replicated egg_<userId> entry.
local function updateState(player: Player, incubator: { EggId: string, Progress: number }?)
	local state = states[player]
	if not incubator then
		if state then
			states[player] = nil
			state:Destroy()
		end
		return
	end
	if not state then
		state = Instance.new("Configuration")
		state.Name = "egg_" .. player.UserId
		state:SetAttribute("OwnerId", player.UserId)
		states[player] = state
	end
	state:SetAttribute("EggId", incubator.EggId)
	state:SetAttribute("Progress", PetRules.EggProgress(incubator))
	state.Parent = PetService.StateFolder
end

local function setIncubator(player: Player, data: PlayerData, incubator: { EggId: string, Progress: number }?)
	data.Incubator = incubator
	DataService.MarkDirty(player, "Incubator")
	updateState(player, incubator)
end

function EggService.AddProgress(player: Player, amount: number)
	local data = DataService.Get(player)
	local incubator = if data then data.Incubator else nil
	if not data or not incubator or not (amount > 0) then
		return
	end
	local goal = Eggs[incubator.EggId].HatchTasks
	if incubator.Progress >= goal then
		return
	end
	local progress = incubator.Progress + amount
	-- tolerance: the passive gain adds up fractions
	incubator.Progress = if progress >= goal - 1e-6 then goal else progress
	setIncubator(player, data, incubator)
	if incubator.Progress >= goal then
		NotifyService.Send(player, `Es knackt! Dein {Eggs[incubator.EggId].Name} ist bereit zum Schlüpfen.`, "success")
	end
end

-- Rolls one drop. `misses` = hatches of this egg without a Legendary so far. Pure except for the generator.
function EggService.Roll(eggId: string, misses: number, generator: Random): string
	local drops = Eggs[eggId].Drops
	local limit = PetRules.Pity[eggId]
	if limit and misses + 1 >= limit then
		local legendary: { Weighted.Entry } = {}
		for _, drop in drops do
			if Pets[drop.Id].Rarity == "Legendary" then
				table.insert(legendary, drop)
			end
		end
		if #legendary > 0 then
			return Weighted.Pick(legendary, generator)
		end
	end
	return Weighted.Pick(drops, generator)
end

local function incubate(player: Player, eggId: string): (boolean, string?)
	local data = DataService.Get(player)
	if not data then
		return false, NOT_LOADED
	elseif not Eggs[eggId] then
		return false, "Das ist kein Ei."
	elseif data.Incubator then
		return false, "Dein Brutkasten ist schon belegt."
	elseif not InventoryService.TryRemove(player, eggId, 1) then
		return false, "Dieses Ei hast du nicht."
	end
	setIncubator(player, data, { EggId = eggId, Progress = 0 })
	return true, nil
end

local function cancel(player: Player): (boolean, string?)
	local data = DataService.Get(player)
	local incubator = if data then data.Incubator else nil
	if not data then
		return false, NOT_LOADED
	elseif not incubator then
		return false, "Dein Brutkasten ist leer."
	end
	setIncubator(player, data, nil)
	InventoryService.Add(player, incubator.EggId, 1)
	return true, nil
end

-- Never yields: the egg disappears and the pet appears in the same data state, so neither spamming nor a
-- save in between can hatch an egg twice or lose it.
local function hatch(player: Player): (boolean, any)
	local data = DataService.Get(player)
	local incubator = if data then data.Incubator else nil
	if not data then
		return false, NOT_LOADED
	elseif not incubator then
		return false, "Dein Brutkasten ist leer."
	end
	local eggId = incubator.EggId
	if incubator.Progress < Eggs[eggId].HatchTasks then
		return false, "Dein Ei braucht noch etwas Fürsorge."
	elseif not PetService.HasSpace(player) then
		return false, "Dein Tierinventar ist voll."
	end

	local flag = PetRules.PityFlag(eggId)
	local misses = data.Flags[flag] or 0
	local petId = EggService.Roll(eggId, misses, rng)
	local rarity = Pets[petId].Rarity
	local isNew = data.Journal[petId] == nil
	local isFirst = next(data.Pets) == nil

	setIncubator(player, data, nil)
	local pet = PetService.Create(player, petId, { Origin = eggId })
	if not pet then -- cannot happen after the checks above, but an egg must never vanish
		setIncubator(player, data, incubator)
		return false, "Da ist etwas schiefgelaufen."
	end
	if PetRules.Pity[eggId] then
		data.Flags[flag] = if rarity == "Legendary" then nil else misses + 1
		DataService.MarkDirty(player, "Flags", flag)
	end
	if isFirst then
		PetService.Equip(player, pet.Uid)
	end
	Bus.Fire("EggHatched", player, { EggId = eggId, PetId = petId, Rarity = rarity })
	return true, { EggId = eggId, Pet = pet, IsNew = isNew }
end

local function onLoad(_player: Player, data: PlayerData)
	local incubator = data.Incubator
	if incubator and not Eggs[incubator.EggId] then
		warn(`[EggService] unknown egg in incubator: {incubator.EggId}`)
		data.Incubator = nil
	end
	-- Brand-new players find their first egg already in the incubator.
	if not data.Flags[STARTER_FLAG] then
		data.Flags[STARTER_FLAG] = true
		local count = data.Inventory[STARTER_EGG] or 0
		if not data.Incubator and next(data.Pets) == nil and count > 0 then
			data.Inventory[STARTER_EGG] = if count > 1 then count - 1 else nil :: any
			data.Incubator = { EggId = STARTER_EGG, Progress = 0 }
		end
	end
end

function EggService.Init()
	DataService.AddLoadHook(onLoad)
	DataService.PlayerLoaded:Connect(function(player: Player, data: PlayerData)
		updateState(player, data.Incubator)
	end)
	DataService.PlayerReleasing:Connect(function(player: Player)
		updateState(player, nil)
	end)
	Bus.On("NeedCompleted", function(player)
		EggService.AddProgress(player, 1)
	end)
	Net.OnFunction("Egg_Incubate", incubate)
	Net.OnFunction("Egg_Cancel", cancel)
	Net.OnFunction("Egg_Hatch", hatch)
end

function EggService.Start()
	task.spawn(function()
		while true do
			task.wait(PASSIVE_INTERVAL)
			for _, player in Players:GetPlayers() do
				local data = DataService.Get(player)
				local alone = data ~= nil and next(data.Pets) == nil and not Roles.Get(data.Settings.Role).HasNeeds
				EggService.AddProgress(player, PASSIVE_INTERVAL / (if alone then FIRST_PET_SECONDS_PER_TASK else PASSIVE_SECONDS_PER_TASK))
			end
		end
	end)
end

return EggService
