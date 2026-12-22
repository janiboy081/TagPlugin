--!strict
--[[
	SocialService - what players see of each other: role + body scale, player level, public profiles,
	emoji bubbles and fast travel between the areas of the map.

	Player attributes (replicated to everybody, set only here): Role (string, "" = not chosen), Level (number).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Emotes = require(ReplicatedStorage.Shared.Config.Emotes)
local Net = require(ReplicatedStorage.Shared.Net)
local PetMath = require(ReplicatedStorage.Shared.PetMath)
local Roles = require(ReplicatedStorage.Shared.Config.Roles)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local NotifyService = require(script.Parent.NotifyService)
local SettingsService = require(script.Parent.SettingsService)

export type PublicPet = { Id: string, Kind: string, Level: number, Age: number, Name: string? }
export type Profile = {
	UserId: number,
	Name: string,
	DisplayName: string,
	Role: string,
	Level: number,
	LevelProgress: number,
	PetCount: number,
	Discovered: number, -- different species ever owned
	Needs: number,
	Trades: number,
	Houses: { string },
	ActiveHouse: string,
	Achievements: { [string]: number }, -- id -> claimed tiers
	Equipped: { PublicPet },
	Favorites: { PublicPet },
}

local LEVEL_TICK = 2
local MAX_FAVORITES = 6
local SCALE_VALUES = { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }

local SocialService = {}

local lastTravel: { [Player]: number } = {}
local travelling: { [Player]: boolean } = {}

-- Role and body scale ------------------------------------------------------------------------------

-- Multiplies the avatar's own proportions. Remembers them, because the avatar may load its real
-- proportions after we already scaled the placeholder.
local function applyScale(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local factor = Roles.Get(SettingsService.Get(player, "Role")).Scale
	for _, name in SCALE_VALUES do
		local value = humanoid:FindFirstChild(name) -- only R15 characters have them
		if value and value:IsA("NumberValue") then
			local base = value:GetAttribute("BaseScale") :: number?
			local applied = value:GetAttribute("AppliedScale") :: number?
			if not base or not applied or math.abs(value.Value - applied) > 1e-3 then
				base = value.Value
			end
			-- heads shrink less, that looks childlike and keeps faces readable
			local own = if name == "HeadScale" then 1 - (1 - factor) * 0.45 else factor
			local new = (base :: number) * own
			value:SetAttribute("BaseScale", base)
			value:SetAttribute("AppliedScale", new)
			value.Value = new
		end
	end
end

local function refreshAttributes(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local role = SettingsService.Get(player, "Role") or ""
	if player:GetAttribute("Role") ~= role then
		player:SetAttribute("Role", role)
	end
	local level = Roles.Level(data)
	if player:GetAttribute("Level") ~= level then
		local before = player:GetAttribute("Level") :: number?
		player:SetAttribute("Level", level)
		if before and level > before then
			NotifyService.Send(player, `Du bist jetzt Level {level}!`, "reward")
		end
	end
end

-- Profiles -----------------------------------------------------------------------------------------

local function publicPet(pet: any): PublicPet
	return { Id = pet.Id, Kind = pet.Kind, Level = PetMath.Level(pet.Xp), Age = PetMath.Age(pet.Xp), Name = pet.Name }
end

function SocialService.GetProfile(player: Player): Profile?
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	local equipped: { PublicPet } = {}
	for uid in data.EquippedPets do
		local pet = data.Pets[uid]
		if pet then
			table.insert(equipped, publicPet(pet))
		end
	end
	local favorites: { any } = {}
	for _, pet in data.Pets do
		if pet.Favorite then
			table.insert(favorites, pet)
		end
	end
	table.sort(favorites, function(a: any, b: any)
		if a.Xp ~= b.Xp then
			return (a.Xp :: number) > b.Xp
		end
		return (a.Uid :: string) < b.Uid
	end)
	local shown: { PublicPet } = {}
	for i = 1, math.min(#favorites, MAX_FAVORITES) do
		shown[i] = publicPet(favorites[i])
	end
	local achievements: { [string]: number } = {}
	for id, tier in data.Achievements do
		if type(tier) == "number" and tier > 0 then
			achievements[id] = tier
		end
	end
	local houses = TableUtil.Keys(data.Houses)
	table.sort(houses)
	local level, progress = Roles.Level(data)
	return {
		UserId = player.UserId,
		Name = player.Name,
		DisplayName = player.DisplayName,
		Role = SettingsService.Get(player, "Role") or Roles.Default,
		Level = level,
		LevelProgress = progress,
		PetCount = TableUtil.Count(data.Pets),
		Discovered = TableUtil.Count(data.Journal),
		Needs = data.Stats.NeedsCompleted or 0,
		Trades = data.Stats.TradesCompleted or 0,
		Houses = houses,
		ActiveHouse = data.ActiveHouse,
		Achievements = achievements,
		Equipped = equipped,
		Favorites = shown,
	}
end

-- Fast travel --------------------------------------------------------------------------------------

-- Moves a point off the asphalt onto the sidewalk, to the side on which the area lies.
local function offRoad(point: Vector3, center: Vector3): Vector3
	for _, road in WorldLayout.Roads do
		local alongX = road.Axis == "X"
		local along, across, target = if alongX then point.X else point.Z, if alongX then point.Z else point.X, if alongX then center.Z else center.X
		if along >= road.From and along <= road.To and math.abs(across - road.At) < road.Width / 2 + 1 then
			local side = if target < road.At then -1 else 1
			local new = road.At + side * (road.Width / 2 + math.max(2, road.Walk / 2))
			return if alongX then Vector3.new(point.X, 0, new) else Vector3.new(new, 0, point.Z)
		end
	end
	return point
end

-- Point just outside the area on the side that faces the plaza; areas are never entered through a wall.
function SocialService.ArrivalPoint(areaId: string): CFrame
	local area = WorldLayout.Areas[areaId]
	if areaId == "residential" then
		return WorldLayout.HomeSpawn
	end
	local center = area.Center
	local flat = Vector3.new(-center.X, 0, -center.Z)
	if areaId == "plaza" or flat.Magnitude < 1 then
		return WorldLayout.Spawn
	end
	local dir = flat.Unit
	local tx = if math.abs(dir.X) > 1e-3 then area.Size.X / 2 / math.abs(dir.X) else math.huge
	local tz = if math.abs(dir.Z) > 1e-3 then area.Size.Y / 2 / math.abs(dir.Z) else math.huge
	local point = offRoad(center + dir * (math.min(tx, tz) + 3), center)
	local height = 0
	local hit = workspace:Raycast(point + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0))
	if hit then
		height = hit.Position.Y
	end
	local position = Vector3.new(point.X, height + 4, point.Z)
	return CFrame.lookAt(position, position - dir)
end

local function travelProblem(player: Player): (string?, Model?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or not character:FindFirstChild("HumanoidRootPart") then
		return "Das geht gerade nicht.", nil
	end
	local wait = Settings.Travel.Cooldown - (os.clock() - (lastTravel[player] or -math.huge))
	if wait > 0 then
		return `Die nächste Schnellreise geht in {math.ceil(wait)} Sekunden.`, nil
	end
	if EconomyService.Balance(player, "Cash") < Settings.Travel.Cost then
		return "Dafür hast du nicht genug Geld.", nil
	end
	return nil, character
end

-- Teleporting somebody who is still welded to a seat would drag the whole vehicle along.
local function standUp(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		local module = script.Parent:FindFirstChild("VehicleService")
		if module then
			(require :: any)(module).Exit(player)
		end
		humanoid.Sit = false -- benches and other seats
	end
end

local function isSeated(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.SeatPart ~= nil
end

function SocialService.Travel(player: Player, areaId: string): (boolean, any)
	if not WorldLayout.Areas[areaId] then
		return false, "Diesen Ort gibt es nicht."
	end
	if travelling[player] then
		return false, "Du bist schon unterwegs."
	end
	local problem = travelProblem(player)
	if problem then
		return false, problem
	end
	local target = SocialService.ArrivalPoint(areaId)
	travelling[player] = true
	pcall(standUp, player)
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 3) -- yields
	end)
	task.wait(0.1) -- lets the seat weld disappear
	travelling[player] = nil
	local problemNow, character = travelProblem(player)
	if problemNow or not character then
		return false, problemNow or "Das geht gerade nicht."
	end
	if isSeated(character) then
		return false, "Steh zuerst auf."
	end
	if not EconomyService.TrySpend(player, "Cash", Settings.Travel.Cost, "travel") then
		return false, "Dafür hast du nicht genug Geld."
	end
	lastTravel[player] = os.clock()
	character:PivotTo(target)
	return true, Settings.Travel.Cooldown
end

-- Emoji bubbles ------------------------------------------------------------------------------------

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

local function showEmoji(player: Player, emojiId: string)
	local from = rootPosition(player)
	if not from or not Emotes.Find(Emotes.Emojis, emojiId) then
		return
	end
	for _, other in Players:GetPlayers() do
		local at = rootPosition(other)
		if at and (at - from).Magnitude <= Emotes.BubbleRange then
			Net.FireClient(other, "Emote_Bubble", player.UserId, emojiId)
		end
	end
end

-- Lifecycle ----------------------------------------------------------------------------------------

local function setupPlayer(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(applyScale, player)
	end)
	player.CharacterAppearanceLoaded:Connect(function()
		applyScale(player)
	end)
end

function SocialService.Init()
	Net.OnFunction("Profile_Get", function(_, userId)
		local target = Players:GetPlayerByUserId(userId)
		local profile = target and SocialService.GetProfile(target)
		if not profile then
			return false, "Dieser Spieler ist nicht mehr hier."
		end
		return true, profile
	end)
	Net.OnFunction("Map_Travel", SocialService.Travel)
	Net.OnEvent("Emote_Emoji", showEmoji)

	SettingsService.Changed:Connect(function(player, key)
		if key == "Role" then
			refreshAttributes(player)
			applyScale(player)
		end
	end)
	DataService.PlayerLoaded:Connect(function(player)
		refreshAttributes(player)
		applyScale(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastTravel[player] = nil
		travelling[player] = nil
	end)
end

function SocialService.Start()
	Players.PlayerAdded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
	task.spawn(function()
		while true do
			task.wait(LEVEL_TICK)
			for _, player in Players:GetPlayers() do
				refreshAttributes(player)
			end
		end
	end)
end

return SocialService
