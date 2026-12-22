--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker, Lighter = Kit.C, Kit.Darker, Kit.Lighter
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_bed_basic = function(b: B, d: D)
		b.Box(5, 2.6, 0.4, 0, 0, 3.8, C.Wood, M.Wood)
		b.Box(5, 1.4, 0.4, 0, 0, -3.8, C.Wood, M.Wood)
		b.Box(4.8, 0.6, 7.2, 0, 0.5, 0, C.DarkWood, M.Wood)
		b.Box(4.6, 0.7, 7.2, 0, 1.1, 0, C.White, M.Fabric)
		b.Box(4.8, 0.5, 4.8, 0, 1.5, -1.2, d.Color, M.Fabric)
		b.Box(4.8, 0.52, 0.7, 0, 1.5, 1.3, C.White, M.Fabric)
		b.Ball(3.2, 0.9, 1.4, 0, 1.7, 2.7, C.Cream, M.Fabric)
	end,
	furn_nightstand = function(b: B, d: D)
		b.Box(1.8, 1.7, 1.8, 0, 0.3, 0, d.Color, M.Wood)
		b.Box(2, 0.25, 2, 0, 2, 0, Darker(d.Color), M.Wood)
		for i = 0, 1 do
			b.Box(1.5, 0.65, 0.1, 0, 0.45 + i * 0.8, -0.93, Lighter(d.Color), M.Wood)
			b.Ball(0.2, 0.2, 0.2, 0, 0.67 + i * 0.8, -0.98 + 0.08, C.Gold, M.Metal)
		end
		b.Box(1.6, 0.3, 1.6, 0, 0, 0, C.DarkWood, M.Wood)
		b.Box(0.8, 0.2, 1.1, 0.3, 2.25, 0.1, C.Red, nil, 0, 20)
	end,
	furn_dresser = function(b: B, d: D)
		b.Box(4.8, 3.3, 1.7, 0, 0.3, 0.1, d.Color, M.Wood)
		b.Box(5, 0.3, 2, 0, 3.5, 0, Darker(d.Color), M.Wood)
		b.Box(4.4, 0.3, 1.4, 0, 0, 0.1, C.DarkWood, M.Wood)
		for i = 0, 2 do
			b.Box(4.3, 0.85, 0.12, 0, 0.5 + i * 1, -0.8, Lighter(d.Color, 0.5), M.Wood)
			b.Ball(0.25, 0.25, 0.25, -1.1, 0.8 + i * 1, -0.87, C.Gold, M.Metal)
			b.Ball(0.25, 0.25, 0.25, 1.1, 0.8 + i * 1, -0.87, C.Gold, M.Metal)
		end
	end,
	furn_wardrobe = function(b: B, d: D)
		b.Box(4.8, 7.1, 2.2, 0, 0.4, 0.1, d.Color, M.Wood)
		b.Box(4.6, 0.4, 2, 0, 0, 0.1, C.DarkWood, M.Wood)
		b.Box(5, 0.5, 2.5, 0, 7.5, 0, C.DarkWood, M.Wood)
		for _, s in { -1, 1 } do
			b.Box(2.2, 6.6, 0.15, s * 1.15, 0.65, -1.05, Lighter(d.Color, 0.25), M.Wood)
			b.Box(1.5, 2.6, 0.08, s * 1.15, 4.2, -1.14, Lighter(d.Color, 0.45), M.Wood)
			b.Box(1.5, 2.6, 0.08, s * 1.15, 1.1, -1.14, Lighter(d.Color, 0.45), M.Wood)
			b.Box(0.12, 0.9, 0.1, s * 0.22, 3.5, -1.17, C.Gold, M.Metal)
		end
	end,
	furn_bed_double = function(b: B, d: D)
		b.Box(8, 4, 0.5, 0, 0, 3.75, C.LightWood, M.Wood)
		b.Box(7.2, 2, 0.2, 0, 1.7, 3.42, Lighter(d.Color), M.Fabric)
		b.Box(7.8, 0.9, 7.4, 0, 0.3, -0.1, C.Wood, M.Wood)
		b.Box(7.5, 0.9, 7.2, 0, 1.2, -0.1, C.White, M.Fabric)
		b.Box(7.8, 0.6, 5, 0, 1.7, -1.3, d.Color, M.Fabric)
		b.Box(7.8, 0.64, 0.9, 0, 1.7, 1.4, Lighter(d.Color, 0.7), M.Fabric)
		for _, s in { -1, 1 } do
			b.Ball(3, 1, 1.5, s * 1.8, 2, 2.5, C.White, M.Fabric)
			b.Ball(1.6, 1.3, 0.8, s * 1.2, 2.2, 1.8, d.Color, M.Fabric)
			b.Box(0.6, 0.3, 0.6, s * 3.4, 0, -3.3, C.DarkWood, M.Wood)
		end
	end,
	furn_bed_bunk = function(b: B, d: D)
		for _, x in { -2.3, 2.3 } do
			for _, z in { -3.8, 3.8 } do
				b.Box(0.4, 9, 0.4, x, 0, z, C.LightWood, M.Wood)
			end
		end
		for i, y in { 1, 5.4 } do
			b.Box(4.4, 0.4, 7.4, 0, y, 0, C.LightWood, M.Wood)
			b.Box(4.2, 0.6, 7.2, 0, y + 0.4, 0, C.White, M.Fabric)
			b.Box(4.3, 0.4, 4.8, 0, y + 0.75, -1.1, if i == 1 then d.Color else C.Blue, M.Fabric)
			b.Ball(2.8, 0.7, 1.3, 0, y + 0.85, 2.8, C.Cream, M.Fabric)
		end
		b.Box(0.2, 0.4, 7.2, 2.3, 7.4, 0, C.LightWood, M.Wood)
		b.Box(0.2, 0.4, 4.8, -2.3, 7.4, 1.2, C.LightWood, M.Wood)
		for i = 0, 3 do
			b.Box(0.3, 0.25, 1.6, -2.3, 1.6 + i * 1.2, -2.7, C.Wood, M.Wood)
		end
	end,
	furn_bed_canopy = function(b: B, d: D)
		for _, x in { -3.75, 3.75 } do
			for _, z in { -4.25, 4.25 } do
				b.Cyl(0.45, 8.6, x, 0, z, C.Gold, M.Metal)
			end
		end
		b.Box(8, 0.4, 9, 0, 8.6, 0, Lighter(d.Color, 0.2), M.Fabric)
		b.Box(7.8, 0.9, 0.15, 0, 7.7, -4.35, d.Color, M.Fabric)
		b.Box(0.15, 7.6, 1.5, -3.85, 0.8, 3.3, Lighter(d.Color, 0.6), M.Fabric)
		b.Box(0.15, 7.6, 1.5, 3.85, 0.8, 3.3, Lighter(d.Color, 0.6), M.Fabric)
		b.Box(7.4, 1, 8.4, 0, 0.4, 0, C.DarkWood, M.Wood)
		b.Box(7.2, 0.9, 8.2, 0, 1.4, 0, C.White, M.Fabric)
		b.Box(7.4, 0.6, 5.6, 0, 1.9, -1.3, d.Color, M.Fabric)
		b.Box(7.4, 0.64, 0.9, 0, 1.9, 1.7, C.Gold, M.Fabric)
		b.Box(7.4, 4.2, 0.4, 0, 0.6, 4.2, Darker(d.Color, 0.15), M.Fabric)
		for _, s in { -1, 1 } do
			b.Ball(3, 1.1, 1.6, s * 1.7, 2.2, 3.1, C.White, M.Fabric)
		end
		b.Ball(1.4, 1.4, 1.4, 0, 2.3, 2.3, C.Gold, M.Fabric)
	end,
	furn_bed_cloud = function(b: B, d: D)
		b.Ball(7.6, 2.4, 8.4, 0, 0, 0, d.Color, M.Fabric)
		for _, p in { { -2.6, -2.8 }, { 2.6, -2.8 }, { -2.7, 0 }, { 2.7, 0 }, { -2.5, 2.6 }, { 2.5, 2.6 } } do
			b.Ball(2.6, 2.4, 3.2, p[1], 0, p[2], d.Color, M.Fabric)
		end
		b.Ball(3.6, 4.2, 1.8, 0, 0.8, 3.5, d.Color, M.Fabric)
		b.Ball(2.8, 3, 1.6, -2.4, 0.8, 3.4, Lighter(d.Color), M.Fabric)
		b.Ball(2.8, 3, 1.6, 2.4, 0.8, 3.4, Lighter(d.Color), M.Fabric)
		b.Box(5, 0.5, 6.2, 0, 1.9, -0.8, C.White, M.Fabric)
		b.Box(5.2, 0.5, 3.8, 0, 2.05, -1.7, Color3.fromRGB(170, 205, 255), M.Fabric)
		b.Ball(2.8, 0.9, 1.3, 0, 2.3, 1.7, C.White, M.Fabric)
		local star = b.Ball(0.8, 0.8, 0.8, 2.6, 4, 3.4, C.Yellow, M.Neon)
		b.Ball(0.5, 0.5, 0.5, -2.8, 4, 3.4, C.Yellow, M.Neon)
		b.Light(star, 10, 0.8, C.Warm)
	end,
} :: { [string]: (B, D) -> () }
