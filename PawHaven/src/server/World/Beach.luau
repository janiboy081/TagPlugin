--!strict
-- Beach: promenade, umbrellas, showers, snack bar, jetty with boats, lighthouse to climb and a treasure island.
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material
local v3 = Vector3.new

local Beach = {}

local function palm(b: Kit.Kit, x: number, z: number, scale: number, rng: Random, y: number?)
	local base = y or 0
	local lean = rng:NextNumber(0, math.pi * 2)
	local dx, dz = math.cos(lean) * 2.4 * scale, math.sin(lean) * 2.4 * scale
	-- trunk of five blocks, each a little further out
	for i = 0, 4 do
		local t = (i / 4) ^ 1.5
		b:Box(x + dx * t, base - 1 + i * 3 * scale, z + dz * t, 2, 3 * scale + 0.2, 2, C.Wood:Lerp(C.DarkWood, i % 2 * 0.35), Mat.Wood)
	end
	local tx, ty, tz = x + dx, base + 14 * scale, z + dz
	b:Box(tx, ty, tz, 3, 1, 3, C.LeafDark, Mat.Grass, { Ghost = true })
	for i = 0, 3 do
		local k = b:At(tx, ty, tz, i * 90)
		local color = if i % 2 == 0 then C.Leaf else C.LeafDark
		k:Box(0, 0, 3.5, 2, 1, 4, color, Mat.Grass, { Ghost = true, Shadow = true })
		k:Box(0, -1, 6, 2, 1, 3, color, Mat.Grass, { Ghost = true })
		k:Box(0, -2, 7.5, 2, 1, 2, color, Mat.Grass, { Ghost = true })
		k:Box(3, -0.6, 3, 2, 1, 2, color, Mat.Grass, { Ghost = true })
	end
	b:Box(tx + 1, ty - 1.2, tz + 0.6, 1.2, 1.2, 1.2, C.DarkWood, nil, { Ghost = true })
end

local function umbrella(b: Kit.Kit, x: number, z: number, color: Color3)
	b:Cyl(x, 0, z, 0.2, 8, C.White, nil, { Shadow = false })
	b:Cyl(x, 7.2, z, 5, 0.5, color, Mat.Fabric, { Ghost = true, Shadow = true })
	b:Cyl(x, 7.7, z, 3, 0.5, C.White, Mat.Fabric, { Ghost = true })
	b:Cyl(x, 8.2, z, 1.2, 0.5, color, Mat.Fabric, { Ghost = true })
	for _, side in { -1, 1 } do
		-- lounger looking at the sea
		b:Box(x + side * 3.6, 0, z + 1, 2.6, 1, 5, color:Lerp(C.White, 0.5), Mat.Fabric, { Shadow = false })
		b:Box(x + side * 3.6, 0.7, z - 2.2, 2.6, 0.5, 3, color:Lerp(C.White, 0.5), Mat.Fabric, { Rot = CFrame.Angles(math.rad(35), 0, 0), Shadow = false })
		b:At(x + side * 3.6, 0, z, 180):Seat(0, 1.1, 0, 2.4, 2.4)
	end
end

local function boat(b: Kit.Kit, x: number, z: number, yaw: number, color: Color3, sail: boolean)
	local s = b:Sub("Boat", CFrame.new(x, -2, z) * CFrame.Angles(0, math.rad(yaw), 0))
	s:Box(0, -0.8, 0, 5, 2.4, 11, color, Mat.Wood, { Ghost = true })
	s:Wedge(0, -0.8, -7, 5, 2.4, 3, color, Mat.Wood, { Ghost = true, Rot = CFrame.Angles(0, 0, math.pi) })
	s:Box(0, 1.4, 0, 4.2, 0.3, 10, C.LightWood, Mat.WoodPlanks, { Ghost = true })
	if sail then
		s:Cyl(0, 1, -1, 0.3, 15, C.White, Mat.Wood, { Ghost = true })
		s:Wedge(0, 4, 2.6, 0.2, 11, 6.4, C.White, Mat.Fabric, { Rot = CFrame.Angles(0, math.pi, 0), Ghost = true })
		s:Box(0, 3.6, 2.4, 0.4, 0.4, 7, C.Wood, Mat.Wood, { Ghost = true })
	end
	s:Animate("Bob", 0.18, nil, 0.5)
end

local function lighthouse(map: Kit.Kit)
	local l = map:Sub("Lighthouse", CFrame.new(270, 0, 470))
	l:Cyl(0, -2, 0, 16, 2.5, C.Rock, Mat.Slate, { Shadow = false })
	for i = 0, 5 do
		l:Cyl(0, 0.5 + i * 5.1, 0, 6.6 - i * 0.15, 5.1, if i % 2 == 0 then C.Red else C.White)
	end
	-- spiral stairs: 20 steps per turn, 1 stud each; the gallery leaves the last six steps open
	local STEPS, TURN = 30, 20
	for i = 1, STEPS do
		local a = i / TURN * math.pi * 2
		l:Box(math.cos(a) * 9.2, i - 0.1, math.sin(a) * 9.2, 5.6, 0.6, 3.6, C.White, Mat.Concrete, { Rot = CFrame.Angles(0, -a, 0), Shadow = false })
		if i % 2 == 0 then
			l:Box(math.cos(a) * 11.6, i + 0.4, math.sin(a) * 11.6, 0.3, 3, 0.3, C.Metal, nil, { Shadow = false })
		end
	end
	for j = 11, 24 do
		local a = j / TURN * math.pi * 2
		l:Box(math.cos(a) * 9.4, 31, math.sin(a) * 9.4, 7, 0.6, 4.2, C.Stone, Mat.Concrete, { Rot = CFrame.Angles(0, -a, 0), Shadow = false })
		l:Box(math.cos(a) * 12.6, 31.6, math.sin(a) * 12.6, 0.3, 3, 4.2, C.Red, nil, { Rot = CFrame.Angles(0, -a, 0), T = 0.15, Shadow = false })
	end
	l:Cyl(0, 31, 0, 4.6, 1.4, C.Metal, Mat.Metal)
	l:Cyl(0, 32.4, 0, 4, 6, C.Glass, Mat.Glass, { T = 0.5 })
	local bulb = l:Ball(0, 33.4, 0, 4, C.Glow, Mat.Neon, { Ghost = true, Name = "Bulb" })
	Kit.MakeLamp(bulb, 60, 3)
	l:Cyl(0, 38.4, 0, 5.4, 1, C.Red)
	l:Cyl(0, 39.4, 0, 3.4, 1.4, C.Red)
	l:Cyl(0, 40.8, 0, 0.3, 4, C.Metal, Mat.Metal, { Ghost = true })
	local beam = l:Sub("LighthouseBeam", CFrame.new(0, 35.4, 0))
	for _, side in { -1, 1 } do
		beam:Box(0, -1.2, side * 32, 2.4, 2.4, 56, C.Glow, Mat.Neon, { T = 0.88, Ghost = true, Name = "Beam" })
	end
	beam:Animate("Spin", 0.07)
	l:Sign("🔦 Leuchtturm", -9, 6.4, -13, 8, 2, 0, C.Red, C.White, true)
	l:Box(-9, 0.5, -13, 0.6, 6, 0.6, C.White)
end

local function island(map: Kit.Kit, rng: Random)
	local x, z = -190, 630
	map:Hill(x, z, 40, 5.6, 1, Color3.fromRGB(246, 220, 160), -6)
	local s = map:Sub("TreasureIsland", CFrame.new(x, 5.4, z))
	palm(s, -8, 4, 1, rng, -1)
	palm(s, -5, -6, 0.8, rng, -1)
	palm(s, 9, -3, 0.9, rng, -1)
	s:Box(4, -1, 9, 4, 2.4, 2.6, C.Wood, Mat.WoodPlanks)
	s:Box(4, 1.3, 10.4, 4.1, 0.6, 2.7, C.DarkWood, Mat.WoodPlanks, { Rot = CFrame.Angles(math.rad(-65), 0, 0), Ghost = true })
	s:Box(4, 1.1, 9, 3.4, 0.6, 2, C.Yellow, Mat.Metal, { Ghost = true })
	for i = 1, 5 do
		s:Ball(1 + i * 1.1, -0.4, 6.6 + i % 2, 0.8, Kit.Rainbow[i], Mat.Metal, { Ghost = true })
	end
	s:Cyl(-2, -1.4, 10, 0.25, 13, C.DarkWood, Mat.Wood)
	s:Box(0.6, 7.8, 10, 5, 3.4, 0.15, C.Dark, Mat.Fabric, { Ghost = true })
	s:Ball(0.6, 8.7, 9.8, 1.6, C.White, nil, { Ghost = true })
	s:Beam(v3(-3, 0.1, -3), v3(3, 0.1, 3), 1, 0.4, C.Red, nil, { Ghost = true })
	s:Beam(v3(3, 0.1, -3), v3(-3, 0.1, 3), 1, 0.4, C.Red, nil, { Ghost = true })
	s:PetSpot("crab", 8, -1, 6, 2, 4)
end

function Beach.Build(map: Kit.Kit)
	local b = map:Sub("Beach")
	local rng = Random.new(101)

	-- promenade with an entrance arch at the end of the Strandstraße
	for i = 0, 11 do
		b:Box(-275 + i * 50, -1, 411, 50, 1.5, 17, if i % 2 == 0 then C.LightWood else C.Wood:Lerp(C.LightWood, 0.6), Mat.WoodPlanks, { Name = "Promenade", Shadow = false })
	end
	b:Box(0, -1, 402, 14, 1.42, 3, C.Walk, Mat.Concrete, { Shadow = false })
	for _, x in { -8, 8 } do
		b:Box(x, 0.5, 404, 1.6, 12, 1.6, C.Teal)
	end
	b:Box(0, 12, 404, 18, 1, 1.8, C.Teal)
	b:Sign("🏖️ Strand", 0, 9.4, 403.6, 13, 2.8, 0, C.Coral, C.White, true)
	for i = -5, 5 do
		if i ~= 0 then
			b:Bench(i * 48 + 12, 406.4, 180, 0.5)
			b:StreetLamp(i * 48 - 8, 418, 0.5)
		end
	end

	for i = 1, 8 do
		local x = -210 + i * 34
		if math.abs(x + 60) > 12 and math.abs(x - 66) > 14 then -- jetty and snack bar
			umbrella(b, x, 446 + i % 2 * 18, Kit.Rainbow[(i - 1) % 6 + 1])
		end
	end
	umbrella(b, 186, 452, C.Yellow)
	for _, at in { { -282, 430 }, { -262, 462 }, { -236, 426 }, { -130, 428 }, { -24, 426 }, { 24, 426 }, { 110, 428 }, { 176, 430 }, { 236, 426 }, { 214, 470 } } do
		palm(b, at[1], at[2], rng:NextNumber(0.95, 1.25), rng)
	end

	-- public showers
	local w = b:Sub("BeachShowers", CFrame.new(-84, 0, 430))
	w:Box(0, -1, 0, 18, 1.3, 9, C.White, Mat.Marble, { Shadow = false })
	w:Box(0, 0.3, -3.6, 18, 8.6, 0.8, C.Teal)
	w:Sign("🚿 Duschen", 0, 9, -3.6, 12, 2, 180, C.Teal, C.White, true)
	for i, x in { -5.4, 0, 5.4 } do
		w:Cyl(x, 0.3, -2.6, 0.3, 8, C.Metal, Mat.Metal, { Shadow = false, Ghost = true })
		w:Box(x, 7.8, -1.4, 0.4, 0.4, 2.8, C.Metal, Mat.Metal, { Ghost = true })
		w:Cyl(x, 7.4, -0.2, 0.9, 0.4, C.Metal, Mat.Metal, { Ghost = true })
		w:Fx("Shower", x, 7.2, -0.2)
		if i ~= 2 then
			w:Interact("Need", "shower", x, 3.6, -0.2, { Prompt = "Duschen", Object = "Stranddusche", Range = 8 })
		end
	end

	-- snack bar, open to the sea
	local s = b:Sub("SnackBar", CFrame.new(66, 0, 432) * CFrame.Angles(0, math.pi, 0))
	s:Box(0, -1, 0, 18, 1.4, 12, C.LightWood, Mat.WoodPlanks, { Shadow = false })
	s:Box(0, 0.4, 4.6, 16, 9, 0.8, C.Orange, Mat.WoodPlanks)
	for _, x in { -7.8, 7.8 } do
		s:Box(x, 0.4, 1, 0.8, 9, 7, C.Orange, Mat.WoodPlanks)
	end
	s:Box(0, 0.4, -2.6, 14.6, 3, 1.8, C.Coral)
	s:Box(0, 3.4, -2.8, 15.6, 0.4, 2.6, C.LightWood, Mat.Wood)
	for i = 0, 2 do
		s:Box(0, 9.4 + i * 1.2, 0.6, 20 - i * 4, 1.2, 13 - i * 3.6, C.Sand:Lerp(C.Wood, i * 0.2), Mat.Fabric)
	end
	s:Sign("🍦 Eis & Snacks", 0, 7, -3.4, 13, 2.2, 0, C.Coral)
	s:Npc("beach", 0, 0.4, 0.4, 0)
	s:Interact("Need", "hungry", -3.6, 4.4, -3.6, { Prompt = "Eis essen", Object = "Strandbar", Range = 9 })
	s:Interact("Need", "thirsty", 3.6, 4.4, -3.6, { Prompt = "Limo trinken", Object = "Strandbar", Range = 9 })
	for _, side in { -1, 1 } do
		s:Cyl(side * 5, 3.8, -2.8, 0.5, 1.4, Kit.Rainbow[3 + side], nil, { Ghost = true })
		s:Cyl(side * 12, 0, -8, 1.9, 2.6, C.Wood, Mat.Wood)
	end

	-- volleyball
	b:Box(-150, -1, 474, 34, 1.08, 18, C.Sand:Lerp(C.White, 0.35), Mat.Sand, { Shadow = false })
	b:Cyl(-150, 0, 464.4, 0.3, 8.4, C.Metal)
	b:Cyl(-150, 0, 483.6, 0.3, 8.4, C.Metal)
	b:Box(-150, 5, 474, 0.15, 3, 19, C.White, Mat.Fabric, { T = 0.45, Shadow = false })
	b:Ball(-141, 0.1, 472, 2, C.Yellow, nil, { Ghost = true })
	b:Interact("Need", "play", -141, 2.4, 472, { Prompt = "Beachball spielen", Object = "Strandball" })

	-- lifeguard tower with stairs in the west
	local t = b:Sub("LifeguardTower", CFrame.new(128, 0, 478))
	for _, x in { -3.8, 3.8 } do
		for _, z in { -3.8, 3.8 } do
			t:Box(x, -1, z, 0.7, 16, 0.7, C.White, Mat.Wood)
		end
	end
	t:Box(0, 6.6, 0, 8.4, 0.6, 8.4, C.LightWood, Mat.WoodPlanks)
	t:Box(0, 15, 0, 9.6, 0.8, 9.6, C.Red)
	t:Box(0, 7.2, -4, 7, 3, 0.4, C.Red)
	for i = 1, 6 do
		t:Box(-4.2 - (6 - i) * 1.3 - 0.65, 0, 0, 1.3, i * 1.1, 4, C.LightWood, Mat.Wood, { Shadow = false })
	end

	-- jetty
	local j = b:Sub("Jetty", CFrame.new(-60, 0, 0))
	for i = 0, 11 do
		j:Box(0, 0.4, 483 + i * 10, 10, 0.6, 10, if i % 2 == 0 then C.Wood else C.LightWood, Mat.WoodPlanks, { Name = "Deck", Shadow = false })
		if i >= 2 then
			for _, x in { -4.8, 4.8 } do
				j:Cyl(x, -16, 483 + i * 10, 0.6, 19, C.DarkWood, Mat.Wood)
			end
		end
	end
	j:Box(0, 0.4, 605, 24, 0.6, 14, C.Wood, Mat.WoodPlanks, { Name = "Deck", Shadow = false })
	j:Bench(-6, 608, 180, 1)
	j:Bench(6, 608, 180, 1)
	j:StreetLamp(0, 610, 1)
	boat(b, -78, 586, 0, C.Red, true)
	boat(b, -40, 574, 8, C.Sky, false)
	boat(b, 90, 610, 120, C.Yellow, true)
	boat(b, 10, 648, 60, C.Purple, true)
	for i, x in { -240, -120, 40, 160, 260 } do
		local buoy = b:Sub("Buoy", CFrame.new(x, -2, 560 + i % 2 * 12))
		buoy:Ball(0, -1.2, 0, 3, C.Coral, nil, { Ghost = true })
		buoy:Cyl(0, 1.4, 0, 0.3, 2, C.White, nil, { Ghost = true })
		buoy:Animate("Bob", 0.25 + i * 0.02, nil, 0.7)
	end

	-- sand castles, surfboards, starfish
	for _, at in { { -20, 478 }, { 98, 462 } } do
		for i = 0, 3 do
			b:Cyl(at[1] + (i % 2) * 5, 0, at[2] + math.floor(i / 2) * 5, 1.2, 3, C.Sand:Lerp(C.Dirt, 0.25), Mat.Sand)
		end
		b:Box(at[1] + 2.5, 0, at[2] + 2.5, 5, 1.8, 5, C.Sand:Lerp(C.Dirt, 0.25), Mat.Sand)
		b:Cyl(at[1] + 2.5, 1.8, at[2] + 2.5, 0.1, 3, C.DarkWood, nil, { Ghost = true })
		b:Box(at[1] + 3.3, 3.8, at[2] + 2.5, 1.6, 1, 0.1, C.Red, Mat.Fabric, { Ghost = true })
	end
	for i = 1, 5 do
		b:Box(190 + i * 4, -1, 424, 2.4, 9, 0.4, Kit.Rainbow[i], nil, { Rot = CFrame.Angles(math.rad(-10), 0, 0) })
	end
	for i = 1, 14 do
		b:Cyl(rng:NextNumber(-270, 240), 0, rng:NextNumber(484, 498), rng:NextNumber(0.4, 0.8), 0.25, Kit.Rainbow[i % 6 + 1], nil, { Ghost = true })
	end
	b:PetSpot("crab", 160, 0, 488, 8, 4)
	b:PetSpot("turtle", -110, 0, 490, 6, 5)
	lighthouse(b)
	island(b, rng)
end

return Beach
