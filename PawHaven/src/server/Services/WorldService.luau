--!strict
--[[
	Provides the town as workspace.Map during Init, so every service finds it complete in Start. Normally it is part of the
	place file (map/Map.rbxm, can be edited in Studio). Without it the builders in server/World create it (tests,
	tools/Map.luau bake). Terrain is always filled here.
	Also brings players back who fall out of the world.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local World = script.Parent.Parent.World
local Kit = require(World.Kit)
local Terrain = require(World.Terrain)

local BUILDERS = {
	"Ground", "Roads", "Plaza", "Shops", "Civic", "Playground", "Park", "Dealership", "Camping", "Forest",
	"Beach", "Cave", "Residential", "Farm", "SecretPlaces", "Nature",
}
local ZONE_BOTTOM, ZONE_TOP = -20, 60
local RESCUE_HEIGHT = -50
local RESCUE_INTERVAL = 0.5

local WorldService = {}

local function buildZones(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Zones"
	folder.Parent = parent
	for id, area in WorldLayout.Areas do
		local part = Instance.new("Part")
		part.Name = "Zone_" .. id
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(area.Size.X, ZONE_TOP - ZONE_BOTTOM, area.Size.Y)
		part.CFrame = CFrame.new(area.Center + Vector3.yAxis * (ZONE_TOP + ZONE_BOTTOM) / 2)
		part:SetAttribute("ZoneId", id)
		part:AddTag("Zone")
		part.Parent = folder
	end
end

local function build()
	local map = Instance.new("Folder")
	map.Name = "Map"
	local kit = Kit.new(map, CFrame.identity)
	for _, name in BUILDERS do
		-- a broken area must not take the rest of the town down
		local ok, err = xpcall(function()
			(require :: any)(World:FindFirstChild(name)).Build(kit)
			return nil
		end, debug.traceback)
		if not ok then
			warn(`[World] {name} failed:\n{err}`)
		end
	end
	buildZones(map)
	map.Parent = workspace
end

local function moveToSpawn(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
		end
	end
	-- houses belong to the residential area, too
	character:PivotTo(if WorldLayout.RegionAt(character:GetPivot().Position) == "Town" then WorldLayout.Spawn else WorldLayout.HomeSpawn)
end

function WorldService._rescue()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root and root.Position.Y < RESCUE_HEIGHT then
			moveToSpawn(character)
		end
	end
end

function WorldService.Init()
	Terrain.Build()
	if not workspace:FindFirstChild("Map") then
		build()
	end
	-- "I am stuck": free way back to the spawn
	Net.OnFunction("World_Unstuck", function(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not humanoid or humanoid.Health <= 0 then
			return false, "Das geht gerade nicht."
		end
		if humanoid.SeatPart then
			return false, "Steh zuerst auf."
		end
		moveToSpawn(character)
		return true
	end)
end

function WorldService.Start()
	task.spawn(function()
		while true do
			task.wait(RESCUE_INTERVAL)
			WorldService._rescue()
		end
	end)
end

return WorldService
