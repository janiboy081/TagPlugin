--!strict
-- Furniture recipes: { [furnitureId] = function(b: Kit.Builder, d: Furniture) }. See Kit for the coordinates.
-- Everything must stay inside d.Size and below 20 parts (checked by tests/housing.spec.luau).
local Kit = require(script.Parent.Kit)
local C, Darker, Lighter = Kit.C, Kit.Darker, Kit.Lighter
local M = Enum.Material
type B = Kit.Builder
type D = { Color: Color3 }

return {
	furn_bowl_food = function(b: B, d: D)
		b.Cyl(2, 0.55, 0, 0, 0, d.Color)
		b.Cyl(1.7, 0.25, 0, 0.4, 0, Darker(d.Color))
		b.Ball(1.5, 0.55, 1.5, 0, 0.4, 0, C.DarkWood)
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			b.Ball(0.35, 0.3, 0.35, math.cos(a) * 0.4, 0.7, math.sin(a) * 0.4, C.Wood)
		end
	end,
	furn_bowl_water = function(b: B, d: D)
		b.Cyl(2, 0.6, 0, 0, 0, d.Color)
		b.Cyl(1.7, 0.1, 0, 0.56, 0, Lighter(C.Water), M.Glass)
		b.Ball(0.3, 0.3, 0.3, 0.3, 0.6, 0.2, C.White, M.Glass)
		b.Ball(0.25, 0.25, 0.25, -0.35, 0.6, -0.15, C.White, M.Glass)
		b.Ball(0.35, 0.35, 0.12, 0, 0.12, -0.94, C.White)
		b.Cyl(1, 0.05, 0, 0.64, 0, C.Water, M.Glass)
	end,
	furn_pet_basket = function(b: B, d: D)
		b.Cyl(4, 0.5, 0, 0, 0, d.Color, M.Wood)
		for i = 0, 9 do
			local a = math.rad(i * 32 + 126)
			b.Ball(1.3, 1.2, 1.3, math.cos(a) * 1.35, 0.3, -math.sin(a) * 1.35, Darker(d.Color, 0.1), M.Fabric)
		end
		b.Ball(3, 0.7, 3, 0, 0.4, 0, C.Cream, M.Fabric)
		b.Box(1.4, 0.1, 1.2, 0.5, 1, -0.2, C.Red, M.Fabric, 0, 20)
	end,
	furn_feeder = function(b: B, d: D)
		b.Box(1.8, 0.4, 1.9, 0, 0, 0, C.White)
		b.Box(1.7, 1.6, 1, 0, 0.4, 0.4, d.Color)
		b.Cyl(1.5, 1.5, 0, 2, 0.2, C.Glass, M.Glass).Transparency = 0.5
		b.Cyl(1.3, 1, 0, 2.02, 0.2, C.Wood)
		b.Cyl(1.7, 0.3, 0, 3.5, 0.2, d.Color)
		b.Cyl(1.1, 0.3, 0, 0.35, -0.42, C.Metal, M.Metal)
		b.Ball(0.9, 0.35, 0.9, 0, 0.45, -0.42, C.DarkWood)
		b.Disc(0.6, 0.1, 0, 1.2, -0.12, C.White)
		b.Ball(0.3, 0.2, 0.3, 0, 3.8, 0.2, C.White)
	end,
	furn_pet_fountain = function(b: B, d: D)
		b.Cyl(2.5, 0.8, 0, 0, 0, d.Color, M.Marble)
		b.Cyl(2.2, 0.1, 0, 0.75, 0, C.Water, M.Glass)
		b.Cyl(0.6, 1.2, 0, 0.7, 0, d.Color, M.Marble)
		b.Cyl(1.4, 0.25, 0, 1.7, 0, d.Color, M.Marble)
		b.Cyl(1.2, 0.08, 0, 1.9, 0, C.Water, M.Glass)
		b.Ball(0.55, 0.55, 0.55, 0, 1.95, 0, C.Water, M.Glass)
		for i = 0, 3 do
			local a = i * math.pi / 2
			b.Cyl(0.12, 1, math.cos(a) * 0.65, 0.8, math.sin(a) * 0.65, Lighter(C.Water), M.Glass).Transparency = 0.3
		end
	end,
	furn_pet_tunnel = function(b: B, d: D)
		-- octagonal tube, open at both ends
		for ring = 0, 1 do
			local color = if ring == 0 then d.Color else C.Yellow
			for i = 0, 7 do
				local a = math.rad(i * 45)
				b.Box(1.52, 0.25, 4, math.sin(a) * 1.72, 1.875 - math.cos(a) * 1.72, -2 + ring * 4, color, M.Fabric, 0, 0, math.deg(a))
			end
		end
		b.Box(2.6, 0.12, 7.6, 0, 0.28, 0, C.Cream, M.Fabric)
	end,
	furn_pet_house = function(b: B, d: D)
		b.Box(4.6, 0.3, 4.6, 0, 0, 0, C.DarkWood, M.Wood)
		b.Box(4.2, 2.6, 0.3, 0, 0.3, 2, C.LightWood, M.WoodPlanks)
		b.Box(0.3, 2.6, 4, -2, 0.3, 0, C.LightWood, M.WoodPlanks)
		b.Box(0.3, 2.6, 4, 2, 0.3, 0, C.LightWood, M.WoodPlanks)
		b.Box(1, 2.6, 0.3, -1.6, 0.3, -2, C.LightWood, M.WoodPlanks)
		b.Box(1, 2.6, 0.3, 1.6, 0.3, -2, C.LightWood, M.WoodPlanks)
		b.Wedge(5, 2, 2.5, 0, 2.9, -1.25, d.Color, M.Wood)
		b.Wedge(5, 2, 2.5, 0, 2.9, 1.25, d.Color, M.Wood, 0, 180)
		b.Ball(3.4, 0.8, 3.4, 0, 0.3, 0, C.Cream, M.Fabric)
		b.Box(1.7, 0.5, 0.15, 0, 2.4, -2.2, C.White)
		b.Ball(0.35, 0.35, 0.1, 0, 2.48, -2.3, d.Color)
	end,
	furn_cat_tree = function(b: B, d: D)
		b.Box(4, 0.4, 4, 0, 0, 0, d.Color, M.Fabric)
		b.Cyl(0.8, 6.8, -1, 0.4, 1, C.LightWood, M.Fabric)
		b.Cyl(0.7, 3.6, 1.1, 0.4, -0.9, C.LightWood, M.Fabric)
		b.Box(2, 1.9, 1.9, 0.9, 0.4, 0.9, d.Color, M.Fabric)
		b.Disc(1.2, 0.06, 0.9, 0.7, -0.06, C.Black)
		b.Box(2.2, 0.3, 2.2, 0.8, 4, -0.8, d.Color, M.Fabric)
		b.Box(2, 0.3, 2, -0.9, 5.4, 0.9, C.Orange, M.Fabric)
		b.Cyl(2, 0.35, -1, 7.1, 1, d.Color, M.Fabric)
		b.Cyl(1.5, 0.4, -1, 7.4, 1, C.Cream, M.Fabric)
		b.Cyl(0.06, 1.2, 1.7, 2.8, -1.7, C.White)
		b.Ball(0.6, 0.6, 0.6, 1.65, 2.3, -1.65, C.Red, M.Fabric)
	end,
	furn_pet_spa = function(b: B, d: D)
		b.Box(3.4, 1.8, 3, 0, 0, 0.2, d.Color)
		b.Box(3.5, 0.5, 3.3, 0, 1.8, 0.1, C.White)
		b.Box(2.8, 0.1, 2.4, 0, 2.25, -0.05, C.Water, M.Glass)
		b.Cyl(0.25, 2.5, 1.1, 2.3, 1.4, C.Metal, M.Metal)
		b.Box(0.25, 0.25, 1.4, 1.1, 4.7, 0.8, C.Metal, M.Metal)
		b.Cyl(0.9, 0.25, 1.1, 4.45, 0.2, C.Metal, M.Metal)
		b.Ball(1.1, 0.7, 1.1, -0.6, 2.2, 0.2, C.White)
		b.Ball(0.8, 0.6, 0.8, 0.3, 2.2, -0.5, C.White)
		b.Ball(0.7, 0.5, 0.7, -0.3, 2.2, -0.6, C.White)
		b.Box(2.4, 0.3, 0.7, 0, 0, -1.4, C.LightWood, M.Wood)
		b.Cyl(0.4, 0.8, -1.3, 2.3, 1.4, C.Pink)
		b.Cyl(0.4, 0.6, -0.8, 2.3, 1.4, C.Yellow)
	end,
} :: { [string]: (B, D) -> () }
