--!strict
-- Main square: fountain, city hall (housing), stage, market stalls, daily gift stand, notice and map boards.
-- Keep the four corners at (+-72, 54) and (+-54, 72) free: LeaderboardService puts its boards there.
local Kit = require(script.Parent.Kit)
local Buildings = require(script.Parent.Buildings)
local C, Mat = Kit.C, Enum.Material
local FLOOR = 0.4

local Plaza = {}

local function fountain(map: Kit.Kit)
	local f = map:Sub("Fountain", CFrame.new(0, FLOOR, 0))
	-- eight-sided basin of grey stone blocks, two layers and a rim
	local stone = C.Rock
	for i = 1, 16 do
		local a = i / 16 * math.pi * 2
		local rot = CFrame.Angles(0, -a, 0)
		f:Box(math.cos(a) * 14, 0, math.sin(a) * 14, 2, 1.8, 5.9, stone:Lerp(C.Stone, i % 2 * 0.4), nil, { Rot = rot })
		f:Box(math.cos(a) * 14, 1.8, math.sin(a) * 14, 2.6, 0.7, 6, C.Stone, nil, { Rot = rot })
	end
	f:Cyl(0, 0, 0, 13.4, 1.7, C.Water, Mat.Glass, { T = 0.15, Shadow = false })
	f:Box(0, 0, 0, 5, 2.4, 5, stone)
	f:Box(0, 2.4, 0, 3.2, 4, 3.2, C.Stone, nil, { Tag = "Knobs" })
	for turn = 0, 1 do
		f:Box(0, 6.4, 0, 10, 1.1, 10, stone:Lerp(C.Stone, turn * 0.3), nil, { Rot = CFrame.Angles(0, turn * math.pi / 4, 0) })
	end
	f:Cyl(0, 7.1, 0, 4.8, 0.5, C.Water, Mat.Glass, { Ghost = true, T = 0.15 })
	f:Box(0, 7, 0, 2, 3.4, 2, C.Stone)
	-- golden paw on top
	local gold = C.Yellow
	f:Ball(0, 10, 0, 3.4, gold, Mat.Metal, { Ghost = true })
	for i, toe in { { -2, 12.6 }, { -0.75, 13.6 }, { 0.75, 13.6 }, { 2, 12.6 } } do
		f:Ball(toe[1], toe[2], 0, if i == 1 or i == 4 then 1.4 else 1.6, gold, Mat.Metal, { Ghost = true })
	end
	f:Fx("Fountain", 0, 9.6, 0)
	for i = 1, 4 do
		local a = (i + 0.5) / 4 * math.pi * 2
		f:Fx("Splash", math.cos(a) * 8, 1.9, math.sin(a) * 8)
	end
end

local function cityHall(map: Kit.Kit)
	local b = map:Sub("CityHall", CFrame.lookAt(Vector3.new(0, 0, -70), Vector3.zero))
	Buildings.Shell(b, {
		W = 56, D = 26, H = 15, Wall = C.Cream, Trim = C.White, Roof = "Gable", RoofColor = C.Teal,
		FloorMaterial = Mat.Marble, Floor = C.White, SideWindows = 2, DoorW = 10,
		Lamps = { Vector3.new(-16, 0, 0), Vector3.new(0, 0, 2), Vector3.new(16, 0, 0) },
	})
	-- portico
	b:Box(0, -0.5, -16.6, 40, 1, 6, C.White, Mat.Marble, { Shadow = false })
	for _, x in { -18, -8.5, 8.5, 18 } do
		b:Cyl(x, 0.5, -17.6, 1.1, 13, C.White, Mat.Marble)
		b:Box(x, 0.5, -17.6, 3, 0.8, 3, C.White, Mat.Marble)
	end
	b:Box(0, 13.5, -16.2, 42, 2, 7, C.White, Mat.Marble)
	b:Sign("🏛️ Rathaus & Hausbau", 0, 13.7, -19.9, 24, 1.7, 0, C.Teal)
	-- clock tower
	b:Box(0, 20, 0, 11, 14, 11, C.Cream)
	b:Box(0, 33.6, 0, 13, 1, 13, C.White)
	b:Box(0, 34.6, 0, 9, 3, 9, C.Teal, Mat.Slate)
	b:Box(0, 37.6, 0, 5, 3, 5, C.Teal, Mat.Slate)
	b:Cyl(0, 40, 0, 0.3, 6, C.Yellow, Mat.Metal, { Ghost = true })
	b:Ball(0, 45.4, 0, 1.6, C.Yellow, Mat.Metal, { Ghost = true })
	for _, side in { -1, 1 } do
		b:Cyl(0, 27.8, side * 5.55, 3.4, 0.4, C.White, nil, { Rot = CFrame.Angles(math.pi / 2, 0, 0), Ghost = true })
		b:Box(0, 28, side * 5.8, 0.4, 2.8, 0.2, C.Dark, nil, { Ghost = true })
		b:Box(-0.9, 27.8, side * 5.8, 2, 0.4, 0.2, C.Dark, nil, { Ghost = true })
	end
	-- interior: reception of the estate office
	b:Box(0, 0.5, 0, 9, 0.08, 20, C.Coral, Mat.Fabric, { Ghost = true })
	Buildings.Counter(b, 0, 5, 16, C.Teal, C.White)
	b:Npc("estate", -1, 0.5, 8, 0)
	b:Interact("Menu", "Housing", 0, 4.6, 4, { Prompt = "Beraten lassen", Object = "Hausbau-Büro" })
	b:Sign("Dein Traumhaus wartet!", 0, 9, 12.2, 18, 2.6, 0, C.Coral)
	for _, side in { -1, 1 } do
		-- little model houses on tables
		for i, z in { -5, 4 } do
			local x = side * 20
			Buildings.Table(b, x, z, 7, 5, 3, C.LightWood)
			local color = Kit.Rainbow[(if side == 1 then 3 else 0) + i]
			b:Box(x, 3.5, z, 3.4, 2, 2.6, color, nil, { Ghost = true })
			b:Wedge(x, 5.5, z - 0.8, 3.9, 1.3, 1.6, C.Red, nil, { Ghost = true })
			b:Wedge(x, 5.5, z + 0.8, 3.9, 1.3, 1.6, C.Red, nil, { Ghost = true, Rot = CFrame.Angles(0, math.pi, 0) })
			b:Box(x, 3.5, z - 1.35, 0.8, 1.3, 0.1, C.DarkWood, nil, { Ghost = true })
		end
		Buildings.PlantPot(b, side * 25.4, 10.4)
		b:Bench(side * 12.4, 10.6, 0, 0.5)
	end
end

local function stage(map: Kit.Kit)
	local s = map:Sub("Stage", CFrame.new(62, FLOOR, -60) * CFrame.Angles(0, math.pi, 0))
	s:Box(0, 0, 0, 36, 3, 18, C.Purple, Mat.WoodPlanks)
	s:Box(0, 3, 0, 35, 0.1, 17, C.LightWood, Mat.WoodPlanks, { Shadow = false })
	for i = 1, 2 do -- steps on both sides
		s:Box(-18 - i * 1.5 + 0.75, 0, 0, 1.5, 3 - i, 6, C.Lilac)
		s:Box(18 + i * 1.5 - 0.75, 0, 0, 1.5, 3 - i, 6, C.Lilac)
	end
	for _, x in { -17, 17 } do
		s:Box(x, 3, 7.6, 1.4, 14, 1.4, C.White)
		s:Box(x, 3, -7.6, 1.4, 14, 1.4, C.White)
		s:Box(x * 0.82, 3, -7, 3, 4.4, 2.6, C.Dark)
		s:Cyl(x * 0.82, 4.2, -8.35, 1, 0.3, C.Metal, nil, { Rot = CFrame.Angles(math.pi / 2, 0, 0), Ghost = true })
	end
	for i = 1, 6 do
		s:Box((i - 3.5) * 6.2, 17, 0, 6.2, 0.7, 18.6, if i % 2 == 0 then C.Yellow else C.Coral, Mat.Fabric)
		s:Box((i - 3.5) * 5.6, 3, 8, 5.6, 14, 0.5, if i % 2 == 0 then C.Pink else C.Lilac, Mat.Fabric, { Shadow = false })
		local bulb = s:Ball((i - 3.5) * 6, 15.6, -8.4, 1.2, Kit.Rainbow[i], Mat.SmoothPlastic, { Ghost = true })
		Kit.MakeLamp(bulb, 22, 1, false, Kit.Rainbow[i])
	end
	s:Sign("⭐ Stadtbühne ⭐", 0, 12.4, 7.4, 20, 2.6, 0, C.Purple)
	s:Cyl(0, 3, -4, 0.15, 4.6, C.Metal, Mat.Metal, { Ghost = true })
	s:Ball(0, 7.4, -4, 0.9, C.Dark, nil, { Ghost = true })
	s:Box(9, 3.1, 3, 5, 3.4, 2.2, C.Dark) -- piano
	s:Box(9, 5, 1.5, 4.6, 0.3, 1.2, C.White, nil, { Ghost = true })
	s:Fx("Music", 0, 8, 0)
	for row = 1, 2 do
		for _, x in { -10, 0, 10 } do
			s:Bench(x, -12 - row * 6, 180)
		end
	end
end

local STALLS = {
	{ X = -78, Z = -64, Yaw = -90, Name = "🍎 Obst", Object = "Obststand", Goods = { C.Red, C.Orange, C.LeafLight }, Need = "hungry", Npc = "fruit" },
	{ X = -78, Z = -48, Yaw = -90, Name = "🧃 Saftbar", Object = "Saftbar", Goods = { C.Pink, C.Yellow, C.Mint }, Need = "thirsty", Npc = "juice" },
	{ X = -78, Z = -32, Yaw = -90, Name = "🌷 Blumen", Goods = { C.Pink, C.Lilac, C.White } },
	{ X = -48, Z = -64, Yaw = 90, Name = "🥨 Bäckerei", Object = "Bäckerei", Goods = { C.Wood, C.LightWood, C.Orange }, Need = "hungry", Npc = "baker" },
	{ X = -48, Z = -48, Yaw = 90, Name = "🧸 Spielzeug", Object = "Spielzeugstand", Goods = { C.Sky, C.Coral, C.Yellow }, Need = "play" },
	{ X = -48, Z = -32, Yaw = 90, Name = "🍯 Honig", Goods = { C.Yellow, C.Orange, C.Cream } },
} :: { any }

local PROMPTS = { hungry = "Kostprobe essen", thirsty = "Trinken", play = "Spielen" } :: { [string]: string }

local function stalls(map: Kit.Kit)
	for i, stall in STALLS do
		local s = map:Sub("Stall", CFrame.new(stall.X, FLOOR, stall.Z) * CFrame.Angles(0, math.rad(stall.Yaw), 0))
		s:Box(0, 0, -1.6, 9, 3, 2.6, C.Wood, Mat.WoodPlanks)
		s:Box(0, 3, -1.6, 9.4, 0.3, 3, C.LightWood, Mat.Wood)
		for _, x in { -4.4, 4.4 } do
			s:Box(x, 0, -2.7, 0.5, 9, 0.5, C.White)
			s:Box(x, 0, 3, 0.5, 9, 0.5, C.White)
		end
		local main = Kit.Rainbow[(i - 1) % 6 + 1]
		for k = 1, 5 do
			s:Box((k - 3) * 2, 8.8, 0, 2, 0.4, 7.8, if k % 2 == 1 then main else C.White, Mat.Fabric, {
				Rot = CFrame.Angles(math.rad(-9), 0, 0), Ghost = true, Shadow = k == 3,
			})
		end
		s:Sign(stall.Name, 0, 6.6, -3.2, 7, 1.6, 0, main:Lerp(C.Dark, 0.25))
		for k = 1, 3 do -- crates with goods
			local x = (k - 2) * 2.9
			s:Box(x, 3.3, -1.6, 2.5, 0.8, 2.2, C.LightWood, Mat.WoodPlanks, { Ghost = true })
			for g = 0, 3 do
				s:Ball(x - 0.55 + g % 2 * 1.1, 3.8, -2.1 + math.floor(g / 2) * 1, 1, stall.Goods[(k + g) % 3 + 1], nil, { Ghost = true })
			end
		end
		if stall.Need then
			s:Interact("Need", stall.Need, 0, 4, -2.8, { Prompt = PROMPTS[stall.Need :: string], Object = stall.Object :: string })
		end
		if stall.Npc then
			s:Npc(stall.Npc, 0, 0, 1.4, 0)
		end
	end
	map:Sign("🧺 Wochenmarkt", -63, 9.5, -73, 18, 2.4, 180, C.Coral, C.White, true)
	for _, x in { -71.6, -54.4 } do
		map:Cyl(x, FLOOR, -73, 0.4, 12.4, C.Wood, Mat.Wood)
	end
end

local function stands(map: Kit.Kit)
	-- daily gifts, looks to the spawn
	local d = map:Sub("DailyStand", CFrame.lookAt(Vector3.new(28, FLOOR, 40), Vector3.new(0, FLOOR, 40)))
	d:Cyl(0, 0, 1, 7, 0.4, C.Pink)
	Buildings.Counter(d, 0, 0, 9, C.Pink, C.White)
	for _, x in { -4.6, 4.6 } do
		d:Box(x, 0, 2.6, 0.6, 9.6, 0.6, C.White)
	end
	for k = 1, 5 do
		d:Box((k - 3) * 2.2, 9.4, 1, 2.2, 0.5, 7, if k % 2 == 1 then C.Coral else C.White, Mat.Fabric, { Ghost = true, Shadow = k == 3 })
	end
	d:Sign("🎁 Tagesgeschenk", 0, 7.2, -1.4, 9, 1.9, 0, C.Coral)
	d:Npc("gift", 0, 0.4, 3, 0)
	d:Interact("Menu", "Daily", 0, 4.4, -1, { Prompt = "Geschenk abholen", Object = "Tagesgeschenk" })
	for i, p in { { -6.4, -1.5, 2.6 }, { 6.6, -1, 2.2 }, { 6, 2, 3 } } do
		local color = Kit.Rainbow[i + 2]
		d:Box(p[1], 0, p[2], p[3], p[3], p[3], color)
		d:Box(p[1], 0, p[2], p[3] + 0.1, p[3] + 0.1, 0.5, C.White, nil, { Ghost = true })
		d:Box(p[1], 0, p[2], 0.5, p[3] + 0.1, p[3] + 0.1, C.White, nil, { Ghost = true })
	end

	local function infoBoard(z: number, title: string, body: string, color: Color3, menu: string, prompt: string)
		local n = map:Sub("Board_" .. menu, CFrame.lookAt(Vector3.new(-26, FLOOR, z), Vector3.new(0, FLOOR, z)))
		n:Box(-4, 0, 0.4, 0.7, 9.4, 0.7, C.DarkWood, Mat.Wood)
		n:Box(4, 0, 0.4, 0.7, 9.4, 0.7, C.DarkWood, Mat.Wood)
		n:Box(0, 2.4, 0.2, 8, 5.4, 0.4, C.LightWood, Mat.Wood)
		n:Box(0, 9.2, 0.2, 10, 0.6, 2.4, color, nil, { Rot = CFrame.Angles(math.rad(-10), 0, 0) })
		n:Sign(title, 0, 7.6, 0.2, 8, 1.5, 0, color)
		n:Sign(body, 0, 2.9, -0.1, 7.2, 4.4, 0, C.White, C.Dark)
		n:Interact("Menu", menu, 0, 4, -1, { Prompt = prompt, Object = title })
	end
	infoBoard(46, "Schwarzes Brett", "📌 Neue Aufgaben!\nSchau nach, wer Hilfe braucht.", C.Teal, "Tasks", "Aufgaben ansehen")
	infoBoard(33, "Stadtplan", "🗺️ Wohin möchtest du?\n⛲ 🥚 🐾 🌳 🏖️", C.Blue, "Map", "Karte öffnen")
end

function Plaza.Build(map: Kit.Kit)
	local p = map:Sub("Plaza")
	local rng = Random.new(11)
	p:Box(0, -1, 0, 180, 1 + FLOOR, 180, C.Paving, Mat.Brick, { Name = "Paving", Shadow = false })
	p:Cyl(0, 0, 0, 34, FLOOR + 0.05, C.PavingAlt, Mat.Cobblestone, { Name = "Paving", Shadow = false })
	p:Cyl(0, 0, 0, 24, FLOOR + 0.1, C.Cream, Mat.Cobblestone, { Name = "Paving", Shadow = false })
	for i = 1, 8 do -- sun rays in the paving
		local a = i / 8 * math.pi * 2
		p:Box(math.cos(a) * 50, 0, math.sin(a) * 50, 30, FLOOR + 0.03, 3, C.PavingAlt, Mat.Cobblestone, { Rot = CFrame.Angles(0, -a, 0), Shadow = false })
	end
	for _, x in { -40, 40 } do -- links to the crossings
		p:Box(x, -1, -96, 9, 1 + FLOOR, 12, C.Paving, Mat.Brick, { Shadow = false })
		p:Box(x, -1, 93.5, 9, 1 + FLOOR, 7, C.Paving, Mat.Brick, { Shadow = false })
	end
	fountain(p)
	cityHall(p)
	stage(p)
	stalls(p)
	stands(p)

	-- welcome arch towards the residential area
	for _, x in { -11, 11 } do
		p:Box(x, FLOOR, 84, 2.4, 13, 2.4, C.Coral)
		p:Ball(x, FLOOR + 13, 84, 3, C.Yellow)
		p:FlowerBed(x * 1.5, 84, 5, 3, rng, nil, FLOOR)
	end
	p:Box(0, FLOOR + 11.4, 84, 22, 3, 1.4, C.White)
	p:Sign("🐾 Willkommen in PawHaven 🐾", 0, 12, 83, 20, 2.4, 0, C.Teal)
	p:Sign("🏘️ Wohngebiet & Strand", 0, 12, 85, 20, 2.4, 180, C.Teal)

	-- benches and beds around the fountain
	for i = 0, 3 do
		local yaw = i * 90 + 45
		local a = math.rad(yaw)
		local x, z = math.sin(a) * 28, math.cos(a) * 28
		p:Bench(x, z, yaw, FLOOR)
		p:FlowerBed(math.sin(a + 0.42) * 28, math.cos(a + 0.42) * 28, 5, 5, rng, nil, FLOOR)
		p:FlowerBed(math.sin(a - 0.42) * 28, math.cos(a - 0.42) * 28, 5, 5, rng, nil, FLOOR)
	end
	-- trees in planters
	for _, at in { { -84, 14 }, { -84, -14 }, { 84, 14 }, { 84, -14 }, { -84, 84 }, { 84, 84 }, { -84, -84 }, { 84, -84 }, { -38, 78 }, { 38, 78 }, { 34, -36 }, { -34, -36 }, { 60, 24 }, { -60, 24 }, { -60, -8 }, { 60, 0 } } do
		p:Box(at[1], FLOOR, at[2], 5, 1.4, 5, C.White, Mat.Marble, { Shadow = false })
		p:Box(at[1], FLOOR + 0.1, at[2], 4.2, 1.5, 4.2, C.Dirt, Mat.Ground, { Shadow = false })
		p:Tree(at[1], at[2], 1, rng, if rng:NextInteger(1, 3) == 1 then Kit.Tints.Cherry else nil, 1.4)
	end
	for _, at in { { -20, 62 }, { 20, 62 }, { -38, 4 }, { 38, 4 }, { -34, -22 }, { 34, -22 }, { -64, -80 }, { 64, 40 }, { -64, 40 } } do
		p:StreetLamp(at[1], at[2], FLOOR)
	end

	-- drinking fountain for two- and four-legged friends
	local w = p:Sub("DrinkingFountain", CFrame.new(38, FLOOR, 24))
	w:Cyl(0, 0, 0, 1.4, 3, C.Stone, Mat.Marble)
	w:Cyl(0, 3, 0, 2, 0.6, C.White, Mat.Marble)
	w:Cyl(0, 3.5, 0, 1.6, 0.2, C.Water, Mat.Glass, { Ghost = true })
	w:Cyl(3, 0, 0, 1.4, 0.8, C.White, Mat.Marble)
	w:Cyl(3, 0.7, 0, 1.1, 0.2, C.Water, Mat.Glass, { Ghost = true })
	w:Interact("Need", "thirsty", 1.8, 3.6, 0, { Prompt = "Trinken", Object = "Trinkbrunnen" })

	-- garage kiosk next to the eastern ring road
	local g = p:Sub("GarageKiosk", CFrame.lookAt(Vector3.new(84, FLOOR, 28), Vector3.new(0, FLOOR, 28)))
	g:Box(0, 0, 0, 3.4, 5.4, 1.6, C.Blue)
	g:Box(0, 3, -0.75, 2.6, 1.9, 0.3, C.Mint, Mat.Neon, { Ghost = true })
	g:Sign("🚗 Garage", 0, 5.6, 0, 5, 1.5, 0, C.Blue, C.White, true)
	g:Interact("Menu", "Vehicles", 0, 3, -1.6, { Prompt = "Fahrzeug holen", Object = "Garage" })
	-- bunting between the arch and the lamps
	for _, side in { -1, 1 } do
		for i = 1, 7 do
			local t = i / 8
			p:Box(side * (20 - t * 9), 11.4 - math.sin(t * math.pi) * 2, 62 + t * 22, 1.2, 1.2, 0.15, Kit.Rainbow[(i - 1) % 6 + 1], Mat.Fabric, {
				Rot = CFrame.Angles(0, 0, math.rad(45)), Ghost = true,
			})
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "TownSpawn"
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Anchored = true
	spawn.Size = Vector3.new(14, 0.4, 14)
	spawn.CFrame = CFrame.new(0, FLOOR, 40)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = C.Mint
	spawn.Material = Mat.SmoothPlastic
	spawn.CastShadow = false
	spawn.Parent = p.Parent
	p:Cyl(0, FLOOR, 41, 3, 0.25, C.White, nil, { Ghost = true })
	for _, toe in { { -3, -2 }, { -1.1, -3.6 }, { 1.1, -3.6 }, { 3, -2 } } do
		p:Cyl(toe[1], FLOOR, 40 + toe[2], 0.9, 0.25, C.White, nil, { Ghost = true })
	end
end

return Plaza
