--!strict
-- Bikes and scooters. Poses: "Ride" = pedalling, "Scooter" = standing with hands on the bar, "Sit" = seated.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit

local V = Vector3.new
local METAL = Enum.Material.Metal

-- Fork, stem and handle bar turn together with the front wheel around its centre.
local function fork(k: Kit, wheel: Vector3, top: Vector3, barWidth: number, painted: boolean, gap: number)
	k:Joint("Fork", "Steer", wheel)
	local color = if painted then nil else Kit.METAL
	for _, side in { -gap, gap } do
		k:Tube(wheel + V(side, 0, 0), V(side, wheel.Y + 1.7, wheel.Z + 0.35), 0.2, { C = color, J = "Fork" })
	end
	k:Box(V(gap * 2 + 0.2, 0.2, 0.35), V(0, wheel.Y + 1.7, wheel.Z + 0.38), { C = color, J = "Fork" })
	k:Tube(V(0, wheel.Y + 1.7, wheel.Z + 0.38), top, 0.26, { C = color, J = "Fork" })
	local half = barWidth / 2
	k:Tube(top + V(-half, 0.1, 0.35), top + V(-0.3, 0, 0), 0.18, { C = Kit.METAL, M = METAL, J = "Fork" })
	k:Tube(top + V(half, 0.1, 0.35), top + V(0.3, 0, 0), 0.18, { C = Kit.METAL, M = METAL, J = "Fork" })
	k:Tube(top + V(-0.32, 0, 0), top + V(0.32, 0, 0), 0.2, { C = Kit.METAL, M = METAL, J = "Fork" })
	for _, side in { -1, 1 } do
		k:Tube(top + V(side * half, 0.1, 0.35), top + V(side * (half + 0.55), 0.1, 0.6), 0.3, { C = Kit.DARK, M = Enum.Material.Rubber, J = "Fork" })
	end
	k:Cyl(0.3, 0.45, top + V(0, -0.25, -0.35), "Z", { C = Kit.LAMP, M = Enum.Material.Neon, J = "Fork" })
end

local function pedals(k: Kit, pos: Vector3)
	k:Joint("Crank", "Crank", pos, nil, { Radius = 1.4 })
	k:Cyl(0.16, 1, pos + V(0.25, 0, 0), "X", { C = Kit.METAL, M = METAL, J = "Crank" })
	k:Tube(pos + V(-0.5, 0, 0), pos + V(0.5, 0, 0), 0.2, { C = Kit.METAL, J = "Crank" })
	for _, side in { -1, 1 } do
		k:Tube(pos + V(side * 0.5, 0, 0), pos + V(side * 0.5, side * 0.75, 0), 0.16, { C = Kit.METAL, J = "Crank" })
		k:Box(V(0.6, 0.14, 0.45), pos + V(side * 0.85, side * 0.75, 0), { C = Kit.DARK, J = "Crank" })
	end
end

local function saddle(k: Kit, y: number, z: number, color: Color3)
	k:Box(V(0.55, 0.28, 0.9), V(0, y - 0.14, z - 0.35), { C = color })
	k:Box(V(1, 0.32, 0.8), V(0, y - 0.14, z + 0.25), { C = color })
end

local function fender(k: Kit, wheel: Vector3, r: number, joint: string?)
	for i = 0, 4 do
		local a = math.rad(35 + i * 27)
		local b = math.rad(35 + (i + 1) * 27)
		k:Tube(wheel + V(0, math.sin(a) * r, -math.cos(a) * r), wheel + V(0, math.sin(b) * r, -math.cos(b) * r), 0.34, { J = joint, P = -0.1 })
	end
end

local Bikes: { [string]: (Kit) -> () } = {}

function Bikes.veh_bike(k)
	k.Pose = "Ride"
	local front, rear = V(0, 1.4, -2.5), V(0, 1.4, 2.3)
	k:Chassis(V(1.2, 1.7, 5.4), 1.1, 28)
	k:Wheel("WheelF", front, 1.4, 0.26, "Bike", true)
	k:Wheel("WheelB", rear, 1.4, 0.26, "Bike", false)
	fork(k, front, V(0, 4.5, -1.6), 1.7, true, 0.24)
	local crank, head, post = V(0, 1.3, 0.1), V(0, 3.3, -2), V(0, 3, 0.75)
	-- low step-through frame: one big curved tube
	k:Tube(head, V(0, 1.7, -1), 0.32)
	k:Tube(V(0, 1.7, -1), crank, 0.32)
	k:Tube(crank, V(0, 3.4, 0.9), 0.26)
	k:Tube(post, rear + V(0.24, 0, 0), 0.16)
	k:Tube(post, rear + V(-0.24, 0, 0), 0.16)
	k:Tube(crank, rear + V(0.24, 0, 0), 0.16)
	k:Tube(crank, rear + V(-0.24, 0, 0), 0.16)
	fender(k, rear, 1.62)
	fender(k, front, 1.62, "Fork")
	pedals(k, crank)
	saddle(k, 3.6, 0.95, Kit.LEATHER)
	-- wicker basket with flowers
	k:Box(V(1.7, 1, 1.1), V(0, 3.75, -2.9), { C = Color3.fromRGB(205, 160, 105), M = Enum.Material.Fabric, J = "Fork" })
	k:Box(V(1.5, 0.1, 0.9), V(0, 4.26, -2.9), { C = Color3.fromRGB(110, 170, 90), M = Enum.Material.Grass, J = "Fork" })
	for i, c in { Color3.fromRGB(255, 120, 150), Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 255, 255) } do
		k:Ball(V(0.42, 0.42, 0.42), V(-0.9 + i * 0.45, 4.45, -2.9 + (i % 2) * 0.25), { C = c, J = "Fork" })
	end
	-- luggage rack and rear light
	k:Box(V(0.9, 0.12, 1.5), V(0, 3.1, 2.3), { C = Kit.METAL, M = METAL })
	k:Box(V(0.4, 0.3, 0.12), V(0, 2.9, 3.1), { C = Kit.TAIL, M = Enum.Material.Neon })
	k:Seat(0, 3.6, 0.95, true)
end

function Bikes.veh_bmx(k)
	k.Pose = "Ride"
	local front, rear = V(0, 1.15, -2.1), V(0, 1.15, 1.9)
	k:Chassis(V(1.2, 1.7, 4.6), 1, 26)
	k:Wheel("WheelF", front, 1.15, 0.42, "Bike", true, Color3.fromRGB(255, 122, 89))
	k:Wheel("WheelB", rear, 1.15, 0.42, "Bike", false, Color3.fromRGB(255, 122, 89))
	fork(k, front, V(0, 4.4, -1.4), 2, false, 0.32)
	local crank, head, post = V(0, 1.2, 0.1), V(0, 2.9, -1.65), V(0, 2.4, 0.7)
	k:Tube(head, crank, 0.36)
	k:Tube(V(0, 3.2, -1.6), post, 0.3)
	k:Tube(crank, V(0, 3, 0.85), 0.28)
	for _, s in { -0.3, 0.3 } do
		k:Tube(post, rear + V(s, 0, 0), 0.2)
		k:Tube(crank, rear + V(s, 0, 0), 0.2)
	end
	pedals(k, crank)
	saddle(k, 3.2, 0.95, Kit.DARK)
	-- axle pegs, number plate, bar pad
	for _, at in { rear } do
		k:Cyl(1.9, 0.24, at, "X", { C = Kit.METAL, M = METAL })
	end
	k:Cyl(1.9, 0.24, front, "X", { C = Kit.METAL, M = METAL, J = "Fork" })
	k:Box(V(1.2, 1, 0.12), V(0, 3.75, -2.05), { C = Kit.CREAM, J = "Fork", R = V(-12, 0, 0) })
	k:Box(V(0.2, 0.65, 0.14), V(0.1, 3.75, -2.08), { C = Kit.TAIL, J = "Fork", R = V(-12, 0, 0) })
	k:Cyl(1.3, 0.4, V(0, 4.45, -1.35), "X", { P = 0.2, J = "Fork" })
	k:Seat(0, 3.2, 0.95, true)
end

function Bikes.veh_cargobike(k)
	k.Pose = "Ride"
	local front, rear = V(0, 1.05, -5), V(0, 1.4, 3)
	k:Chassis(V(2, 1.8, 8.6), 1, 38)
	k:Wheel("WheelF", front, 1.05, 0.32, "Bike", true)
	k:Wheel("WheelB", rear, 1.4, 0.3, "Bike", false)
	k:Joint("Fork", "Steer", front)
	for _, s in { -0.28, 0.28 } do
		k:Tube(front + V(s, 0, 0), V(s, 2.5, -4.6), 0.2, { C = Kit.METAL, J = "Fork" })
	end
	k:Box(V(0.8, 0.22, 0.4), V(0, 2.5, -4.6), { C = Kit.METAL, J = "Fork" })
	-- long low frame
	k:Tube(V(0, 2.6, -4.5), V(0, 0.95, -3.4), 0.34)
	k:Tube(V(0, 0.95, -3.4), V(0, 1.2, 0.8), 0.36)
	k:Tube(V(0, 1.2, 0.8), V(0, 3.4, 1.6), 0.28)
	k:Tube(V(0, 1.1, -0.3), V(0, 3.4, -0.6), 0.3)
	for _, s in { -0.26, 0.26 } do
		k:Tube(V(0, 2.8, 1.4), rear + V(s, 0, 0), 0.18)
		k:Tube(V(0, 1.2, 0.8), rear + V(s, 0, 0), 0.18)
	end
	fender(k, rear, 1.62)
	pedals(k, V(0, 1.3, 0.8))
	saddle(k, 3.6, 1.7, Kit.LEATHER)
	-- upright bar behind the box (turns a little with the wheel)
	k:Joint("Bar", "Steer", V(0, 3.4, -0.6))
	k:Tube(V(0, 3.4, -0.6), V(0, 4.6, -0.75), 0.22, { C = Kit.METAL, M = METAL, J = "Bar" })
	k:Tube(V(-1.2, 4.6, -0.75), V(1.2, 4.6, -0.75), 0.2, { C = Kit.METAL, M = METAL, J = "Bar" })
	for _, s in { -1.2, 1.2 } do
		k:Tube(V(s, 4.6, -0.75), V(s, 4.6, -0.1), 0.3, { C = Kit.DARK, J = "Bar" })
	end
	-- wooden box with a bench for one passenger
	local wood = { C = Color3.fromRGB(214, 170, 112), M = Enum.Material.WoodPlanks } :: Kit.Opts
	k:Box(V(2.8, 0.2, 3), V(0, 1.45, -2.4), wood)
	k:Box(V(0.2, 1.7, 3), V(-1.4, 2.25, -2.4), wood)
	k:Box(V(0.2, 1.7, 3), V(1.4, 2.25, -2.4), wood)
	k:Box(V(3, 1.9, 0.2), V(0, 2.35, -0.95), wood)
	k:Box(V(3, 1.3, 0.2), V(0, 2.05, -3.9), wood)
	k:Box(V(3.1, 0.18, 0.34), V(0, 2.75, -3.9), {})
	k:Box(V(0.34, 0.18, 3.1), V(-1.4, 3.15, -2.4), {})
	k:Box(V(0.34, 0.18, 3.1), V(1.4, 3.15, -2.4), {})
	k:Box(V(2.4, 0.4, 1.2), V(0, 1.8, -1.7), { C = Kit.CREAM, M = Enum.Material.Fabric })
	k:Cyl(0.3, 0.5, V(0, 2.2, -4.05), "Z", { C = Kit.LAMP, M = Enum.Material.Neon })
	k:Seat(0, 3.6, 1.7, true)
	k:Seat(0, 2, -1.8)
end

local function kickScooter(k: Kit, electric: boolean)
	k.Pose = "Scooter"
	local r = if electric then 0.75 else 0.6
	local front, rear = V(0, r, -2.5), V(0, r, 2.1)
	k:Chassis(V(1.2, 1.7, 5), 0.9, 24)
	k:Wheel("WheelF", front, r, 0.4, "Car", true)
	k:Wheel("WheelB", rear, r, 0.4, "Car", false)
	k:Joint("Fork", "Steer", front)
	for _, s in { -0.34, 0.34 } do
		k:Tube(front + V(s, 0, 0), V(s, r + 0.85, -2.45), 0.18, { C = Kit.METAL, J = "Fork" })
	end
	k:Box(V(0.9, 0.24, 0.5), V(0, r + 0.9, -2.45), { J = "Fork" })
	k:Tube(V(0, r + 0.9, -2.45), V(0, 4.3, -1.95), if electric then 0.4 else 0.26, { C = if electric then Kit.DARK else Kit.METAL, J = "Fork" })
	k:Tube(V(-1.15, 4.3, -1.95), V(1.15, 4.3, -1.95), 0.2, { C = Kit.METAL, M = METAL, J = "Fork" })
	for _, s in { -1, 1 } do
		k:Tube(V(s * 1.1, 4.3, -1.95), V(s * 1.65, 4.3, -1.85), 0.32, { J = "Fork", P = -0.15 })
	end
	-- deck, neck
	local deckY = if electric then 1.05 else 0.8
	k:Box(V(1.3, if electric then 0.45 else 0.22, 3.6), V(0, deckY, 0), {})
	k:Box(V(1.1, 0.06, 3.3), V(0, deckY + (if electric then 0.25 else 0.14), 0), { C = Kit.DARK, M = Enum.Material.Rubber })
	k:Tube(V(0, deckY, -1.7), V(0, r + 1.3, -2.3), 0.36, {})
	k:Box(V(0.6, 0.14, 1), V(0, r * 2 + 0.12, 2.15), { P = -0.2, R = V(-8, 0, 0) })
	if electric then
		k:Box(V(0.9, 0.55, 0.12), V(0, 4.55, -2.05), { C = Kit.DARK, J = "Fork" })
		k:Box(V(0.7, 0.36, 0.06), V(0, 4.56, -1.98), { C = Color3.fromRGB(120, 255, 210), M = Enum.Material.Neon, J = "Fork" })
		k:Cyl(0.24, 0.5, V(0, 3.7, -2.3), "Z", { C = Kit.LAMP, M = Enum.Material.Neon, J = "Fork" })
		for _, s in { -0.68, 0.68 } do
			k:Box(V(0.08, 0.12, 3.4), V(s, deckY, 0), { C = Color3.fromRGB(120, 255, 210), M = Enum.Material.Neon })
		end
		k:Box(V(0.7, 0.2, 0.1), V(0, 1.75, 2.75), { C = Kit.TAIL, M = Enum.Material.Neon })
	else
		-- streamers and a bell
		for i = -1, 1 do
			k:Box(V(0.06, 0.8, 0.12), V(1.72, 3.95, -1.85 + i * 0.12), { C = Color3.fromHSV(0.5 + i * 0.2, 0.5, 1), J = "Fork", R = V(i * 12, 0, 8) })
			k:Box(V(0.06, 0.8, 0.12), V(-1.72, 3.95, -1.85 + i * 0.12), { C = Color3.fromHSV(0.5 + i * 0.2, 0.5, 1), J = "Fork", R = V(i * 12, 0, -8) })
		end
		k:Ball(V(0.36, 0.36, 0.36), V(0.55, 4.5, -1.95), { C = Color3.fromRGB(255, 214, 90), J = "Fork" })
	end
	-- for standing poses the surface is where the feet are
	k:Seat(0, deckY + 0.28, 0.3, true)
end

function Bikes.veh_scooter(k)
	kickScooter(k, false)
end

function Bikes.veh_escooter(k)
	kickScooter(k, true)
end

function Bikes.veh_moped(k)
	local front, rear = V(0, 0.95, -2.7), V(0, 0.95, 2.2)
	k:Chassis(V(1.8, 1.9, 5.6), 0.95, 34)
	k:Wheel("WheelF", front, 0.95, 0.55, "Car", true, Kit.CREAM)
	k:Wheel("WheelB", rear, 0.95, 0.55, "Car", false, Kit.CREAM)
	k:Joint("Fork", "Steer", front)
	k:Tube(front + V(-0.42, 0, 0), V(-0.2, 2.2, -2.45), 0.2, { C = Kit.METAL, J = "Fork" })
	k:Tube(front + V(0.42, 0, 0), V(0.2, 2.2, -2.45), 0.2, { C = Kit.METAL, J = "Fork" })
	k:Egg(V(1, 0.9, 2), V(0, 1.75, -2.75), { J = "Fork" })
	k:Tube(V(0, 2.1, -2.45), V(0, 4.1, -1.95), 0.5, { J = "Fork" })
	k:Egg(V(1.3, 1, 1), V(0, 4.15, -2.05), { J = "Fork" })
	k:Cyl(0.3, 0.75, V(0, 4.2, -2.5), "Z", { C = Kit.LAMP, M = Enum.Material.Neon, J = "Fork" })
	k:Tube(V(-1.4, 4.35, -1.7), V(1.4, 4.35, -1.7), 0.18, { C = Kit.METAL, M = METAL, J = "Fork" })
	for _, s in { -1, 1 } do
		k:Tube(V(s * 1.1, 4.35, -1.7), V(s * 1.6, 4.35, -1.6), 0.32, { C = Kit.LEATHER, J = "Fork" })
		k:Tube(V(s * 1, 4.35, -1.75), V(s * 1.35, 5.2, -1.9), 0.09, { C = Kit.METAL, J = "Fork" })
		k:Cyl(0.12, 0.6, V(s * 1.38, 5.3, -1.9), "Z", { C = Kit.METAL, M = METAL, J = "Fork" })
	end
	-- leg shield, floor board, rounded tail
	k:Box(V(2.2, 2.5, 0.25), V(0, 2.4, -1.75), { R = V(12, 0, 0) })
	k:Cyl(0.26, 2.2, V(0, 3.55, -1.5), "Z", { R = V(12, 90, 0) })
	k:Box(V(2, 0.25, 2.2), V(0, 1.15, -0.7), { P = -0.12 })
	k:Box(V(1.7, 0.06, 1.8), V(0, 1.3, -0.7), { C = Kit.DARK, M = Enum.Material.Rubber })
	k:Box(V(1.5, 1.5, 1), V(0, 2, 0.6), {})
	k:Egg(V(2, 2.1, 3.6), V(0, 1.95, 1.9), {})
	k:Box(V(1.3, 0.5, 2.9), V(0, 3, 1.35), { C = Kit.LEATHER })
	k:Cyl(1.3, 0.5, V(0, 3, -0.1), "X", { C = Kit.LEATHER })
	k:Cyl(0.2, 0.6, V(0, 2.3, 3.62), "Z", { C = Kit.TAIL, M = Enum.Material.Neon })
	k:Tube(V(0.75, 0.85, 1), V(0.95, 0.95, 3.2), 0.32, { C = Kit.METAL, M = METAL })
	k:Box(V(1.1, 0.9, 1), V(0, 3.7, 3.35), { P = 0.25 })
	k:Box(V(1.2, 0.15, 1.1), V(0, 4.2, 3.35), { P = -0.15 })
	k:Seat(0, 3.25, 0.5, true)
	k:Seat(0, 3.25, 2)
end

return Bikes
