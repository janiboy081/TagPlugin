--!strict
-- Unusual vehicles. Hover height comes from Config/Vehicles (Hover), the models themselves stand on the ground.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit

local V = Vector3.new
local rgb = Color3.fromRGB
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon

local GOLD = rgb(255, 200, 60)

local Specials: { [string]: (Kit) -> () } = {}

function Specials.veh_hoverboard(k)
	k.Pose = "Stand"
	k:Chassis(V(2, 0.9, 5.2), 0.2, 24)
	k:Box(V(2, 0.35, 4), V(0, 0.75, 0), {})
	k:Cyl(0.35, 2, V(0, 0.75, -2), "Y", {})
	k:Cyl(0.35, 2, V(0, 0.75, 2), "Y", {})
	k:Box(V(1.6, 0.06, 3.8), V(0, 0.95, 0), { C = Kit.DARK, M = Enum.Material.Rubber })
	k:Box(V(0.5, 0.07, 3.4), V(0, 0.96, 0), { P = 0.45, M = NEON })
	for _, s in { -1, 1 } do
		k:Box(V(0.1, 0.16, 4), V(s * 1.02, 0.75, 0), { P = 0.4, M = NEON })
		k:Cyl(0.3, 1.3, V(0, 0.45, s * 1.6), "Y", { C = Kit.METAL, M = METAL })
		k:Cyl(0.12, 1.05, V(0, 0.26, s * 1.6), "Y", { P = 0.35, M = NEON })
		k:Wedge(V(0.18, 0.8, 1), V(s * 0.75, 1.1, 2.4), { P = -0.2 })
	end
	k:Seat(0, 0.98, 0.1, true)
end

function Specials.veh_snail(k)
	k:Chassis(V(4.4, 2.2, 9), 0.6, 60)
	local skin = rgb(255, 224, 170)
	-- body: long soft foot that waves a little
	k:Egg(V(4.2, 1.6, 10), V(0, 0.8, 0), { C = skin })
	k:Egg(V(3, 1.1, 4), V(0, 0.6, 4.6), { C = skin })
	k:Egg(V(2.8, 3.6, 2.4), V(0, 2.3, -4.1), { C = skin })
	k:Ball(V(2.7, 2.7, 2.7), V(0, 4, -4.5), { C = skin })
	for _, s in { -1, 1 } do
		local name = "Eye" .. s
		k:Joint(name, "Wave", V(s * 0.7, 5, -4.6), nil, { Phase = s })
		k:Tube(V(s * 0.7, 5, -4.6), V(s * 1.05, 6.5, -5), 0.32, { C = skin, J = name })
		k:Ball(V(1.05, 1.05, 1.05), V(s * 1.08, 6.8, -5.05), { C = Kit.CREAM, J = name })
		k:Ball(V(0.55, 0.55, 0.55), V(s * 1.1, 6.85, -5.45), { C = Kit.DARK, J = name })
		k:Ball(V(0.6, 0.6, 0.6), V(s * 1.05, 3.65, -5.45), { C = rgb(255, 160, 150) })
		k:Tube(V(s * 0.5, 3.35, -5.8), V(0, 3.2, -5.88), 0.12, { C = Kit.DARK })
	end
	-- spiral shell: discs that get smaller towards the outside
	k:Cyl(3, 6, V(0, 4, 2.6), "X", {})
	for _, s in { -1, 1 } do
		k:Cyl(0.5, 5, V(s * 1.7, 4, 2.6), "X", { P = 0.25 })
		k:Cyl(0.5, 3.7, V(s * 2.05, 3.8, 2.8), "X", {})
		k:Cyl(0.5, 2.4, V(s * 2.4, 3.65, 2.95), "X", { P = 0.25 })
		k:Cyl(0.5, 1.2, V(s * 2.7, 3.55, 3.05), "X", {})
		-- turbo jets
		k:Tube(V(s * 2.3, 1.8, 3.4), V(s * 2.3, 1.8, 5.8), 1, { C = Kit.METAL, M = METAL })
		k:Tube(V(s * 2.3, 1.8, 5.7), V(s * 2.3, 1.8, 6), 0.75, { C = rgb(255, 150, 60), M = NEON })
	end
	-- saddle in front of the shell, second one on top of it
	k:Cushion(0, 2.4, -1.6, 2.6, Kit.LEATHER, 1.6)
	k:Cushion(0, 7.1, 2.4, 2.4, Kit.LEATHER, 1.4)
	k:Tube(V(-0.7, 4, -3.6), V(-1, 3.9, -2.8), 0.14, { C = Kit.LEATHER })
	k:Tube(V(0.7, 4, -3.6), V(1, 3.9, -2.8), 0.14, { C = Kit.LEATHER })
	k:Seat(0, 2.4, -1.6, true)
	k:Seat(0, 7.1, 2.4)
end

function Specials.veh_bubble(k)
	k:Chassis(V(6, 3, 6), 0.4, 45)
	-- base ring with glowing underside, clear sphere above
	k:Egg(V(7, 1.8, 7), V(0, 1.1, 0), {})
	k:Cyl(0.5, 7.6, V(0, 1.5, 0), "Y", { P = 0.35 })
	k:Cyl(0.2, 4.6, V(0, 0.32, 0), "Y", { P = 0.5, M = NEON })
	k:Ball(V(8.4, 8.4, 8.4), V(0, 4.5, 0), { C = rgb(215, 240, 255), T = 0.78, M = Enum.Material.Glass })
	k:Egg(V(1.5, 0.8, 0.1), V(-1.9, 7, -2.9), { C = Color3.new(1, 1, 1), T = 0.35, R = V(35, 30, 25) }) -- highlight
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		k:Ball(V(0.75, 0.75, 0.75), V(math.cos(a) * 3.85, 1.5, math.sin(a) * 3.85), { C = Color3.fromHSV(i / 8, 0.35, 1), M = NEON })
	end
	-- small bubbles trailing behind
	for i = 1, 3 do
		k:Ball(V(1, 1, 1) * (1.5 - i * 0.35), V((i - 2) * 1.2, 1.5 + i * 0.9, 4.3 + i * 0.5), { C = rgb(225, 235, 255), T = 0.6, M = Enum.Material.Glass })
	end
	for _, x in { -1.4, 1.4 } do
		k:Cushion(x, 2.3, 0.6, 2.2, Kit.CREAM, 1.9)
		k:Seat(x, 2.3, 0.6, x < 0)
	end
	k:SteeringWheel(-1.4, 3.7, -1.2)
end

function Specials.veh_pumpkin(k)
	k:Chassis(V(6.4, 3.4, 11), 1.2, 70)
	k:CarWheels(3.6, -4.3, 3.6, 1.5, 0.5, "Wood", GOLD)
	-- pumpkin: overlapping ribs around the centre, open windows at the front and the sides
	local c = V(0, 4.8, 1.2)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		if i ~= 0 and i ~= 5 then -- gaps left and right are the doors
			local top = i % 2 == 0
			k:Egg(V(2.7, 3.4, 2.7), c + V(math.cos(a) * 2.6, -1.4, math.sin(a) * 2.6), { P = if top then 0 else -0.1 })
		end
	end
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		k:Egg(V(2.9, 1.7, 2.9), c + V(math.cos(a) * 2.4, 3.3, math.sin(a) * 2.4), { P = if i % 2 == 0 then 0 else -0.1 })
	end
	k:Egg(V(5.4, 1.7, 5.4), c + V(0, 3.6, 0), { P = 0.05 })
	for i = 0, 5 do
		local a = (i + 0.5) / 6 * math.pi * 2
		k:Tube(c + V(math.cos(a) * 2.9, -0.4, math.sin(a) * 2.9), c + V(math.cos(a) * 2.9, 3, math.sin(a) * 2.9), 0.26, { C = GOLD, M = METAL })
	end
	-- stem with curly vines
	k:Tube(c + V(0, 4.2, 0), c + V(0.3, 5.4, 0.2), 0.8, { C = rgb(96, 140, 62) })
	k:Tube(c + V(0.3, 5.4, 0.2), c + V(1.1, 5.9, 0.3), 0.55, { C = rgb(96, 140, 62) })
	for _, s in { -1, 1 } do
		k:Egg(V(1.7, 0.16, 1.2), c + V(s * 1.4, 4.6, -0.7), { C = rgb(110, 165, 75), R = V(0, s * 30, s * -14) })
		-- lanterns
		k:Tube(V(s * 2.4, 2.9, -4.6), V(s * 2.4, 4.6, -4.6), 0.16, { C = GOLD, M = METAL })
		k:Box(V(0.75, 0.95, 0.75), V(s * 2.4, 5, -4.6), { C = Kit.LAMP, M = NEON })
		k:Box(V(0.95, 0.18, 0.95), V(s * 2.4, 5.55, -4.6), { C = GOLD, M = METAL })
	end
	-- floor and coachman's bench
	k:Box(V(4.8, 0.35, 10.4), V(0, 1.9, -0.4), { C = Kit.LEATHER, M = Enum.Material.WoodPlanks })
	k:Box(V(4.8, 1.3, 0.3), V(0, 2.6, -5.5), { C = GOLD, R = V(-12, 0, 0) })
	for _, x in { -1.3, 1.3 } do
		k:Cushion(x, 3.1, -3.1, 2.4, rgb(150, 70, 140), 1.3)
		k:Cushion(x, 3.1, 1.4, 2.2, rgb(150, 70, 140), 1.6)
		k:Seat(x, 3.1, -3.1, x < 0)
		k:Seat(x, 3.1, 1.4)
	end
end

function Specials.veh_carpet(k)
	k:Chassis(V(5.4, 0.8, 8.6), 0.1, 30)
	-- seven strips, each one waving with its own phase
	local strips, depth = 7, 1.35
	for i = 1, strips do
		local z = (i - (strips + 1) / 2) * depth
		local name = "Strip" .. i
		local edge = i == 1 or i == strips
		k:Joint(name, "Wave", V(0, 0.55, z), nil, { Phase = i * 0.9 })
		local shade = if edge then -0.35 elseif i % 2 == 0 then 0 else 0.1
		k:Box(V(5.4, 0.2, depth + 0.12), V(0, 0.55, z), { P = shade, M = Enum.Material.Fabric, J = name })
		for _, s in { -1, 1 } do
			k:Box(V(0.4, 0.24, depth + 0.12), V(s * 2.3, 0.55, z), { C = GOLD, M = Enum.Material.Fabric, J = name })
		end
		if edge then
			local out = if i == 1 then -1 else 1
			for t = -4, 4 do -- tassels
				k:Box(V(0.2, 0.12, 0.8), V(t * 0.6, 0.5, z + out * (depth / 2 + 0.4)), { C = GOLD, M = Enum.Material.Fabric, J = name, R = V(out * 10, 0, 0) })
			end
		else
			k:Box(V(1.1, 0.24, 1.1), V(0, 0.56, z), { C = if i % 2 == 0 then GOLD else rgb(70, 160, 175), M = Enum.Material.Fabric, J = name, R = V(0, 45, 0) })
		end
	end
	for _, z in { -1, 2.2 } do
		k:Egg(V(2.6, 0.8, 2.2), V(0, 0.95, z), { C = rgb(120, 80, 170), M = Enum.Material.Fabric })
		for _, x in { -1.2, 1.2 } do
			k:Ball(V(0.3, 0.3, 0.3), V(x, 0.9, z + 0.9), { C = GOLD })
		end
	end
	k:Seat(0, 1.3, -1, true)
	k:Seat(0, 1.3, 2.2)
end

function Specials.veh_cloud(k)
	k:Chassis(V(6, 1.6, 8), 0.3, 32)
	local puffs = {
		{ 0, 1.4, 0, 4.6 }, { -2, 1.3, -1.4, 3.6 }, { 2, 1.3, -1.2, 3.8 }, { -1.9, 1.4, 2, 4 }, { 2.1, 1.3, 2.2, 3.5 },
		{ 0, 1.3, -3, 3.6 }, { 0, 1.5, 3.6, 3.8 }, { -3.2, 1.1, 0.5, 2.6 }, { 3.3, 1.1, 0.6, 2.7 }, { -1.4, 1, -3.9, 2.2 },
		{ 1.6, 1, -3.8, 2.3 }, { 0.4, 1.2, 5.2, 2.2 },
	}
	for i, p in puffs do
		k:Egg(V(p[4], p[4] * 0.62, p[4]), V(p[1], p[2], p[3]), { P = if i % 3 == 0 then -0.05 else 0 })
	end
	-- sleepy face
	for _, s in { -1, 1 } do
		k:Tube(V(s * 0.95, 1.45, -4.62), V(s * 0.6, 1.3, -4.78), 0.13, { C = Kit.DARK })
		k:Tube(V(s * 0.6, 1.3, -4.78), V(s * 0.35, 1.45, -4.8), 0.13, { C = Kit.DARK })
		k:Egg(V(0.6, 0.36, 0.14), V(s * 1.15, 1, -4.55), { C = rgb(255, 170, 185) })
	end
	k:Tube(V(-0.2, 1.05, -4.82), V(0.2, 1.05, -4.82), 0.12, { C = Kit.DARK })
	-- little rainbow at the back
	for i, hue in { 0, 0.1, 0.16, 0.35, 0.58 } do
		local r = 2.7 - i * 0.26
		local last = V(r, 1.6, 4.6)
		for step = 1, 8 do
			local a = step / 8 * math.pi
			local p = V(math.cos(a) * r, 1.6 + math.sin(a) * r, 4.6)
			k:Tube(last, p, 0.3, { C = Color3.fromHSV(hue, 0.6, 1) })
			last = p
		end
	end
	for i = 0, 4 do
		k:Ball(V(0.3, 0.3, 0.3), V(-3 + i * 1.5, 0.3, (i % 2) * 2 - 1), { C = rgb(255, 235, 140), M = NEON })
	end
	k:Seat(0, 2.6, -1, true)
	k:Seat(0, 2.6, 1.9)
end

function Specials.veh_goldkart(k)
	k:Chassis(V(5, 1.5, 7.6), 0.6, 45)
	k:CarWheels(2.7, -2.9, 2.6, 0.95, 1, "Kart", GOLD)
	k:Box(V(4, 0.4, 7), V(0, 0.8, 0), { M = METAL })
	k:Wedge(V(3.4, 1, 2.4), V(0, 1.4, -3.2), { M = METAL })
	k:Box(V(5.4, 0.35, 0.7), V(0, 0.75, -4.4), { P = -0.2, M = METAL })
	for _, s in { -1, 1 } do
		k:Cyl(3.4, 0.9, V(s * 2.3, 1, 0), "Z", { M = METAL }) -- side pods
		k:Ball(V(0.5, 0.5, 0.5), V(s * 1.1, 1.75, -3.5), { C = Kit.LAMP, M = NEON })
		k:Tube(V(s * 0.8, 1.2, 2.6), V(s * 1.2, 2, 4.2), 0.45, { C = Kit.METAL, M = METAL })
		k:Tube(V(s * 1.18, 1.97, 4.1), V(s * 1.22, 2.04, 4.3), 0.36, { C = rgb(120, 220, 255), M = NEON })
		k:Box(V(0.2, 1.4, 0.6), V(s * 1.8, 2.3, 3.4), { P = -0.2, M = METAL })
	end
	k:Box(V(5, 0.2, 1.2), V(0, 3, 3.5), { M = METAL })
	k:Box(V(2.2, 1.1, 1.6), V(0, 1.6, 2.7), { C = Kit.DARK })
	-- crown on the nose
	k:Cyl(0.35, 1.2, V(0, 2, -2.6), "Y", { P = 0.2, M = METAL })
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local at = V(math.cos(a) * 0.5, 2.4, -2.6 + math.sin(a) * 0.5)
		k:Box(V(0.24, 0.55, 0.24), at, { P = 0.2, M = METAL })
		k:Ball(V(0.28, 0.28, 0.28), at + V(0, 0.35, 0), { C = Color3.fromHSV(i / 5, 0.65, 1), M = NEON })
	end
	k:Cushion(0, 1.3, 0.9, 2.4, rgb(180, 40, 70), 2)
	k:SteeringWheel(0, 2.7, -1)
	k:Seat(0, 1.3, 0.9, true)
end

return Specials
