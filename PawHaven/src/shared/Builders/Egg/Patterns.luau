--!strict
-- One decoration per egg; key = Look.Pattern in Config/Eggs. Own PawHaven designs. Keep every egg below 60 parts.
local Shell = require(script.Parent.Shell)

type Context = Shell.Context
local At, Dot, Part, Ring = Shell.At, Shell.Dot, Shell.Part, Shell.Ring
local v3 = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local SEAM, TOP = Shell.SEAM, Shell.TOP
local GLASS, METAL, NEON = Enum.Material.Glass, Enum.Material.Metal, Enum.Material.Neon

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local Patterns: { [string]: (Context, Color3, Color3) -> () } = {}

-- Starter: a sleeping face, a ribbon with a bow, pastel dots
function Patterns.Dots(ctx, base, accent)
	local ink, pink = rgb(110, 74, 70), rgb(255, 160, 160)
	for _, side in { -1, 1 } do
		for _, half in { -1, 1 } do -- closed eye: a smiling arc of two strokes
			Dot(ctx, 0.235, side * 21 + half * 3.4, v3(0.24, 0.085, 0.09), ink, { Name = "Eye", Roll = half * -27 })
		end
		Dot(ctx, 0.1, side * 34, v3(0.3, 0.18, 0.08), pink, { Name = "Cheek" })
	end
	Dot(ctx, 0.12, 0, v3(0.14, 0.1, 0.1), ink, { Name = "Mouth" })
	local spots = { { 0.68, 12, 0.36, 1 }, { 0.62, -38, 0.44, 2 }, { 0.42, 84, 0.46, 3 }, { 0.74, 104, 0.32, 2 }, { 0.36, 142, 0.4, 1 }, { 0.6, 178, 0.48, 3 }, { 0.3, 214, 0.38, 2 },
		{ 0.7, 246, 0.36, 1 }, { 0.34, 274, 0.46, 3 }, { -0.62, 34, 0.34, 3 }, { -0.64, -40, 0.38, 1 }, { -0.6, 110, 0.4, 2 }, { -0.62, 180, 0.36, 3 }, { -0.6, 250, 0.4, 2 } }
	local colors = { accent, rgb(255, 205, 120), rgb(160, 214, 236) }
	for _, s in spots do
		Dot(ctx, s[1], s[2], v3(s[3], s[3], 0.12), colors[s[4]])
	end
	Ring(ctx, -0.28, 0.34, 0.07, accent)
	local knot = At(-0.28, 0) * CFrame.new(0, 0, -0.12)
	local dark = Shell.Dark(accent, 0.14)
	for _, side in { -1, 1 } do
		Part(ctx.Bottom, "Tail", "Sphere", v3(0.22, 0.62, 0.1), knot * CFrame.new(side * 0.17, -0.27, 0.05) * Shell.Spin(side * 24), dark)
		Part(ctx.Bottom, "Loop", "Sphere", v3(0.6, 0.4, 0.26), knot * CFrame.new(side * 0.31, 0.05, 0) * Shell.Spin(side * 18), accent)
		Part(ctx.Bottom, "Fold", "Sphere", v3(0.3, 0.16, 0.14), knot * CFrame.new(side * 0.33, 0.06, -0.1) * Shell.Spin(side * 18), dark)
	end
	Part(ctx.Bottom, "Knot", "Sphere", v3(0.24, 0.28, 0.28), knot * CFrame.new(0, 0, -0.06), Shell.Light(accent, 0.25))
	Shell.Gloss(ctx, 0.7)
end

-- Basic: blue cap and bands, a paw on each side, a garland of diamonds
function Patterns.Stripes(ctx, base, accent)
	local deep, sun = Shell.Dark(accent, 0.16), rgb(255, 205, 96)
	Ring(ctx, 0.84, 0.34, 0.07, accent)
	Part(ctx.Top, "Tip", "Sphere", v3(1.16, 0.62, 1.16), CFrame.new(0, SEAM + TOP * 0.9, 0), accent)
	Ring(ctx, 0.05, 0.28, 0.07, accent)
	Ring(ctx, -0.52, 0.3, 0.07, accent)
	for _, side in { 0, 120, 240 } do
		local at = At(0.4, side)
		Part(ctx.Top, "Paw", "Sphere", v3(0.52, 0.42, 0.14), at * CFrame.new(0, -0.12, 0), deep)
		for i, toe in { { -0.29, 0.1 }, { -0.1, 0.27 }, { 0.1, 0.27 }, { 0.29, 0.1 } } do
			Part(ctx.Top, "Toe", "Sphere", v3(0.18, 0.25, 0.14), at * CFrame.new(toe[1], toe[2], 0.03) * Shell.Spin(toe[1] * -60), deep)
		end
	end
	for i = 0, 9 do
		Dot(ctx, -0.23, i * 36, v3(0.32, 0.32, 0.1), if i % 2 == 0 then sun else Shell.Light(accent, 0.35), { Name = "Diamond", Shape = "Block", Roll = 45 })
	end
	for _, angle in { 60, 180, 300 } do
		Shell.Flower(ctx.Top, At(0.42, angle), 4, 0.24, 0.16, sun)
	end
	Shell.Gloss(ctx, 0.75)
end

-- Forest: cup of leaves, moss cap, mushrooms, a flower and a ladybird
function Patterns.Moss(ctx, base, accent)
	local moss, leaf = rgb(86, 146, 70), rgb(70, 128, 72)
	for i = 0, 8 do -- two rows of leaves hold the egg
		local out = i % 2 == 0
		Dot(ctx, -0.5, i * 40 + 12, v3(0.86, 1.16, 0.16), if out then leaf else Shell.Light(leaf, 0.2), { Name = "Leaf", Out = if out then 0.05 else 0.01 })
	end
	for i = 0, 6 do
		local a = i * 51.4
		Dot(ctx, if i % 2 == 0 then 0.62 else 0.72, a, v3(0.86, 0.8, 0.34), if i % 2 == 0 then moss else Shell.Light(moss, 0.12), { Name = "Moss" })
	end
	Part(ctx.Top, "Moss", "Sphere", v3(1.44, 0.62, 1.44), CFrame.new(0, SEAM + TOP * 0.93, 0), Shell.Light(moss, 0.12))
	Shell.Mushroom(ctx.Top, At(0.66, 24), 0.72, rgb(232, 88, 76))
	Shell.Mushroom(ctx.Top, At(0.5, -2), 0.42, rgb(240, 132, 84))
	Shell.Flower(ctx.Top, At(0.6, -44) * CFrame.new(0, 0, -0.16), 5, 0.32, 0.26, WHITE, rgb(255, 204, 84))
	Shell.Flower(ctx.Top, At(0.62, 180) * CFrame.new(0, 0, -0.16), 5, 0.3, 0.24, rgb(255, 178, 206), rgb(255, 204, 84))
	-- sprout
	for _, side in { -1, 1 } do
		Part(ctx.Top, "Sprout", "Sphere", v3(0.3, 0.72, 0.12), CFrame.new(side * 0.22, SEAM + TOP + 0.42, 0) * Shell.Spin(side * -42), rgb(160, 212, 92))
	end
	-- ladybird
	local bug = At(0.14, -22)
	Part(ctx.Top, "BugHead", "Sphere", v3(0.2, 0.18, 0.18), bug * CFrame.new(0.06, 0.17, 0), rgb(50, 40, 48))
	Part(ctx.Top, "Bug", "Sphere", v3(0.32, 0.36, 0.28), bug * Shell.Spin(-18), rgb(232, 74, 70))
	for _, p in { { -0.07, 0.05 }, { 0.09, 0.02 }, { -0.01, -0.09 } } do
		Part(ctx.Top, "BugDot", "Sphere", v3(0.08, 0.08, 0.06), bug * CFrame.new(p[1], p[2], -0.12), rgb(50, 40, 48))
	end
	for _, s in { { 0.2, 50, 0.2 }, { 0.1, 84, 0.26 }, { 0.26, 130, 0.22 }, { 0.12, 215, 0.24 }, { 0.24, 290, 0.2 } } do
		Dot(ctx, s[1], s[2], v3(s[3], s[3] * 1.2, 0.08), Shell.Light(base, 0.35), { Name = "Speckle" })
	end
end

-- Ocean: deep water below, foam crest, starfish, coral, shell with a pearl
function Patterns.Waves(ctx, base, accent)
	local deep = Shell.Dark(base, 0.22)
	for i = 0, 8 do
		Dot(ctx, -0.06, i * 40, v3(1.08, 0.44, 0.3), deep, { Name = "Wave", Roll = 14 })
		Dot(ctx, 0.06, i * 40 + 20, v3(0.78, 0.26, 0.26), accent, { Name = "Foam", Roll = 14 })
	end
	Part(ctx.Bottom, "Sand", "Sphere", v3(2, 0.7, 2), CFrame.new(0, 0.32, 0), rgb(246, 222, 172))
	-- starfish
	Shell.Flower(ctx.Top, At(0.45, -14) * CFrame.new(0, 0, -0.03) * Shell.Spin(12), 5, 0.52, 0.26, rgb(255, 150, 96), rgb(255, 190, 130))
	-- coral branches grow from the sand
	for _, c in { { 26, rgb(255, 118, 146) }, { 205, rgb(255, 188, 92) } } :: { { any } } do
		local root = At(-0.62, c[1]) * CFrame.new(0, 0, -0.02)
		for _, branch in { { 0, 0, 0, 0.8 }, { -0.13, 0.12, 42, 0.5 }, { 0.14, 0.2, -44, 0.46 }, { -0.02, 0.34, 26, 0.4 } } do
			local at = root * CFrame.new(branch[1], branch[2], 0) * Shell.Spin(branch[3])
			Part(ctx.Bottom, "Coral", "Sphere", v3(0.17, branch[4], 0.2), at * CFrame.new(0, branch[4] * 0.4, 0), c[2])
			Part(ctx.Bottom, "Bud", "Sphere", v3(0.2, 0.2, 0.2), at * CFrame.new(0, branch[4] * 0.8, 0), Shell.Light(c[2], 0.35))
		end
	end
	-- scallop with a pearl
	local shell = At(-0.52, -28) * CFrame.new(0, 0, -0.06)
	for i = -2, 2 do
		Part(ctx.Bottom, "Scallop", "Sphere", v3(0.2, 0.62, 0.18), shell * Shell.Spin(i * 25) * CFrame.new(0, 0.2, 0), if i % 2 == 0 then rgb(255, 208, 196) else rgb(255, 184, 176))
	end
	Part(ctx.Bottom, "Pearl", "Sphere", v3(0.26, 0.26, 0.26), shell * CFrame.new(0, 0.02, -0.12), rgb(255, 252, 246))
	for _, s in { { 0.72, -40, 0.24 }, { 0.8, 20, 0.18 }, { 0.5, 100, 0.3 }, { 0.66, 150, 0.2 }, { 0.44, 240, 0.28 }, { 0.3, 24, 0.16 } } do
		Dot(ctx, s[1], s[2], v3(s[3], s[3], s[3]), rgb(236, 252, 255), { Name = "Bubble", Material = GLASS, Transparency = 0.25 })
	end
	Shell.Gloss(ctx)
end

-- Royal: gold foot and belt, jewels, strings of pearls and a crown with velvet
function Patterns.Crown(ctx, base, accent)
	local pearl, ruby, sapphire = rgb(255, 246, 236), rgb(236, 62, 92), rgb(76, 176, 255)
	Part(ctx.Bottom, "Foot", "Sphere", v3(1.9, 0.5, 1.9), CFrame.new(0, 0.25, 0), accent, METAL)
	Ring(ctx, 0.03, 0.36, 0.08, accent, METAL)
	for i = 0, 5 do -- jewels on the belt
		local at = At(0.03, i * 60) * CFrame.new(0, 0, -0.09)
		Part(ctx.Top, "Setting", "Sphere", v3(0.46, 0.46, 0.14), at, Shell.Light(accent, 0.3), METAL)
		Part(ctx.Top, "Gem", "Sphere", v3(0.3, 0.32, 0.2), at * CFrame.new(0, 0, -0.05), if i % 2 == 0 then ruby else sapphire, GLASS)
	end
	for i = 0, 17 do -- strings of pearls hang from jewel to jewel
		local step = i % 3
		Dot(ctx, if step == 1 then -0.46 else -0.36, i * 20 + 10, v3(0.17, 0.17, 0.17), pearl, { Name = "Pearl" })
	end
	-- crown
	local rim = SEAM + TOP * 0.8
	Part(ctx.Top, "Velvet", "Sphere", v3(1.36, 1.2, 1.36), CFrame.new(0, rim + 0.28, 0), ruby, Enum.Material.Fabric)
	Part(ctx.Top, "CrownRim", "Sphere", v3(1.86, 0.44, 1.86), CFrame.new(0, rim, 0), accent, METAL)
	for i = 0, 5 do
		local turn = CFrame.new(0, rim, 0) * CFrame.Angles(0, math.rad(i * 60), 0)
		Part(ctx.Top, "CrownPoint", "Sphere", v3(0.42, 0.92, 0.18), turn * CFrame.new(0, 0.34, -0.8) * CFrame.Angles(math.rad(-10), 0, 0), accent, METAL)
		Part(ctx.Top, "Pearl", "Sphere", v3(0.2, 0.2, 0.2), turn * CFrame.new(0, 0.82, -0.89), pearl)
	end
	Part(ctx.Top, "Orb", "Sphere", v3(0.38, 0.38, 0.38), CFrame.new(0, rim + 0.98, 0), accent, METAL)
	Shell.Heart(ctx.Top, At(0.42, 0), 0.4, Shell.Light(accent, 0.1))
	Shell.Gloss(ctx, 0.4)
end

-- Legendary: a small galaxy with a planet ring, moon, stars and glowing crystals
function Patterns.Stars(ctx, base, accent)
	local violet, gold = rgb(150, 92, 230), rgb(255, 220, 130)
	for _, s in { { 0.5, -46, 0.9, 0.6, 24 }, { -0.3, 40, 0.9, 0.56, -20 }, { 0.3, 110, 1, 0.64, 18 }, { -0.3, 200, 0.9, 0.6, -16 }, { 0.5, 230, 0.86, 0.6, 26 } } do
		Dot(ctx, s[1], s[2], v3(s[3], s[4], 0.12), violet, { Name = "Nebula", Roll = s[5], Transparency = 0.45, Out = -0.02 })
	end
	-- crescent: a bright disc with a dark one on top
	Dot(ctx, 0.46, 12, v3(0.72, 0.72, 0.12), gold, { Name = "Moon", Material = NEON })
	Dot(ctx, 0.51, 3, v3(0.62, 0.62, 0.22), base, { Name = "MoonShade" })
	for _, s in { { 0.4, -34, 0.24 }, { 0.72, 40, 0.18 }, { 0.36, 150, 0.28 }, { 0.62, 250, 0.22 }, { -0.5, 100, 0.22 }, { -0.42, -30, 0.2 } } do
		Shell.Flower(Shell.Half(ctx, s[1]), At(s[1], s[2]) * CFrame.new(0, 0, -0.02), 4, s[3], s[3] * 0.4, accent, nil, NEON)
	end
	for _, s in { { 0.74, -20 }, { 0.2, 34 }, { 0.22, -58 }, { 0.56, 90 }, { 0.2, 190 } } do
		Dot(ctx, s[1], s[2], v3(0.09, 0.09, 0.06), WHITE, { Name = "Sparkle", Material = NEON })
	end
	-- planet ring with two moons
	local plane = CFrame.new(0, SEAM - 0.12, 0) * CFrame.Angles(math.rad(-13), 0, math.rad(11))
	Part(ctx.Bottom, "Orbit", "Sphere", v3(4, 0.09, 4), plane, accent, NEON, 0.45)
	Part(ctx.Bottom, "Orbit", "Sphere", v3(3.4, 0.14, 3.4), plane, violet, NEON, 0.25)
	for _, p in { { 35, 0.42, gold }, { 200, 0.3, accent } } :: { { any } } do
		local a = math.rad(p[1])
		Part(ctx.Bottom, "Planet", "Sphere", v3(1, 1, 1) * p[2], plane * CFrame.new(math.sin(a) * 1.82, 0, -math.cos(a) * 1.82), p[3])
	end
	-- crystals around the foot
	for i = 0, 5 do
		local size = if i % 2 == 0 then 0.86 else 0.6
		Part(ctx.Bottom, "Crystal", "Block", v3(0.24, size, 0.24), CFrame.Angles(0, math.rad(i * 60 + 20), 0) * CFrame.new(0, size * 0.32 + 0.2, -0.98) * CFrame.Angles(math.rad(-26), math.rad(45), 0), if i % 2 == 0 then accent else violet, NEON)
	end
	Shell.Flower(ctx.Top, CFrame.new(0, SEAM + TOP + 0.2, 0), 5, 0.42, 0.24, gold, nil, NEON)
	Shell.Gloss(ctx, 0.3)
end

--[[ Pixel: no ellipsoid at all, but square layers with notched corners (EggModelBuilder leaves out the domes).
     The face sits on the widest layer of the upper half. ]]
function Patterns.Pixels(ctx, base, accent)
	local LAYERS = { { 1.2, 0, 0.25 }, { 1.8, 0.25, 0.6 }, { 2.3, 0.6, SEAM }, { 2.3, SEAM, 1.95 }, { 1.95, 1.95, 2.35 }, { 1.45, 2.35, 2.7 }, { 0.85, 2.7, 2.95 } }
	local dark, light, sun = Shell.Dark(base, 0.16), Shell.Light(base, 0.45), rgb(255, 209, 92)
	for i, layer in LAYERS do
		local width, low, high = layer[1], layer[2], layer[3]
		local half = if low >= SEAM then ctx.Top else ctx.Bottom
		local color = if i <= 2 then dark elseif i >= 6 then light else base
		local notch = width * 0.72
		Part(half, "Layer", "Block", v3(width, high - low, notch), CFrame.new(0, (low + high) / 2, 0), color)
		Part(half, "Layer", "Block", v3(notch, high - low, width), CFrame.new(0, (low + high) / 2, 0), color)
		-- fills the corners up to one pixel
		Part(half, "Corner", "Block", v3(width * 0.88, high - low, width * 0.88), CFrame.new(0, (low + high) / 2, 0), color)
	end
	local function pixel(half: Model, side: number, x: number, y: number, z: number, w: number, h: number, color: Color3, material: Enum.Material?)
		Part(half, "Pixel", "Block", v3(w, h, 0.1), CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(x, y, -z), color, material)
	end
	-- sleepy face
	for _, side in { -1, 1 } do
		pixel(ctx.Top, 0, side * 0.46, 1.68, 1.15, 0.24, 0.36, rgb(52, 48, 70))
		pixel(ctx.Top, 0, side * 0.46 + 0.06, 1.8, 1.17, 0.12, 0.12, WHITE)
		pixel(ctx.Top, 0, side * 0.7, 1.4, 1.15, 0.24, 0.12, rgb(255, 158, 160))
	end
	pixel(ctx.Top, 0, 0, 1.44, 1.15, 0.24, 0.12, rgb(52, 48, 70))
	-- checkered belt on all sides
	for side = 0, 3 do
		for i = -1, 1 do
			pixel(ctx.Bottom, side, i * 0.52, if i == 0 then 1.02 else 0.78, 1.15, 0.26, 0.26, if i == 0 then sun else accent)
		end
	end
	for side = 1, 3 do
		pixel(ctx.Top, side, 0.3, 1.66, 1.15, 0.3, 0.3, light)
		pixel(ctx.Top, side, -0.4, 2.14, 0.98, 0.26, 0.26, accent)
	end
	-- glowing cubes on top
	Part(ctx.Top, "Cube", "Block", v3(0.34, 0.34, 0.34), CFrame.new(0, 3.14, 0), sun, NEON)
	for i = 0, 2 do
		local a = math.rad(i * 120 + 40)
		Part(ctx.Top, "Cube", "Block", v3(0.2, 0.2, 0.2), CFrame.new(math.sin(a) * 1.1, 2.72 + i * 0.12, -math.cos(a) * 1.1), if i == 1 then sun else accent, NEON)
	end
end

return Patterns
