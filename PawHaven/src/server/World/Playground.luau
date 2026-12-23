--!strict
-- Playground (slides, swings, dome, trampolines, sand pit) and the sports field.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material
local v3 = Vector3.new

local Playground = {}
local Y = 0.25

-- Tower with stairs at the back (+Z) and a slide at the front (-Z).
local function slideTower(map: Kit.Kit, x: number, z: number, yaw: number, height: number, main: Color3, slide: Color3)
	local s = map:Sub("SlideTower", CFrame.new(x, Y, z) * CFrame.Angles(0, math.rad(yaw), 0))
	for _, px in { -3.6, 3.6 } do
		for _, pz in { -3.6, 3.6 } do
			s:Box(px, 0, pz, 0.8, height + 9, 0.8, C.White)
		end
		s:Box(px, height, 0, 0.4, 3, 6.6, main)
	end
	s:Box(0, height - 0.6, 0, 8, 0.6, 8, C.LightWood, Mat.WoodPlanks)
	for i = 0, 3 do -- stepped roof
		s:Box(0, height + 9 + i * 1.1, 0, 10 - i * 2.6, 1.1, 10 - i * 2.6, if i % 2 == 0 then main else C.White)
	end
	local steps = math.ceil(height / 1.2)
	local rise = height / steps
	for i = 1, steps - 1 do
		s:Box(0, 0, 4.4 + (steps - 1 - i) * 1.4 + 0.3, 4.4, i * rise, 1.4, if i % 2 == 0 then C.LightWood else C.Wood, Mat.Wood, { Shadow = false })
	end
	local length = height * 1.7
	local top, bottom = v3(0, height - 0.5, -4), v3(0, 0.5, -4 - length)
	local board = s:Beam(top, bottom, 4, 0.4, slide)
	board.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.02, 0, 100, 1)
	for _, side in { -2.1, 2.1 } do
		s:Beam(top + v3(side, 0.7, 0), bottom + v3(side, 0.7, 0), 0.4, 1.8, slide:Lerp(C.White, 0.3), nil, { Shadow = false })
	end
end

local function swings(map: Kit.Kit, x: number, z: number, yaw: number)
	local s = map:Sub("Swings", CFrame.new(x, Y, z) * CFrame.Angles(0, math.rad(yaw), 0))
	for _, px in { -10, 10 } do
		s:Beam(v3(px, 0, -3.4), v3(px, 11, 0), 0.7, 0.7, C.Coral)
		s:Beam(v3(px, 0, 3.4), v3(px, 11, 0), 0.7, 0.7, C.Coral)
	end
	s:Box(0, 10.7, 0, 21, 0.8, 0.8, C.Yellow)
	for i, px in { -6, 0, 6 } do
		local seat = s:Sub("Swing", CFrame.new(px, 10.8, 0))
		for _, side in { -1.1, 1.1 } do
			seat:Box(side, -8.6, 0, 0.15, 8.6, 0.15, C.Metal, nil, { Ghost = true })
		end
		seat:Box(0, -8.8, 0, 2.8, 0.35, 1.4, Kit.Rainbow[i + 2], nil, { Ghost = true })
		seat:Animate("Swing", 0.28 + i * 0.03, Vector3.xAxis, 24)
	end
end

local function trampoline(map: Kit.Kit, x: number, z: number, color: Color3)
	local t = map:Sub("Trampoline", CFrame.new(x, Y, z))
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		t:Box(math.cos(a) * 5, 0, math.sin(a) * 5, 1, 1.6, 3.4, color, nil, { Rot = CFrame.Angles(0, -a, 0) })
	end
	-- the client gives its own character the jump (AmbienceController)
	local mat = t:Cyl(0, 0, 0, 4.7, 1.3, C.Dark, Mat.Fabric, { Name = "TrampolineMat", Tag = "Trampoline" })
	mat.CanTouch = true
end

local function dome(map: Kit.Kit, x: number, z: number)
	local d = map:Sub("ClimbingDome", CFrame.new(x, Y, z))
	local r = 8
	local rings = { { 0, r }, { r * 0.55, r * 0.835 }, { r * 0.9, r * 0.436 } }
	for level = 1, 2 do
		local y0, r0 = rings[level][1], rings[level][2]
		local y1, r1 = rings[level + 1][1], rings[level + 1][2]
		for i = 1, 8 do
			local a0, a1 = i / 8 * math.pi * 2, (i + 1) / 8 * math.pi * 2
			local low = v3(math.cos(a0) * r0, y0, math.sin(a0) * r0)
			local high = v3(math.cos(a0) * r1, y1, math.sin(a0) * r1)
			local color = Kit.Rainbow[(i + level) % 6 + 1]
			d:Beam(low, high, 0.45, 0.45, color, nil, { Shadow = false })
			d:Beam(high, v3(math.cos(a1) * r1, y1, math.sin(a1) * r1), 0.45, 0.45, color, nil, { Shadow = false })
		end
	end
	d:Cyl(0, r * 0.88, 0, 3.6, 0.5, C.Sky)
end

local function seesaw(map: Kit.Kit, x: number, z: number, yaw: number, color: Color3)
	local s = map:Sub("Seesaw", CFrame.new(x, Y, z) * CFrame.Angles(0, math.rad(yaw), 0))
	s:Cyl(0, 0, 0, 0.9, 2, C.Metal)
	local board = s:Sub("SeesawBoard", CFrame.new(0, 2.2, 0))
	board:Box(0, -0.2, 0, 1.6, 0.4, 12, color, nil, { Ghost = true })
	for _, side in { -1, 1 } do
		board:Box(0, 0.2, side * 4, 1.8, 1, 0.3, C.White, nil, { Ghost = true })
		board:Cyl(0, 0.2, side * 5.2, 0.9, 0.3, C.Dark, nil, { Ghost = true })
	end
	board:Animate("Swing", 0.16, Vector3.xAxis, 14)
end

local function sports(map: Kit.Kit)
	local c = WorldLayout.Areas.sports.Center
	local s = map:Sub("SportsField", CFrame.new(c))
	local rng = Random.new(61)
	s:Box(0, -1, 0, 106, 1.12, 68, C.Coral, Mat.Concrete, { Name = "Track", Shadow = false })
	for i = 1, 8 do
		s:Box((i - 4.5) * 11, -1, 0, 11, 1.2, 54, if i % 2 == 0 then C.Leaf else C.LeafLight, Mat.Grass, { Name = "Pitch", Shadow = false })
	end
	local function line(x: number, z: number, w: number, d: number)
		s:Box(x, 0.1, z, w, 0.14, d, C.White, nil, { Ghost = true })
	end
	line(0, 0, 0.6, 52)
	line(0, -26, 84, 0.6)
	line(0, 26, 84, 0.6)
	line(-42, 0, 0.6, 52)
	line(42, 0, 0.6, 52)
	for i = 1, 16 do
		local a = i / 16 * math.pi * 2
		s:Box(math.cos(a) * 8, 0.1, math.sin(a) * 8, 0.6, 0.14, 3.2, C.White, nil, { Rot = CFrame.Angles(0, -a, 0), Ghost = true })
	end
	for _, side in { -1, 1 } do
		local x = side * 42
		line(side * 35, -10, 14, 0.6)
		line(side * 35, 10, 14, 0.6)
		line(side * 28, 0, 0.6, 20)
		s:Box(x, 0, -6, 0.6, 7, 0.6, C.White)
		s:Box(x, 0, 6, 0.6, 7, 0.6, C.White)
		s:Box(x, 6.6, 0, 0.6, 0.6, 12.6, C.White)
		s:Beam(v3(x, 7, 0), v3(x + side * 4, 0, 0), 12, 0.15, C.White, Mat.Fabric, { T = 0.6, Shadow = false })
	end
	s:Ball(3, 0.2, 2, 1.8, C.White)
	s:Interact("Need", "play", 3, 2.4, 2, { Prompt = "Kicken", Object = "Fußball" })
	-- stand on the north side, scoreboard behind it
	for row = 0, 2 do
		s:Box(0, 0, -30 - row * 2.6, 44, 1.4 + row * 1.4, 2.6, Kit.Rainbow[row + 1])
	end
	s:Box(-12, 0, -37.4, 1, 15, 1, C.Metal)
	s:Box(12, 0, -37.4, 1, 15, 1, C.Metal)
	s:Sign("HEIM 3 : 3 GÄSTE", 0, 10, -36.6, 28, 5, 180, C.Dark, C.Yellow)
	for _, x in { -50, 50 } do
		for _, z in { -31, 31 } do
			s:Cyl(x, 0, z, 0.5, 20, C.Metal, Mat.Metal, { Shadow = false })
			Kit.MakeLamp(s:Box(x, 19.6, z, 4, 2.4, 1, C.Glow, nil, { Ghost = true, Smooth = true, Name = "Bulb" }), 60, 1.4)
		end
	end
	s:Tree(-51, 0, 0.9, rng)
	s:Tree(51, 0, 0.9, rng)
	-- path to the street in the south
	s:Box(0, -1, 40, 10, 1.3, 32, C.Walk, Mat.Concrete, { Shadow = false })
end

function Playground.Build(map: Kit.Kit)
	local c = WorldLayout.Areas.playground.Center
	local p = map:Sub("Playground", CFrame.new(c))
	local rng = Random.new(41)
	p:Box(0, -1, 0, 109, 1.1, 99, C.LeafLight, Mat.Grass, { Name = "Lawn", Shadow = false })
	-- soft rubber floor in overlapping colour blots
	for i, blot in {
		{ -28, -20, 21, C.Sky }, { 26, -24, 19, C.Pink }, { -30, 22, 17, C.Mint }, { 28, 20, 21, C.Lilac }, { 0, 0, 20, C.Yellow },
	} :: { any } do
		p:Cyl(blot[1], -1, blot[2], blot[3], 1.13 + i * 0.02, blot[4], Mat.Concrete, { Name = "Rubber", Shadow = false })
	end
	p:Box(0, -1, 38, 10, 1.3, 40, C.Walk, Mat.Concrete, { Name = "Path", Shadow = false })

	slideTower(p, -34, -26, 180, 8, C.Coral, C.Yellow)
	slideTower(p, -16, -30, 180, 5, C.Purple, C.Mint)
	swings(p, 28, 24, 0)
	trampoline(p, 18, -34, C.Coral)
	trampoline(p, 34, -34, C.Teal)
	trampoline(p, 26, -18, C.Purple)
	dome(p, -32, 26)
	seesaw(p, -6, 6, 60, C.Red)
	seesaw(p, 6, -6, 60, C.Blue)

	-- merry-go-round
	local m = p:Sub("Carousel", CFrame.new(46, Y, 0))
	m:Cyl(0, 0, 0, 1, 1, C.Metal)
	local deck = p:Sub("CarouselDeck", CFrame.new(46, Y + 0.6, 0))
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		deck:Box(math.cos(a) * 2.6, 0, math.sin(a) * 2.6, 5, 0.5, 5, Kit.Rainbow[i], nil, { Rot = CFrame.Angles(0, -a, 0), Ghost = true })
		deck:Box(math.cos(a) * 3.6, 0.5, math.sin(a) * 3.6, 0.4, 3.4, 0.4, C.White, nil, { Ghost = true })
	end
	deck:Animate("Spin", 0.08)

	-- sand pit with castle
	p:Box(-46, 0, -4, 14, 0.9, 14, C.LightWood, Mat.Wood, { Shadow = false })
	p:Box(-46, 0, -4, 12.6, 1, 12.6, C.Sand, Mat.Sand, { Shadow = false })
	for _, t in { { -48, -6 }, { -44, -6 }, { -48, -2 }, { -44, -2 } } do
		p:Cyl(t[1], 1, t[2], 0.9, 2, C.Sand, Mat.Sand, { Ghost = true })
	end
	p:Box(-46, 1, -4, 3.6, 1.2, 3.6, C.Sand, Mat.Sand, { Ghost = true })
	p:Cyl(-41.6, 1, 0.4, 0.7, 1, C.Red, nil, { Ghost = true })

	-- ball corner = play station, water tap
	p:Cyl(12, 0, 30, 3, 0.8, C.Teal, nil, { Shadow = false })
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		p:Ball(12 + math.cos(a) * 1.5, 0.8, 30 + math.sin(a) * 1.5, 1.7, Kit.Rainbow[i], nil, { Ghost = true })
	end
	p:Interact("Need", "play", 12, 3, 30, { Prompt = "Spielen", Object = "Spielbälle" })
	p:Cyl(-12, 0, 36, 0.8, 3.4, C.Sky)
	p:Cyl(-12, 3.4, 36, 1.5, 0.5, C.White)
	p:Interact("Need", "thirsty", -12, 3.4, 37, { Prompt = "Trinken", Object = "Wasserspender" })

	-- low fence with an open gate in the south and north, benches for tired parents
	for _, side in { -1, 1 } do
		p:Fence(side * 7, 48.6, side * 53.6, 48.6, Kit.Rainbow[2], 2.6)
		p:Fence(side * 7, -48.6, side * 53.6, -48.6, Kit.Rainbow[4], 2.6)
		p:Fence(side * 53.6, -48.6, side * 53.6, 48.6, Kit.Rainbow[3 + side], 2.6)
		p:Bench(side * 20, 44, 0, 0.1)
		p:Tree(side * 49, 43, 1, rng)
		p:Tree(side * 49, -43, 1.1, rng, if side == 1 then Kit.Tints.Cherry else nil)
		p:Box(side * 6, 0, 48.6, 1.4, 10, 1.4, C.White)
	end
	p:Sign("🛝 Spielplatz", 0, 9.4, 48.6, 13.6, 2.6, 180, C.Coral, C.White, true)
	p:PetSpot("puppy", 2, 0.25, 20, 7, 4)

	sports(map)
end

return Playground
