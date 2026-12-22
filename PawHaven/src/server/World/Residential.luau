--!strict
-- Greenery between the house lots and the colourful row houses of the old town. The lots themselves stay
-- completely empty: HousingService builds there.
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material

local Residential = {}

-- Facade house, front = local -Z.
local function townHouse(map: Kit.Kit, x: number, z: number, yaw: number, width: number, floors: number, color: Color3, rng: Random)
	local h = map:Sub("TownHouse", CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0))
	local depth, height = 20, floors * 10
	local roof = ({ C.Red, C.Teal, C.DarkWood, C.Purple })[rng:NextInteger(1, 4)]
	h:Box(0, -1, 0, width, height + 1, depth, color)
	h:Box(0, 0, 0, width + 0.6, 1.4, depth + 0.6, C.Stone, Mat.Brick, { Shadow = false })
	h:Box(0, height, 0, width + 1.4, 0.8, depth + 1.4, C.White)
	h:Wedge(0, height + 0.8, -depth / 4, width + 1, 7, depth / 2 + 0.6, roof, Mat.Slate)
	h:Wedge(0, height + 0.8, depth / 4, width + 1, 7, depth / 2 + 0.6, roof, Mat.Slate, { Rot = CFrame.Angles(0, math.pi, 0) })
	h:Box(width / 2 - 4, height + 3, 3, 2.4, 7, 2.4, C.Coral:Lerp(C.Dark, 0.2), Mat.Brick)
	h:Box(0, 0, -depth / 2 - 0.1, 4.6, 7.6, 0.4, C.White, nil, { Ghost = true })
	h:Box(0, 0, -depth / 2 - 0.25, 3.8, 7, 0.4, roof, Mat.Wood, { Ghost = true })
	h:Ball(1.2, 3.3, -depth / 2 - 0.6, 0.5, C.Yellow, nil, { Ghost = true })
	h:Box(0, 0, -depth / 2 - 1.6, 5.6, 0.6, 2.8, C.Stone, Mat.Concrete, { Shadow = false })
	for level = 0, floors - 1 do
		for _, side in { -1, 1 } do
			local wx, wy = side * width * 0.31, level * 10 + 3.4
			h:Box(wx, wy, -depth / 2 - 0.1, 4.6, 4.8, 0.4, C.White, nil, { Ghost = true })
			h:Box(wx, wy + 0.4, -depth / 2 - 0.25, 3.8, 4, 0.4, C.Glass, Mat.SmoothPlastic, { Ghost = true, Name = "Window", Tag = "NightWindow" })
			h:Box(wx, wy - 0.9, -depth / 2 - 0.6, 4.6, 0.9, 1.2, C.Wood, Mat.Wood, { Ghost = true })
			h:Box(wx, wy, -depth / 2 - 0.6, 4, 0.7, 0.8, Kit.Rainbow[rng:NextInteger(1, 6)], Mat.Grass, { Ghost = true })
		end
	end
end

function Residential.Build(map: Kit.Kit)
	local r = map:Sub("Residential")
	local rng = Random.new(121)
	-- narrow gardens in the gaps between the lots; the gaps at 0 and +-264 belong to the streets
	for _, x in { -176, -88, 88, 176 } do
		for _, side in { -1, 1 } do
			local z = 250 + side * 52
			r:Hedge(x - 9.4, z, 2.2, 60)
			r:Hedge(x + 9.4, z, 2.2, 60)
			r:Path({ Vector2.new(x, 250 + side * 21), Vector2.new(x, 250 + side * 88) }, 4, C.Sand, Mat.Sand, 0.16)
			for _, at in { -20, 0, 20 } do
				r:FlowerBed(x - 5.6, z + at, 3, 9, rng)
			end
			r:Tree(x + 5, z - 14, 0.75, rng, if side == 1 then Kit.Tints.Cherry else nil)
			r:Tree(x + 5, z + 12, 0.75, rng)
			r:Bench(x + 5.4, z - 1, 90)
		end
	end
	-- hedges and trees behind both rows
	for i = 0, 7 do
		local x = -308 + i * 88
		for _, side in { -1, 1 } do
			local z = 250 + side * 90
			r:Hedge(x, z, 60, 2.4, 4.5)
			r:Tree(x - 20, z + side * 9, 1, rng)
			r:Tree(x + 18, z + side * 10, 1.1, rng, if i % 3 == 0 then Kit.Tints.Autumn else nil)
		end
	end
	for _, x in { -344, 344 } do
		for _, side in { -1, 1 } do
			r:Hedge(x, 250 + side * 52, 2.4, 62, 4.5)
		end
	end

	-- old town between the shops and the Waldstraße, facing west
	local colors = { C.Pink, C.Sky, C.Yellow, C.Mint, C.Coral, C.Lilac }
	local town = map:Sub("OldTown")
	for i = 1, 6 do
		townHouse(town, -236, -83 + i * 26 - 13, 90, 24, 2 + i % 2, colors[i], rng)
	end
	for i = 1, 3 do
		townHouse(town, -236, -138 - i * 26, 90, 22, 2 + (i + 1) % 2, colors[i + 3], rng)
	end
	-- a small row next to the dealership
	for i = 1, 3 do
		townHouse(town, 233 + i * 27, 78, 180, 24, 2 + i % 2, colors[i], rng)
	end
	-- courtyard garden behind the shops
	for i = 1, 6 do
		town:Tree(-207, -88 + i * 26, 0.9, rng, if i % 3 == 0 then Kit.Tints.Cherry else nil)
		town:FlowerBed(-196, -76 + i * 26, 3.4, 8, rng)
	end
end

return Residential
