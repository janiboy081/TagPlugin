--!strict
-- The island of the players' houses (ground, greenery between the lots, portal to the town) and the colourful row houses
-- of the old town. The lots themselves stay completely empty: HousingService builds there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local Portal = require(script.Parent.Portal)
local C, Mat = Kit.C, Enum.Material
local Z = WorldLayout.HomeCenter.Z
local MEADOW, LEAFY = Color3.fromRGB(116, 188, 92), Color3.fromRGB(92, 166, 84)

local Residential = {}

-- Facade house, front = local -Z.
local function townHouse(map: Kit.Kit, x: number, z: number, yaw: number, width: number, floors: number, color: Color3, rng: Random)
	local h = map:Sub("TownHouse", CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0))
	local depth, height = 20, floors * 10
	local roof = ({ C.Red, C.Teal, C.DarkWood, C.Purple })[rng:NextInteger(1, 4)]
	h:Box(0, -1, 0, width, height + 1, depth, color)
	h:Box(0, 0, 0, width + 0.6, 1.4, depth + 0.6, C.Stone, Mat.Brick, { Shadow = false })
	h:Box(0, height, 0, width + 1.4, 0.8, depth + 1.4, C.White)
	h:Wedge(0, height + 0.8, -depth / 4, width + 1, 7, depth / 2 + 0.6, roof, Mat.Slate)
	h:Wedge(0, height + 0.8, depth / 4, width + 1, 7, depth / 2 + 0.6, roof, Mat.Slate, { Rot = CFrame.Angles(0, math.pi, 0) })
	h:Box(width / 2 - 4, height + 3, 3, 2.4, 7, 2.4, C.Coral:Lerp(C.Dark, 0.2), Mat.Brick)
	h:Box(0, 0, -depth / 2 - 0.1, 4.6, 7.6, 0.4, C.White, nil, { Ghost = true })
	h:Box(0, 0, -depth / 2 - 0.25, 3.8, 7, 0.4, roof, Mat.Wood, { Ghost = true })
	h:Ball(1.2, 3.3, -depth / 2 - 0.6, 0.5, C.Yellow, nil, { Ghost = true })
	h:Box(0, 0, -depth / 2 - 1.6, 5.6, 0.6, 2.8, C.Stone, Mat.Concrete, { Shadow = false })
	for level = 0, floors - 1 do
		for _, side in { -1, 1 } do
			local wx, wy = side * width * 0.31, level * 10 + 3.4
			h:Box(wx, wy, -depth / 2 - 0.1, 4.6, 4.8, 0.4, C.White, nil, { Ghost = true })
			h:Box(wx, wy + 0.4, -depth / 2 - 0.25, 3.8, 4, 0.4, C.Glass, Mat.SmoothPlastic, { Ghost = true, Name = "Window", Tag = "NightWindow" })
			h:Box(wx, wy - 0.9, -depth / 2 - 0.6, 4.6, 0.9, 1.2, C.Wood, Mat.Wood, { Ghost = true })
			h:Box(wx, wy, -depth / 2 - 0.6, 4, 0.7, 0.8, Kit.Rainbow[rng:NextInteger(1, 6)], Mat.Grass, { Ghost = true })
		end
	end
end

-- Meadow with a ring of hills; nobody can see or walk beyond them.
local function island(map: Kit.Kit)
	local g = map:Sub("HomeLand", CFrame.new(0, 0, Z));
	-- always loaded, so nobody falls through after a teleport
	(g.Parent :: Model).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	g:Box(0, -24, 0, 1160, 24, 780, MEADOW, Mat.Grass, { Name = "Ground", Shadow = false })
	local count = 0
	local function hill(x: number, z: number)
		count += 1
		g:Hill(x, z, 150, 52 + count * 7 % 24, 10, if count % 3 == 0 then LEAFY else MEADOW)
	end
	for x = -480, 480, 160 do
		hill(x, -312)
		hill(x + 20, 312)
	end
	for z = -160, 160, 160 do
		hill(-535, z)
		hill(535, z)
	end
	for _, wall in { { 0, -330, 1160, 4 }, { 0, 330, 1160, 4 }, { -555, 0, 4, 780 }, { 555, 0, 4, 780 } } do
		g:Box(wall[1], -40, wall[2], wall[3], 340, wall[4], C.White, nil, { Name = "Barrier", T = 1, Shadow = false })
	end
end

-- Square with the spawn and the portal to the town.
local function portalSquare(r: Kit.Kit, rng: Random)
	local p = r:Sub("PortalSquare")
	local gate, spawnAt = WorldLayout.Portals[2].Position, WorldLayout.HomeSpawn.Position
	p:Box(0, -1, Z - 122, 74, 1.25, 60, C.Sand, Mat.Cobblestone, { Name = "Square", Shadow = false })
	Portal.Build(p, gate, 0.25, "🏙️ Zur Stadt", C.Lilac)
	for _, side in { -1, 1 } do
		p:FlowerBed(side * 18, gate.Z, 6, 4, rng)
		p:FlowerBed(side * 33, gate.Z + 18, 4, 14, rng)
		p:Bench(side * 26, gate.Z + 12, side * 90)
		p:StreetLamp(side * 31, gate.Z + 30, 0.25)
		p:Tree(side * 32, gate.Z - 4, 1.2, rng, Kit.Tints.Cherry)
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HomeSpawn"
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Anchored = true
	spawn.Size = Vector3.new(14, 0.4, 14)
	spawn.CFrame = CFrame.new(spawnAt.X, 0.25, spawnAt.Z)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = C.Mint
	spawn.Material = Mat.SmoothPlastic
	spawn.CastShadow = false
	spawn.Parent = p.Parent
end

function Residential.Build(map: Kit.Kit)
	island(map)
	local r = map:Sub("Residential")
	local rng = Random.new(121)
	portalSquare(r, rng)
	-- trees and flowers on the meadows in front of and behind the houses
	for i = 1, 46 do
		local x, side = rng:NextNumber(-390, 390), if i % 2 == 0 then 1 else -1
		local z = Z + side * rng:NextNumber(112, 165)
		if side == 1 or math.abs(x) > 50 then
			if i % 5 == 0 then
				r:Bush(x, z, rng:NextNumber(2.4, 4), nil, nil, if i % 2 == 0 then C.Pink else C.Purple)
			elseif i % 3 == 0 then
				r:Pine(x, z, rng:NextNumber(1, 1.6), rng)
			else
				r:Tree(x, z, rng:NextNumber(0.9, 1.4), rng, if i % 7 == 0 then Kit.Tints.Lilac elseif i % 4 == 0 then Kit.Tints.Autumn else nil)
			end
			r:Flower(x + 6, z, rng:NextNumber(1.4, 2.2), i)
		end
	end
	-- narrow gardens in the gaps between the lots; the northern gap in the middle belongs to the street
	for _, x in { -264, -176, -88, 0, 88, 176, 264 } do
		for _, side in if x == 0 then { 1 } else { -1, 1 } do
			local z = Z + side * 52
			r:Hedge(x - 9.4, z, 2.2, 60)
			r:Hedge(x + 9.4, z, 2.2, 60)
			r:Path({ Vector2.new(x, Z + side * 21), Vector2.new(x, Z + side * 88) }, 4, C.Sand, Mat.Sand, 0.16)
			for _, at in { -20, 0, 20 } do
				r:FlowerBed(x - 5.6, z + at, 3, 9, rng)
			end
			r:Tree(x + 5, z - 14, 0.75, rng, if side == 1 then Kit.Tints.Cherry else nil)
			r:Tree(x + 5, z + 12, 0.75, rng)
			r:Bench(x + 5.4, z - 1, 90)
		end
	end
	-- hedges and trees behind both rows
	for i = 0, 7 do
		local x = -308 + i * 88
		for _, side in { -1, 1 } do
			local z = Z + side * 90
			r:Hedge(x, z, 60, 2.4, 4.5)
			r:Tree(x - 20, z + side * 9, 1, rng)
			r:Tree(x + 18, z + side * 10, 1.1, rng, if i % 3 == 0 then Kit.Tints.Autumn else nil)
		end
	end
	for _, x in { -344, 344 } do
		for _, side in { -1, 1 } do
			r:Hedge(x, Z + side * 52, 2.4, 62, 4.5)
		end
	end

	-- old town between the shops and the Waldstraße, facing west
	local colors = { C.Pink, C.Sky, C.Yellow, C.Mint, C.Coral, C.Lilac }
	local town = map:Sub("OldTown")
	for i = 1, 6 do
		townHouse(town, -236, -83 + i * 26 - 13, 90, 24, 2 + i % 2, colors[i], rng)
	end
	for i = 1, 3 do
		townHouse(town, -236, -138 - i * 26, 90, 22, 2 + (i + 1) % 2, colors[i + 3], rng)
	end
	-- a small row next to the dealership
	for i = 1, 3 do
		townHouse(town, 233 + i * 27, 78, 180, 24, 2 + i % 2, colors[i], rng)
	end
	-- courtyard garden behind the shops
	for i = 1, 6 do
		town:Tree(-207, -88 + i * 26, 0.9, rng, if i % 3 == 0 then Kit.Tints.Cherry else nil)
		town:FlowerBed(-196, -76 + i * 26, 3.4, 8, rng)
	end
end

return Residential
