--!strict
--[[
	Everything made of Roblox terrain: sea, pond and the rock inside the cave mountain. Runs at every start, also with the
	map from the place file. To see it while editing, enter this in the command bar of Studio:
		require(game.ServerScriptService.Server.World.Terrain).Build()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)

local Mat = Enum.Material
local v3 = Vector3.new
local TILE = 200

local Terrain = {}

local function colors()
	local terrain = workspace.Terrain
	for material, color in {
		[Mat.Grass] = Color3.fromRGB(116, 188, 92),
		[Mat.LeafyGrass] = Color3.fromRGB(92, 166, 84),
		[Mat.Sand] = Color3.fromRGB(246, 220, 160),
		[Mat.Rock] = Color3.fromRGB(140, 134, 152),
		[Mat.Slate] = Color3.fromRGB(96, 88, 124),
		[Mat.Ground] = Color3.fromRGB(176, 136, 96),
	} do
		terrain:SetMaterialColor(material, color)
	end
	terrain.WaterColor = Color3.fromRGB(58, 176, 214)
	terrain.WaterTransparency = 0.65
	terrain.WaterReflectance = 0.25
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 9
end

local function sea()
	local half, bed = WorldLayout.MapSize / 2, -26
	for x = -half, half - TILE, TILE do
		local z = WorldLayout.ShoreZ - 20
		while z < half do
			local d = math.min(TILE, half - z)
			Kit.FillBlock(CFrame.new(x + TILE / 2, (WorldLayout.SeaLevel + bed) / 2, z + d / 2), v3(TILE, WorldLayout.SeaLevel - bed, d), Mat.Water)
			Kit.FillBlock(CFrame.new(x + TILE / 2, bed - 6, z + d / 2), v3(TILE, 12, d), Mat.Sand)
			z += d
		end
	end
end

local function pond()
	local size = WorldLayout.Pond.Hole + 4
	Kit.FillBlock(CFrame.new(WorldLayout.Pond.Center + v3(0, -3.5, 0)), v3(size, 5, size), Mat.Water)
end

-- Smooth rock behind the blocks of the cave (World/Cave), hollowed out.
local function cave()
	local x, z = 460, -384
	Kit.FillBall(v3(x - 34, -8, z - 26), 38, Mat.Rock)
	Kit.FillBall(v3(x + 30, -8, z - 22), 40, Mat.Rock)
	Kit.FillBall(v3(x, 0, z), 60, Mat.Rock)
	Kit.FillBall(v3(x, 6, z - 6), 42, Mat.Air)
	Kit.FillBall(v3(x + 40, 4, z), 16, Mat.Air)
	Kit.FillBlock(CFrame.new(x, 8, -338), v3(16, 16, 64), Mat.Air)
end

function Terrain.Build()
	colors()
	sea()
	pond()
	cave()
end

return Terrain
