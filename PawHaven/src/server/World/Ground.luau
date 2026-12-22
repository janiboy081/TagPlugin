--!strict
-- Terrain: meadow, hills around the town, sea, beach slope and the invisible border walls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)

local Mat = Enum.Material
local HALF = WorldLayout.MapSize / 2
local THICKNESS = 24
local TILE = 200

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
		-- slope: falls 22 studs on 90 studs, its upper edge meets the beach at ShoreZ
		local from, to = Vector3.new(x + TILE / 2, 0, shore), Vector3.new(x + TILE / 2, -22, shore + 90)
		local cf = CFrame.lookAt((from + to) / 2, to)
		Kit.FillBlock(cf * CFrame.new(0, -8, 0), Vector3.new(TILE, 16, (to - from).Magnitude + 8), Mat.Sand)

		-- meadow up to the promenade, sand behind it
		local meadowEnd = 403
		for gz = -HALF, meadowEnd - 1, TILE do
			local d = math.min(TILE, meadowEnd - gz)
			Kit.FillBlock(CFrame.new(x + TILE / 2, -THICKNESS / 2, gz + d / 2), Vector3.new(TILE, THICKNESS, d), Mat.Grass)
		end
		Kit.FillBlock(
			CFrame.new(x + TILE / 2, -THICKNESS / 2, (meadowEnd + shore) / 2),
			Vector3.new(TILE, THICKNESS, shore - meadowEnd),
			Mat.Sand
		)
	end

	for i, hill in HILLS do
		local x, z, radius, height = hill[1], hill[2], hill[3], hill[4]
		Kit.FillBall(Vector3.new(x, height - radius, z), radius, if i % 3 == 0 then Mat.LeafyGrass else Mat.Grass)
	end
	-- rocky ends of the beach
	for _, side in { -1, 1 } do
		for i, rock in { { 390, 470, 40, 22 }, { 440, 510, 50, 30 }, { 520, 480, 60, 34 }, { 600, 500, 70, 44 }, { 670, 560, 70, 46 } } do
			Kit.FillBall(Vector3.new(rock[1] * side, rock[4] - rock[3], rock[2] + (i % 2) * 8), rock[3], Mat.Rock)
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
