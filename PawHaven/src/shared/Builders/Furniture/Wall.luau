--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker = Kit.C, Kit.Darker
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_wall_clock = function(b: B, d: D)
		b.Disc(2.5, 0.3, 0, 0, 0.1, d.Color)
		b.Disc(2.1, 0.1, 0, 0.2, -0.08, C.White)
		b.Box(0.12, 0.8, 0.06, 0, 1.25, -0.15, C.Black)
		b.Box(0.6, 0.12, 0.06, 0.3, 1.2, -0.15, C.Black)
		b.Disc(0.25, 0.1, 0, 1.125, -0.17, d.Color)
		for i = 0, 3 do
			local a = i * math.pi / 2
			b.Ball(0.16, 0.16, 0.06, math.cos(a) * 0.85, 1.17 + math.sin(a) * 0.85, -0.14, C.Black)
		end
	end,
	furn_wall_painting = function(b: B, d: D)
		b.Box(4, 3, 0.3, 0, 0, 0.1, C.Gold, M.Wood)
		b.Box(3.5, 2.5, 0.08, 0, 0.25, -0.08, d.Color)
		b.Box(3.5, 0.7, 0.08, 0, 0.25, -0.11, C.Leaf)
		b.Ball(1.8, 1, 0.08, -0.8, 0.5, -0.12, C.DarkLeaf)
		b.Ball(1.5, 0.8, 0.08, 0.8, 0.45, -0.13, C.Green)
		b.Disc(0.6, 0.08, 1, 1.9, -0.12, C.Yellow)
		b.Ball(0.9, 0.35, 0.08, -0.7, 2, -0.12, C.White)
	end,
	furn_wall_shelf = function(b: B, d: D)
		b.Box(4, 0.25, 1.4, 0, 0.6, 0.05, d.Color, M.Wood)
		b.Box(0.25, 0.6, 1, -1.5, 0, 0.2, Darker(d.Color), M.Wood)
		b.Box(0.25, 0.6, 1, 1.5, 0, 0.2, Darker(d.Color), M.Wood)
		b.Box(0.3, 1.2, 0.8, -1.6, 0.85, 0.1, C.Red)
		b.Box(0.3, 1.35, 0.8, -1.28, 0.85, 0.1, C.Blue)
		b.Box(0.3, 1.1, 0.8, -0.95, 0.85, 0.1, C.Yellow)
		b.Cyl(0.7, 0.6, 1.2, 0.85, 0, C.Clay)
		b.Ball(0.9, 0.9, 0.9, 1.2, 1.4, 0, C.Leaf, M.Grass)
		b.Box(0.8, 0.9, 0.15, 0.1, 0.85, 0.2, C.Gold, nil, -8)
	end,
	furn_wall_board = function(b: B, d: D)
		b.Box(5, 4, 0.25, 0, 0, 0.12, C.Wood, M.Wood)
		b.Box(4.5, 3.5, 0.1, 0, 0.25, -0.02, d.Color, M.Fabric)
		for i, p in { { -1.4, 2.2, C.White, 6 }, { 0.1, 2, C.Yellow, -5 }, { 1.4, 2.3, C.Pink, 8 }, { -1.2, 0.6, C.Water, -7 }, { 0.9, 0.5, C.White, 4 } } do
			b.Box(1, 1.1, 0.05, p[1] :: number, p[2] :: number, -0.1, p[3] :: Color3, nil, 0, 0, p[4] :: number)
			b.Ball(0.18, 0.18, 0.12, p[1] :: number, (p[2] :: number) + 0.85, -0.15, if i % 2 == 0 then C.Red else C.Blue)
		end
	end,
	furn_wall_window = function(b: B, d: D)
		local sky = b.Box(4.4, 4, 0.1, 0, 0.6, 0.1, d.Color, M.Neon)
		b.Ball(1.6, 0.6, 0.1, -0.9, 3.2, 0.04, C.White, M.Neon)
		b.Box(4.4, 0.9, 0.1, 0, 0.6, 0.05, C.Green, M.Neon)
		b.Box(0.4, 4.6, 0.4, -2.2, 0.4, 0.05, C.White, M.Wood)
		b.Box(0.4, 4.6, 0.4, 2.2, 0.4, 0.05, C.White, M.Wood)
		b.Box(4.8, 0.4, 0.4, 0, 4.6, 0.05, C.White, M.Wood)
		b.Box(5, 0.4, 0.5, 0, 0.2, 0, C.White, M.Wood)
		b.Box(0.2, 4.2, 0.3, 0, 0.5, 0.05, C.White, M.Wood)
		b.Box(4.2, 0.2, 0.3, 0, 2.5, 0.05, C.White, M.Wood)
		b.Light(sky, 14, 0.7, Color3.fromRGB(220, 238, 255))
	end,
	furn_wall_lamp = function(b: B, d: D)
		b.Box(0.7, 1.4, 0.2, 0, 0.3, 0.65, C.Gold, M.Metal)
		b.Box(0.2, 0.2, 0.8, 0, 0.8, 0.2, C.Gold, M.Metal)
		b.Cyl(0.5, 0.2, 0, 0.9, 0, C.Gold, M.Metal)
		local shade = b.Cyl(1.4, 1.3, 0, 1.1, 0, d.Color, M.Neon)
		b.Cyl(1.45, 0.1, 0, 2.38, 0, C.Gold, M.Metal)
		b.Light(shade, 18, 1, d.Color)
	end,
	furn_wall_garland = function(b: B, d: D)
		local colors = { d.Color, C.Yellow, C.Blue, C.Green, C.Pink, C.Purple, C.Red }
		for i = -3, 3 do
			local y = 1.45 - (9 - i * i) * 0.07
			b.Box(1.02, 0.08, 0.08, i * 0.98, y + 0.3, 0.1, C.White, nil, 0, 0, i * 7)
			-- flag: square turned by 45 degrees, half hidden behind the cord
			b.Box(0.62, 0.62, 0.08, i * 0.98, y - 0.33, 0, colors[i + 4], M.Fabric, 0, 0, 45)
		end
		b.Ball(0.3, 0.3, 0.3, -3.3, 1.6, 0.05, C.Gold, M.Metal)
		b.Ball(0.3, 0.3, 0.3, 3.3, 1.6, 0.05, C.Gold, M.Metal)
	end,
	furn_wall_mirror = function(b: B, d: D)
		b.Box(3, 5, 0.3, 0, 0, 0.1, d.Color, M.Wood)
		local glass = b.Box(2.5, 4.5, 0.08, 0, 0.25, -0.08, Color3.fromRGB(214, 232, 244), M.Glass)
		glass.Reflectance = 0.35
		b.Box(0.15, 2.4, 0.05, -0.6, 1.6, -0.14, C.White, nil, 0, 0, -20)
		b.Box(0.1, 1.6, 0.05, -0.25, 1.8, -0.14, C.White, nil, 0, 0, -20)
		for _, x in { -1.3, 1.3 } do
			for _, y in { 0, 4.6 } do
				b.Ball(0.4, 0.4, 0.4, x, y, -0.05, d.Color, M.Metal)
			end
		end
	end,
	furn_wall_neon = function(b: B, d: D)
		b.Box(4, 4, 0.2, 0, 0, 0.15, C.Black)
		local pad = b.Ball(1.8, 1.4, 0.25, 0, 0.6, 0, d.Color, M.Neon)
		b.Ball(0.65, 0.9, 0.25, -1.3, 1.7, 0, d.Color, M.Neon)
		b.Ball(0.65, 0.9, 0.25, 1.3, 1.7, 0, d.Color, M.Neon)
		b.Ball(0.7, 1, 0.25, -0.5, 2.4, 0, d.Color, M.Neon)
		b.Ball(0.7, 1, 0.25, 0.5, 2.4, 0, d.Color, M.Neon)
		for _, s in { -1, 1 } do
			b.Box(3.6, 0.12, 0.12, 0, 1.94 + s * 1.74, 0, C.Pink, M.Neon)
			b.Box(0.12, 3.6, 0.12, s * 1.74, 0.2, 0, C.Pink, M.Neon)
		end
		b.Light(pad, 16, 1.2, d.Color)
	end,
} :: { [string]: (B, D) -> () }
