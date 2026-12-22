--!strict
-- Sunflower farm at the eastern end of the Schulstraße: barn, windmill, fields and animals.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local Buildings = require(script.Parent.Buildings)
local C, Mat = Kit.C, Enum.Material
local v2, v3 = Vector2.new, Vector3.new

local Farm = {}

local function hay(b: Kit.Kit, x: number, y: number, z: number, yaw: number)
	b:Box(x, y, z, 4.6, 2.4, 3, C.Yellow:Lerp(C.Dirt, 0.25), Mat.Fabric, { Rot = CFrame.Angles(0, math.rad(yaw), 0) })
end

local function barn(f: Kit.Kit)
	local b = f:Sub("Barn", CFrame.new(30, 0, -35) * CFrame.Angles(0, math.pi, 0)) -- front = south
	local W, D, H = 34, 28, 13
	b:Box(0, -1, 0, W + 1, 1.3, D + 1, C.Dirt, Mat.Ground, { Name = "Floor", Shadow = false })
	b:Wall(-W / 2, -D / 2 + 0.5, W / 2, -D / 2 + 0.5, 0, H, 1, C.Red, Mat.WoodPlanks, { { C = W / 2, W = 13, Y0 = 0, Y1 = 11 } })
	b:Wall(-W / 2, D / 2 - 0.5, W / 2, D / 2 - 0.5, 0, H, 1, C.Red, Mat.WoodPlanks)
	for _, side in { -1, 1 } do
		b:Wall(side * (W / 2 - 0.5), -D / 2 + 1, side * (W / 2 - 0.5), D / 2 - 1, 0, H, 1, C.Red, Mat.WoodPlanks, { { C = 13, W = 6, Y0 = 5, Y1 = 9 } })
		b:Box(side * 7.2, 0, -D / 2 - 0.1, 1.2, 11.6, 0.8, C.White, nil, { Shadow = false })
		-- open door wings
		b:Box(side * 11.6, 0, -D / 2 - 0.5, 7, 10.8, 0.5, C.Red:Lerp(C.Dark, 0.15), Mat.WoodPlanks, { Ghost = true })
		b:Beam(v3(side * 8.4, 0.6, -D / 2 - 0.9), v3(side * 14.8, 10.4, -D / 2 - 0.9), 0.7, 0.3, C.White, nil, { Ghost = true })
		b:Box(side * W / 2, 0, -D / 2, 1.4, H, 1.4, C.White)
	end
	b:Box(0, 11, -D / 2 - 0.1, 15.6, 1.2, 0.8, C.White, nil, { Shadow = false })
	Buildings.Gable(b, H, W, D, 9, C.DarkWood, C.Red)
	b:Sign("🌻 Sonnenhof", 0, 13.4, -D / 2 - 2.4, 14, 2.4, 0, C.LeafDark)
	for i, at in { { -13, 0, 7 }, { -13, 2.4, 7.4 }, { -8, 0, 9.4 }, { 11.4, 0, 9.6 }, { 11, 0, 4 }, { 11.2, 2.4, 6.4 } } do
		hay(b, at[1], 0.3 + at[2], at[3], i * 7 - 20)
	end
	Buildings.Lamp(b, 0, 12.4, 0, 26)
end

local function windmill(f: Kit.Kit)
	local w = f:Sub("Windmill", CFrame.new(-42, 0, -44))
	for i, r in { 8, 7.2, 6.4, 5.6 } do
		w:Cyl(0, (i - 1) * 7 - 0.5, 0, r, 7.5, if i % 2 == 1 then C.White else C.Cream)
	end
	w:Cyl(0, 28, 0, 6.6, 1, C.Teal)
	w:Ball(0, 24.4, 0, 10.4, C.Teal, Mat.Slate)
	w:Box(0, 0, 7.8, 3.8, 7.4, 1, C.Teal, Mat.Wood, { Ghost = true })
	w:Box(0, 14, 6.6, 3, 3.4, 0.6, C.Glass, nil, { Ghost = true, Tag = "NightWindow" })
	w:Beam(v3(0, 29, 3), v3(0, 29, 9.4), 1.4, 1.4, C.DarkWood, Mat.Wood, { Ghost = true })
	local rotor = w:Sub("Rotor", CFrame.new(0, 29, 9.6))
	for i = 0, 3 do
		local k = Kit.new(rotor.Parent, rotor.Origin * CFrame.Angles(0, 0, i * math.pi / 2))
		k:Box(0, 0, 0, 0.7, 17, 0.5, C.DarkWood, Mat.Wood, { Ghost = true })
		k:Box(1.7, 4, 0, 3, 12.4, 0.2, Kit.Rainbow[i + 1], Mat.Fabric, { Ghost = true })
	end
	rotor:Ball(0, -1.2, 0, 2.4, C.Yellow, nil, { Ghost = true })
	rotor:Animate("Spin", 0.06, Vector3.zAxis)
end

function Farm.Build(map: Kit.Kit)
	local f = map:Sub("Farm", CFrame.new(WorldLayout.Areas.farm.Center))
	local rng = Random.new(131)
	f:Path({ v2(-73, 0), v2(-40, 0), v2(0, 0), v2(30, -6), v2(30, -20) }, 9, C.Dirt, Mat.Ground, 0.22)
	f:Path({ v2(-40, 0), v2(-42, -34) }, 6, C.Dirt, Mat.Ground, 0.2)
	f:Path({ v2(0, 0), v2(0, 56) }, 6, C.Dirt, Mat.Ground, 0.2)
	for _, z in { -8, 8 } do
		f:Cyl(-66, 0, z, 0.7, 11, C.DarkWood, Mat.Wood)
	end
	f:Box(-66, 10.6, 0, 1.4, 1.4, 19, C.DarkWood, Mat.Wood)
	f:Sign("🌻 Sonnenhof", -66.9, 8, 0, 13, 2.4, 90, C.LeafDark)
	barn(f)
	windmill(f)

	-- fields: sunflowers, carrots, pumpkins
	for row = 0, 4 do
		local z = 16 + row * 9
		f:Box(-37, -0.5, z, 56, 1, 5, C.DarkWood:Lerp(C.Dirt, 0.4), Mat.Ground, { Name = "Field", Shadow = false })
		for i = 0, 8 do
			local x = -62 + i * 6.2 + rng:NextNumber(-0.6, 0.6)
			if row <= 2 then
				local tall = rng:NextNumber(4.6, 6.4)
				f:Cyl(x, 0.4, z, 0.2, tall, C.LeafDark, nil, { Ghost = true })
				f:Cyl(x, tall - 0.8, z + 0.3, 1.5, 0.4, C.Yellow, nil, { Rot = CFrame.Angles(math.rad(75), 0, 0), Ghost = true })
				f:Cyl(x, tall - 0.8, z + 0.5, 0.75, 0.4, C.DarkWood, nil, { Rot = CFrame.Angles(math.rad(75), 0, 0), Ghost = true })
			elseif row == 3 then
				f:Ball(x, 0.2, z, 1.7, C.LeafLight, Mat.Grass, { Ghost = true })
				f:Cyl(x, 0.3, z, 0.4, 0.5, C.Orange, nil, { Ghost = true })
			elseif i % 2 == 0 then
				f:Ball(x, 0, z, 3, C.Orange, nil, { Ghost = true })
				f:Cyl(x, 2.8, z, 0.25, 0.8, C.LeafDark, nil, { Ghost = true })
			end
		end
	end
	-- scarecrow
	f:Box(-37, 0.4, 47.6, 0.5, 8, 0.5, C.DarkWood, Mat.Wood, { Ghost = true })
	f:Box(-37, 5, 47.6, 7, 0.5, 0.5, C.DarkWood, Mat.Wood, { Ghost = true })
	f:Box(-37, 3.4, 47.6, 2.6, 3, 1.4, C.Blue, Mat.Fabric, { Ghost = true })
	f:Ball(-37, 6.4, 47.6, 2.2, C.LightWood, Mat.Fabric, { Ghost = true })
	f:Cyl(-37, 8.2, 47.6, 2, 0.4, C.Yellow, Mat.Fabric, { Ghost = true })

	-- pasture with an open gate in the west
	f:Fence(10, 14, 66, 14, C.White, 3.4)
	f:Fence(10, 58, 66, 58, C.White, 3.4)
	f:Fence(66, 14, 66, 58, C.White, 3.4)
	f:Fence(10, 14, 10, 31, C.White, 3.4)
	f:Fence(10, 41, 10, 58, C.White, 3.4)
	f:PetSpot("lamb", 26, 0, 29, 6, 4)
	f:PetSpot("lamb", 48, 0, 48, 7, 3)
	f:PetSpot("foal", 46, 0, 26, 8, 5)
	f:PetSpot("piglet", 28, 0, 48, 6, 4)
	f:Box(60, 0, 36, 3, 1.8, 12, C.Wood, Mat.WoodPlanks)
	f:Box(60, 1.5, 36, 2.2, 0.4, 11, C.Water, Mat.Glass, { Ghost = true, T = 0.2 })
	f:Interact("Need", "thirsty", 57.6, 2.6, 36, { Prompt = "Trinken", Object = "Tränke" })
	f:Box(18, 0, 19, 8, 1.8, 3, C.Wood, Mat.WoodPlanks)
	f:Box(18, 1.4, 19, 7.4, 0.7, 2.4, C.Yellow, Mat.Fabric, { Ghost = true })
	f:Interact("Need", "hungry", 18, 2.6, 21.4, { Prompt = "Fressen", Object = "Futterkrippe" })

	f:Npc("farmer", 14, 0, -14, 160)
	for _, at in { { -20, -28 }, { -12, -50 }, { 56, -48 }, { 60, -20 }, { 58, 2 }, { -62, -18 }, { -62, -56 }, { 4, -58 } } do
		f:Tree(at[1], at[2], rng:NextNumber(0.9, 1.2), rng, if rng:NextInteger(1, 3) == 1 then Kit.Tints.Autumn else nil)
	end
	hay(f, -6, 0, -18, 15)
	hay(f, -2, 0, -22, -30)
	hay(f, -4.4, 2.4, -20, 60)
	for _, at in { { -20, 7 }, { 16, 7 }, { 4, 34 } } do
		f:StreetLamp(at[1], at[2])
	end
	f:Fx("Butterflies", -37, 5, 26, v3(40, 4, 24))
end

return Farm
