--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker = Kit.C, Kit.Darker
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_toy_chest = function(b: B, d: D)
		b.Box(4, 1.9, 2.4, 0, 0, 0, d.Color, M.Wood)
		b.Box(4, 0.25, 0.1, 0, 1.6, -1.2, C.Yellow)
		b.Box(4, 1.1, 0.25, 0, 1.9, 1.1, Darker(d.Color, 0.12), M.Wood)
		b.Ball(0.7, 0.7, 0.12, 0, 0.6, -1.18, C.Yellow)
		b.Ball(1.1, 1.1, 1.1, -1.2, 1.5, -0.2, C.Red)
		b.Ball(1, 1, 1, 0, 1.6, 0.2, C.Wood, M.Fabric)
		b.Ball(0.35, 0.35, 0.35, -0.35, 2.4, 0.2, C.Wood, M.Fabric)
		b.Ball(0.35, 0.35, 0.35, 0.35, 2.4, 0.2, C.Wood, M.Fabric)
		b.Box(0.8, 0.8, 0.8, 1.2, 1.6, 0, C.Green, nil, 0, 25)
		b.Cyl(0.2, 1.2, 1.7, 1.7, 0.6, C.Purple)
	end,
	furn_train = function(b: B, d: D)
		b.Cyl(6, 0.15, 0, 0, 0, C.Leaf, M.Grass)
		b.Cyl(5.6, 0.12, 0, 0.08, 0, C.Stone)
		b.Cyl(4.4, 0.14, 0, 0.09, 0, C.Leaf, M.Grass)
		b.Box(1.5, 0.5, 0.7, -0.2, 0.3, -2.45, d.Color)
		b.Box(0.6, 0.95, 0.75, 0.4, 0.35, -2.45, C.Blue)
		b.Cyl(0.25, 0.4, -0.7, 0.8, -2.45, C.Black)
		b.Ball(0.35, 0.28, 0.35, -0.7, 1.2, -2.45, C.White)
		b.Box(0.7, 0.55, 1.2, 2.35, 0.3, -0.7, C.Yellow)
		b.Box(0.7, 0.55, 1.2, 2.45, 0.3, 0.8, C.Green)
		b.Box(1, 0.7, 0.8, -0.8, 0.2, 0.6, C.Cream)
		b.Wedge(1.2, 0.45, 0.5, -0.8, 0.9, 0.35, C.Red)
		b.Wedge(1.2, 0.45, 0.5, -0.8, 0.9, 0.85, C.Red, nil, 0, 180)
		b.Cyl(0.2, 0.4, 0.9, 0.2, 0.3, C.DarkWood)
		b.Ball(0.9, 0.9, 0.9, 0.9, 0.55, 0.3, C.DarkLeaf, M.Grass)
	end,
	furn_tent = function(b: B, d: D)
		b.Cyl(5.6, 0.12, 0, 0, 0, C.Cream, M.Fabric)
		for i = 0, 3 do
			local a = math.rad(45 + i * 90)
			local x, z = math.sin(a) * 1.45, math.cos(a) * 1.45
			-- poles lean from the corners to the tip
			b.Box(0.2, 7.9, 0.2, x * 0.94, 0.05, z * 0.94, C.Wood, M.Wood, if z > 0 then -16 else 16, 0, if x > 0 then 16 else -16)
		end
		-- three closed sides, narrowing towards the top; the front stays open
		for level = 0, 2 do
			local width, reach, y = 4.4 - level * 1.35, 1.9 - level * 0.6, 0.1 + level * 2
			local color = if level == 1 then C.Orange else d.Color
			b.Box(width, 2.1, 0.12, 0, y, reach, color, M.Fabric, -16)
			b.Box(0.12, 2.1, width, -reach, y, 0, color, M.Fabric, 0, 0, -16)
			b.Box(0.12, 2.1, width, reach, y, 0, color, M.Fabric, 0, 0, 16)
		end
		b.Ball(2.6, 0.7, 1.4, 0, 0.1, 0.8, C.Red, M.Fabric)
	end,
	furn_trampoline = function(b: B, d: D)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			b.Cyl(0.3, 1.6, math.cos(a) * 3, 0, math.sin(a) * 3, C.Metal, M.Metal)
		end
		b.Cyl(7, 0.4, 0, 1.5, 0, d.Color)
		b.Cyl(5.6, 0.15, 0, 1.8, 0, C.Black, M.Fabric)
		b.Cyl(1.6, 0.05, 0, 1.94, 0, C.Yellow)
		b.Box(0.2, 1.4, 0.2, -1.4, 1.5, 3.1, C.Metal, M.Metal)
		b.Box(0.2, 1.4, 0.2, 1.4, 1.5, 3.1, C.Metal, M.Metal)
		b.Roll(0.3, 3.2, 0, 2.7, 3.1, C.Red)
	end,
	furn_ball_pit = function(b: B, d: D)
		b.Box(7, 0.4, 7, 0, 0, 0, C.Blue)
		b.Box(7, 2, 0.8, 0, 0.4, 3.1, d.Color, M.Fabric)
		b.Box(7, 1.4, 0.8, 0, 0.4, -3.1, d.Color, M.Fabric)
		b.Box(0.8, 2, 5.4, -3.1, 0.4, 0, C.Yellow, M.Fabric)
		b.Box(0.8, 2, 5.4, 3.1, 0.4, 0, C.Yellow, M.Fabric)
		b.Box(5.4, 0.9, 5.4, 0, 0.4, 0, C.Purple)
		local colors = { C.Red, C.Green, C.Blue, C.Yellow, C.Pink, C.Orange }
		for i = 0, 11 do
			local x, z = -1.95 + (i % 4) * 1.3, -1.7 + (i // 4) * 1.7
			local ball = b.Ball(1.4, 1.4, 1.4, x, 0.8 + (i % 3) * 0.12, z, colors[i % 6 + 1])
			ball.CanCollide = false
		end
	end,
	furn_slide = function(b: B, d: D)
		-- ladder at the back (+Z), slide runs to the front
		for _, x in { -1.5, 1.5 } do
			b.Box(0.3, 7, 0.3, x, 0, 4.2, C.Red)
			b.Box(0.3, 7, 0.3, x, 0, 2.2, C.Red)
			b.Box(0.25, 0.25, 2.1, x, 6.75, 3.2, C.Red)
		end
		for i = 0, 3 do
			b.Box(2.8, 0.25, 0.4, 0, 0.8 + i * 1.05, 4.2, C.Blue)
		end
		b.Box(3.2, 0.3, 2.3, 0, 4.6, 3.2, C.Blue)
		b.Box(2.6, 0.25, 6.6, 0, 2.45, -0.75, d.Color, nil, -40)
		b.Box(0.25, 0.8, 6.6, -1.4, 2.4, -0.75, C.Orange, nil, -40)
		b.Box(0.25, 0.8, 6.6, 1.4, 2.4, -0.75, C.Orange, nil, -40)
		b.Box(2.6, 0.25, 1.4, 0, 0.35, -3.75, d.Color)
	end,
	furn_arcade = function(b: B, d: D)
		b.Box(2.8, 2.8, 2.6, 0, 0, 0.1, d.Color)
		b.Box(2.8, 4, 1.4, 0, 2.8, 0.7, d.Color)
		b.Box(0.2, 7, 2.9, -1.4, 0, 0, Darker(d.Color))
		b.Box(0.2, 7, 2.9, 1.4, 0, 0, Darker(d.Color))
		local screen = b.Box(2.4, 1.9, 0.1, 0, 3.6, -0.05, C.Water, M.Neon, 10)
		b.Box(2.6, 0.9, 1, 0, 5.9, -0.4, C.Yellow, M.Neon)
		b.Box(2.6, 0.25, 1.4, 0, 2.8, -0.6, C.Black, nil, 6)
		b.Cyl(0.12, 0.5, -0.7, 3, -0.7, C.Metal, M.Metal)
		b.Ball(0.35, 0.35, 0.35, -0.7, 3.4, -0.7, C.Red)
		b.Cyl(0.3, 0.15, 0.2, 3, -0.7, C.Green, M.Neon)
		b.Cyl(0.3, 0.15, 0.65, 3, -0.7, C.Pink, M.Neon)
		b.Box(0.5, 0.5, 0.06, -0.4, 4.2, -0.18, C.Yellow, M.Neon)
		b.Box(0.3, 0.3, 0.06, 0.5, 4.8, -0.1, C.Red, M.Neon)
		b.Box(1, 0.8, 0.06, 0, 1, -1.22, C.Black)
		b.Light(screen, 12, 1, d.Color)
	end,
} :: { [string]: (B, D) -> () }
