--!strict
--[[
	House exteriors, built from parts. Local coordinates as in Furniture/Kit: origin = centre of the lot on the
	ground, front (street side) = -Z. Every house has one part named "Door" at ground level; HousingService turns
	it into the entrance. The PrimaryPart is the foundation.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Kit = require(script.Parent.Furniture.Kit)
local Studs = require(script.Parent.Parent.Util.Studs)

type B = Kit.Builder
local C, Darker, Lighter = Kit.C, Kit.Darker, Kit.Lighter
local M = Enum.Material

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Entrance on a wall whose outer face is at z.
local function door(b: B, x: number, z: number, color: Color3, frame: Color3)
	b.Box(5.2, 7.9, 0.5, x, 0.4, z - 0.15, frame, M.Wood)
	b.Box(4.2, 7.2, 0.5, x, 0.5, z - 0.35, color, M.Wood).Name = "Door"
	b.Box(2.6, 2, 0.2, x, 4.8, z - 0.6, C.Glass, M.Glass)
	b.Ball(0.5, 0.5, 0.5, x + 1.5, 3.6, z - 0.75, C.Gold, M.Metal)
	b.Box(6.6, 0.4, 2.6, x, 0, z - 1.6, C.Stone, M.Slate)
end

-- Window on a wall; side = true for walls facing left or right.
local function window(b: B, x: number, y: number, z: number, w: number, h: number, frame: Color3, side: boolean?)
	local turn = if side then 90 else 0
	b.Box(w + 0.8, h + 0.8, 0.5, x, y - 0.4, z, frame, M.Wood, 0, turn)
	b.Box(w, h, 0.7, x, y, z, C.Glass, M.Glass, 0, turn).Reflectance = 0.1
	b.Box(0.25, h, 0.85, x, y, z, frame, M.Wood, 0, turn)
	b.Box(w, 0.25, 0.85, x, y + h / 2 - 0.12, z, frame, M.Wood, 0, turn)
end

-- Gable roof with the ridge along X.
local function gable(b: B, x: number, y: number, z: number, w: number, h: number, d: number, color: Color3, material: Enum.Material?)
	b.Wedge(w, h, d / 2, x, y, z - d / 4, color, material)
	b.Wedge(w, h, d / 2, x, y, z + d / 4, color, material, 0, 180)
end

-- Cone made of discs.
local function cone(b: B, x: number, y: number, z: number, dia: number, h: number, steps: number, color: Color3, material: Enum.Material?)
	for i = 0, steps - 1 do
		b.Cyl(dia * (1 - i / steps), h / steps + 0.05, x, y + i * h / steps, z, if i % 2 == 0 then color else Darker(color, 0.08), material)
	end
end

local function bush(b: B, x: number, z: number, size: number)
	local w = math.max(2, math.round(size))
	b.Box(w, math.max(1, math.round(size * 0.6)), w, x, 0, z, C.Leaf, M.Grass)
	b.Box(math.max(1, w - 1), 1, math.max(1, w - 1), x, math.max(1, math.round(size * 0.6)), z, C.Leaf, M.Grass)
end

local styles: { [string]: (B) -> Part } = {}

function styles.Cottage(b)
	local wall, wood = rgb(255, 236, 206), C.DarkWood
	local base = b.Box(27, 0.6, 21, 0, 0, 2, C.Stone, M.Slate)
	b.Box(24, 10, 18, 0, 0.6, 2, wall, M.SmoothPlastic)
	for _, x in { -12, 12 } do
		for _, z in { -7, 11 } do
			b.Box(1, 10, 1, x, 0.6, z, wood, M.Wood)
		end
	end
	gable(b, 0, 10.4, 2, 28, 8, 23, rgb(214, 96, 78), M.WoodPlanks)
	b.Box(3, 7, 3, 7, 13, 6, rgb(176, 104, 88), M.Brick)
	b.Box(3.6, 0.7, 3.6, 7, 20, 6, C.Stone, M.Slate)
	door(b, 0, -7, rgb(64, 178, 191), C.White)
	window(b, -7.5, 3.6, -7, 4, 4, C.White)
	window(b, 7.5, 3.6, -7, 4, 4, C.White)
	window(b, -12, 3.6, 2, 5, 4, C.White, true)
	window(b, 12, 3.6, 2, 5, 4, C.White, true)
	for _, x in { -7.5, 7.5 } do
		b.Box(5.4, 1.1, 1.2, x, 1.9, -7.9, wood, M.Wood)
		b.Ball(1.5, 1.2, 1.2, x - 1.5, 2.6, -8, C.Red)
		b.Ball(1.5, 1.2, 1.2, x, 2.6, -8, C.Yellow)
		b.Ball(1.5, 1.2, 1.2, x + 1.5, 2.6, -8, C.Pink)
	end
	bush(b, -14, -6, 4)
	bush(b, 14, -6, 4)
	return base
end

function styles.Family(b)
	local wall, trim = rgb(170, 212, 236), C.White
	local base = b.Box(38, 0.6, 28, 0, 0, 3, C.Stone, M.Slate)
	b.Box(34, 11, 22, 0, 0.6, 5, wall, M.WoodPlanks)
	b.Box(22, 9, 20, -4, 11.6, 5, wall, M.WoodPlanks)
	b.Box(35, 0.7, 23, 0, 11.3, 5, trim, M.Wood)
	gable(b, -4, 20.6, 5, 25, 7, 24, rgb(92, 104, 140), M.WoodPlanks)
	gable(b, 12, 11.9, 5, 11, 5, 24, rgb(92, 104, 140), M.WoodPlanks)
	-- porch
	b.Box(20, 0.5, 6, -4, 0.3, -8.8, C.LightWood, M.WoodPlanks)
	b.Box(21, 0.6, 7, -4, 9.6, -9, rgb(92, 104, 140), M.WoodPlanks)
	for _, x in { -13, -8.5, 0.5, 5 } do
		b.Box(0.8, 9, 0.8, x, 0.6, -11.4, trim, M.Wood)
	end
	door(b, -4, -6, rgb(255, 122, 89), trim)
	b.Box(6.6, 0.4, 2, -4, 0, -12.6, C.Stone, M.Slate)
	window(b, -11, 3.6, -6, 4.5, 4.5, trim)
	window(b, 3, 3.6, -6, 4.5, 4.5, trim)
	window(b, -11, 14, -5, 4, 4, trim)
	window(b, -4, 14, -5, 4, 4, trim)
	window(b, 3, 14, -5, 4, 4, trim)
	b.Box(8.4, 8, 0.6, 12, 0.6, -6, C.White, M.Metal)
	for i = 1, 3 do
		b.Box(8.4, 0.2, 0.75, 12, 0.6 + i * 2, -6, C.Metal, M.Metal)
	end
	window(b, -17, 3.6, 5, 6, 4.5, trim, true)
	window(b, 17, 3.6, 5, 6, 4.5, trim, true)
	bush(b, 7, -8, 3.4)
	bush(b, 17.5, -8, 3.4)
	bush(b, -17, -9, 4)
	return base
end

function styles.Beach(b)
	local wall, trim, roof = rgb(255, 250, 238), rgb(64, 178, 191), rgb(255, 196, 110)
	local base = b.Box(42, 0.5, 34, 0, 0, 0, rgb(240, 218, 164), M.Sand)
	b.Box(30, 11, 18, 0, 0.5, 6, wall, M.WoodPlanks)
	b.Box(30.4, 1.2, 18.4, 0, 0.5, 6, trim, M.Wood)
	b.Box(38, 0.5, 10, 0, 0.35, -8, C.LightWood, M.WoodPlanks)
	gable(b, 0, 11.4, 3, 36, 6, 28, roof, M.Fabric)
	for _, x in { -16, -6, 6, 16 } do
		b.Cyl(0.9, 11, x, 0.6, -9.6, C.Wood, M.Wood)
	end
	door(b, 0, -3, trim, C.White)
	b.Box(6.6, 0.3, 2.4, 0, 0, -13.8, C.LightWood, M.Wood)
	window(b, -9, 3, -3, 7, 6, trim)
	window(b, 9, 3, -3, 7, 6, trim)
	window(b, -15, 4, 6, 6, 5, trim, true)
	window(b, 15, 4, 6, 6, 5, trim, true)
	-- hammock, surfboard, palm
	b.Box(5, 0.25, 2, -11, 2.6, -9.6, C.Orange, M.Fabric)
	b.Ball(2, 9, 0.5, 13.5, 0.9, -4.6, C.Pink, nil, -8)
	b.Box(0.3, 8, 0.55, 13.5, 1.4, -4.6, C.White, nil, -8)
	for i = 0, 5 do
		b.Cyl(1.6 - i * 0.1, 3, 18 + i * 0.35, i * 2.8, -11, if i % 2 == 0 then C.Wood else C.DarkWood, M.Wood, 0, 0, -6)
	end
	for i = 0, 6 do
		local a = i / 7 * 360
		local r = math.rad(a)
		b.Ball(9, 0.6, 2.4, 20 + math.cos(r) * 3.8, 15.8, -11 - math.sin(r) * 3.8, if i % 2 == 0 then C.Leaf else C.DarkLeaf, nil, 0, a, -20)
	end
	b.Ball(1.3, 1.3, 1.3, 20.8, 15.2, -11.8, C.DarkWood)
	b.Ball(1.3, 1.3, 1.3, 19.4, 15.2, -11.9, C.DarkWood)
	return base
end

function styles.Tree(b)
	local bark, plank = rgb(134, 94, 64), C.LightWood
	local base = b.Cyl(26, 0.5, 0, 0, 0, C.Green, M.Grass)
	b.Cyl(13, 18, 0, 0.4, 0, bark, M.Wood)
	for _, degrees in { 0, 62, 118, 242, 298 } do -- 180 = front, stays free for the door
		local a = math.rad(degrees)
		b.Ball(7, 6, 7, math.sin(a) * 6.5, -2, math.cos(a) * 6.5, Darker(bark, 0.08), M.Wood)
	end
	door(b, 0, -6.6, rgb(112, 204, 124), Darker(bark, 0.3))
	window(b, 0, 11, -6.4, 3, 3, plank)
	-- platform and cabin
	b.Cyl(30, 1, 0, 18, 0, plank, M.WoodPlanks)
	b.Box(18, 9, 15, 0, 19, 2, rgb(214, 164, 110), M.WoodPlanks)
	gable(b, 0, 27.8, 2, 21, 7, 19, rgb(108, 176, 96), M.Grass)
	window(b, -5, 21.6, -5.5, 4, 4, C.White)
	window(b, 5, 21.6, -5.5, 4, 4, C.White)
	b.Box(3.4, 6.6, 0.5, 0, 19, -5.6, C.DarkWood, M.Wood)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		b.Box(0.5, 3.4, 0.5, math.sin(a) * 14, 19, math.cos(a) * 14, C.Wood, M.Wood)
		b.Box(7.4, 0.4, 0.4, math.sin(a + 0.262) * 13.5, 22, math.cos(a + 0.262) * 13.5, C.Wood, M.Wood, 0, math.deg(a + 0.262))
	end
	-- branches and leaves
	for _, p in { { -13, 24, 7, 13 }, { 13, 25, 6, 14 }, { 0, 32, 10, 17 }, { -10, 33, 3, 12 }, { 10, 34, 4, 12 } } do
		local color = if p[4] > 13 then C.Leaf else C.DarkLeaf
		local w = math.round(p[4] / 2) * 2
		b.Box(w - 2, 2, w - 2, p[1], p[2], p[3], color, M.Grass)
		b.Box(w, 5, w, p[1], p[2] + 2, p[3], color, M.Grass)
		b.Box(w - 4, 2, w - 4, p[1], p[2] + 7, p[3], color, M.Grass)
	end
	-- swing
	b.Box(4, 0.3, 1.4, 10.5, 2.4, -3, C.Red, M.Wood)
	b.Cyl(0.2, 15.6, 8.8, 2.5, -3, C.Cream)
	b.Cyl(0.2, 15.6, 12.2, 2.5, -3, C.Cream)
	return base
end

function styles.Lighthouse(b)
	local base = b.Cyl(30, 1, 0, 0, 0, C.Stone, M.Slate)
	for i = 0, 5 do
		b.Cyl(18 - i * 1.4, 6.05, 0, 0.8 + i * 6, 0, if i % 2 == 0 then C.White else rgb(230, 84, 84))
	end
	door(b, 0, -8.9, rgb(64, 120, 190), C.White)
	window(b, 0, 14, -7.8, 2.6, 3.4, C.White)
	window(b, 0, 26, -6.4, 2.6, 3.4, C.White)
	b.Cyl(16, 0.8, 0, 36.8, 0, C.Black, M.Metal)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		b.Cyl(0.35, 2.6, math.sin(a) * 7.6, 37.6, math.cos(a) * 7.6, C.White, M.Metal)
		b.Box(5.9, 0.3, 0.3, math.sin(a + 0.393) * 7, 40, math.cos(a + 0.393) * 7, C.White, M.Metal, 0, math.deg(a + 0.393))
	end
	b.Cyl(8, 6, 0, 37.6, 0, C.Glass, M.Glass).Transparency = 0.45
	local lamp = b.Ball(4, 4, 4, 0, 38.6, 0, C.Yellow, M.Neon)
	b.Light(lamp, 60, 1.5, C.Warm)
	cone(b, 0, 43.6, 0, 11, 5, 5, rgb(230, 84, 84))
	b.Ball(1.2, 1.2, 1.2, 0, 48.4, 0, C.Gold, M.Metal)
	-- keeper's annex
	b.Box(12, 8, 11, 12, 0.6, 4, C.White, M.Brick)
	gable(b, 12, 8.6, 4, 13.5, 4.5, 13, rgb(230, 84, 84), M.WoodPlanks)
	window(b, 13.5, 3, -1.5, 4, 3.4, rgb(64, 120, 190))
	for _, p in { { -12, -8, 5 }, { -14.5, -4, 4 }, { -11, 9, 6 }, { 10, -11, 3.6 } } do
		b.Ball(p[3], p[3] * 0.7, p[3], p[1], -0.4, p[2], C.Stone, M.Slate)
	end
	return base
end

function styles.Villa(b)
	local wall, dark = rgb(248, 248, 250), rgb(70, 74, 92)
	local base = b.Box(50, 0.5, 40, 0, 0, 2, rgb(206, 210, 218), M.Concrete)
	b.Box(30, 11, 22, -6, 0.5, 8, wall)
	b.Box(32, 0.8, 26, -6, 11.5, 7, dark, M.Metal)
	b.Box(26, 9.5, 18, 6, 12.3, 8, dark, M.WoodPlanks)
	b.Box(30, 0.8, 23, 6, 21.8, 7, wall)
	b.Box(1.2, 11, 1.2, 18, 0.5, 0.5, dark, M.Metal)
	b.Box(1.2, 11, 1.2, 18, 0.5, 16, dark, M.Metal)
	door(b, 2, -3, rgb(255, 183, 62), dark)
	window(b, -7, 1.6, -3, 9, 8.4, dark)
	window(b, -17, 1.6, -3, 6, 8.4, dark)
	window(b, 0.5, 13.8, -1, 9, 6.4, wall)
	window(b, 12, 13.8, -1, 9, 6.4, wall)
	window(b, -21, 2, 8, 12, 7, dark, true)
	-- balcony with glass railing
	b.Box(13, 3, 0.2, -14, 12.4, -5.6, C.Glass, M.Glass).Transparency = 0.5
	b.Box(0.2, 3, 12, -21.6, 12.4, 1, C.Glass, M.Glass).Transparency = 0.5
	-- pool
	b.Box(18, 0.5, 12, 14, 0.3, -11, C.White, M.Marble)
	b.Box(16, 0.3, 10, 14, 0.55, -11, C.Water, M.Glass)
	b.Cyl(3, 0.4, 11, 0.8, -12, C.Pink)
	b.Cyl(1.5, 0.45, 11, 0.8, -12, C.Water, M.Glass)
	for i = 0, 1 do
		b.Box(2.6, 0.6, 6, -9 - i * 4.5, 0.9, -11, C.LightWood, M.WoodPlanks)
		b.Box(2.6, 0.5, 2.6, -9 - i * 4.5, 1.6, -7.7, C.Orange, M.Fabric, -40)
	end
	b.Cyl(0.4, 8, -18.5, 0.5, -11, C.White)
	cone(b, -18.5, 8, -11, 9, 2, 3, C.Orange, M.Fabric)
	bush(b, 22, 0, 4)
	bush(b, -22, -8, 4)
	return base
end

function styles.Mushroom(b)
	local stem, cap = rgb(255, 242, 220), rgb(236, 84, 96)
	local base = b.Cyl(34, 0.5, 0, 0, 0, C.Green, M.Grass)
	b.Cyl(20, 12, 0, 0.4, 0, stem)
	b.Ball(23, 8, 23, 0, -2, 0, stem)
	b.Cyl(24, 0.8, 0, 11.6, 0, rgb(255, 226, 196), M.Fabric)
	b.Ball(38, 24, 38, 0, 6.5, 0, cap)
	b.Cyl(33, 0.6, 0, 11.4, 0, rgb(255, 214, 190), M.Fabric)
	-- white dots on the cap (ellipsoid, centre y = 18.5)
	for i = 0, 6 do
		local a, up = i / 7 * math.pi * 2, if i % 2 == 0 then 0.35 else 0.8
		local r = math.cos(up) * 18.3
		b.Ball(5, 5, 5, math.sin(a) * r, 18.5 + math.sin(up) * 11.3 - 2.5, math.cos(a) * r, C.White)
	end
	b.Ball(6, 3, 6, 0, 28.3, 0, C.White)
	b.Ball(8, 10, 2, 0, -0.4, -10.4, C.DarkWood, M.Wood)
	door(b, 0, -11, rgb(120, 200, 110), C.DarkWood)
	for _, s in { -1, 1 } do
		b.Cyl(4.4, 1, s * 7.2, 4, -7.6, C.DarkWood, M.Wood, 90, 0, s * 43)
		b.Cyl(3.4, 1.2, s * 7.2, 4.5, -7.6, C.Yellow, M.Neon, 90, 0, s * 43)
	end
	b.Cyl(2.4, 7, 9, 26, 5, C.Stone, M.Cobblestone)
	-- little neighbours
	for _, p in { { -13, -9, 3 }, { 13.5, -8, 4 }, { 14, 7, 3 } } do
		b.Cyl(p[3] * 0.4, p[3], p[1], 0.4, p[2], stem)
		b.Ball(p[3] * 1.4, p[3] * 0.8, p[3] * 1.4, p[1], p[3] * 0.8, p[2], C.Purple)
	end
	local lantern = b.Ball(1.4, 1.4, 1.4, 4.4, 7.6, -12, C.Yellow, M.Neon)
	b.Light(lantern, 18, 1, C.Warm)
	return base
end

function styles.Castle(b)
	local stone, roof = rgb(206, 204, 220), rgb(112, 96, 200)
	local base = b.Box(48, 0.6, 42, 0, 0, 3, C.Stone, M.Cobblestone)
	b.Box(34, 15, 26, 0, 0.6, 5, stone, M.Brick)
	b.Box(20, 10, 16, 0, 15.6, 6, Lighter(stone, 0.2), M.Brick)
	gable(b, 0, 25.6, 6, 22, 8, 18, roof, M.Slate)
	for i = -4, 4 do
		if math.abs(i) > 0 then
			b.Box(2, 2, 1.6, i * 3.7, 15.6, -7.4, stone, M.Brick)
		end
	end
	for _, x in { -18, 18 } do
		for _, z in { -8, 18 } do
			b.Cyl(9, 21, x, 0.4, z, stone, M.Brick)
			b.Cyl(10.4, 1.4, x, 20.6, z, Lighter(stone, 0.2), M.Brick)
			cone(b, x, 22, z, 11, 10, 5, roof, M.Slate)
			b.Cyl(0.25, 4, x, 31.5, z, C.Gold, M.Metal)
			b.Box(2.6, 1.5, 0.15, x + 1.3, 33.8, z, C.Pink, M.Fabric)
		end
		window(b, x, 9, -12.4, 2, 4, C.Gold)
	end
	-- gatehouse
	b.Box(12, 14, 4, 0, 0.6, -9.5, Lighter(stone, 0.2), M.Brick)
	for _, x in { -5, -1.7, 1.7, 5 } do
		b.Box(2, 1.8, 4.4, x, 14.6, -9.5, Lighter(stone, 0.2), M.Brick)
	end
	door(b, 0, -11.5, C.DarkWood, C.Gold)
	b.Box(3, 3.4, 0.3, 0, 9.4, -11.6, roof, M.Fabric)
	b.Ball(1.6, 1.4, 0.4, 0, 10.2, -11.7, C.Gold, M.Metal)
	window(b, -10, 5, -8, 3, 5, C.Gold)
	window(b, 10, 5, -8, 3, 5, C.Gold)
	window(b, -5, 18, -2, 3, 5, C.Gold)
	window(b, 5, 18, -2, 3, 5, C.Gold)
	for _, x in { -4.6, 4.6 } do
		local torch = b.Ball(0.9, 1.3, 0.9, x, 7.6, -12.2, C.Orange, M.Neon)
		b.Light(torch, 14, 1, C.Orange)
		b.Cyl(0.4, 1.6, x, 6.2, -12.2, C.DarkWood, M.Wood)
	end
	b.Box(9, 0.4, 5, 0, 0, -14.5, C.DarkWood, M.WoodPlanks)
	return base
end

local HouseModelBuilder = {}

-- base = centre of the lot on the ground, facing the street
function HouseModelBuilder.BuildAt(houseId: string, base: CFrame): Model
	local house = Houses[houseId]
	assert(house, "unknown house " .. tostring(houseId))
	local builder = Kit.new(houseId, base)
	local foundation = (styles[house.Style] or styles.Cottage)(builder)
	foundation.Name = "Foundation"
	builder.Model.PrimaryPart = foundation
	Studs.ApplyAll(builder.Model)
	return builder.Model
end

function HouseModelBuilder.Build(houseId: string): Model
	return HouseModelBuilder.BuildAt(houseId, CFrame.identity)
end

return HouseModelBuilder
