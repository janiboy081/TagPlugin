--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C = Kit.C
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_shower = function(b: B, d: D)
		b.Box(4, 0.5, 4, 0, 0, 0, C.White, M.CeramicTiles)
		b.Box(4, 7.5, 0.3, 0, 0.5, 1.85, d.Color, M.CeramicTiles)
		b.Box(0.3, 7.5, 3.7, 1.85, 0.5, 0, d.Color, M.CeramicTiles)
		b.Box(0.15, 6.8, 3.6, -1.9, 0.5, 0, C.Glass, M.Glass).Transparency = 0.6
		b.Cyl(0.2, 4, 0, 3.2, 1.55, C.Metal, M.Metal)
		b.Box(0.2, 0.2, 1.4, 0, 7.1, 0.95, C.Metal, M.Metal)
		b.Cyl(1.3, 0.25, 0, 6.8, 0.3, C.Metal, M.Metal)
		b.Disc(0.5, 0.2, 0, 3.4, 1.6, C.Red)
		b.Cyl(0.6, 0.12, 0, 0.5, 0, C.Metal, M.Metal)
		for _, x in { -0.35, 0, 0.35 } do
			local water = b.Cyl(0.08, 6, x, 0.8, 0.3, C.Water, M.Glass)
			water.Transparency = 0.5
		end
	end,
	furn_towel_rack = function(b: B, d: D)
		b.Box(0.2, 3.9, 0.2, -1.4, 0, 0, C.Metal, M.Metal)
		b.Box(0.2, 3.9, 0.2, 1.4, 0, 0, C.Metal, M.Metal)
		b.Box(0.3, 0.15, 1, -1.35, 0, 0, C.Metal, M.Metal)
		b.Box(0.3, 0.15, 1, 1.35, 0, 0, C.Metal, M.Metal)
		b.Roll(0.2, 3, 0, 3.8, 0, C.Metal, M.Metal)
		b.Roll(0.2, 3, 0, 2, 0, C.Metal, M.Metal)
		b.Box(1.2, 2, 0.5, -0.6, 1.95, 0, d.Color, M.Fabric)
		b.Box(1, 1.6, 0.5, 0.7, 2.35, 0, C.Blue, M.Fabric)
		b.Box(1.8, 1.4, 0.45, 0, 0.7, 0, C.Cream, M.Fabric)
	end,
	furn_toilet = function(b: B, d: D)
		b.Box(1.4, 1.8, 2.6, 0, 0, 0.4, d.Color)
		b.Ball(2.2, 1.6, 2.6, 0, 0.6, -0.4, d.Color)
		b.Cyl(2.1, 0.2, 0, 1.85, -0.5, C.White)
		b.Cyl(1.3, 0.05, 0, 2.03, -0.5, C.Water)
		b.Box(2.4, 1.8, 0.9, 0, 1.8, 1.25, d.Color)
		b.Box(2.5, 0.2, 1, 0, 3.6, 1.2, C.White)
		b.Cyl(0.4, 0.15, 0, 3.8, 1.2, C.Metal, M.Metal)
	end,
	furn_sink = function(b: B, d: D)
		b.Box(2.6, 2.4, 1.6, 0, 0, 0.15, C.LightWood, M.Wood)
		b.Box(1.2, 1.9, 0.1, -0.63, 0.25, -0.7, C.Wood, M.Wood)
		b.Box(1.2, 1.9, 0.1, 0.63, 0.25, -0.7, C.Wood, M.Wood)
		b.Box(3, 0.5, 2, 0, 2.4, 0, d.Color, M.Marble)
		b.Cyl(1.5, 0.06, 0, 2.88, -0.1, C.Water, M.Glass)
		b.Cyl(0.2, 1, 0, 2.9, 0.75, C.Metal, M.Metal)
		b.Box(0.2, 0.2, 0.8, 0, 3.8, 0.45, C.Metal, M.Metal)
		b.Ball(0.3, 0.3, 0.3, -0.5, 2.9, 0.75, C.Red)
		b.Ball(0.3, 0.3, 0.3, 0.5, 2.9, 0.75, C.Blue)
	end,
	furn_washer = function(b: B, d: D)
		b.Box(3, 4, 2.8, 0, 0, 0.1, d.Color)
		b.Box(2.9, 0.7, 0.1, 0, 3.15, -1.32, C.Metal)
		b.Disc(2.2, 0.15, 0, 0.7, -1.35, C.Metal, M.Metal)
		b.Disc(1.7, 0.16, 0, 0.95, -1.4, C.Water, M.Glass)
		b.Disc(0.45, 0.12, 0.9, 3.27, -1.4, C.Black)
		b.Box(0.7, 0.3, 0.1, -0.8, 3.35, -1.38, C.Green, M.Neon)
		b.Ball(0.6, 0.5, 0.15, 0.2, 1.3, -1.42, C.Red, M.Fabric)
	end,
	furn_bathtub = function(b: B, d: D)
		b.Box(3.4, 0.4, 6.4, 0, 0, 0, C.Metal)
		b.Box(4, 2, 0.5, 0, 0.4, 3.25, d.Color)
		b.Box(4, 2, 0.5, 0, 0.4, -3.25, d.Color)
		b.Box(0.5, 2, 6, -1.75, 0.4, 0, d.Color)
		b.Box(0.5, 2, 6, 1.75, 0.4, 0, d.Color)
		b.Box(3, 1.5, 6, 0, 0.4, 0, C.Water, M.Glass)
		b.Ball(1.6, 0.9, 1.6, -0.4, 1.6, 1.4, C.White)
		b.Ball(1.3, 0.8, 1.3, 0.6, 1.6, 0.6, C.White)
		b.Ball(1, 0.6, 1, -0.7, 1.6, -0.6, C.White)
		b.Cyl(0.25, 0.6, 0, 2.4, 3.2, C.Metal, M.Metal)
		b.Box(0.25, 0.25, 0.9, 0, 2.75, 2.9, C.Metal, M.Metal)
		b.Ball(0.7, 0.6, 0.8, 0.5, 1.8, -1.8, C.Yellow)
		b.Ball(0.45, 0.45, 0.45, 0.5, 2.2, -2, C.Yellow)
	end,
	furn_bathtub_royal = function(b: B, d: D)
		for _, x in { -1.7, 1.7 } do
			for _, z in { -2.9, 2.9 } do
				b.Ball(0.8, 0.9, 0.8, x, 0, z, d.Color, M.Metal)
			end
		end
		b.Box(4.2, 1.9, 7.4, 0, 0.7, 0, C.White, M.Marble)
		b.Box(4.4, 0.35, 0.5, 0, 2.6, 3.7, d.Color, M.Metal)
		b.Box(4.4, 0.35, 0.5, 0, 2.6, -3.7, d.Color, M.Metal)
		b.Box(0.5, 0.35, 7.9, -2.2, 2.6, 0, d.Color, M.Metal)
		b.Box(0.5, 0.35, 7.9, 2.2, 2.6, 0, d.Color, M.Metal)
		b.Box(4, 0.5, 6.9, 0, 2.35, 0, C.Water, M.Glass)
		b.Cyl(0.3, 1.6, 0, 2.8, 3.6, d.Color, M.Metal)
		b.Box(0.3, 0.3, 1.2, 0, 4.2, 3.1, d.Color, M.Metal)
		for _, p in { { -0.8, 1.6, 1.5 }, { 0.7, 1.8, 1.2 }, { 0, 0.4, 1.7 }, { -1, -0.8, 1.1 } } do
			b.Ball(p[3], p[3] * 0.6, p[3], p[1], 2.6, p[2], C.White)
		end
	end,
} :: { [string]: (B, D) -> () }
