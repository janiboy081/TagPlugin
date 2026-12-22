--!strict
-- School (two classrooms, hall, yard) and hospital (reception, ward, treatment room).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local Buildings = require(script.Parent.Buildings)
local C, Mat = Kit.C, Enum.Material
local FLOOR = Buildings.FLOOR
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- cylinder facing local Z

local Civic = {}

local function desk(b: Kit.Kit, x: number, z: number, yaw: number, color: Color3)
	local d = b:At(x, FLOOR, z, yaw)
	d:Box(0, 2.3, 0, 3.6, 0.3, 2, C.LightWood, Mat.Wood)
	d:Box(-1.5, 0, 0, 0.3, 2.3, 1.6, C.Metal)
	d:Box(1.5, 0, 0, 0.3, 2.3, 1.6, C.Metal)
	d:Box(0, 0, 2.1, 1.8, 1.5, 1.6, color)
	d:Box(0, 1.5, 2.8, 1.8, 1.8, 0.3, color)
	d:Seat(0, 1.5, 2, 1.8, 1.6)
	d:Box(0.7, 2.6, 0, 0.9, 0.12, 1.2, C.White, nil, { Ghost = true })
end

local function school(map: Kit.Kit)
	local area = WorldLayout.Areas.school
	-- local -Z = south, towards the street
	local b = map:Sub("School", CFrame.new(area.Center + Vector3.new(0, 0, -13)) * CFrame.Angles(0, math.pi, 0))
	b:Box(0, -1, -13.5, 109, 1.25, 79, C.PavingAlt, Mat.Concrete, { Name = "Yard", Shadow = false })
	local W, D, H = 94, 42, 13
	Buildings.Shell(b, {
		W = W, D = D, H = H, Wall = C.Yellow, Trim = C.White, Roof = "Gable", RoofColor = C.Red, DoorW = 12,
		SideWindows = 3, Lamps = { Vector3.new(-30, 0, 0), Vector3.new(0, 0, -6), Vector3.new(30, 0, 0) },
	})
	-- inner walls with doors: classrooms left and right of the hall
	for _, side in { -1, 1 } do
		b:Wall(side * 12, -D / 2 + 1, side * 12, D / 2 - 1, FLOOR, H, 0.8, C.Cream, nil, { { C = 9, W = 7, Y0 = 0, Y1 = 9 } })
	end
	b:Sign("Klasse 1 · Pfotenkunde", -11.4, FLOOR + 9.4, -11.5, 7, 1.4, -90, C.Teal)
	b:Sign("Klasse 2 · Kunst", 11.4, FLOOR + 9.4, -11.5, 7, 1.4, 90, C.Purple)
	-- hall: lockers, notice board, trophy case, teacher
	for i = 1, 6 do
		b:Box(-10.6, FLOOR, -3 + i * 2.6, 1.8, 7, 2.4, Kit.Rainbow[i])
		b:Box(10.6, FLOOR, -3 + i * 2.6, 1.8, 7, 2.4, Kit.Rainbow[7 - i])
	end
	b:Sign("🎓 PawHaven-Schule", 0, FLOOR + 6.6, 19.6, 18, 3, 0, C.Teal)
	b:Box(0, FLOOR, 18.6, 10, 3, 2, C.Wood, Mat.Wood)
	for i = 1, 3 do
		b:Cyl((i - 2) * 3, FLOOR + 3, 18.6, 0.6, 1.8 - math.abs(i - 2) * 0.5, C.Yellow, Mat.Metal, { Ghost = true })
	end
	b:Npc("teacher", 5, FLOOR, 13.5, 20)

	for _, side in { -1, 1 } do
		-- board on the outer wall, desks look at it
		local wallX = side * (W / 2 - 1.4)
		local yaw = side * -90
		b:Box(wallX, FLOOR + 3, 0, 0.4, 6.4, 15.6, C.Wood, Mat.Wood)
		b:Sign(
			if side == -1 then "1 Ei + Liebe = 1 Freund 🐣\nHausaufgabe: Tier streicheln!" else "Heute malen wir unser Lieblingstier 🎨",
			side * (W / 2 - 1.8), FLOOR + 3.3, 0, 14.8, 5.8, -yaw, Color3.fromRGB(54, 110, 88), C.White
		)
		b:Box(side * (W / 2 - 7), FLOOR, 9, 3, 3.4, 6, C.Wood, Mat.Wood) -- teacher's desk
		b:Box(side * (W / 2 - 7), FLOOR + 3.4, 8, 1, 0.8, 1, C.Red, nil, { Ghost = true })
		for row = 0, 2 do
			for col = -1, 1 do
				desk(b, side * (31 - row * 6), col * 6 - 1, yaw, Kit.Rainbow[(row * 3 + col + 1) % 6 + 1])
			end
		end
		b:Cyl(side * 38, FLOOR, -15, 0.3, 3, C.Metal, nil, { Ghost = true })
		b:Ball(side * 38, FLOOR + 2.6, -15, 2.8, if side == 1 then C.Orange else C.Blue, nil, { Ghost = true })
	end
	local rng = Random.new(21)
	Buildings.Shelf(b, -30, 18.6, 16, 0, rng, C.Wood, { C.Coral, C.Teal, C.Yellow, C.Purple })
	for i = 1, 4 do -- easels in the art room
		b:Sign(({ "🐶", "🐱", "🦊", "🐢" })[i], 14 + i * 6, FLOOR + 3, 18, 3.6, 3.6, 0, C.White, C.Dark)
		b:Box(14 + i * 6, FLOOR, 18.6, 0.4, 7, 0.4, C.Wood, Mat.Wood)
	end

	-- bell tower on the ridge
	b:Box(0, 21, 0, 8, 13, 8, C.Yellow)
	b:Box(0, 34, 0, 10, 0.8, 10, C.White)
	b:Box(0, 34.8, 0, 7, 2.6, 7, C.Red, Mat.Slate)
	b:Box(0, 37.4, 0, 3.6, 2.6, 3.6, C.Red, Mat.Slate)
	b:Cyl(0, 28, -4.1, 2.6, 0.4, C.White, nil, { Rot = FLAT, Ghost = true })
	b:Box(0, 30.4, -4.4, 0.3, 2.2, 0.2, C.Dark, nil, { Ghost = true })
	b:Box(0.8, 30.3, -4.4, 1.6, 0.3, 0.2, C.Dark, nil, { Ghost = true })
	b:Sign("📚 Schule", 0, 11.2, -23.7, 20, 2.6, 0, C.Red)

	-- yard: fence with gate, basketball, hopscotch, flag
	b:Fence(-54, -52, -9, -52, C.White, 3)
	b:Fence(9, -52, 54, -52, C.White, 3)
	b:Fence(-54, -52, -54, 24, C.White, 3)
	b:Fence(54, -52, 54, 24, C.White, 3)
	b:Box(-36, 0, -38, 26, 0.3, 20, C.Coral, Mat.Concrete, { Shadow = false })
	b:Cyl(-36, 0, -38, 4, 0.33, C.Cream, nil, { Shadow = false })
	for _, side in { -1, 1 } do
		local x = -36 + side * 13.6
		b:Cyl(x, 0, -38, 0.4, 11, C.Metal, Mat.Metal)
		b:Box(x - side * 0.7, 9, -38, 0.4, 4.4, 6.4, C.White)
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2
			b:Box(x - side * 2.3 + math.cos(a) * 1.2, 9.6, -38 + math.sin(a) * 1.2, 0.2, 0.25, 1.3, C.Orange, nil, { Rot = CFrame.Angles(0, -a, 0), Ghost = true })
		end
	end
	for i = 1, 8 do -- hopscotch
		b:Box(20 + (if i % 3 == 0 then 1.3 else 0), 0, -48 + i * 2.6, 2.4, 0.32, 2.4, Kit.Rainbow[(i - 1) % 6 + 1], nil, { Shadow = false })
		if i % 3 == 0 then
			b:Box(18.7, 0, -48 + i * 2.6, 2.4, 0.32, 2.4, Kit.Rainbow[i % 6 + 1], nil, { Shadow = false })
		end
	end
	b:Cyl(12, 0, -40, 0.3, 22, C.White, Mat.Metal, { Shadow = false })
	b:Box(15, 17.4, -40, 5.6, 1.8, 0.2, C.Teal, Mat.Fabric, { Ghost = true })
	b:Box(15, 19.2, -40, 5.6, 1.8, 0.2, C.Yellow, Mat.Fabric, { Ghost = true })
	b:Bench(34, -30, 0, 0.25)
	b:Bench(42, -30, 0, 0.25)
	for _, x in { -48, 30, 48 } do
		b:Tree(x, -46.5, 0.9, rng)
	end
	b:FlowerBed(-16, -25, 12, 3, rng, nil, 0.25)
	b:FlowerBed(16, -25, 12, 3, rng, nil, 0.25)
end

local function bed(b: Kit.Kit, x: number, z: number, yaw: number, color: Color3)
	local d = b:At(x, FLOOR, z, yaw)
	d:Box(0, 0.8, 0, 4.4, 0.6, 8, C.Metal)
	d:Box(0, 1.4, 0, 4.2, 0.9, 7.8, C.White, Mat.Fabric)
	d:Box(0, 1.6, -1.2, 4.4, 0.9, 5.2, color, Mat.Fabric, { Ghost = true })
	d:Box(0, 2.3, 3, 3, 0.6, 1.4, C.White, Mat.Fabric, { Ghost = true })
	d:Box(0, 0, 4, 4.4, 4, 0.3, C.Sky)
end

local function hospital(map: Kit.Kit)
	local area = WorldLayout.Areas.hospital
	local b = map:Sub("Hospital", CFrame.new(area.Center + Vector3.new(0, 0, -13)) * CFrame.Angles(0, math.pi, 0))
	b:Box(0, -1, -13.5, 99, 1.25, 79, C.Walk, Mat.Concrete, { Name = "Forecourt", Shadow = false })
	local W, D, H = 84, 42, 14
	Buildings.Shell(b, {
		W = W, D = D, H = H, Wall = C.White, Trim = C.Teal, Roof = "Flat", RoofColor = C.Mint, DoorW = 14,
		Floor = C.White, FloorMaterial = Mat.Marble, SideWindows = 3, Sign = "🏥 Krankenhaus", SignColor = C.Teal,
		Awning = { C.Mint, C.White },
		Lamps = { Vector3.new(-28, 0, 0), Vector3.new(0, 0, -8), Vector3.new(28, 0, 0), Vector3.new(0, 0, 12) },
	})
	-- upper storey with a big glowing heart
	b:Box(0, 15.5, 6, 54, 12, 26, C.White)
	b:Box(0, 27.5, 6, 56, 1, 28, C.Mint)
	for i = 1, 6 do
		if i ~= 3 and i ~= 4 then
			b:Box((i - 3.5) * 8.6, 18.5, -7.1, 5.4, 6, 0.4, C.Glass, Mat.Glass, { Ghost = true })
		end
	end
	for _, side in { -1, 1 } do
		b:Cyl(side * 1.9, 21.6, -7.4, 2.7, 0.8, C.Pink, Mat.Neon, { Rot = FLAT, Ghost = true, Name = "NeonLine" })
	end
	b:Box(0, 19.2, -7.4, 5.4, 5.4, 0.8, C.Pink, Mat.Neon, { Rot = CFrame.Angles(0, 0, math.pi / 4), Ghost = true, Name = "NeonLine" })

	-- reception
	b:Box(0, FLOOR, -6, 12, 0.08, 28, C.Mint, Mat.Fabric, { Ghost = true })
	Buildings.Counter(b, 0, 2, 14, C.Teal, C.White)
	b:Npc("nurse", 0, FLOOR, 5, 0)
	b:Sign("Anmeldung", 0, FLOOR + 9, 2, 10, 1.8, 0, C.Teal)
	for _, side in { -1, 1 } do
		b:Wall(side * 14, -D / 2 + 1, side * 14, D / 2 - 1, FLOOR, H, 0.8, C.Mint, nil, { { C = 9, W = 8, Y0 = 0, Y1 = 9 } })
		for i = 0, 1 do -- waiting chairs
			local x, z = side * (9 + i * 2.6), -17.4
			b:Box(x, FLOOR, z, 2.2, 1.6, 2.2, C.Sky)
			b:Box(x, FLOOR + 1.6, z - 1, 2.2, 2, 0.3, C.Sky)
			b:At(x, FLOOR, z, 180):Seat(0, 1.6, 0, 2, 2)
		end
		Buildings.PlantPot(b, side * 11.6, 17.5)
	end
	b:Sign("🛏️ Station", -13.4, FLOOR + 9.4, -11.5, 6, 1.5, -90, C.Purple)
	b:Sign("🩺 Behandlung", 13.4, FLOOR + 9.4, -11.5, 6.4, 1.5, 90, C.Coral)
	-- ward: six beds
	for i = 0, 2 do
		bed(b, -20 - i * 8, 15.4, 0, Kit.Rainbow[i + 1])
		bed(b, -22 - i * 7.4, -14.6, 180, Kit.Rainbow[i + 4])
		if i < 2 then
			b:Box(-24 - i * 8, FLOOR, 15, 0.3, 7.6, 9, C.Sky, Mat.Fabric, { T = 0.25, Shadow = false })
		end
	end
	-- treatment room
	b:Box(28, FLOOR, 6, 5, 2.8, 9, C.Teal)
	b:Box(28, FLOOR + 2.8, 6, 4.6, 0.6, 8.6, C.White, Mat.Fabric)
	b:Cyl(28, FLOOR + 9, 6, 2.4, 0.6, C.Glow, Mat.Neon, { Ghost = true })
	b:Cyl(28, FLOOR + 9.6, 6, 0.3, 4.4, C.Metal, Mat.Metal, { Ghost = true })
	b:Npc("doctor", 28, FLOOR, 13, 0)
	b:Interact("Need", "sick", 28, FLOOR + 4, 1, { Prompt = "Behandeln lassen", Object = "Behandlungsliege" })
	b:Box(39.4, FLOOR, 0, 2.4, 8, 16, C.White)
	for i = 1, 5 do
		b:Cyl(38, FLOOR + 3 + i % 2 * 2.4, -7 + i * 2.6, 0.5, 1.4, Kit.Rainbow[i], nil, { Ghost = true })
	end
	b:Sign("Lächeln hilft immer 😊", 28, FLOOR + 5, 19.6, 14, 3, 0, C.Coral)
	b:Box(18, FLOOR, 17, 3, 6, 3, C.Sky) -- scale
	b:Cyl(18, FLOOR + 4, 15.3, 1, 0.3, C.White, nil, { Rot = FLAT, Ghost = true })

	-- ambulance and garden
	local v = b:Sub("Ambulance", CFrame.new(34, 0.25, -36) * CFrame.Angles(0, math.rad(90), 0))
	v:Box(0, 1, 2, 7, 6.4, 11, C.White)
	v:Box(0, 1, -5.6, 7, 3.4, 4.4, C.White)
	v:Wedge(0, 4.4, -4.6, 6.6, 3, 2.6, C.Glass, Mat.Glass)
	v:Box(0, 3, 2, 7.1, 0.8, 11.1, C.Pink, nil, { Ghost = true })
	v:Box(-1.6, 7.4, -1.6, 2, 0.8, 1.2, C.Blue, Mat.Neon, { Ghost = true })
	v:Box(1.6, 7.4, -1.6, 2, 0.8, 1.2, C.Red, Mat.Neon, { Ghost = true })
	for _, x in { -3.3, 3.3 } do
		for _, z in { -4.6, 4.6 } do
			v:Cyl(x, 0.25, z, 1.35, 1, C.Dark, nil, { Rot = CFrame.Angles(0, 0, math.pi / 2) })
		end
	end
	local rng = Random.new(31)
	for _, x in { -44, -30, -16, 14 } do
		b:Tree(x, -47, 0.85, rng, if x == -30 then Kit.Tints.Cherry else nil)
	end
	b:FlowerBed(-30, -30, 14, 4, rng, { C.Pink, C.White, C.Lilac }, 0.25)
	b:Bench(-20, -38, 0, 0.25)
	b:Bench(-38, -38, 0, 0.25)
end

function Civic.Build(map: Kit.Kit)
	school(map)
	hospital(map)
end

return Civic
