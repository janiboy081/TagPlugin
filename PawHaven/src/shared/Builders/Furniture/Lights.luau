--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker, Lighter = Kit.C, Kit.Darker, Kit.Lighter
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_lamp_lantern = function(b: B, d: D)
		b.Box(1.8, 0.3, 1.8, 0, 0, 0, C.Black, M.Metal)
		for _, x in { -0.7, 0.7 } do
			for _, z in { -0.7, 0.7 } do
				b.Box(0.15, 1.7, 0.15, x, 0.3, z, C.Black, M.Metal)
			end
		end
		b.Box(1.25, 1.7, 1.25, 0, 0.3, 0, C.Glass, M.Glass).Transparency = 0.7
		b.Cyl(0.45, 0.8, 0, 0.3, 0, C.Cream)
		local flame = b.Ball(0.35, 0.55, 0.35, 0, 1.1, 0, d.Color, M.Neon)
		b.Box(1.9, 0.25, 1.9, 0, 2, 0, C.Black, M.Metal)
		b.Cyl(1, 0.3, 0, 2.25, 0, C.Black, M.Metal)
		b.Disc(0.45, 0.12, 0, 2.55, 0, C.Black, M.Metal)
		b.Light(flame, 16, 1, d.Color)
	end,
	furn_lamp_floor = function(b: B, d: D)
		b.Cyl(1.6, 0.25, 0, 0, 0, C.DarkWood, M.Wood)
		b.Cyl(0.2, 5.2, 0, 0.25, 0, C.Gold, M.Metal)
		local shade = b.Cyl(2, 1.4, 0, 5.2, 0, d.Color, M.Neon)
		shade.Transparency = 0.15
		b.Cyl(1.9, 0.12, 0, 5.1, 0, C.Gold, M.Metal)
		b.Cyl(1.9, 0.12, 0, 6.58, 0, C.Gold, M.Metal)
		b.Ball(0.3, 0.3, 0.3, 0, 6.7, 0, C.Gold, M.Metal)
		b.Light(shade, 24, 1.1, d.Color)
	end,
	furn_lamp_mushroom = function(b: B, d: D)
		b.Cyl(1.8, 0.3, 0, 0, 0, C.Leaf, M.Grass)
		b.Cyl(0.9, 2, 0, 0.3, 0, C.Cream)
		local glow = b.Cyl(1.9, 0.25, 0, 2.1, 0, C.Warm, M.Neon)
		b.Ball(3, 1.8, 3, 0, 2.1, 0, d.Color, M.Neon).Transparency = 0.2
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			b.Ball(0.5, 0.4, 0.5, math.cos(a) * 0.9, 3.15, math.sin(a) * 0.9, C.White, M.Neon)
		end
		b.Ball(0.6, 0.35, 0.6, 0, 3.63, 0, C.White, M.Neon)
		b.Light(glow, 18, 1, Lighter(d.Color))
	end,
	furn_lamp_lava = function(b: B, d: D)
		b.Cyl(1.4, 0.8, 0, 0, 0, C.Metal, M.Metal)
		local glass = b.Cyl(1.1, 2.3, 0, 0.8, 0, d.Color, M.Glass)
		glass.Transparency = 0.45
		b.Ball(0.7, 0.8, 0.7, 0.05, 0.9, 0, C.Orange, M.Neon)
		b.Ball(0.5, 0.6, 0.5, -0.15, 1.75, 0.05, C.Orange, M.Neon)
		b.Ball(0.35, 0.4, 0.35, 0.15, 2.5, 0, C.Orange, M.Neon)
		b.Cyl(1.2, 0.7, 0, 3.1, 0, C.Metal, M.Metal)
		b.Cyl(0.7, 0.2, 0, 3.8, 0, C.Metal, M.Metal)
		b.Light(glass, 14, 1, d.Color)
	end,
	furn_lamp_arc = function(b: B, d: D)
		b.Cyl(1.9, 0.35, 1.5, 0, 0, C.White, M.Marble)
		b.Cyl(0.18, 5.6, 1.9, 0.35, 0, C.Metal, M.Metal)
		b.Box(0.18, 1.4, 0.18, 1.6, 5.75, 0, C.Metal, M.Metal, 0, 0, 27)
		b.Box(0.18, 1.5, 0.18, 0.75, 6.5, 0, C.Metal, M.Metal, 0, 0, 65)
		b.Box(1.6, 0.18, 0.18, -0.6, 7.45, 0, C.Metal, M.Metal, 0, 0, -4)
		b.Cyl(0.1, 0.8, -1.4, 6.75, 0, C.Black)
		b.Ball(1.9, 1.5, 1.9, -1.4, 5.5, 0, C.Black, M.Metal)
		local bulb = b.Ball(1.2, 0.9, 1.2, -1.4, 5.3, 0, d.Color, M.Neon)
		b.Light(bulb, 26, 1.2, d.Color)
	end,
	furn_lamp_candelabra = function(b: B, d: D)
		b.Cyl(1.4, 0.3, 0, 0, 0, d.Color, M.Metal)
		b.Cyl(0.3, 4.4, 0, 0.3, 0, d.Color, M.Metal)
		b.Roll(0.2, 2.6, 0, 4, 0, d.Color, M.Metal)
		b.Ball(0.6, 0.6, 0.6, 0, 2.2, 0, d.Color, M.Metal)
		for i = -2, 2 do
			local x, y = i * 0.6, if i == 0 then 4.7 else 4.15
			b.Cyl(0.5, 0.12, x, y, 0, d.Color, M.Metal)
			b.Cyl(0.24, 0.7, x, y + 0.1, 0, C.Cream)
			local flame = b.Ball(0.22, 0.4, 0.22, x, y + 0.8, 0, C.Orange, M.Neon)
			if i == 0 then
				b.Light(flame, 20, 1.1, C.Warm)
			end
		end
	end,
	furn_lamp_moon = function(b: B, d: D)
		b.Cyl(2.2, 0.3, 0, 0, 0, C.DarkWood, M.Wood)
		b.Cyl(0.3, 1.4, 0, 0.3, 0, C.DarkWood, M.Wood)
		b.Cyl(1.3, 0.2, 0, 1.5, 0, C.DarkWood, M.Wood)
		local moon = b.Ball(3.3, 3.3, 3.3, 0, 1.6, 0, d.Color, M.Neon)
		for _, p in { { -0.6, 3.6, 0.9 }, { 0.6, 2.7, 0.7 }, { 0.3, 4, 0.5 }, { -0.7, 2.4, 0.5 } } do
			local x, y = p[1], p[2] + p[3] / 2 - 3.25
			-- craters sit on the surface of the sphere
			local z = -math.sqrt(math.max(0, 1.62 ^ 2 - x * x - y * y))
			b.Ball(p[3], p[3], 0.2, x, p[2], z, Darker(d.Color, 0.15), M.SmoothPlastic, math.deg(math.asin(y / 1.65)), math.deg(math.atan2(-x, -z)))
		end
		b.Light(moon, 26, 1.1, Color3.fromRGB(214, 220, 255))
	end,
} :: { [string]: (B, D) -> () }
