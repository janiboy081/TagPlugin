--!strict
--[[
	Trees, plants, rocks and street furniture in the block look of the town. Every recipe gets a Kit whose origin is the
	foot of the piece. Methods of Kit (Tree, Bush, Rock, ...) are the way to use them.
	Parts tagged "Knobs" get small raised squares from the client (KnobController), only near the camera.
]]
local Blocky = {}

local rgb = Color3.fromRGB
local Mat = Enum.Material
local WHITE, BLACK = rgb(255, 255, 255), rgb(30, 26, 40)

local P = {
	Leaf = { rgb(96, 172, 52), rgb(112, 188, 60), rgb(82, 156, 56) },
	Pine = rgb(38, 104, 72),
	Bark = rgb(124, 78, 52),
	Birch = rgb(238, 232, 240),
	Stem = rgb(62, 146, 56),
	Stone = rgb(150, 146, 166),
	Moss = rgb(120, 164, 62),
	Wood = rgb(158, 100, 60),
	DarkWood = rgb(106, 66, 46),
	Iron = rgb(64, 62, 80),
	Glow = rgb(255, 206, 104),
	Cap = rgb(226, 52, 52),
	Cream = rgb(240, 232, 236),
	Petals = { rgb(152, 104, 236), rgb(255, 132, 188), rgb(250, 248, 252), rgb(92, 146, 246), rgb(236, 62, 70) },
}
Blocky.Palette = P

local KNOBS = { Ghost = true, Shadow = false, Tag = "Knobs", Name = "Leaves" }
local KNOBS_SHADOW = { Ghost = true, Shadow = true, Tag = "Knobs", Name = "Leaves" }
local GHOST = { Ghost = true, Shadow = false }

local function shade(color: Color3, amount: number): Color3
	return if amount >= 0 then color:Lerp(WHITE, amount) else color:Lerp(BLACK, -amount)
end

-- TREES -------------------------------------------------------------------------------------------
-- Crown blocks: { x, bottom y, z, width, height, depth } for scale 1. The first one casts the shadow.
type Shape = { Trunk: number, Height: number, Crown: { { number } }, Branches: boolean? }
local SHAPES: { [string]: Shape } = {
	Round = { Trunk = 1.5, Height = 7, Branches = true, Crown = {
		{ 0, 6.2, 0, 6.4, 4.2, 6.4 }, { 0, 10.4, 0, 4.4, 1.5, 4.4 },
		{ 3.9, 5.2, 0.8, 3.4, 3.2, 4 }, { -4, 5.6, -0.6, 3.4, 3.2, 4 }, { 0.8, 5.4, -3.9, 4, 3, 3 }, { -0.8, 5, 3.9, 4, 3.2, 3 },
	} },
	Cluster = { Trunk = 1.5, Height = 7, Branches = true, Crown = {
		{ 0, 7, 0, 5.6, 4, 5.6 }, { 0.4, 11, -0.2, 3.6, 1.3, 3.6 },
		{ 3.8, 5.4, 1.8, 3.4, 3.4, 3.4 }, { -3.8, 5, 1.4, 3.6, 3.4, 3.4 }, { 2, 6, -3.7, 3.4, 3.4, 3.4 }, { -2.6, 6.6, -3.2, 3.2, 3, 3.2 }, { -0.2, 5.4, 3.9, 3.2, 3, 3 },
	} },
	Slanted = { Trunk = 1.4, Height = 7, Branches = true, Crown = {
		{ -0.6, 6.6, 0, 5.4, 4.6, 5.6 }, { -0.8, 11.2, 0, 3.6, 1.8, 3.8 },
		{ 3.7, 5, 0.6, 4, 4, 4.4 }, { -4.2, 5.6, 0.4, 3, 3.6, 3.8 }, { 0.4, 5.6, -3.8, 4.2, 3.4, 3 }, { 0.2, 6, 3.7, 3.6, 3, 3 },
	} },
	Broad = { Trunk = 1.5, Height = 7, Branches = true, Crown = {
		{ 0, 7, 0, 7.6, 2.6, 6.6 }, { -0.4, 9.6, 0, 5, 2, 4.8 }, { -0.4, 11.6, 0, 3, 0.9, 3 },
		{ 4.8, 5.2, 0.8, 3.4, 2.8, 3.6 }, { -4.6, 5.2, -0.8, 3, 2.2, 3.6 }, { 0.6, 5.8, -3.8, 5, 2.6, 2.6 }, { -0.8, 5.8, 3.8, 5, 2.6, 2.6 },
	} },
	Birch = { Trunk = 1.3, Height = 9, Crown = {
		{ 0, 8, 0, 6.6, 2.4, 6.6 }, { 0, 6.8, 0, 4.4, 1.2, 4.4 }, { 0, 10.4, 0, 4.8, 2, 4.8 }, { 0, 12.4, 0, 3, 1.1, 3 },
	} },
	Willow = { Trunk = 1.5, Height = 9, Crown = {
		{ 0, 9.4, 0, 6.4, 2.2, 6.4 }, { 0, 11.6, 0, 4, 1.3, 4 },
		{ 3.6, 5.2, -1.6, 1.4, 5.8, 1.8 }, { 3.6, 6.4, 1.6, 1.4, 4.6, 1.8 }, { -3.6, 5.6, 1.7, 1.4, 5.4, 1.8 }, { -3.6, 6.6, -1.5, 1.4, 4.4, 1.8 },
		{ 1.6, 6.2, 3.6, 1.8, 4.8, 1.4 }, { -1.6, 5, 3.6, 1.8, 6, 1.4 }, { -1.7, 6.2, -3.6, 1.8, 4.8, 1.4 }, { 1.5, 5.2, -3.6, 1.8, 5.8, 1.4 },
	} },
}
local GREEN = { "Round", "Broad", "Round", "Birch", "Broad", "Willow" }
local TINTED = { "Cluster", "Slanted" }

-- kind = number that chooses the form, tint = colour of cherry or autumn trees
function Blocky.Tree(k: any, s: number, kind: number, tint: Color3?)
	local list = if tint then TINTED else GREEN
	local name = list[kind % #list + 1]
	local shape = SHAPES[name]
	local color = tint or P.Leaf[kind % #P.Leaf + 1]
	local birch = name == "Birch"
	local bark = if birch then P.Birch else P.Bark
	local t = shape.Trunk * s
	k:Box(0, -1, 0, t, shape.Height * s + 1, t, bark, if birch then nil else Mat.Wood, { Name = "Trunk", Shadow = true })
	k:Box(0, -1, 0, t * 1.45, 1 + 0.9 * s, t * 1.45, shade(bark, -0.12), if birch then nil else Mat.Wood, GHOST)
	if birch then
		for i, mark in { { 1, 2.2, 0.3 }, { -1, 3.9, -0.2 }, { 1, 5.6, -0.25 } } do
			k:Box(mark[3] * s, mark[2] * s, mark[1] * 0.04 * s, 0.8 * s, 0.3 * s, t + 0.1, P.Iron, nil, GHOST)
			k:Box(0, (mark[2] + 0.8) * s, mark[3] * s, t + 0.1, 0.26 * s, 0.6 * s, P.Iron, nil, GHOST)
		end
	elseif shape.Branches then
		k:Box(1.7 * s, 4.3 * s, 0.3 * s, 2.4 * s, 0.9 * s, 0.9 * s, bark, Mat.Wood, GHOST)
		k:Box(-1.7 * s, 4.7 * s, -0.3 * s, 2.4 * s, 0.9 * s, 0.9 * s, bark, Mat.Wood, GHOST)
	end
	for i, b in shape.Crown do
		k:Box(b[1] * s, b[2] * s, b[3] * s, b[4] * s, b[5] * s, b[6] * s, shade(color, ({ 0, 0.1, -0.08, 0.05, -0.12, 0.03 })[(i - 1) % 6 + 1]), nil, if i == 1 then KNOBS_SHADOW else KNOBS)
	end
end

-- Five tiers of two steps; every tier starts wider than the one below ends.
function Blocky.Pine(k: any, s: number, dark: number)
	local color = shade(P.Pine, dark)
	k:Box(0, -1, 0, 1.4 * s, 5 * s + 1, 1.4 * s, P.Bark, Mat.Wood, { Name = "Trunk", Shadow = true })
	k:Box(0, -1, 0, 2 * s, 1 + 0.8 * s, 2 * s, shade(P.Bark, -0.12), Mat.Wood, GHOST)
	for i, width in { 8.6, 7.2, 5.8, 4.4, 3 } do
		local y, tone = 3 + (i - 1) * 2.1, shade(color, (i - 1) * 0.045)
		k:Box(0, y * s, 0, width * s, 0.95 * s, width * s, tone, nil, if i == 1 then KNOBS_SHADOW else KNOBS)
		k:Box(0, (y + 0.95) * s, 0, width * 0.74 * s, 1.2 * s, width * 0.74 * s, shade(tone, -0.05), nil, KNOBS)
	end
	k:Box(0, 13.4 * s, 0, 1.1 * s, 1.2 * s, 1.1 * s, shade(color, 0.24), nil, GHOST)
end

-- PLANTS ------------------------------------------------------------------------------------------

function Blocky.Bush(k: any, size: number, color: Color3, petals: Color3?)
	k:Box(0, -0.4, 0, size, size * 0.5 + 0.4, size * 0.9, color, nil, KNOBS)
	k:Box(size * 0.06, size * 0.5, 0, size * 0.72, size * 0.24, size * 0.64, shade(color, 0.08), nil, KNOBS)
	if petals then
		local h = size * 0.28
		for i, at in { { 0.52, 0.5, 0.2 }, { -0.52, 0.8, -0.15 }, { 0.2, 1.1, -0.47 }, { -0.22, 0.45, -0.47 }, { 0.12, 0.7, 0.47 }, { 0.1, 2.35, 0.1 } } do
			k:Box(at[1] * size, at[2] * h, at[3] * size, 0.5, 0.5, 0.5, if i % 3 == 0 then shade(petals, 0.3) else petals, nil, { Ghost = true, Rot = CFrame.Angles(0.6, i, 0.6) })
		end
	end
end

-- Blossom with two crossed leaves of petals, turned towards local -Z.
function Blocky.Flower(k: any, height: number, color: Color3, tulip: boolean?)
	k:Box(0, -0.2, 0, 0.18, height + 0.2, 0.18, P.Stem, nil, GHOST)
	if tulip then
		k:Box(0, height - 0.1, 0, 0.75, 0.6, 0.75, color, nil, GHOST)
		k:Box(0, height + 0.3, 0, 0.62, 0.5, 0.62, shade(color, -0.12), nil, { Ghost = true, Rot = CFrame.Angles(0, math.pi / 4, 0) })
		return
	end
	local tilt = CFrame.Angles(math.rad(-50), 0, 0)
	k:Box(0, height, 0, 1.25, 0.16, 0.5, color, nil, { Ghost = true, Rot = tilt })
	k:Box(0, height - 0.17, 0, 0.5, 0.17, 1.25, shade(color, 0.08), nil, { Ghost = true, Rot = tilt })
	k:Box(0, height, 0, 0.42, 0.34, 0.42, P.Glow, nil, { Ghost = true, Rot = tilt })
end

function Blocky.Leaves(k: any, height: number)
	for side = -1, 1, 2 do
		k:Box(side * 0.36, -0.1, 0, 0.3, height, 0.14, shade(P.Stem, 0.08), nil, { Ghost = true, Rot = CFrame.Angles(0, 0, side * -0.55) })
	end
end

function Blocky.Grass(k: any, size: number)
	for i, blade in { { 0, 1, 0.05 }, { 0.34, 0.75, -0.3 }, { -0.36, 0.7, 0.32 }, { 0.1, 0.6, -0.5 } } do
		k:Box(blade[1] * size, -0.15, (i % 2 - 0.5) * 0.3 * size, 0.22 * size, blade[2] * size * 1.6, 0.14 * size, P.Leaf[i % 3 + 1], nil, { Ghost = true, Rot = CFrame.Angles(0, i, blade[3]) })
	end
end

function Blocky.Mushroom(k: any, size: number, color: Color3, glow: boolean?): BasePart
	local material = if glow then Mat.Neon else nil
	local h = size * 0.75
	k:Box(0, -0.3, 0, size * 0.42, h * 0.35 + 0.3, size * 0.42, shade(P.Cream, -0.06), nil, GHOST)
	k:Box(0, 0, 0, size * 0.32, h, size * 0.32, P.Cream, nil, GHOST)
	local cap = k:Box(0, h, 0, size * 1.3, size * 0.34, size * 1.3, color, material, GHOST)
	k:Box(0, h + size * 0.34, 0, size * 0.86, size * 0.2, size * 0.86, shade(color, 0.08), material, GHOST)
	if not glow then
		local dot = size * 0.2
		k:Box(size * 0.3, h + size * 0.08, 0, dot, dot, size * 1.36, P.Cream, nil, GHOST)
		k:Box(0, h + size * 0.1, -size * 0.28, size * 1.36, dot, dot, P.Cream, nil, GHOST)
		k:Box(-size * 0.12, h + size * 0.36, size * 0.1, dot * 1.2, size * 0.22, dot * 1.2, P.Cream, nil, GHOST)
	end
	return cap
end

-- STONE AND WOOD ----------------------------------------------------------------------------------

function Blocky.Rock(k: any, size: number, moss: boolean?)
	local stone = P.Stone
	k:Box(0, -size * 0.15, 0, size, size * 0.72, size * 0.86, stone, nil, { Shadow = true, Tag = "Knobs", Name = "Rock" })
	k:Box(0, -size * 0.12, 0, size * 0.92, size * 0.82, size * 0.92, shade(stone, -0.07), nil, { Rot = CFrame.Angles(0, math.pi / 4, 0), Name = "Rock" })
	k:Box(size * 0.04, size * 0.5, 0, size * 0.66, size * 0.3, size * 0.6, shade(stone, 0.08), nil, { Rot = CFrame.Angles(0, 0.35, 0), Tag = "Knobs", Name = "Rock" })
	k:Box(size * 0.62, -0.3, size * 0.3, size * 0.45, size * 0.36 + 0.3, size * 0.42, shade(stone, -0.12), nil, { Rot = CFrame.Angles(0, 0.7, 0), Name = "Rock" })
	if moss then
		k:Box(size * 0.04, size * 0.78, 0, size * 0.7, size * 0.07, size * 0.5, P.Moss, nil, { Rot = CFrame.Angles(0, 0.35, 0), Ghost = true })
		k:Box(-size * 0.25, size * 0.4, 0, size * 0.56, size * 0.2, size * 0.9, P.Moss, nil, GHOST)
	end
end

-- Old wall of offset blocks with a pillar
function Blocky.Ruin(k: any, length: number)
	local n = math.max(2, math.round(length / 3))
	for row = 0, 2 do
		for i = 1, n - row do
			local x = (i - 0.5) * 3 + (row % 2) * 0.7
			k:Box(x, row * 1.7 - (if row == 0 then 0.5 else 0), 0, 2.94, if row == 0 then 2.16 else 1.66, 1.9, shade(P.Stone, ((i * 2 + row * 3) % 5 - 2) * 0.05), nil, { Name = "Ruin" })
		end
	end
	k:Box(1.4, 5, 0, 2.6, 0.24, 2.1, P.Moss, nil, GHOST)
	k:Box(-2.4, -0.5, 0, 3, 2, 3, P.Stone, nil, { Name = "Ruin" })
	k:Box(-2.4, 1.5, 0, 2.1, 6, 2.1, shade(P.Stone, 0.06), nil, { Name = "Ruin", Tag = "Knobs" })
	k:Box(-2.4, 7.5, 0, 2.7, 0.9, 2.7, shade(P.Stone, -0.05), nil, { Name = "Ruin" })
end

function Blocky.Stump(k: any, size: number)
	k:Box(0, -0.5, 0, size, size * 0.8 + 0.5, size, P.Bark, Mat.Wood, { Name = "Stump" })
	k:Box(0, -0.5, 0, size * 1.35, size * 0.25 + 0.5, size * 0.5, shade(P.Bark, -0.1), Mat.Wood, GHOST)
	k:Box(0, -0.5, 0, size * 0.5, size * 0.25 + 0.5, size * 1.35, shade(P.Bark, -0.1), Mat.Wood, GHOST)
	k:Box(0, size * 0.8, 0, size * 0.86, 0.08, size * 0.86, rgb(214, 160, 106), Mat.Wood, GHOST)
	k:Box(0, size * 0.8 + 0.06, 0, size * 0.44, 0.06, size * 0.44, rgb(186, 128, 80), Mat.Wood, GHOST)
end

function Blocky.Log(k: any, length: number)
	k:Box(0, -0.2, 0, length, 1.6, 1.5, P.Bark, Mat.Wood, { Name = "Log" })
	k:Box(0, 0.05, 0, length + 0.1, 1.1, 1, rgb(214, 160, 106), Mat.Wood, GHOST)
	k:Box(length * 0.2, 0.9, 0, 0.6, 1.3, 0.6, P.Bark, Mat.Wood, { Ghost = true, Rot = CFrame.Angles(0, 0, 0.5) })
end

function Blocky.Barrel(k: any, size: number)
	k:Cyl(0, 0, 0, 0.42 * size, 1.25 * size, P.Wood, Mat.WoodPlanks, { Name = "Barrel" })
	k:Cyl(0, 0.32 * size, 0, 0.48 * size, 0.6 * size, shade(P.Wood, 0.06), Mat.WoodPlanks, GHOST)
	for _, y in { 0.18, 0.95 } do
		k:Cyl(0, y * size, 0, 0.47 * size, 0.12 * size, P.Iron, Mat.Metal, GHOST)
	end
	k:Cyl(0, 1.2 * size, 0, 0.36 * size, 0.07 * size, shade(P.Wood, 0.15), Mat.WoodPlanks, GHOST)
end

function Blocky.Crate(k: any, size: number)
	k:Box(0, 0, 0, size * 0.92, size * 0.96, size * 0.92, shade(P.Wood, 0.12), Mat.WoodPlanks, { Name = "Crate" })
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			k:Box(sx * size * 0.44, 0, sz * size * 0.44, size * 0.14, size, size * 0.14, P.DarkWood, Mat.Wood, GHOST)
		end
	end
	for _, y in { 0, 0.88 } do
		k:Box(0, y * size, 0, size, size * 0.13, size * 0.8, P.DarkWood, Mat.Wood, GHOST)
		k:Box(0, y * size, 0, size * 0.8, size * 0.13, size, P.DarkWood, Mat.Wood, GHOST)
	end
	k:Box(0, size * 0.42, 0, size * 1.02, size * 0.14, size * 0.96, P.DarkWood, Mat.Wood, { Ghost = true, Rot = CFrame.Angles(math.pi / 4, 0, 0) })
	k:Box(0, size * 0.42, 0, size * 0.96, size * 0.14, size * 1.02, P.DarkWood, Mat.Wood, { Ghost = true, Rot = CFrame.Angles(0, 0, math.pi / 4) })
end

function Blocky.Bench(k: any)
	for _, z in { -0.55, 0.45 } do
		k:Box(0, 1.5, z, 6, 0.4, 0.92, P.Wood, Mat.Wood)
	end
	for _, y in { 2.2, 3.2 } do
		k:Box(0, y, 1.05, 6, 0.8, 0.3, P.Wood, Mat.Wood)
	end
	for side = -1, 1, 2 do
		k:Box(side * 2.5, 0, -0.6, 0.6, 1.5, 0.6, P.DarkWood, Mat.Wood)
		k:Box(side * 2.5, 0, 1, 0.6, 3.8, 0.5, P.DarkWood, Mat.Wood)
	end
end

-- Square lantern, returns the glowing part.
local function lantern(k: any, y: number, size: number): BasePart
	k:Box(0, y, 0, size, size * 0.18, size, P.Iron, nil, GHOST)
	local bulb = k:Box(0, y + size * 0.18, 0, size * 0.7, size, size * 0.7, P.Glow, Mat.SmoothPlastic, { Name = "Bulb", Ghost = true })
	k:Box(0, y + size * 0.18, 0, size * 0.78, size, size * 0.12, P.Iron, nil, GHOST)
	k:Box(0, y + size * 0.18, 0, size * 0.12, size, size * 0.78, P.Iron, nil, GHOST)
	k:Box(0, y + size * 1.18, 0, size * 1.1, size * 0.2, size * 1.1, P.Iron, nil, GHOST)
	k:Box(0, y + size * 1.38, 0, size * 0.6, size * 0.25, size * 0.6, P.Iron, nil, GHOST)
	return bulb
end

function Blocky.StreetLamp(k: any): BasePart
	k:Box(0, 0, 0, 1.3, 1.6, 1.3, P.Iron)
	k:Box(0, 1.6, 0, 0.6, 9, 0.6, P.Iron, nil, { Shadow = false })
	return lantern(k, 10.4, 1.7)
end

-- Wooden post with a lantern hanging on an arm along local X.
function Blocky.LanternPost(k: any): BasePart
	k:Box(0, 0, 0, 1.4, 1.1, 1.4, P.DarkWood, Mat.Wood)
	k:Box(0, 1.1, 0, 0.8, 6.6, 0.8, P.DarkWood, Mat.Wood)
	k:Box(1.1, 7.2, 0, 4, 0.7, 0.8, P.DarkWood, Mat.Wood, GHOST)
	k:Box(0.9, 5.9, 0, 0.45, 2, 0.45, P.DarkWood, Mat.Wood, { Ghost = true, Rot = CFrame.Angles(0, 0, -math.pi / 4) })
	k:Box(2.4, 6.6, 0, 0.16, 0.8, 0.16, P.Iron, nil, GHOST)
	return lantern(k:At(2.4, 0, 0), 4.6, 1.3)
end

return Blocky
