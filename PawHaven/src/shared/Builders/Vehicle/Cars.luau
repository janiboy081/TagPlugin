--!strict
-- Cars. body() lays the tub (front block, rear block, doors, floor), cabin() the glass house on top of it.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit

local V = Vector3.new
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon

type Body = {
	W: number, -- width
	L: number, -- length, centred on Z = 0
	Low: number, -- underside
	Belt: number, -- upper edge of the doors
	Hood: number, -- Z where the front block ends
	Trunk: number, -- Z where the rear block starts
	HoodY: number?, -- upper edge of the front block (default Belt)
	TrunkY: number?,
}

local function body(k: Kit, b: Body)
	local front, rear = -b.L / 2, b.L / 2
	local hoodY, trunkY = b.HoodY or b.Belt, b.TrunkY or b.Belt
	k:Box(V(b.W, hoodY - b.Low, b.Hood - front), V(0, (hoodY + b.Low) / 2, (b.Hood + front) / 2), {})
	k:Box(V(b.W, trunkY - b.Low, rear - b.Trunk), V(0, (trunkY + b.Low) / 2, (rear + b.Trunk) / 2), {})
	local length, mid = b.Trunk - b.Hood, (b.Trunk + b.Hood) / 2
	for _, s in { -1, 1 } do
		k:Box(V(0.4, b.Belt - b.Low, length), V(s * (b.W / 2 - 0.2), (b.Belt + b.Low) / 2, mid), { P = 0.06 })
		k:Box(V(0.14, 0.16, 0.8), V(s * (b.W / 2 + 0.04), b.Belt - 0.55, mid + 0.6), { C = Kit.METAL, M = METAL }) -- handle
	end
	k:Box(V(b.W - 0.6, 0.35, b.L - 0.8), V(0, b.Low + 0.12, 0), { C = Kit.DARK })
	-- bumpers
	k:Box(V(b.W + 0.3, 0.5, 0.5), V(0, b.Low + 0.35, front - 0.1), { C = Kit.METAL, M = METAL })
	k:Box(V(b.W + 0.3, 0.5, 0.5), V(0, b.Low + 0.35, rear + 0.1), { C = Kit.METAL, M = METAL })
end

-- Glass house between z0 (foot of the windscreen) and z1 (rear), roof at `top`.
local function cabin(k: Kit, w: number, belt: number, top: number, z0: number, z1: number, rake: number, rearRake: number, roofShade: number?)
	local h = top - belt
	local glass: Kit.Opts = { C = Kit.GLASS, T = 0.6, M = Enum.Material.Glass }
	local function pane(z: number, lean: number)
		local length = math.sqrt(h * h + lean * lean)
		k:Box(V(w - 0.5, length, 0.14), V(0, belt + h / 2, z + lean / 2), {
			C = glass.C, T = glass.T, M = glass.M,
			R = V(math.deg(math.atan2(lean, h)), 0, 0),
		})
		for _, s in { -1, 1 } do
			local x = s * (w / 2 - 0.2)
			k:Tube(V(x, belt, z), V(x, top, z + lean), 0.3, { P = roofShade or 0 })
		end
	end
	pane(z0, rake)
	pane(z1, -rearRake)
	local r0, r1 = z0 + rake, z1 - rearRake
	k:Box(V(w, 0.35, r1 - r0 + 0.5), V(0, top + 0.1, (r0 + r1) / 2), { P = roofShade or 0 })
	for _, s in { -1, 1 } do
		k:Box(V(0.12, h, r1 - r0), V(s * (w / 2 - 0.2), belt + h / 2, (r0 + r1) / 2), glass)
		k:Box(V(0.3, h, 0.3), V(s * (w / 2 - 0.2), belt + h / 2, (r0 + r1) / 2), { P = roofShade or 0 })
		k:Box(V(0.6, 0.45, 0.35), V(s * (w / 2 + 0.3), belt + 0.35, z0 + 0.9), { P = -0.1 }) -- mirror
	end
end

local function plate(k: Kit, y: number, z: number)
	k:Box(V(1.6, 0.5, 0.08), V(0, y, z), { C = Kit.CREAM })
	k:Box(V(1.2, 0.16, 0.1), V(0, y, z), { C = Kit.DARK })
end

local Cars: { [string]: (Kit) -> () } = {}

function Cars.veh_smallcar(k)
	k:Chassis(V(6.4, 2.4, 10), 1.1, 60)
	k:CarWheels(3, -3.2, 3.2, 1.15, 0.9, nil, Kit.CREAM)
	body(k, { W = 6.6, L = 10, Low = 1, Belt = 3.1, Hood = -2, Trunk = 3 })
	-- round nose with friendly eyes
	k:Cyl(6.6, 2.1, V(0, 2.05, -5), "X", {})
	k:Egg(V(6.2, 1.3, 3.4), V(0, 3.05, -3.6), { P = 0.05 })
	cabin(k, 6.4, 3.1, 6.1, -2.1, 4.2, 1, 0.9, 0.55)
	k:Lamps(1.9, 2.75, -5.75, 1.25, Kit.LAMP)
	for _, s in { -1, 1 } do
		k:Ball(V(0.42, 0.42, 0.42), V(s * 1.9, 2.75, -5.95), { C = Kit.DARK })
	end
	for i = -2, 2 do -- smile
		k:Box(V(0.55, 0.14, 0.1), V(i * 0.5, 1.75 + math.abs(i) * 0.09, -6.06), { C = Kit.DARK, R = V(0, 0, i * 9) })
	end
	k:Lamps(2.6, 2.4, 5.05, 0.7, Kit.TAIL)
	plate(k, 1.9, 5.1)
	for _, x in { -1.5, 1.5 } do
		k:Cushion(x, 1.9, 0.9, 2.2)
	end
	k:SteeringWheel(-1.5, 3.4, -0.9)
	k:Seat(-1.5, 1.9, 0.9, true)
	k:Seat(1.5, 1.9, 0.9)
end

function Cars.veh_buggy(k)
	k:Chassis(V(6.4, 2.2, 10), 1.3, 55)
	for _, side in { -1, 1 } do
		k:Wheel("WheelF" .. side, V(side * 3.4, 1.3, -3.7), 1.3, 1.1, "Car", true, Color3.fromRGB(255, 240, 200))
		k:Wheel("WheelB" .. side, V(side * 3.5, 1.55, 3.3), 1.55, 1.5, "Car", false, Color3.fromRGB(255, 240, 200))
		k:Tube(V(side * 1.6, 1.7, -3.2), V(side * 3, 1.35, -3.7), 0.25, { C = Kit.METAL, M = METAL })
		k:Tube(V(side * 1.6, 1.9, 2.8), V(side * 3, 1.55, 3.3), 0.3, { C = Kit.METAL, M = METAL })
		k:Egg(V(1.5, 0.35, 3), V(side * 3.4, 2.85, -3.7), { P = -0.08 })
		k:Egg(V(1.9, 0.35, 3.4), V(side * 3.5, 3.35, 3.3), { P = -0.08 })
	end
	k:Box(V(4.6, 1.3, 7.6), V(0, 1.75, 0), {})
	k:Wedge(V(4.6, 1.3, 2.2), V(0, 1.75, -4.9), { P = 0.06 })
	k:Box(V(4.4, 0.9, 1.6), V(0, 2.8, -3), { P = 0.06 })
	-- roll cage
	for _, s in { -1, 1 } do
		local x = s * 2.3
		k:Tube(V(x, 2.6, -2.2), V(x, 6, -0.4), 0.32, { C = Kit.CREAM })
		k:Tube(V(x, 6, -0.4), V(x, 6.1, 2.4), 0.32, { C = Kit.CREAM })
		k:Tube(V(x, 6.1, 2.4), V(x, 2.4, 3.6), 0.32, { C = Kit.CREAM })
		k:Tube(V(x, 2.4, 1.9), V(x, 6.1, 2.2), 0.24, { C = Kit.CREAM })
	end
	k:Tube(V(-2.3, 6, -0.4), V(2.3, 6, -0.4), 0.32, { C = Kit.CREAM })
	k:Tube(V(-2.3, 6.1, 2.4), V(2.3, 6.1, 2.4), 0.32, { C = Kit.CREAM })
	k:Box(V(4.8, 0.1, 2.9), V(0, 6.3, 1), { M = Enum.Material.Fabric, P = 0.25 })
	for i = -1, 1 do
		k:Cyl(0.4, 0.75, V(i * 1.2, 6.6, -0.5), "Z", { C = Kit.LAMP, M = NEON })
	end
	k:Lamps(1.4, 2.5, -3.95, 0.9, Kit.LAMP)
	k:Lamps(1.6, 2.2, 3.85, 0.5, Kit.TAIL)
	-- engine and surf board at the back
	k:Box(V(2.2, 1.2, 1.4), V(0, 2.9, 3.5), { C = Kit.METAL, M = METAL })
	k:Tube(V(-0.8, 2.6, 4.2), V(-0.8, 4, 4.8), 0.32, { C = Kit.METAL, M = METAL })
	k:Tube(V(0.8, 2.6, 4.2), V(0.8, 4, 4.8), 0.32, { C = Kit.METAL, M = METAL })
	k:Egg(V(1.6, 0.25, 6.4), V(0, 6.65, 1.3), { C = Color3.fromRGB(90, 210, 220) })
	for _, x in { -1.15, 1.15 } do
		k:Cushion(x, 2.6, 0.7, 1.9, Kit.DARK, 2)
	end
	k:SteeringWheel(-1.15, 3.9, -1.1)
	k:Seat(-1.15, 2.6, 0.7, true)
	k:Seat(1.15, 2.6, 0.7)
end

function Cars.veh_van(k)
	k:Chassis(V(6.8, 3, 13), 1.2, 75)
	k:CarWheels(3.1, -4.2, 4, 1.2, 0.95, nil, Kit.CREAM)
	body(k, { W = 7, L = 13, Low = 1.1, Belt = 3.5, Hood = -4.9, Trunk = 5.4 })
	k:Cyl(7, 2.4, V(0, 2.3, -6.4), "X", {})
	-- two-tone: cream upper half
	cabin(k, 6.8, 3.5, 6.6, -6, 6.3, 0.9, 0.3, 0.7)
	k:Box(V(7.08, 0.3, 12.6), V(0, 3.45, 0), { C = Kit.CREAM })
	for _, z in { -1.5, 3 } do
		for _, s in { -1, 1 } do
			k:Box(V(0.35, 3.1, 0.5), V(s * 3.2, 5, z), { P = 0.7 })
		end
	end
	-- flower emblem on the nose
	k:Cyl(0.16, 0.7, V(0, 2.5, -7.62), "Z", { C = Color3.fromRGB(255, 214, 90) })
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		k:Cyl(0.12, 0.62, V(math.cos(a) * 0.6, 2.5 + math.sin(a) * 0.6, -7.6), "Z", { C = Kit.CREAM })
	end
	k:Lamps(2.5, 2.5, -7.5, 1.1, Kit.LAMP)
	k:Lamps(2.9, 2.6, 6.55, 0.7, Kit.TAIL)
	plate(k, 2, 6.55)
	-- roof rack with luggage
	for _, s in { -1, 1 } do
		k:Tube(V(s * 2.6, 7.1, -2.5), V(s * 2.6, 7.1, 5), 0.18, { C = Kit.METAL, M = METAL })
	end
	k:Box(V(2.4, 1, 1.6), V(-1, 7.5, 1), { C = Kit.LEATHER, M = Enum.Material.Fabric })
	k:Box(V(1.8, 0.8, 2.2), V(1.4, 7.4, 2.8), { C = Color3.fromRGB(255, 150, 120), M = Enum.Material.Fabric })
	k:Cyl(3, 0.9, V(0.3, 7.4, -1.2), "X", { C = Color3.fromRGB(110, 180, 110), M = Enum.Material.Fabric })
	for _, z in { -2.6, 2 } do
		k:Cushion(-1.6, 2.2, z, 2.4)
		k:Cushion(1.6, 2.2, z, 2.4)
	end
	k:SteeringWheel(-1.6, 3.9, -4.4)
	k:Seat(-1.6, 2.2, -2.6, true)
	k:Seat(1.6, 2.2, -2.6)
	k:Seat(-1.6, 2.2, 2)
	k:Seat(1.6, 2.2, 2)
end

function Cars.veh_pickup(k)
	k:Chassis(V(6.8, 2.8, 14), 1.5, 75)
	k:CarWheels(3.2, -4.5, 4.4, 1.5, 1.1)
	body(k, { W = 7, L = 14, Low = 1.5, Belt = 3.8, Hood = -3, Trunk = 6.7 })
	-- hood scoop, grille
	k:Box(V(3, 0.35, 2.4), V(0, 3.95, -5), { P = -0.15 })
	k:Box(V(4, 1, 0.16), V(0, 2.9, -7.04), { C = Kit.DARK })
	for i = -3, 3 do
		k:Box(V(0.16, 0.9, 0.12), V(i * 0.55, 2.9, -7.12), { C = Kit.METAL, M = METAL })
	end
	k:Lamps(2.7, 3, -7.05, 1, Kit.LAMP)
	k:Lamps(3, 2.8, 7.05, 0.7, Kit.TAIL)
	cabin(k, 6.8, 3.8, 7, -3.1, 1.3, 1, 0.2)
	-- wall between cab and wooden load bed
	k:Box(V(6.6, 2.2, 0.35), V(0, 2.8, 1.35), {})
	local wood: Kit.Opts = { C = Color3.fromRGB(196, 150, 98), M = Enum.Material.WoodPlanks }
	k:Box(V(6.2, 0.25, 5.4), V(0, 2, 4.05), wood)
	for _, s in { -1, 1 } do
		k:Box(V(0.3, 0.25, 5.6), V(s * 3.25, 4.25, 4.1), wood)
		k:Tube(V(s * 3.2, 3.8, 1.6), V(s * 3.2, 6.6, 1.6), 0.28, { C = Kit.METAL, M = METAL })
		k:Box(V(1.6, 0.6, 3.2), V(s * 2.1, 2.4, 4.3), { C = Color3.fromRGB(232, 200, 110), M = Enum.Material.Grass }) -- hay bales
	end
	k:Tube(V(-3.2, 6.6, 1.6), V(3.2, 6.6, 1.6), 0.28, { C = Kit.METAL, M = METAL })
	for i = -1, 1, 2 do
		k:Cyl(0.4, 0.7, V(i * 1.2, 7, 1.4), "Z", { C = Kit.LAMP, M = NEON })
	end
	plate(k, 2.4, 7.05)
	for _, x in { -1.6, 1.6 } do
		k:Cushion(x, 2.6, -0.3, 2.4, Kit.LEATHER)
		k:Seat(x, 2.6, -0.3, x < 0)
		k:Seat(x, 2.75, 4)
	end
	k:SteeringWheel(-1.6, 4.2, -2)
end

function Cars.veh_convertible(k)
	k:Chassis(V(6.4, 2, 13), 1.1, 62)
	k:CarWheels(3, -4.2, 4, 1.15, 0.9)
	body(k, { W = 6.6, L = 13, Low = 1, Belt = 2.9, Hood = -1.8, Trunk = 3.2 })
	k:Cyl(6.6, 1.9, V(0, 1.95, -6.4), "X", {})
	k:Cyl(6.6, 1.9, V(0, 1.95, 6.4), "X", {})
	k:Egg(V(4.4, 0.9, 5), V(0, 2.95, -4.4), { P = 0.08 })
	-- tail fins
	for _, s in { -1, 1 } do
		k:Wedge(V(0.4, 0.9, 3.4), V(s * 3, 3.3, 5.2), { P = -0.08 })
		k:Cyl(0.3, 0.55, V(s * 3, 3.2, 6.95), "Z", { C = Kit.TAIL, M = NEON })
		k:Box(V(0.1, 0.16, 11), V(s * 3.34, 2.3, 0), { C = Kit.METAL, M = METAL })
	end
	-- windscreen frame, folded roof
	k:Box(V(5.8, 1.9, 0.12), V(0, 3.75, -1.35), { C = Kit.GLASS, T = 0.6, M = Enum.Material.Glass, R = V(25, 0, 0) })
	k:Tube(V(-2.95, 2.9, -1.8), V(-2.8, 4.65, -0.95), 0.2, { C = Kit.METAL, M = METAL })
	k:Tube(V(2.95, 2.9, -1.8), V(2.8, 4.65, -0.95), 0.2, { C = Kit.METAL, M = METAL })
	k:Tube(V(-2.8, 4.65, -0.95), V(2.8, 4.65, -0.95), 0.2, { C = Kit.METAL, M = METAL })
	k:Cyl(5.8, 1.1, V(0, 3.2, 3.5), "X", { C = Kit.CREAM, M = Enum.Material.Fabric })
	k:Lamps(2.4, 2.3, -7.25, 1, Kit.LAMP)
	k:Box(V(3, 0.6, 0.12), V(0, 1.9, -7.36), { C = Kit.METAL, M = METAL })
	plate(k, 1.9, 7.38)
	k:Cushion(0, 1.9, 1.3, 5.6, Kit.CREAM, 1.9)
	k:SteeringWheel(-1.5, 3.2, -0.5, Kit.CREAM)
	k:Seat(-1.5, 1.9, 1.3, true)
	k:Seat(1.5, 1.9, 1.3)
end

function Cars.veh_camper(k)
	k:Chassis(V(7.4, 3.4, 16), 1.3, 90)
	k:CarWheels(3.4, -5.4, 4.6, 1.3, 1)
	body(k, { W = 7.2, L = 16, Low = 1.3, Belt = 3.7, Hood = -5.6, Trunk = 1.2 })
	k:Cyl(7.2, 2.2, V(0, 2.5, -7.9), "X", {})
	cabin(k, 7, 3.7, 6.8, -6.4, -1, 0.8, 0.1, 0.6)
	-- living part: cream box with stripe, bunk over the cab, round windows, chimney
	k:Box(V(7.8, 6.2, 9), V(0, 5.6, 3.6), { C = Kit.CREAM })
	k:Box(V(7.8, 2, 3.4), V(0, 7.8, -2.6), { C = Kit.CREAM })
	k:Cyl(7.8, 2, V(0, 7.8, -4.3), "X", { C = Kit.CREAM })
	k:Box(V(7.9, 0.7, 9.1), V(0, 4, 3.6), {})
	k:Box(V(7.9, 0.25, 9.1), V(0, 4.75, 3.6), { P = 0.35 })
	for _, s in { -1, 1 } do
		for _, z in { 1.2, 5.8 } do
			k:Cyl(0.2, 2, V(s * 3.95, 6.6, z), "X", { P = -0.1 })
			k:Cyl(0.26, 1.6, V(s * 3.95, 6.6, z), "X", { C = Kit.GLASS, M = Enum.Material.Glass })
		end
		k:Cyl(0.24, 1.2, V(s * 3.95, 7.9, -3.2), "X", { C = Kit.GLASS, M = Enum.Material.Glass })
	end
	k:Box(V(0.16, 4.4, 1.9), V(3.95, 5.2, 3.5), { P = 0.2 }) -- door
	k:Ball(V(0.3, 0.3, 0.3), V(4.05, 5, 4.2), { C = Kit.METAL })
	for i = 0, 5 do -- striped awning
		k:Box(V(2, 0.12, 0.7), V(4.8, 7.6, 1.75 + i * 0.7), { C = if i % 2 == 0 then nil else Kit.CREAM, R = V(0, 0, -20), M = Enum.Material.Fabric })
	end
	k:Cyl(1.2, 0.5, V(-2.4, 9.2, 5.6), "Y", { C = Kit.DARK })
	k:Cyl(0.2, 0.9, V(-2.4, 9.9, 5.6), "Y", { C = Kit.DARK })
	k:Box(V(3.4, 0.14, 2.2), V(1.4, 8.8, 3), { C = Color3.fromRGB(60, 80, 140), M = Enum.Material.Glass }) -- solar panel
	k:Cyl(0.5, 2.2, V(0, 3.6, 8.3), "Z", { C = Kit.TIRE }) -- spare wheel
	k:Cyl(0.56, 1.3, V(0, 3.6, 8.32), "Z", { P = 0.3 })
	k:Lamps(2.6, 2.7, -9, 1, Kit.LAMP)
	k:Lamps(3.3, 2.6, 8.1, 0.7, Kit.TAIL)
	for _, x in { -1.7, 1.7 } do
		k:Cushion(x, 2.4, -3.4, 2.4)
		k:Seat(x, 2.4, -3.4, x < 0)
		-- roof terrace for two
		k:Cushion(x, 9, 0.2, 2.4, Color3.fromRGB(255, 150, 120), 1.6)
		k:Seat(x, 9, 0.2)
	end
	k:SteeringWheel(-1.7, 4.1, -5.1)
end

function Cars.veh_sports(k)
	k:Chassis(V(6.8, 1.8, 13), 0.95, 60)
	k:CarWheels(3.1, -4.3, 4.2, 1.15, 1.1, nil, Color3.fromRGB(255, 205, 80))
	body(k, { W = 6.8, L = 11.6, Low = 0.8, Belt = 2.6, Hood = -1.6, Trunk = 3 })
	-- pointed nose, side intakes, spoiler
	k:Wedge(V(6.8, 1.1, 2.4), V(0, 1.45, -7), {})
	k:Wedge(V(6.4, 0.7, 4.6), V(0, 2.55, -3.5), { P = 0.08 })
	k:Box(V(7, 0.2, 1.6), V(0, 0.75, -7.3), { C = Kit.DARK })
	k:Box(V(1, 0.06, 3), V(-0.9, 2.58, -3.5), { C = Kit.CREAM, R = V(-8.7, 0, 0) })
	k:Box(V(1, 0.06, 3), V(0.9, 2.58, -3.5), { C = Kit.CREAM, R = V(-8.7, 0, 0) })
	for _, s in { -1, 1 } do
		k:Wedge(V(0.5, 1, 2.2), V(s * 3.5, 1.9, 2.6), { C = Kit.DARK, R = V(0, 180, 0) })
		k:Box(V(1.4, 0.25, 0.3), V(s * 2.3, 1.85, -6.75), { C = Kit.LAMP, M = NEON, R = V(0, s * -12, s * 8) })
		k:Box(V(0.3, 1.5, 0.7), V(s * 2.6, 3.2, 5.3), { C = Kit.DARK, R = V(-15, 0, 0) })
		k:Box(V(0.2, 0.8, 1.6), V(s * 3.6, 4, 5.5), { P = -0.1 })
		k:Cyl(0.5, 0.65, V(s * 1.3, 1.1, 5.95), "Z", { C = Kit.METAL, M = METAL })
		k:Cyl(0.54, 0.45, V(s * 1.3, 1.1, 5.95), "Z", { C = Kit.DARK })
	end
	k:Box(V(7.2, 0.22, 1.5), V(0, 4, 5.5), { R = V(-6, 0, 0) })
	k:Box(V(5.8, 0.3, 0.14), V(0, 2.15, 5.85), { C = Kit.TAIL, M = NEON })
	for i = 0, 3 do -- louvres
		k:Box(V(4.2, 0.12, 0.5), V(0, 2.75, 3.6 + i * 0.62), { C = Kit.DARK, R = V(-14, 0, 0) })
	end
	cabin(k, 6, 2.6, 5.2, -1.8, 4.4, 2, 1.6)
	for _, x in { -1.5, 1.5 } do
		k:Cushion(x, 1.3, 1.2, 2.2, Kit.DARK, 2)
		k:Seat(x, 1.3, 1.2, x < 0)
	end
	k:SteeringWheel(-1.5, 2.9, -0.7)
end

return Cars
