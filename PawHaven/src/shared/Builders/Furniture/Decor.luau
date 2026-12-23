--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker, Lighter = Kit.C, Kit.Darker, Kit.Lighter
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_vase = function(b: B, d: D)
		b.Cyl(0.8, 0.2, 0, 0, 0, d.Color)
		b.Ball(1.4, 1.5, 1.4, 0, 0.1, 0, d.Color)
		b.Cyl(0.6, 0.5, 0, 1.4, 0, d.Color)
		for i, color in { C.Red, C.Yellow, C.Pink } do
			local a = i * 2.09
			local x, z = math.cos(a) * 0.35, math.sin(a) * 0.35
			b.Cyl(0.1, 1.2, x * 0.6, 1.8, z * 0.6, C.Leaf)
			b.Ball(0.65, 0.5, 0.65, x, 2.95 - (i % 2) * 0.2, z, color)
		end
	end,
	furn_globe = function(b: B, d: D)
		b.Cyl(1.8, 0.3, 0, 0, 0, C.DarkWood, M.Wood)
		b.Cyl(0.3, 1.3, 0, 0.3, 0, C.Gold, M.Metal)
		b.Ball(2.3, 2.3, 2.3, 0, 1.5, 0, d.Color)
		b.Ball(1.1, 0.9, 0.5, -0.35, 2.6, -0.8, C.Leaf)
		b.Ball(0.8, 1, 0.5, 0.55, 1.9, -0.72, C.Leaf)
		b.Ball(0.5, 1.1, 1, 0.85, 2.3, 0.25, C.Leaf)
		b.Ball(0.5, 1, 1.2, -0.85, 1.9, 0.2, C.Leaf)
		b.Cyl(0.2, 0.2, 0, 3.75, 0, C.Gold, M.Metal)
	end,
	furn_folding_screen = function(b: B, d: D)
		for i = -1, 1 do
			local turn = if i == 0 then -12 else 12
			b.Box(1.9, 6.6, 0.15, i * 1.95, 0.2, 0, d.Color, M.Fabric, 0, turn)
			b.Box(2, 0.25, 0.3, i * 1.95, 6.7, 0, C.DarkWood, M.Wood, 0, turn)
			b.Box(2, 0.25, 0.3, i * 1.95, 0, 0, C.DarkWood, M.Wood, 0, turn)
			b.Ball(1, 1, 0.24, i * 1.95, 4, 0, C.Pink, nil, 0, turn)
			b.Ball(0.7, 1.6, 0.22, i * 1.95, 1.6, 0, C.Leaf, nil, 0, turn)
		end
		for _, x in { -2.9, -0.98, 0.98, 2.9 } do
			b.Box(0.2, 6.9, 0.2, x, 0, if math.abs(x) > 2 then (if x > 0 then -0.2 else 0.2) else (if x > 0 then 0.2 else -0.2), C.DarkWood, M.Wood)
		end
	end,
	furn_trophy = function(b: B, d: D)
		b.Box(1.6, 0.6, 1.6, 0, 0, 0, C.DarkWood, M.Wood)
		b.Box(0.9, 0.3, 0.06, 0, 0.15, -0.82, d.Color, M.Metal)
		b.Cyl(0.9, 0.2, 0, 0.6, 0, d.Color, M.Metal)
		b.Cyl(0.3, 0.8, 0, 0.8, 0, d.Color, M.Metal)
		b.Ball(1.4, 1.2, 1.4, 0, 1.4, 0, d.Color, M.Metal)
		b.Cyl(1.4, 0.9, 0, 2, 0, d.Color, M.Metal)
		b.Box(0.25, 0.8, 0.25, -0.85, 1.9, 0, d.Color, M.Metal)
		b.Box(0.25, 0.8, 0.25, 0.85, 1.9, 0, d.Color, M.Metal)
		b.Ball(0.6, 0.6, 0.2, 0, 2.1, -0.7, C.White, M.Neon)
		b.Ball(0.6, 0.6, 0.6, 0, 2.85, 0, Lighter(d.Color), M.Metal)
	end,
	furn_snowglobe = function(b: B, d: D)
		b.Cyl(2.8, 0.7, 0, 0, 0, C.DarkWood, M.Wood)
		b.Cyl(2.5, 0.2, 0, 0.7, 0, C.White, M.Sand)
		b.Ball(2.8, 2.8, 2.8, 0, 0.7, 0, d.Color, M.Glass).Transparency = 0.7
		b.Cyl(0.25, 0.4, -0.4, 0.9, 0.2, C.DarkWood)
		b.Cyl(1.1, 0.4, -0.4, 1.2, 0.2, C.DarkLeaf)
		b.Cyl(0.8, 0.4, -0.4, 1.6, 0.2, C.DarkLeaf)
		b.Cyl(0.45, 0.4, -0.4, 2, 0.2, C.White)
		b.Box(0.7, 0.55, 0.6, 0.6, 0.9, -0.1, C.Red)
		b.Wedge(0.8, 0.35, 0.4, 0.6, 1.45, -0.3, C.White)
		b.Wedge(0.8, 0.35, 0.4, 0.6, 1.45, 0.1, C.White, nil, 0, 180)
		for i = 0, 4 do
			local a = i * 1.7
			b.Ball(0.14, 0.14, 0.14, math.cos(a) * 0.7, 1.9 + (i % 3) * 0.4, math.sin(a) * 0.6, C.White, M.Neon)
		end
	end,
	furn_aquarium = function(b: B, d: D)
		b.Box(6, 1.8, 2.5, 0, 0, 0, C.DarkWood, M.Wood)
		b.Box(5.8, 0.4, 2.3, 0, 1.8, 0, C.Yellow, M.Sand)
		local water = b.Box(5.8, 2.7, 2.3, 0, 2.2, 0, d.Color, M.Glass)
		water.Transparency = 0.45
		local lid = b.Box(6, 0.4, 2.5, 0, 4.9, 0, C.Black)
		b.Light(lid, 12, 0.9, Color3.fromRGB(140, 210, 255))
		for i, color in { C.Orange, C.Yellow, C.Pink } do
			local x, y = -1.7 + (i - 1) * 1.6, 2.9 + (i % 2) * 0.8
			b.Ball(0.8, 0.5, 0.3, x, y, -0.3, color)
			b.Box(0.3, 0.4, 0.1, x + 0.45, y + 0.05, -0.3, Darker(color, 0.15), nil, 0, 0, 45)
		end
		b.Box(0.25, 1.6, 0.25, -2.3, 2.2, 0.5, C.Leaf, nil, 0, 0, 8)
		b.Box(0.25, 1.9, 0.25, -1.9, 2.2, 0.6, C.DarkLeaf, nil, 0, 0, -6)
		b.Box(0.25, 1.5, 0.25, 2.3, 2.2, 0.4, C.Leaf, nil, 0, 0, -8)
		b.Ball(1, 0.8, 0.8, 1.3, 2.1, 0.4, C.Stone, M.Slate)
		b.Box(0.9, 0.7, 0.6, 0.1, 2.2, 0.5, C.Clay, M.Brick)
	end,
	furn_statue = function(b: B, d: D)
		b.Box(3, 0.6, 3, 0, 0, 0, C.White, M.Marble)
		b.Box(2.4, 1.6, 2.4, 0, 0.6, 0, C.White, M.Marble)
		b.Box(2.8, 0.4, 2.8, 0, 2.2, 0, C.White, M.Marble)
		b.Box(1.6, 0.6, 0.06, 0, 1.1, -1.22, d.Color, M.Metal)
		b.Ball(2.2, 2, 1, 0, 2.7, 0, d.Color, M.Metal)
		b.Ball(0.8, 1.1, 0.8, -1.05, 4.2, 0, d.Color, M.Metal)
		b.Ball(0.8, 1.1, 0.8, 1.05, 4.2, 0, d.Color, M.Metal)
		b.Ball(0.85, 1.2, 0.8, -0.4, 4.9, 0, d.Color, M.Metal)
		local toe = b.Ball(0.85, 1.2, 0.8, 0.45, 4.9, 0, d.Color, M.Metal)
		b.Ball(0.35, 0.9, 0.35, 0, 6.1, 0, C.White, M.Neon)
		b.Ball(0.9, 0.35, 0.35, 0, 6.37, 0, C.White, M.Neon)
		b.Light(toe, 10, 0.7, C.Gold)
	end,
	furn_cactus = function(b: B, d: D)
		b.Cyl(1.7, 1.1, 0, 0, 0, C.Clay)
		b.Cyl(1.9, 0.25, 0, 0.95, 0, Darker(C.Clay, 0.12))
		b.Cyl(0.9, 2.1, 0, 1.1, 0, d.Color)
		b.Ball(0.9, 0.9, 0.9, 0, 2.75, 0, d.Color)
		b.Roll(0.4, 0.5, -0.6, 1.9, 0, d.Color)
		b.Cyl(0.42, 0.8, -0.78, 2, 0, d.Color)
		b.Roll(0.4, 0.5, 0.6, 1.6, 0, d.Color)
		b.Cyl(0.42, 1, 0.78, 1.7, 0, d.Color)
		b.Ball(0.5, 0.4, 0.5, 0, 3.55, 0, C.Pink)
	end,
	furn_flowerbox = function(b: B, d: D)
		b.Box(4, 1, 1.5, 0, 0, 0, d.Color, M.WoodPlanks)
		b.Box(3.8, 0.1, 1.3, 0, 0.98, 0, C.Soil, M.Sand)
		for i, color in { C.Red, C.Yellow, C.Pink, C.Purple, C.Orange } do
			local x, z = -1.6 + (i - 1) * 0.8, if i % 2 == 0 then 0.25 else -0.25
			b.Cyl(0.12, 0.9, x, 1, z, C.Leaf)
			b.Ball(0.55, 0.65, 0.55, x, 1.8, z, color)
			b.Ball(0.5, 0.35, 0.3, x + 0.2, 1, z, C.Leaf)
		end
	end,
	furn_plant_monstera = function(b: B, d: D)
		b.Cyl(1.6, 1.3, 0, 0, 0, C.White)
		b.Cyl(1.4, 0.1, 0, 1.25, 0, C.Soil, M.Sand)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			local h = 2.4 + (i % 3) * 0.75
			b.Cyl(0.12, h - 1.1, math.cos(a) * 0.35, 1.3, math.sin(a) * 0.35, C.DarkLeaf)
			b.Ball(1.1, 0.25, 1.1, math.cos(a) * 0.85, h, math.sin(a) * 0.85, if i % 2 == 0 then d.Color else C.Leaf)
		end
		b.Ball(1.2, 0.9, 1.2, 0, 4.1, 0, d.Color)
	end,
	furn_sunflower = function(b: B, d: D)
		b.Cyl(1.6, 1.2, 0, 0, 0, C.Blue)
		b.Cyl(1.4, 0.1, 0, 1.15, 0, C.Soil, M.Sand)
		b.Cyl(0.25, 3.6, 0, 1.2, 0, C.Leaf)
		b.Ball(0.9, 0.2, 0.5, -0.5, 2.4, 0, C.Leaf, nil, 0, 0, -20)
		b.Ball(0.9, 0.2, 0.5, 0.5, 3, 0, C.Leaf, nil, 0, 0, 20)
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			b.Ball(0.6, 0.6, 0.2, math.cos(a) * 0.65, 4.65 + math.sin(a) * 0.65, -0.25, d.Color)
		end
		b.Disc(0.9, 0.35, 0, 4.5, -0.3, C.DarkWood)
	end,
	furn_bonsai = function(b: B, d: D)
		b.Box(2.6, 0.6, 1.8, 0, 0.1, 0, C.Blue)
		b.Box(2.2, 0.1, 1.4, 0, 0, 0, C.Black)
		b.Box(2.3, 0.1, 1.5, 0, 0.65, 0, C.Leaf, M.Grass)
		b.Cyl(0.45, 1.2, 0.2, 0.7, 0, C.DarkWood, M.Wood, 0, 0, 20)
		b.Cyl(0.35, 1.1, -0.1, 1.6, 0, C.DarkWood, M.Wood, 0, 0, -20)
		b.Ball(1.5, 0.7, 1.4, -0.65, 1.7, 0, d.Color, M.Grass)
		b.Ball(1.5, 0.7, 1.4, 0.7, 2.1, 0, d.Color, M.Grass)
		b.Ball(1.7, 0.9, 1.5, 0, 2.6, 0, Lighter(d.Color, 0.12), M.Grass)
		b.Ball(0.5, 0.35, 0.4, -0.8, 0.7, -0.4, C.Stone, M.Slate)
	end,
	furn_tree_lemon = function(b: B, d: D)
		b.Cyl(2.2, 1.7, 0, 0, 0, C.Clay)
		b.Cyl(2.5, 0.3, 0, 1.5, 0, Darker(C.Clay, 0.12))
		b.Cyl(0.45, 3, 0, 1.8, 0, C.DarkWood, M.Wood)
		b.Ball(3.6, 3, 3.6, 0, 4.3, 0, C.Leaf, M.Grass)
		b.Ball(2.4, 2, 2.4, 0.3, 5.9, 0.2, C.DarkLeaf, M.Grass)
		for i = 0, 6 do
			local a = i * 2.4
			local y = 4.7 + (i % 4) * 0.5
			b.Ball(0.45, 0.55, 0.45, math.cos(a) * 1.55, y, math.sin(a) * 1.55, d.Color)
		end
	end,
	furn_palm = function(b: B, d: D)
		b.Cyl(2.4, 1.5, 0, 0, 0, C.LightWood, M.WoodPlanks)
		b.Cyl(2.1, 0.1, 0, 1.45, 0, C.Soil, M.Sand)
		for i = 0, 4 do
			b.Cyl(0.75 - i * 0.07, 1.3, i * 0.06, 1.5 + i * 1.25, 0, if i % 2 == 0 then C.Wood else C.DarkWood, M.Wood)
		end
		for i = 0, 6 do
			local a = i / 7 * 360
			local r = math.rad(a)
			b.Ball(3, 0.25, 0.9, 0.24 + math.cos(r) * 1.35, 7.7, -math.sin(r) * 1.35, if i % 2 == 0 then d.Color else C.DarkLeaf, nil, 0, a, -18)
		end
		b.Ball(0.5, 0.5, 0.5, 0.5, 7.2, 0.3, C.DarkWood)
		b.Ball(0.5, 0.5, 0.5, 0, 7.2, -0.3, C.DarkWood)
		b.Ball(1, 0.9, 1, 0.24, 8, 0, d.Color)
	end,
} :: { [string]: (B, D) -> () }
