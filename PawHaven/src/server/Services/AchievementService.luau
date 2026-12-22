--!strict
--[[
	AchievementService - counts lifetime statistics from Bus events into data.Stats and pays out tiers.
	data.Achievements[id] = number of claimed tiers. Reached tiers are derived (Config/Achievements).

	Counters written here (nobody else may AddStat them): NeedsCompleted, PetNeedsCompleted, Need_<id>,
	EggsHatched, PetsFused, PetsGrown, BestPetLevel, FoodBought, FurnitureBought, FurniturePlaced, CashFromPlay,
	CashSpent, TradePartners, HousesVisited, VehicleSpawns, PlacesDiscovered, Seen_<zoneId>, SecretsFound,
	DailyClaims, QuestsClaimed (added by QuestService).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Achievements = require(ReplicatedStorage.Shared.Config.Achievements)
local Net = require(ReplicatedStorage.Shared.Net)
local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)
local NotifyService = require(script.Parent.NotifyService)

local CHECK_INTERVAL = 2

local AchievementService = {}

-- Reached tiers the player already knows about, so every tier is announced once.
local announced: { [Player]: { [string]: number } } = {}
-- Trade partners and visited hosts of this session: ping-ponging with one friend counts once.
local seen: { [Player]: { [string]: boolean } } = {}

local function firstTime(player: Player, key: string): boolean
	local set = seen[player]
	if not set then
		set = {}
		seen[player] = set
	end
	if set[key] then
		return false
	end
	set[key] = true
	return true
end

local function add(player: Player, stat: string, amount: number)
	DataService.AddStat(player, stat, amount)
end

-- False for cash that only changes hands (trades, refunds, gem exchange): it is not earned by playing.
function AchievementService.IsEarned(reason: any): boolean
	local text = string.lower(tostring(reason))
	return text ~= "refund" and text ~= "exchange" and string.find(text, "trade", 1, true) == nil
end

-- Announces newly reached tiers.
function AchievementService._check(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local known = announced[player]
	local isFirst = known == nil
	local map: { [string]: number } = known or {}
	announced[player] = map
	for id, achievement in Achievements.List do
		local reached = Achievements.Reached(data, achievement)
		if not isFirst and reached > (map[id] or 0) and reached > ((data.Achievements[id] :: number?) or 0) then
			NotifyService.Send(player, `Erfolg erreicht: {achievement.Icon} {achievement.Name}! Hol dir deine Belohnung.`, "reward")
		end
		map[id] = math.max(map[id] or 0, reached)
	end
end

-- The reward service is resolved here (not at the top) because it sits in the same layer.
-- nil while it is unavailable, so nothing is marked as claimed without a payout.
function AchievementService.RewardService(): any
	local module = script.Parent:FindFirstChild("RewardService")
	if not module then
		return nil
	end
	local ok, service = pcall(require :: any, module)
	return if ok then service else nil
end

local function claim(player: Player, id: string): (boolean, any)
	local achievement = Achievements.List[id]
	local data = DataService.Get(player)
	if not achievement or not data then
		return false, "Diesen Erfolg gibt es nicht."
	end
	local claimed: number = data.Achievements[id] or 0
	local tier = achievement.Tiers[claimed + 1]
	if not tier then
		return false, "Diesen Erfolg hast du schon vollständig abgeschlossen."
	end
	if Achievements.Reached(data, achievement) <= claimed then
		return false, "Das hast du noch nicht geschafft."
	end
	local rewards = AchievementService.RewardService()
	if not rewards then
		return false, "Belohnungen sind gerade nicht verfügbar."
	end
	-- Mark first: a second request can never pay out twice.
	data.Achievements[id] = claimed + 1
	DataService.MarkDirty(player, "Achievements", id)
	return true, rewards.Grant(player, tier.Reward, "achievement_" .. id)
end

function AchievementService.Init()
	Net.OnFunction("Achievement_Claim", claim)

	Bus.On("NeedCompleted", function(player, info)
		add(player, "NeedsCompleted", 1)
		add(player, "Need_" .. info.NeedId, 1)
		if info.OwnerKey ~= "player" then
			add(player, "PetNeedsCompleted", 1)
		end
	end)
	Bus.On("EggHatched", function(player)
		add(player, "EggsHatched", 1)
	end)
	Bus.On("PetFused", function(player)
		add(player, "PetsFused", 1)
	end)
	Bus.On("PetLevelUp", function(player, info)
		local data = DataService.Get(player)
		local best = if data then data.Stats.BestPetLevel or 0 else 0
		if info.Level > best then
			add(player, "BestPetLevel", info.Level - best)
		end
		if info.AgedUp and info.Age >= 6 then
			add(player, "PetsGrown", 1)
		end
	end)
	Bus.On("Purchased", function(player, info)
		if info.Category == "Food" then
			add(player, "FoodBought", info.Count or 1)
		elseif info.Category == "Furniture" then
			add(player, "FurnitureBought", info.Count or 1)
		end
	end)
	Bus.On("FurniturePlaced", function(player)
		add(player, "FurniturePlaced", 1)
	end)
	Bus.On("CashEarned", function(player, info)
		if AchievementService.IsEarned(info.Reason) then
			add(player, "CashFromPlay", info.Amount)
		end
	end)
	Bus.On("CashSpent", function(player, info)
		if AchievementService.IsEarned(info.Reason) then
			add(player, "CashSpent", info.Amount)
		end
	end)
	Bus.On("TradeCompleted", function(player, info)
		if firstTime(player, "trade_" .. tostring(info.PartnerId)) then
			add(player, "TradePartners", 1)
		end
	end)
	Bus.On("HouseVisited", function(player, info)
		if info.OwnerId ~= player.UserId and firstTime(player, "visit_" .. tostring(info.OwnerId)) then
			add(player, "HousesVisited", 1)
		end
	end)
	Bus.On("VehicleSpawned", function(player)
		add(player, "VehicleSpawns", 1)
	end)
	Bus.On("ZoneEntered", function(player, info)
		local data = DataService.Get(player)
		local key = "Seen_" .. tostring(info.ZoneId)
		if data and not data.Stats[key] then
			add(player, key, 1)
			add(player, "PlacesDiscovered", 1)
		end
	end)
	Bus.On("SecretFound", function(player)
		add(player, "SecretsFound", 1)
	end)
	Bus.On("DailyClaimed", function(player)
		add(player, "DailyClaims", 1)
	end)
end

function AchievementService.Start()
	Players.PlayerRemoving:Connect(function(player)
		announced[player] = nil
		seen[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_INTERVAL)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(AchievementService._check, player)
				if not ok then
					warn("[Achievements]", err)
				end
			end
		end
	end)
end

return AchievementService
