--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker = Kit.C, Kit.Darker
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_rug_runner = function(b: B, d: D)
		b.Box(4, 0.12, 11.6, 0, 0, 0, d.Color, M.Fabric)
		b.Box(3.2, 0.06, 10.8, 0, 0.1, 0, C.Cream, M.Fabric)
		b.Box(2.8, 0.06, 10.4, 0, 0.13, 0, d.Color, M.Fabric)
		for i = -1, 1 do
			b.Box(1.4, 0.04, 1.4, 0, 0.16, i * 3.2, C.Gold, M.Fabric, 0, 45)
		end
		b.Box(3.8, 0.06, 0.4, 0, 0, 5.8, C.Cream, M.Fabric)
		b.Box(3.8, 0.06, 0.4, 0, 0, -5.8, C.Cream, M.Fabric)
	end,
	furn_rug_round = function(b: B, d: D)
		b.Cyl(8, 0.1, 0, 0, 0, d.Color, M.Fabric)
		b.Cyl(6.6, 0.1, 0, 0.03, 0, C.Cream, M.Fabric)
		b.Cyl(5.4, 0.1, 0, 0.06, 0, C.Orange, M.Fabric)
		b.Cyl(3.6, 0.1, 0, 0.08, 0, C.Yellow, M.Fabric)
		b.Cyl(1.8, 0.1, 0, 0.1, 0, d.Color, M.Fabric)
	end,
	furn_rug_stripes = function(b: B, d: D)
		b.Box(9, 0.12, 6, 0, 0, 0, C.Cream, M.Fabric)
		for i = 0, 5 do
			b.Box(0.8, 0.08, 6, -3.75 + i * 1.5, 0.1, 0, if i % 2 == 0 then d.Color else C.Red, M.Fabric)
		end
	end,
	furn_rug_fluffy = function(b: B, d: D)
		b.Cyl(5.6, 0.36, 0, 0, 0, d.Color, M.Fabric)
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			b.Ball(1.8, 0.4, 1.8, math.cos(a) * 2.55, 0, math.sin(a) * 2.55, if i % 2 == 0 then d.Color else Darker(d.Color, 0.05), M.Fabric)
		end
	end,
	furn_rug_paw = function(b: B, d: D)
		b.Cyl(8, 0.12, 0, 0, 0, d.Color, M.Fabric)
		b.Cyl(7.2, 0.06, 0, 0.09, 0, C.Cream, M.Fabric)
		b.Cyl(3, 0.06, 0, 0.13, 1.1, d.Color, M.Fabric)
		b.Cyl(1.3, 0.06, -2.3, 0.13, -0.5, d.Color, M.Fabric)
		b.Cyl(1.4, 0.06, -0.9, 0.13, -1.9, d.Color, M.Fabric)
		b.Cyl(1.4, 0.06, 0.9, 0.13, -1.9, d.Color, M.Fabric)
		b.Cyl(1.3, 0.06, 2.3, 0.13, -0.5, d.Color, M.Fabric)
	end,
	furn_rug_rainbow = function(b: B, d: D)
		b.Box(10, 0.1, 6, 0, 0, 0, C.White, M.Fabric)
		for i, color in { C.Red, C.Orange, C.Yellow, C.Green, C.Blue, d.Color } do
			b.Box(9.6, 0.1, 0.92, 0, 0.08, 2.35 - (i - 1) * 0.94, color, M.Fabric)
		end
	end,
} :: { [string]: (B, D) -> () }
