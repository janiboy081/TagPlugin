--!strict
-- Studded meadow, beach and hills around the town, the sea (terrain water) and the invisible border walls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)

local Mat = Enum.Material
local HALF = WorldLayout.MapSize / 2
local THICKNESS = 24
local TILE = 200
local MEADOW, LEAFY = Color3.fromRGB(116, 188, 92), Color3.fromRGB(92, 166, 84)
local SAND, ROCK = Color3.fromRGB(246, 220, 160), Color3.fromRGB(140, 134, 152)

local Ground = {}

-- Foothills just inside the border and higher peaks behind them. x, z, radius of the ball, height above ground.
local HILLS = {
	-- north
	{ -640, -560, 150, 70 }, { -480, -590, 150, 60 }, { -310, -600, 170, 76 }, { -140, -590, 150, 58 },
	{ 30, -600, 160, 72 }, { 200, -590, 150, 62 }, { 360, -610, 170, 80 }, { 540, -590, 150, 66 },
	{ -230, -490, 60, 18 }, { 130, -500, 60, 16 }, { 280, -470, 70, 22 },
	-- west
	{ -680, -420, 150, 66 }, { -680, -250, 140, 60 }, { -690, -90, 150, 72 }, { -680, 80, 140, 58 },
	{ -680, 240, 150, 68 }, { -660, 400, 140, 50 },
	-- east
	{ 690, -430, 150, 70 }, { 680, -260, 140, 58 }, { 690, -100, 150, 68 }, { 680, 60, 140, 56 },
	{ 680, 220, 150, 70 }, { 660, 390, 140, 48 },
	-- meadows beside the residential area
	{ -520, 330, 100, 26 }, { 490, 160, 80, 20 }, { 540, 310, 110, 30 }, { -400, 420, 60, 14 }, { 420, 400, 60, 13 },
} :: { { number } }

function Ground.Build(map: Kit.Kit)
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

	-- The sea first: solid ground filled later wins over the water.
	local shore = WorldLayout.ShoreZ
	local seaBed = -26
	for x = -HALF, HALF - TILE, TILE do
		local z = shore - 20
		while z < HALF do
			local d = math.min(TILE, HALF - z)
			Kit.FillBlock(
				CFrame.new(x + TILE / 2, (WorldLayout.SeaLevel + seaBed) / 2, z + d / 2),
				Vector3.new(TILE, WorldLayout.SeaLevel - seaBed, d),
				Mat.Water
			)
			Kit.FillBlock(CFrame.new(x + TILE / 2, seaBed - 6, z + d / 2), Vector3.new(TILE, 12, d), Mat.Sand)
			z += d
		end
	end

	-- Land is made of studded blocks. The meadow leaves a square hole for the pond of the park.
	local land = map:Sub("Land");
	-- always loaded: hills on the horizon and solid ground everywhere, however far the rest is streamed
	(land.Parent :: Model).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local meadowEnd = 403
	local pond = WorldLayout.Pond
	local p, r = pond.Center, pond.Hole / 2
	local function block(x0: number, z0: number, x1: number, z1: number, color: Color3)
		land:Box((x0 + x1) / 2, -THICKNESS, (z0 + z1) / 2, x1 - x0, THICKNESS, z1 - z0, color, Mat.Grass, { Name = "Ground", Shadow = false })
	end
	block(-HALF, -HALF, HALF, p.Z - r, MEADOW)
	block(-HALF, p.Z + r, HALF, meadowEnd, MEADOW)
	block(-HALF, p.Z - r, p.X - r, p.Z + r, MEADOW)
	block(p.X + r, p.Z - r, HALF, p.Z + r, MEADOW)
	block(-HALF, meadowEnd, HALF, shore, SAND)
	-- beach slope: falls 22 studs on 90 studs, its upper edge meets the beach at ShoreZ
	local from, to = Vector3.new(0, 0, shore), Vector3.new(0, -22, shore + 90)
	local down = CFrame.lookAt((from + to) / 2, to)
	land:Box(0, down.Y - 1, down.Z, HALF * 2, 2, (to - from).Magnitude, SAND, Mat.Sand, {
		Name = "Slope", Shadow = false, Rot = CFrame.new(0, 0, 0) * down.Rotation * CFrame.new(0, -1, 0),
	})

	for i, hill in HILLS do
		local walkable = hill[4] <= 30
		land:Hill(hill[1], hill[2], hill[3], hill[4], if walkable then 2 else 6, if i % 3 == 0 then LEAFY else MEADOW)
	end
	-- rocky ends of the beach
	for _, side in { -1, 1 } do
		for i, rock in { { 390, 470, 40, 22 }, { 440, 510, 50, 30 }, { 520, 480, 60, 34 }, { 600, 500, 70, 44 }, { 670, 560, 70, 46 } } do
			land:Hill(rock[1] * side, rock[2] + (i % 2) * 8, rock[3], rock[4], 5, ROCK, -10)
		end
	end

	local border = map:Sub("Border")
	for _, wall in {
		{ 0, -HALF + 8, HALF * 2, 4 },
		{ 0, HALF - 12, HALF * 2, 4 },
		{ -HALF + 8, 0, 4, HALF * 2 },
		{ HALF - 8, 0, 4, HALF * 2 },
	} do
		border:Box(wall[1], -40, wall[2], wall[3], 340, wall[4], Kit.C.White, nil, { Name = "Barrier", T = 1, Shadow = false })
	end
end

return Ground
