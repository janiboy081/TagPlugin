--!strict
-- Park: pond with an arched bridge, pavilion, loop path, flower beds and a grotto behind the waterfall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material
local v2, v3 = Vector2.new, Vector3.new

local Park = {}
local POND = v3(38, 0, -8) -- relative to the park

local function bridge(p: Kit.Kit)
	local b = p:Sub("Bridge", CFrame.new(POND))
	local half, segments, rise = 31, 10, 6
	local function at(i: number): Vector3
		local t = i / segments * 2 - 1
		return v3(t * half, 0.2 + rise * (1 - t * t), 0)
	end
	for i = 0, segments - 1 do
		local a, c = at(i), at(i + 1)
		b:Beam(a - v3(0, 0.3, 0), c - v3(0, 0.3, 0), 8, 0.6, if i % 2 == 0 then C.Wood else C.LightWood, Mat.WoodPlanks)
		for _, side in { -3.8, 3.8 } do
			local up = v3(0, 3, side)
			b:Beam(a + up, c + up, 0.5, 0.6, C.DarkWood, Mat.Wood, { Shadow = false })
			b:Beam(a + v3(0, 0, side), a + up, 0.6, 0.6, C.DarkWood, Mat.Wood, { Shadow = false })
		end
	end
	for _, side in { -1, 1 } do
		for _, z in { -3.8, 3.8 } do
			b:Box(side * half, 0, z, 1.4, 4, 1.4, C.Rock)
			b:Box(side * half, 4, z, 1.9, 0.6, 1.9, C.Stone, nil, { Ghost = true })
		end
	end
end

local function pavilion(p: Kit.Kit)
	local s = p:Sub("Pavilion", CFrame.new(-46, 0, -8))
	s:Cyl(0, 0, 0, 12, 0.8, C.White, Mat.Marble)
	s:Cyl(0, 0, 0, 13.6, 0.4, C.Stone, Mat.Marble, { Shadow = false })
	for i = 1, 8 do
		local a = (i + 0.5) / 8 * math.pi * 2
		s:Cyl(math.cos(a) * 10.6, 0.8, math.sin(a) * 10.6, 0.55, 10, C.White, Mat.Marble)
	end
	for i, r in { 13, 9.4, 5.6, 2 } do
		s:Cyl(0, 10.8 + (i - 1) * 1.6, 0, r, 1.6, if i % 2 == 1 then C.Teal else C.White)
	end
	s:Ball(0, 17, 0, 2, C.Yellow, Mat.Metal, { Ghost = true })
	s:Cyl(0, 0.8, 0, 2.6, 2.4, C.LightWood, Mat.Wood)
	s:Bench(0, -6, 180, 0.8)
	s:Bench(0, 6, 0, 0.8)
	local lamp = s:Ball(0, 9, 0, 1.8, C.Glow, nil, { Ghost = true })
	Kit.MakeLamp(lamp, 30, 1.2)
end

-- Rock wall with a waterfall; the sheet of water has no collision and hides a small cave.
local function grotto(p: Kit.Kit)
	local g = p:Sub("Grotto", CFrame.new(-86, 0, -62))
	local rng = Random.new(83)
	local function rock(x: number, y: number, z: number, w: number, h: number, d: number)
		g:Box(x, y, z, w, h, d, C.Rock:Lerp(C.Dark, rng:NextNumber(0, 0.2)), Mat.Slate, {
			Rot = CFrame.Angles(math.rad(rng:NextNumber(-5, 5)), math.rad(rng:NextNumber(-9, 9)), math.rad(rng:NextNumber(-5, 5))),
		})
	end
	g:Box(0, -1, -10, 16, 1.2, 18, C.DarkStone, Mat.Slate, { Shadow = false })
	for _, side in { -1, 1 } do
		rock(side * 10, -1, -3, 9, 15, 9)
		rock(side * 11, -1, -11, 8, 16, 11)
		rock(side * 17, -1, -4, 9, 9, 9)
		rock(side * 18, -1, -13, 10, 11, 10)
	end
	rock(23, -1, -8, 8, 5, 8)
	rock(0, -1, -21, 24, 17, 7)
	rock(0, 10, -6, 20, 6, 13)
	rock(2, 14, -14, 18, 6, 14)
	rock(-5, 18, -16, 9, 5, 8)
	g:Box(0, 0.2, 1.2, 11.4, 14, 0.7, C.Water, Mat.Glass, { T = 0.3, Ghost = true, Name = "Waterfall", Shadow = false })
	g:Box(0, 14, -1.4, 11.4, 2.4, 6, C.Water, Mat.Glass, { T = 0.2, Ghost = true, Shadow = false })
	g:Fx("Waterfall", 0, 13.6, 1.6, v3(11, 0.5, 0.5))
	g:Fx("Splash", 0, 0.6, 2.2, v3(10, 0.5, 1))
	g:Cyl(0, -0.9, 8, 9, 1.15, C.Water, Mat.Glass, { T = 0.2, Shadow = false, Ghost = true })
	for i = 1, 9 do
		local a = i / 9 * math.pi * 1.1 - 0.15
		g:Ball(math.cos(a) * 9.4, -0.6, 8 + math.sin(a) * 9.4, 2, C.Stone, Mat.Slate, { Ghost = true })
	end
	for i, x in { -5, 5.4 } do
		local crystal = g:Box(x, 0, -14, 1.2, 3.4, 1.2, if i == 1 then C.Sky else C.Lilac, Mat.Neon, { Rot = CFrame.Angles(0.2, i, 0.25), Ghost = true })
		Kit.MakeLamp(crystal, 18, 1.4, true, crystal.Color)
	end
end

function Park.Build(map: Kit.Kit)
	local c = WorldLayout.Areas.park.Center
	local p = map:Sub("Park", CFrame.new(c))
	local rng = Random.new(51)

	-- pond
	local center = c + POND
	local hole = WorldLayout.Pond.Hole
	Kit.FillBlock(CFrame.new(center + v3(0, -3.5, 0)), v3(hole + 4, 5, hole + 4), Mat.Water)
	local w = map:Sub("Pond", CFrame.new(center))
	w:Box(0, -8, 0, hole, 2, hole, C.Sand, Mat.Sand, { Shadow = false })
	-- the bank: one row of blocks every 4 studs makes the hole round
	local meadow = Color3.fromRGB(116, 188, 92)
	for z = -hole / 2 + 2, hole / 2 - 2, 4 do
		local chord = math.round(math.sqrt(math.max(0, WorldLayout.Pond.Radius ^ 2 - z * z)) / 2) * 2
		if chord == 0 then
			w:Box(0, -8, z, hole, 8, 4, meadow, Mat.Grass, { Name = "Bank", Shadow = false })
		else
			local width = hole / 2 - chord
			for _, side in { -1, 1 } do
				w:Box(side * (chord + width / 2), -8, z, width, 8, 4, meadow, Mat.Grass, { Name = "Bank", Shadow = false })
			end
		end
	end
	bridge(p)
	pavilion(p)
	grotto(p)

	local stone = C.Stone:Lerp(C.Rock, 0.25)
	p:Path({
		v2(0, 72), v2(0, 42), v2(-24, 32), v2(-62, 32), v2(-92, 4), v2(-74, -38), v2(-22, -48), v2(30, -50), v2(80, -40), v2(94, 0),
		v2(72, 34), v2(24, 34), v2(0, 42), v2(-8, 14), v2(-10, -8),
	}, 7, stone, Mat.Cobblestone, 0.18)
	p:Path({ v2(-33, -8), v2(6, -8) }, 7, stone, Mat.Cobblestone, 0.2)
	p:Path({ v2(70, -8), v2(94, 0) }, 7, stone, Mat.Cobblestone, 0.2)
	p:Path({ v2(-74, -38), v2(-84, -48) }, 6, stone, Mat.Cobblestone, 0.2)

	-- entrance arch covered in roses
	for _, x in { -7, 7 } do
		p:Box(x, 0, 67, 1.6, 11, 1.6, C.Stone)
		p:Box(x, 0, 67, 2.6, 1.6, 2.6, C.Rock)
		p:Bush(x, 67, 3.2, nil, 9, C.Pink)
		p:Bush(x * 0.6, 67, 2.8, nil, 12, C.Purple)
	end
	p:Box(0, 11, 67, 16, 1.2, 1.8, C.Rock)
	p:Sign("🌳 Stadtpark", 0, 12.2, 67, 12, 2.4, 180, C.LeafDark, C.White, true)
	for _, side in { -1, 1 } do
		p:Hedge(side * 56, 66, 94, 3)
		p:Hedge(side * 107, 4, 3, 122)
		p:FlowerBed(side * 11, 56, 6, 4, rng)
	end

	for _, at in { { -40, 25, 0 }, { -76, -14, -120 }, { -48, -36, 180 }, { 20, 26, 0 }, { 60, 42, 180 }, { 50, -41, 0 }, { 78, 14, 60 } } do
		p:Bench(at[1], at[2], at[3])
	end
	for _, at in { { -24, 14, 10, 6 }, { -60, 16, 12, 5 }, { -28, -28, 12, 5 }, { -60, -58, 6, 6 }, { 92, 32, 6, 6 }, { 6, -36, 10, 5 }, { 60, 50, 12, 4 }, { -30, 46, 12, 4 } } do
		p:FlowerBed(at[1], at[2], at[3], at[4], rng)
	end
	for _, at in { { -4, 50 }, { -56, 38 }, { -97, -8 }, { -44, -51 }, { 14, -44 }, { 88, -36 }, { 90, 22 }, { 40, 40 }, { -4, -14 } } do
		p:StreetLamp(at[1], at[2])
	end
	for _, at in {
		{ -98, 52 }, { -80, 48 }, { -50, 52 }, { -16, 58 }, { 24, 56 }, { 44, 56 }, { 82, 54 }, { 98, 42 }, { 100, 20 }, { 100, -24 }, { 96, -58 },
		{ 74, -56 }, { 52, -60 }, { 24, -62 }, { 0, -60 }, { -24, -62 }, { -48, -62 }, { -100, 24 }, { -100, -30 }, { -68, 14 }, { -66, -20 },
		{ -20, -34 }, { 6, 20 }, { 74, -26 }, { 68, 14 },
	} do
		p:Tree(at[1], at[2], rng:NextNumber(0.95, 1.45), rng, if rng:NextInteger(1, 4) == 1 then Kit.Tints.Cherry elseif rng:NextInteger(1, 6) == 1 then Kit.Tints.Autumn else nil)
	end
	-- water lilies and reeds
	for i = 1, 9 do
		local a = i * 2.4
		local r = 9 + (i % 4) * 4
		local x, z = POND.X + math.cos(a) * r, POND.Z + math.sin(a) * r
		if math.abs(z - POND.Z) > 6 then
			p:Cyl(x, -1.05, z, 1.4, 0.2, C.LeafDark, nil, { Ghost = true })
			if i % 2 == 0 then
				p:Ball(x, -1, z, 0.9, C.Pink, nil, { Ghost = true })
			end
		end
	end
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2 + 0.2
		if math.abs(math.sin(a)) > 0.4 then
			p:Cyl(POND.X + math.cos(a) * 26.5, 0, POND.Z + math.sin(a) * 26.5, 0.2, rng:NextNumber(3, 5), C.LeafLight, nil, { Ghost = true })
		end
	end
	p:PetSpot("duckling", POND.X - 8, -1.4, POND.Z + 13, 5, 3)
	p:PetSpot("duckling", POND.X - 3, -1.4, POND.Z + 15, 5, 2)
	p:PetSpot("goose", POND.X + 8, -1.4, POND.Z - 13, 6, 5)
	p:PetSpot("squirrel", -80, 0, 40, 5, 4)
	-- picnic
	p:Box(-14, 0, -24, 9, 0.14, 7, C.Coral, Mat.Fabric, { Ghost = true })
	p:Box(-12, 0.1, -25, 2, 1.6, 1.4, C.Wood, Mat.Wood, { Ghost = true })
	p:Ball(-15, 0.1, -23, 0.9, C.Red, nil, { Ghost = true })
	p:Interact("Need", "hungry", -13, 1.8, -23.4, { Prompt = "Picknicken", Object = "Picknickdecke" })
	for _, at in { v3(-60, 3, 20), v3(10, 3, 50), v3(60, 3, 46), v3(-40, 3, -40) } do
		p:Fx("Butterflies", at.X, at.Y, at.Z, v3(14, 4, 10))
	end
	p:Fx("Fireflies", POND.X, 2, POND.Z, v3(40, 5, 40))
end

return Park
