--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker, Lighter = Kit.C, Kit.Darker, Kit.Lighter
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_bar_stool = function(b: B, d: D)
		b.Cyl(1.4, 0.2, 0, 0, 0, C.Metal, M.Metal)
		b.Cyl(0.25, 2.4, 0, 0.2, 0, C.Metal, M.Metal)
		b.Cyl(0.9, 0.12, 0, 0.9, 0, C.Metal, M.Metal)
		b.Cyl(1.5, 0.4, 0, 2.6, 0, d.Color, M.Fabric)
	end,
	furn_chair = function(b: B, d: D)
		for _, x in { -0.8, 0.8 } do
			b.Box(0.25, 1.8, 0.25, x, 0, -0.8, d.Color, M.Wood)
			b.Box(0.25, 4, 0.25, x, 0, 0.85, d.Color, M.Wood)
		end
		b.Box(2, 0.3, 2, 0, 1.8, 0, Darker(d.Color, 0.12), M.Wood)
		b.Box(1.7, 0.2, 1.6, 0, 2.1, -0.1, C.Red, M.Fabric)
		b.Box(1.5, 0.4, 0.15, 0, 3.4, 0.85, d.Color, M.Wood)
		b.Box(1.5, 0.4, 0.15, 0, 2.7, 0.85, d.Color, M.Wood)
	end,
	furn_table_dining = function(b: B, d: D)
		b.Box(7, 0.35, 4, 0, 2.75, 0, d.Color, M.Wood)
		for _, x in { -3.1, 3.1 } do
			for _, z in { -1.6, 1.6 } do
				b.Box(0.4, 2.75, 0.4, x, 0, z, Darker(d.Color), M.Wood)
			end
		end
		b.Box(6.4, 0.3, 1.2, 0, 2.82, 0, C.Red, M.Fabric)
		for _, x in { -2.2, 2.2 } do
			b.Cyl(1.2, 0.08, x, 3.12, 0, C.White)
			b.Cyl(0.4, 0.38, x + 0.9, 3.1, 0.7, C.Water, M.Glass)
		end
		b.Cyl(1.3, 0.2, 0, 3.12, 0, C.LightWood, M.Wood)
		b.Ball(0.38, 0.38, 0.38, -0.25, 3.12, 0, C.Red)
		b.Ball(0.38, 0.38, 0.38, 0.25, 3.12, 0.1, C.Green)
	end,
	furn_counter = function(b: B, d: D)
		b.Box(4, 0.3, 2.6, 0, 0, 0.2, C.Black)
		b.Box(4, 2.9, 2.8, 0, 0.3, 0.1, d.Color, M.Wood)
		b.Box(4, 0.3, 3, 0, 3.2, 0, C.White, M.Marble)
		b.Box(3.7, 0.7, 0.1, 0, 2.35, -1.34, Lighter(d.Color, 0.25), M.Wood)
		b.Box(1.2, 0.12, 0.12, 0, 2.65, -1.42, C.Metal, M.Metal)
		for _, s in { -1, 1 } do
			b.Box(1.8, 1.8, 0.1, s * 0.95, 0.42, -1.34, Lighter(d.Color, 0.25), M.Wood)
			b.Box(0.12, 0.7, 0.12, s * 0.25, 1.3, -1.42, C.Metal, M.Metal)
		end
	end,
	furn_stove = function(b: B, d: D)
		b.Box(3.5, 3.4, 2.8, 0, 0, 0.1, d.Color, M.Metal)
		b.Box(3.5, 0.15, 2.9, 0, 3.4, 0.05, C.Black)
		b.Box(3.5, 0.45, 0.25, 0, 3.55, 1.37, d.Color, M.Metal)
		b.Box(2.8, 1.7, 0.1, 0, 0.5, -1.33, C.Black, M.Glass)
		b.Box(2.2, 0.8, 0.08, 0, 0.9, -1.38, C.Orange, M.Neon).Transparency = 0.3
		b.Roll(0.18, 2.8, 0, 2.3, -1.4, C.Metal, M.Metal)
		for i = 0, 3 do
			b.Disc(0.35, 0.12, -1.2 + i * 0.8, 2.75, -1.37, C.Black)
		end
		b.Cyl(1, 0.06, -0.85, 3.54, -0.6, C.Red, M.Neon)
		b.Cyl(1, 0.06, 0.85, 3.54, -0.6, C.Metal, M.Metal)
		b.Cyl(0.8, 0.06, 0.85, 3.54, 0.6, C.Metal, M.Metal)
		b.Cyl(1.1, 0.4, -0.85, 3.58, 0.5, C.Blue, M.Metal)
	end,
	furn_kitchen_sink = function(b: B, d: D)
		b.Box(4, 3.2, 2.8, 0, 0, 0.1, d.Color, M.Wood)
		b.Box(4, 0.3, 3, 0, 3.2, 0, C.White, M.Marble)
		b.Box(2.4, 0.06, 1.7, -0.4, 3.47, -0.2, C.Metal, M.Metal)
		b.Box(2.1, 0.08, 1.4, -0.4, 3.48, -0.2, C.Water, M.Glass)
		b.Cyl(0.22, 0.9, -0.4, 3.5, 1, C.Metal, M.Metal)
		b.Box(0.22, 0.2, 1.2, -0.4, 4.3, 0.5, C.Metal, M.Metal)
		for _, s in { -1, 1 } do
			b.Box(1.8, 2.6, 0.1, s * 0.95, 0.35, -1.34, Lighter(d.Color, 0.25), M.Wood)
			b.Box(0.12, 0.7, 0.12, s * 0.25, 1.8, -1.42, C.Metal, M.Metal)
		end
		b.Cyl(0.45, 0.8, 1.4, 3.5, 0.8, C.Green, M.Glass)
		b.Cyl(0.18, 0.2, 1.4, 4.3, 0.8, C.White)
	end,
	furn_fridge = function(b: B, d: D)
		b.Box(3.5, 7.5, 2.6, 0, 0, 0.2, d.Color)
		b.Box(3.4, 4.4, 0.25, 0, 0.3, -1.2, Lighter(d.Color, 0.3))
		b.Box(3.4, 2.4, 0.25, 0, 4.9, -1.2, Lighter(d.Color, 0.3))
		b.Box(0.18, 1.6, 0.17, -1.3, 2.7, -1.41, C.Metal, M.Metal)
		b.Box(0.18, 1.1, 0.17, -1.3, 5.2, -1.41, C.Metal, M.Metal)
		b.Box(0.9, 1.1, 0.06, 0.5, 5.6, -1.35, C.White)
		b.Ball(0.35, 0.35, 0.12, 0.2, 6.5, -1.37, C.Red)
		b.Ball(0.35, 0.35, 0.12, 1.1, 3.9, -1.37, C.Yellow)
		b.Ball(0.35, 0.35, 0.12, 0.5, 3.4, -1.37, C.Pink)
	end,
	furn_smoothie_bar = function(b: B, d: D)
		b.Box(3.8, 2.8, 2.4, 0, 0, 0.1, d.Color, M.Wood)
		b.Box(4, 0.3, 3, 0, 2.8, 0, C.White, M.Marble)
		for i = 0, 3 do
			b.Box(0.5, 2.8, 0.08, -1.45 + i * 0.97, 0, -1.13, C.White)
		end
		for i, color in { C.Red, C.Yellow, C.Purple } do
			local x = -1.3 + (i - 1) * 1.3
			b.Cyl(0.8, 0.4, x, 3.1, 0.4, C.Metal, M.Metal)
			b.Cyl(0.75, 1.1, x, 3.5, 0.4, color, M.Glass)
			b.Cyl(0.8, 0.12, x, 4.6, 0.4, C.Black)
		end
		b.Cyl(0.5, 0.7, 0.2, 3.1, -0.9, C.Pink, M.Glass)
		b.Cyl(0.1, 1, 0.3, 3.2, -0.9, C.Red)
		b.Ball(0.5, 0.5, 0.5, -1.2, 3.1, -0.9, C.Orange)
	end,
} :: { [string]: (B, D) -> () }
