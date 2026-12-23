--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker, Lighter = Kit.C, Kit.Darker, Kit.Lighter
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_coffee_table = function(b: B, d: D)
		b.Box(5, 0.3, 3, 0, 1.05, 0, d.Color, M.Wood)
		for _, x in { -2.1, 2.1 } do
			for _, z in { -1.1, 1.1 } do
				b.Box(0.35, 1.05, 0.35, x, 0, z, Darker(d.Color), M.Wood)
			end
		end
		b.Box(4.2, 0.15, 2.2, 0, 0.35, 0, Lighter(d.Color, 0.2), M.Wood)
		b.Box(1.1, 0.14, 0.8, -1.2, 1.35, 0.2, C.Blue, nil, 0, 15)
		b.Ball(0.6, 0.14, 0.6, 1.2, 1.35, -0.2, C.Yellow)
	end,
	furn_beanbag = function(b: B, d: D)
		b.Ball(3.5, 1.9, 3.5, 0, 0, 0, d.Color, M.Fabric)
		b.Ball(3, 2.4, 1.8, 0, 0.1, 0.8, d.Color, M.Fabric)
		b.Ball(2.2, 0.5, 1.8, 0, 1.45, -0.4, Lighter(d.Color, 0.2), M.Fabric)
		b.Ball(0.4, 0.3, 0.4, 0, 2.2, 0.9, Darker(d.Color), M.Fabric)
	end,
	furn_armchair = function(b: B, d: D)
		for _, x in { -1.4, 1.4 } do
			b.Box(0.35, 0.5, 0.35, x, 0, -1.3, C.DarkWood, M.Wood)
			b.Box(0.35, 0.5, 0.35, x, 0, 1.3, C.DarkWood, M.Wood)
			b.Box(0.8, 1.6, 3.2, x * 1.14, 0.5, -0.1, d.Color, M.Fabric)
			b.Ball(0.8, 0.8, 0.8, x * 1.14, 1.7, -1.3, d.Color, M.Fabric)
		end
		b.Box(2.5, 0.9, 3, 0, 0.5, 0, Darker(d.Color, 0.12), M.Fabric)
		b.Box(2.3, 0.5, 2.4, 0, 1.4, -0.3, Lighter(d.Color, 0.25), M.Fabric)
		b.Box(3.6, 3, 0.8, 0, 0.5, 1.3, d.Color, M.Fabric)
		b.Ball(1.5, 1.3, 0.6, 0, 1.8, 0.7, C.Yellow, M.Fabric)
	end,
	furn_sofa = function(b: B, d: D)
		b.Box(8, 0.4, 3.1, 0, 0, 0.1, C.DarkWood, M.Wood)
		b.Box(6.6, 0.9, 3.1, 0, 0.4, 0, Darker(d.Color, 0.12), M.Fabric)
		b.Box(7.6, 3.1, 0.8, 0, 0.4, 1.35, d.Color, M.Fabric)
		for _, x in { -3.55, 3.55 } do
			b.Box(0.9, 1.7, 3.3, x, 0.4, -0.1, d.Color, M.Fabric)
		end
		for i = -1, 1 do
			b.Box(2.1, 0.5, 2.5, i * 2.15, 1.3, -0.35, Lighter(d.Color, 0.2), M.Fabric)
			b.Box(2.1, 1.5, 0.5, i * 2.15, 1.7, 0.8, Lighter(d.Color, 0.2), M.Fabric, -10)
		end
		b.Ball(1.4, 1.2, 0.6, -2.4, 1.8, 0.2, C.Yellow, M.Fabric)
		b.Ball(1.4, 1.2, 0.6, 2.4, 1.8, 0.2, C.Blue, M.Fabric)
	end,
	furn_bookshelf = function(b: B, d: D)
		b.Box(5, 8, 0.2, 0, 0, 0.65, Darker(d.Color), M.Wood)
		b.Box(0.3, 8, 1.4, -2.35, 0, 0, d.Color, M.Wood)
		b.Box(0.3, 8, 1.4, 2.35, 0, 0, d.Color, M.Wood)
		for i = 0, 4 do
			b.Box(4.4, 0.25, 1.4, 0, i * 1.93, 0, d.Color, M.Wood)
		end
		local colors = { C.Red, C.Blue, C.Yellow, C.Green, C.Purple, C.Orange, C.Pink, C.Cream }
		for i = 0, 7 do
			local shelf = i // 2
			b.Box(1.5 - (i % 3) * 0.2, 1.2 + (i % 3) * 0.12, 0.9, if i % 2 == 0 then -1.2 else 0.8, 0.25 + shelf * 1.93, 0.05, colors[i + 1])
		end
		b.Ball(0.6, 0.6, 0.6, 1.8, 0.25, -0.1, C.Gold, M.Metal)
	end,
	furn_desk = function(b: B, d: D)
		b.Box(6, 0.3, 3, 0, 2.6, 0, d.Color, M.Wood)
		b.Box(1.6, 2.6, 2.6, 2, 0, 0.1, Lighter(d.Color, 0.3), M.Wood)
		for i = 0, 2 do
			b.Box(1.4, 0.7, 0.1, 2, 0.2 + i * 0.8, -1.22, Darker(d.Color, 0.12), M.Wood)
		end
		b.Box(0.3, 2.6, 0.3, -2.7, 0, -1.2, C.Metal, M.Metal)
		b.Box(0.3, 2.6, 0.3, -2.7, 0, 1.2, C.Metal, M.Metal)
		b.Box(0.8, 0.1, 0.6, -0.4, 2.9, 0.7, C.Black)
		b.Box(0.2, 0.4, 0.15, -0.4, 2.95, 0.8, C.Black)
		b.Box(2.2, 1.25, 0.15, -0.4, 3.25, 0.65, C.Black)
		b.Box(2, 1.05, 0.05, -0.4, 3.35, 0.56, C.Water, M.Neon)
		b.Box(1.7, 0.1, 0.6, -0.4, 2.9, -0.5, C.White)
		b.Box(0.3, 0.1, 0.45, 0.8, 2.9, -0.5, C.White)
		b.Cyl(0.4, 0.6, -2.3, 2.9, 0.5, C.Red)
		b.Cyl(0.1, 0.9, -2.3, 3.1, 0.5, C.Yellow, nil, 0, 0, 10)
	end,
	furn_tv = function(b: B, d: D)
		b.Box(7, 1.1, 2, 0, 0.2, 0, C.LightWood, M.Wood)
		b.Box(6.4, 0.2, 1.6, 0, 0, 0, C.DarkWood, M.Wood)
		b.Box(3, 0.7, 0.1, -1.7, 0.4, -0.96, C.White, M.Wood)
		b.Box(3, 0.7, 0.1, 1.7, 0.4, -0.96, C.White, M.Wood)
		b.Box(1.8, 0.15, 0.9, 0, 1.3, 0.2, C.Black)
		b.Box(0.4, 0.5, 0.2, 0, 1.4, 0.3, C.Black)
		b.Box(6.2, 3.3, 0.25, 0, 1.7, 0.2, d.Color)
		local screen = b.Box(5.8, 2.9, 0.06, 0, 1.9, 0.05, Color3.fromRGB(120, 200, 255), M.Neon)
		b.Box(5.8, 1, 0.06, 0, 1.9, 0.02, C.Green, M.Neon)
		b.Ball(0.9, 0.9, 0.06, 1.7, 3.6, 0, C.Yellow, M.Neon)
		b.Ball(1.3, 1, 0.08, -0.8, 2.5, -0.02, C.Orange, M.Neon)
		b.Light(screen, 9, 0.6, Color3.fromRGB(170, 215, 255))
	end,
	furn_fireplace = function(b: B, d: D)
		b.Box(7, 0.4, 2.5, 0, 0, 0, C.Stone, M.Slate)
		b.Box(1.5, 4.4, 2, -2.4, 0.4, 0.2, d.Color, M.Brick)
		b.Box(1.5, 4.4, 2, 2.4, 0.4, 0.2, d.Color, M.Brick)
		b.Box(3.4, 1.2, 2, 0, 3.6, 0.2, d.Color, M.Brick)
		b.Box(3.4, 3.2, 0.4, 0, 0.4, 1, C.Black, M.Brick)
		b.Box(7, 0.4, 2.5, 0, 4.8, 0, C.DarkWood, M.Wood)
		b.Box(4.4, 2.8, 1.6, 0, 5.2, 0.4, d.Color, M.Brick)
		b.Roll(0.5, 2.4, 0, 0.45, 0.2, C.DarkWood, M.Wood)
		b.Roll(0.5, 2, 0, 0.45, -0.4, C.DarkWood, M.Wood)
		local fire = b.Ball(1.6, 1.9, 0.9, 0, 0.8, 0.1, C.Orange, M.Neon)
		b.Ball(0.9, 1.2, 0.6, -0.1, 0.8, -0.2, C.Yellow, M.Neon)
		b.Ball(0.8, 1.1, 0.6, 0.8, 0.7, 0.1, C.Red, M.Neon)
		b.Cyl(0.35, 0.7, -2.7, 5.2, -0.6, C.Cream)
		b.Cyl(0.35, 1, 2.7, 5.2, -0.6, C.Cream)
		b.Light(fire, 18, 1.2, C.Orange)
	end,
	furn_piano = function(b: B, d: D)
		b.Box(6.8, 3.6, 1.4, 0, 0.6, 0.75, d.Color, M.Wood)
		b.Box(7, 0.3, 1.8, 0, 4.2, 0.6, Lighter(d.Color, 0.12), M.Wood)
		b.Box(6.8, 0.4, 1.4, 0, 2, -0.7, d.Color, M.Wood)
		b.Box(6.2, 0.15, 0.9, 0, 2.4, -0.8, C.White)
		for i = 0, 6 do
			b.Box(0.3, 0.15, 0.5, -2.6 + i * 0.86, 2.5, -0.55, C.Black)
		end
		b.Box(0.5, 2, 0.5, -3.1, 0, -1.1, d.Color, M.Wood)
		b.Box(0.5, 2, 0.5, 3.1, 0, -1.1, d.Color, M.Wood)
		b.Box(6.8, 0.6, 1.4, 0, 0, 0.75, Lighter(d.Color, 0.12), M.Wood)
		b.Box(2, 1.2, 0.1, 0, 2.9, 0, C.Cream, nil, -8)
		b.Cyl(0.3, 0.5, 2.6, 4.5, 0.6, C.Gold, M.Metal)
	end,
} :: { [string]: (B, D) -> () }
