--!strict
-- Camp site: tents around a big fire, caravans, wash house, picnic tables.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local Buildings = require(script.Parent.Buildings)
local C, Mat = Kit.C, Enum.Material
local v2, v3 = Vector2.new, Vector3.new

local Camping = {}

-- A-frame tent, 10 wide, 11 deep, 8.6 high in the middle, open towards -Z.
local function tent(p: Kit.Kit, x: number, z: number, yaw: number, color: Color3)
	local t = p:Sub("Tent", CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0))
	t:Box(0, 0, 0, 9, 0.2, 11, C.DarkWood, Mat.Fabric, { Shadow = false })
	for _, side in { -1, 1 } do
		t:Beam(v3(side * 5, 0, 0), v3(0, 8.6, 0), 11, 0.35, color, Mat.Fabric)
		t:Beam(v3(side * 5.05, 0.1, -5.2), v3(0, 8.8, -5.2), 0.5, 0.5, C.White, Mat.Fabric, { Ghost = true })
		-- back wall: two triangles, high edge in the middle
		t:Wedge(side * 2.3, 0.2, 5.2, 0.3, 8, 4.6, color:Lerp(C.Dark, 0.15), Mat.Fabric, { Rot = CFrame.Angles(0, side * -math.pi / 2, 0) })
	end
	t:Box(0, 0.2, 1.6, 4, 0.7, 6.4, C.Cream, Mat.Fabric, { Ghost = true })
	t:Box(0, 0.4, 0.9, 4.2, 0.8, 4.4, Kit.Rainbow[4], Mat.Fabric, { Ghost = true })
	t:Box(0, 0.9, 4.2, 3, 0.6, 1.3, C.White, Mat.Fabric, { Ghost = true })
	t:Interact("Need", "sleep", 0, 2.4, 0, { Prompt = "Schlafen", Object = "Zelt" })
end

local function caravan(p: Kit.Kit, x: number, z: number, yaw: number, color: Color3)
	local v = p:Sub("Caravan", CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0))
	v:Box(0, 1.6, 0, 16, 7, 8, C.White)
	v:Box(0, 3, 0, 16.2, 1.2, 8.2, color, nil, { Ghost = true })
	v:Box(0, 8.6, 0, 14.6, 0.8, 7, color)
	v:Box(-4, 1.8, -4.1, 3, 6, 0.3, color, nil, { Ghost = true })
	v:Box(3, 4.6, -4.1, 5, 2.4, 0.3, C.Glass, Mat.Glass, { Ghost = true })
	for _, wz in { -3.4, 3.4 } do
		v:Cyl(1, 0.9, wz, 1.5, 1.2, C.Dark, nil, { Rot = CFrame.Angles(math.pi / 2, 0, 0) })
	end
	v:Beam(v3(8, 1.6, 0), v3(12, 1.2, 0), 0.6, 0.6, C.Metal)
	for i = 1, 5 do
		v:Box(-8 + i * 2.6, 7, -6.6, 2.6, 0.2, 5.4, if i % 2 == 0 then C.White else color, Mat.Fabric, { Rot = CFrame.Angles(math.rad(-10), 0, 0), Ghost = true })
	end
end

local function picnicTable(p: Kit.Kit, x: number, z: number, yaw: number)
	local t = p:At(x, 0, z, yaw)
	t:Box(0, 2.8, 0, 8, 0.4, 3.4, C.Wood, Mat.WoodPlanks)
	t:Box(-2.6, 0, 0, 0.6, 2.8, 5.6, C.DarkWood, Mat.Wood)
	t:Box(2.6, 0, 0, 0.6, 2.8, 5.6, C.DarkWood, Mat.Wood)
	for _, side in { -1, 1 } do
		t:Box(0, 1.5, side * 3, 8, 0.35, 1.5, C.Wood, Mat.WoodPlanks)
		t:At(0, 0, side * 3, if side == 1 then 0 else 180):Seat(0, 1.8, 0, 3, 1.5)
	end
end

function Camping.Build(map: Kit.Kit)
	local c = WorldLayout.Areas.camping.Center
	local p = map:Sub("Camping", CFrame.new(c))
	local rng = Random.new(71)

	-- entrance from the end of the Nordallee
	p:Path({ v2(98, 65), v2(76, 60), v2(46, 40), v2(24, 22) }, 9, C.Dirt, Mat.Ground, 0.22)
	p:Path({ v2(24, 22), v2(14, 50), v2(10, 82) }, 6, C.Dirt, Mat.Ground, 0.18)
	p:Path({ v2(-20, -10), v2(-46, -34), v2(-60, -40) }, 6, C.Dirt, Mat.Ground, 0.18)
	p:Cyl(0, -1, 0, 27, 1.15, C.Dirt, Mat.Ground, { Name = "Path", Shadow = false })
	for _, z in { 51, 73 } do
		p:Box(82, 0, z, 1.6, 13, 1.6, C.DarkWood, Mat.Wood)
	end
	p:Box(82, 11, 62, 1.6, 3, 24, C.Wood, Mat.WoodPlanks)
	p:Sign("🏕️ Campingplatz", 83.1, 11.3, 62, 20, 2.4, -90, C.LeafDark)

	-- camp fire
	local f = p:Sub("CampFire")
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		f:Ball(math.cos(a) * 4, -0.5, math.sin(a) * 4, 2.2, C.DarkStone, Mat.Slate)
	end
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2
		f:Beam(v3(math.cos(a) * 2.6, 0.3, math.sin(a) * 2.6), v3(0, 3.4, 0), 0.8, 0.8, C.DarkWood, Mat.Wood)
	end
	f:Cyl(0, 0, 0, 2.4, 0.5, C.Orange, Mat.Neon, { Ghost = true })
	f:Fx("Campfire", 0, 1.4, 0, v3(2, 1, 2))
	for i = 0, 5 do -- log seats
		local l = f:At(0, 0, 0, i * 60 + 30)
		l:Cyl(0, -2, 11, 1, 6, C.Wood, Mat.Wood, { Rot = CFrame.Angles(0, 0, math.pi / 2), Shadow = false, Ghost = true })
		l:Box(0, 0, 11, 6, 1.6, 1.4, C.Wood, Mat.Wood, { Shadow = false })
		l:Seat(-1.5, 1.8, 11, 2, 1.8)
		l:Seat(1.5, 1.8, 11, 2, 1.8)
	end
	p:Cyl(6.5, 0, -6, 0.2, 4.4, C.Metal, nil, { Ghost = true })
	p:Ball(6.5, 2, -6, 2.4, C.Dark, Mat.Metal, { Ghost = true })
	p:Interact("Need", "hungry", 6.5, 3.4, -6, { Prompt = "Eintopf essen", Object = "Kochtopf" })

	for i, at in { { -4, -36, 180 }, { 22, -32, 145 }, { -36, 14, -110 }, { 38, -6, 95 }, { -18, 38, -25 }, { -32, -20, -125 } } do
		tent(p, at[1], at[2], at[3], Kit.Rainbow[i])
	end
	caravan(p, -70, -54, 180, C.Coral)
	caravan(p, -66, 22, -90, C.Teal)
	caravan(p, 56, -52, 180, C.Purple)

	-- wash house with open front towards the fire
	local w = p:Sub("WashHouse", CFrame.new(62, 0, 14) * CFrame.Angles(0, math.rad(90), 0))
	w:Box(0, -1, 0, 20, 1.3, 12, C.White, Mat.Marble, { Shadow = false })
	w:Box(0, 0.3, 5.6, 20, 9, 0.8, C.Sky)
	for _, x in { -9.6, 0, 9.6 } do
		w:Box(x, 0.3, 1.4, 0.8, 9, 8, C.Sky)
	end
	w:Box(0, 9.3, 0, 22, 0.8, 14, C.LeafDark)
	w:Box(0, 7.4, -2.7, 19.6, 1.9, 0.3, C.White, nil, { Ghost = true })
	w:Sign("🚿 Waschhaus", 0, 7.5, -3, 12, 1.7, 0, C.Teal)
	for _, x in { -4.8, 4.8 } do
		w:Cyl(x, 0.3, 4.6, 0.25, 7, C.Metal, Mat.Metal, { Ghost = true })
		w:Cyl(x, 7, 3.4, 1, 0.4, C.Metal, Mat.Metal, { Ghost = true })
		w:Fx("Shower", x, 6.8, 3.2)
		w:Interact("Need", "shower", x, 3.6, 2.6, { Prompt = "Duschen", Object = "Waschhaus", Range = 8 })
	end

	picnicTable(p, 30, 44, 20)
	picnicTable(p, -44, 48, -15)
	picnicTable(p, -4, 62, 80)
	-- hammock
	p:Cyl(-52, 0, -9, 0.6, 9, C.DarkWood, Mat.Wood)
	p:Cyl(-52, 0, 7, 0.6, 9, C.DarkWood, Mat.Wood)
	p:Box(-52, 2.4, -1, 3.4, 0.4, 10, C.Coral, Mat.Fabric, { Ghost = true })
	p:Beam(v3(-52, 2.6, 4), v3(-52, 5, 6.8), 0.2, 0.2, C.White, nil, { Ghost = true })
	p:Beam(v3(-52, 2.6, -6), v3(-52, 5, -8.8), 0.2, 0.2, C.White, nil, { Ghost = true })
	p:Interact("Need", "sleep", -52, 3.6, -1, { Prompt = "Dösen", Object = "Hängematte" })

	for _, at in {
		{ -84, 60 }, { -64, 66 }, { -40, 70 }, { -20, 72 }, { 30, 70 }, { 50, 72 }, { -86, 36 }, { -84, 4 }, { -86, -26 }, { -86, -48 },
		{ -50, -74 }, { -26, -70 }, { -4, -64 }, { 18, -70 }, { 40, -74 }, { 76, -72 }, { 84, -48 }, { 80, -20 }, { 82, 30 }, { 46, -28 }, { -52, -20 },
	} do
		p:Pine(at[1], at[2], rng:NextNumber(1.1, 1.7), rng)
	end
	for _, at in { { 70, 52 }, { 34, 24 }, { -24, 24 }, { 14, -22 }, { -44, -40 } } do
		p:LanternPost(at[1], at[2], at[1] * 5)
	end
	for _, at in { { 70, 8, 3 }, { 72, 11.4, 2.4 }, { -60, 34, 3 }, { -24, -44, 2.6 } } do
		p:Crate(at[1], at[2], at[3], at[1] * 3)
	end
	p:Barrel(-57, 36)
	p:Barrel(10, -7.6)
	p:Npc("ranger", 72, 0, 46, 180)
	Buildings.Table(p, 72, 49, 5, 2.4, 3.4, C.LightWood, 0)
	p:PetSpot("raccoon", -40, 0, -54, 7, 4)
	p:Fx("Fireflies", 0, 3, 0, v3(90, 6, 80))
end

return Camping
