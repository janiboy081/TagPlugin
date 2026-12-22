--!strict
-- The walk-in shops around the plaza: eggs, pets, furniture, supermarket and the fusion lab.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Eggs = require(Shared.Config.Eggs)
local Furniture = require(Shared.Config.Furniture)
local WorldLayout = require(Shared.Config.WorldLayout)
local EggModelBuilder = require(Shared.Builders.EggModelBuilder)
local FurnitureModelBuilder = require(Shared.Builders.FurnitureModelBuilder)
local Kit = require(script.Parent.Kit)
local Buildings = require(script.Parent.Buildings)

local C, Mat = Kit.C, Enum.Material
local FLOOR = Buildings.FLOOR

local Shops = {}

-- Shop frame: origin a little behind the area centre, front towards the plaza, forecourt included.
local function lot(map: Kit.Kit, areaId: string, name: string): Kit.Kit
	local area = WorldLayout.Areas[areaId]
	local toPlaza = Vector3.new(-math.sign(area.Center.X), 0, 0)
	local center = area.Center - toPlaza * 4
	local b = map:Sub(name, CFrame.lookAt(center, center + toPlaza))
	-- forecourt from the building to the sidewalk
	b:Box(0, -1, -4, area.Size.Y - 1, 1.35, area.Size.X, C.PavingAlt, Mat.Brick, { Name = "Forecourt", Shadow = false })
	return b
end

local function sidePlants(b: Kit.Kit, half: number, front: number, color: Color3)
	for _, x in { -half, half } do
		Buildings.PlantPot(b, x, front, 0.35, color)
	end
end

local function eggShop(map: Kit.Kit)
	local b = lot(map, "eggshop", "EggShop")
	Buildings.Shell(b, {
		W = 44, D = 42, H = 14, Wall = C.Cream, Trim = C.Coral, Roof = "Flat", RoofColor = C.Coral,
		Sign = "🥚 Eierladen", Awning = { C.Coral, C.White }, SideWindows = 3,
		Lamps = { Vector3.new(-12, 0, -8), Vector3.new(12, 0, -8), Vector3.new(0, 0, 8) },
	})
	-- the giant egg in its nest on the roof
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		b:Box(math.cos(a) * 6, 15.4, math.sin(a) * 6, 1.6, 2.4, 5, if i % 2 == 0 then C.Wood else C.LightWood, Mat.Wood, {
			Rot = CFrame.Angles(math.rad(12), -a, 0.2), Ghost = true,
		})
	end
	Buildings.Display(b, function()
		return EggModelBuilder.Build("egg_basic")
	end, 0, 15.4, 0, 0, Vector3.new(12, 15, 12))

	local list: { { Id: string, Egg: any } } = {}
	for id, egg in Eggs :: any do
		table.insert(list, { Id = id, Egg = egg })
	end
	table.sort(list, function(x: any, y: any)
		return x.Egg.Order < y.Egg.Order
	end)
	for i, entry in list do
		-- two aisles: left and right of the entrance axis
		local side = if i % 2 == 1 then -1 else 1
		local row = math.ceil(i / 2)
		if row > 4 then
			break
		end
		local x, z = side * 14, -13 + (row - 1) * 8.5
		local look = entry.Egg.Look
		b:Cyl(x, FLOOR, z, 2.6, 1.2, C.White, Mat.Marble)
		b:Cyl(x, FLOOR + 1.2, z, 2.1, 1.2, look.Accent, nil, { Shadow = false })
		b:Cyl(x, FLOOR + 2.4, z, 1.5, 0.3, C.Glow, Mat.Neon, { Ghost = true })
		Buildings.Display(b, function()
			return EggModelBuilder.Build(entry.Id)
		end, x, FLOOR + 2.7, z, 90 * side, Vector3.new(3.2, 3.8, 3.2))
		local price = if entry.Egg.Price then `{entry.Egg.Price} {if entry.Egg.Currency == "Gems" then "💎" else "💵"}` else "Geschenk"
		b:Sign(`{entry.Egg.Name}\n{price}`, side * 20.6, FLOOR + 5, z, 6, 2.6, 90 * side, look.Accent:Lerp(C.Dark, 0.35))
		b:Interact("Menu", "EggShop", x - side * 1.6, FLOOR + 3, z, { Prompt = "Ansehen", Object = entry.Egg.Name, Range = 7 })
	end
	Buildings.Counter(b, 0, 12, 14, C.Coral, C.White)
	b:Npc("egg", 0, FLOOR, 15.5, 0)
	b:Interact("Menu", "EggShop", 0, FLOOR + 4, 11, { Prompt = "Einkaufen", Object = "Eierladen", Range = 9 })
	b:Box(0, FLOOR, -3, 8, 0.08, 24, C.Yellow, Mat.Fabric, { Ghost = true })
	-- incubator shelf behind the counter
	b:Box(0, FLOOR + 4, 19.6, 20, 5, 1.6, C.White)
	for i = 1, 5 do
		b:Ball((i - 3) * 3.8, FLOOR + 5, 18.7, 2.4, Kit.Rainbow[i], nil, { Ghost = true })
	end
	b:Sign("Mit Liebe ausgebrütet", 0, FLOOR + 9.6, 19.8, 18, 2, 0, C.Coral)
	sidePlants(b, 19, -24.5, C.Coral)
end

local PENS = {
	{ X = -14, Z = -11, Pets = { "puppy", "puppy" } },
	{ X = 14, Z = -11, Pets = { "kitten", "kitten" } },
	{ X = -14, Z = 2, Pets = { "bunny", "hamster", "bunny" } },
	{ X = 14, Z = 2, Pets = { "duckling", "piglet" } },
} :: { any }

local function petShop(map: Kit.Kit)
	local b = lot(map, "petshop", "PetShop")
	Buildings.Shell(b, {
		W = 44, D = 42, H = 14, Wall = C.Mint, Trim = C.White, Roof = "Gable", RoofColor = C.Teal,
		Sign = "🐾 Tierhandlung", SignColor = C.Teal, Awning = { C.Teal, C.White }, SideWindows = 3,
		Lamps = { Vector3.new(-12, 0, -8), Vector3.new(12, 0, -8), Vector3.new(0, 0, 8) },
	})
	-- paw shield on the ridge
	b:Cyl(0, 31, -1.6, 4, 0.8, C.Coral, nil, { Rot = CFrame.Angles(math.pi / 2, 0, 0), Ghost = true })
	b:Box(0, 25, -1.2, 1.4, 7, 1.4, C.White)
	for _, toe in { { -4.6, 35.4 }, { -1.7, 37.6 }, { 1.7, 37.6 }, { 4.6, 35.4 } } do
		b:Cyl(toe[1], toe[2], -1.6, 1.5, 0.8, C.Coral, nil, { Rot = CFrame.Angles(math.pi / 2, 0, 0), Ghost = true })
	end
	for _, pen in PENS do
		local x, z = pen.X, pen.Z
		b:Box(x, FLOOR, z, 11, 0.3, 9, C.LeafLight, Mat.Grass, { Shadow = false })
		b:Fence(x - 5.5, z - 4.5, x + 5.5, z - 4.5, C.White, 2.4, FLOOR)
		b:Fence(x - 5.5, z + 4.5, x + 5.5, z + 4.5, C.White, 2.4, FLOOR)
		b:Fence(x - 5.5, z - 4.5, x - 5.5, z + 4.5, C.White, 2.4, FLOOR)
		b:Fence(x + 5.5, z - 4.5, x + 5.5, z + 4.5, C.White, 2.4, FLOOR)
		b:Cyl(x + 3.4, FLOOR + 0.3, z + 2.6, 0.9, 0.5, C.Coral, nil, { Ghost = true })
		for i, id in pen.Pets do
			b:PetSpot(id, x + (i - 1.5) * 3.2, FLOOR + 0.3, z + (i % 2) * 1.6 - 1, 1.6, 2)
		end
	end
	Buildings.Counter(b, 0, 12.5, 14, C.Teal, C.White)
	b:Npc("pet", 0, FLOOR, 16, 0)
	b:Interact("Menu", "PetShop", 0, FLOOR + 4, 11.5, { Prompt = "Einkaufen", Object = "Tierhandlung" })
	local rng = Random.new(5)
	Buildings.Shelf(b, -14, 18.6, 14, 0, rng, C.White, { C.Coral, C.Yellow, C.Sky, C.Pink })
	Buildings.Shelf(b, 14, 18.6, 14, 0, rng, C.White, { C.Orange, C.Mint, C.Lilac, C.Yellow })
	sidePlants(b, 19, -24.5, C.Teal)
end

local function furnitureShop(map: Kit.Kit)
	local b = lot(map, "furnitureshop", "FurnitureShop")
	Buildings.Shell(b, {
		W = 44, D = 42, H = 15, Wall = C.Lilac, Trim = C.Purple, Roof = "Flat", RoofColor = C.Purple,
		Sign = "🛋️ Möbelhaus", Awning = { C.Purple, C.White }, SideWindows = 3,
		Lamps = { Vector3.new(-12, 0, -8), Vector3.new(12, 0, -8), Vector3.new(0, 0, 8) },
	})
	-- giant armchair on the roof
	local a = b:At(0, 16.5, -6)
	a:Box(0, 0, 0, 14, 4, 11, C.Yellow, Mat.Fabric)
	a:Box(0, 4, 0.4, 9, 1.6, 8.6, C.Orange, Mat.Fabric)
	a:Box(0, 4, 4.4, 14, 9, 2.8, C.Yellow, Mat.Fabric)
	a:Box(-5.8, 4, -0.4, 2.4, 3, 9.6, C.Yellow, Mat.Fabric)
	a:Box(5.8, 4, -0.4, 2.4, 3, 9.6, C.Yellow, Mat.Fabric)

	-- show rooms: the most expensive fitting piece of every group
	local byGroup: { [string]: string } = {}
	local ids = {}
	for id in Furniture do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local def = Furniture[id]
		local old = byGroup[def.Group]
		if def.Surface == "Floor" and (not old or def.Price > Furniture[old].Price) and math.max(def.Size.X, def.Size.Z) <= 11 then
			byGroup[def.Group] = id
		end
	end
	local groups = {}
	for group in byGroup do
		table.insert(groups, group)
	end
	table.sort(groups)
	for i, group in groups do
		if i > 8 then
			break
		end
		local side = if i % 2 == 1 then -1 else 1
		local x, z = side * 15, -14 + (math.ceil(i / 2) - 1) * 8.4
		b:Box(x, FLOOR, z, 9.4, 0.4, 7.4, Kit.Rainbow[(i - 1) % 6 + 1], Mat.Fabric, { Shadow = false })
		Buildings.Display(b, function()
			return FurnitureModelBuilder.Build(byGroup[group])
		end, x, FLOOR + 0.4, z, 90 * side, Vector3.new(7, 7, 7))
		b:Sign(group, side * 21.3, FLOOR + 10.2, z, 6, 1.6, 90 * side, C.Purple)
	end
	Buildings.Counter(b, 0, 13, 13, C.Purple, C.White)
	b:Npc("furniture", 0, FLOOR, 16.5, 0)
	b:Interact("Menu", "FurnitureShop", 0, FLOOR + 4, 12, { Prompt = "Einkaufen", Object = "Möbelhaus" })
	b:Box(0, FLOOR, -4, 8, 0.08, 24, C.Pink, Mat.Fabric, { Ghost = true })
	sidePlants(b, 19, -24.5, C.Purple)
end

local function market(map: Kit.Kit)
	local b = lot(map, "market", "Market")
	Buildings.Shell(b, {
		W = 46, D = 42, H = 14, Wall = C.White, Trim = C.LeafDark, Roof = "Flat", RoofColor = C.Leaf,
		Sign = "🛒 Supermarkt", SignColor = C.LeafDark, Awning = { C.Leaf, C.Yellow }, SideWindows = 3, DoorW = 12,
		Floor = C.Cream, FloorMaterial = Mat.Marble,
		Lamps = { Vector3.new(-13, 0, -4), Vector3.new(13, 0, -4), Vector3.new(0, 0, 8) },
	})
	-- giant apple and shopping bag
	b:Ball(-5, 16, -8, 9, C.Red)
	b:Ball(-1.6, 16.2, -8, 8.6, C.Red)
	b:Cyl(-3.2, 23.6, -8, 0.4, 3, C.DarkWood, Mat.Wood, { Ghost = true })
	b:Box(-1.6, 25, -8, 3.4, 0.5, 1.8, C.Leaf, nil, { Rot = CFrame.Angles(0, 0, 0.4), Ghost = true })
	b:Box(6, 16.5, -8, 5, 8, 4, C.LightWood, Mat.Cardboard)
	b:Sign("Frisch!", 6, 19, -10.3, 4.6, 2, 0, C.LeafDark)

	local rng = Random.new(8)
	local sets = {
		{ C.Red, C.Orange, C.Yellow },
		{ C.Sky, C.White, C.Teal },
		{ C.Pink, C.Lilac, C.Coral },
		{ C.LeafLight, C.Leaf, C.Yellow },
	}
	for i, z in { 1, 9 } do -- double-sided shelves form the aisles
		for _, x in { -13, 13 } do
			Buildings.Shelf(b, x, z - 1.2, 14, 0, rng, C.LeafDark, sets[i])
			Buildings.Shelf(b, x, z + 1.2, 14, 180, rng, C.LeafDark, sets[i + 2])
		end
	end
	Buildings.Shelf(b, -13, 19, 16, 0, rng, C.LeafDark, sets[3])
	for i = 1, 3 do -- fridges
		local x = 5.4 + i * 4.2
		b:Box(x, FLOOR, 19, 4, 9, 2.4, C.Sky)
		b:Box(x, FLOOR + 0.8, 17.7, 3.4, 7.4, 0.3, C.Glass, Mat.Glass, { T = 0.3, Ghost = true })
	end
	for _, side in { -1, 1 } do -- fruit crates next to the entrance
		for k = 0, 1 do
			local x, z = side * (10 + k * 6.4), -13.5
			b:Box(x, FLOOR, z, 5.6, 2, 4, C.LightWood, Mat.WoodPlanks)
			for g = 0, 5 do
				b:Ball(x - 1.7 + g % 3 * 1.7, FLOOR + 1.6, z - 0.9 + math.floor(g / 3) * 1.8, 1.6, sets[(k + side + 1) % 4 + 1][g % 3 + 1], nil, { Ghost = true })
			end
		end
	end
	Buildings.Counter(b, 0, -5.5, 9, C.LeafDark, C.White)
	b:Npc("market", 0, FLOOR, -2.8, 0)
	b:Interact("Menu", "Shop", 0, FLOOR + 4, -6.5, { Prompt = "Einkaufen", Object = "Supermarkt" })

	-- free samples in front of the shop: the needs guidance sends players here
	local out = b:At(0, 0.35, -28)
	out:Box(-12, 0, 0, 6, 3, 2.6, C.Coral)
	out:Box(-12, 3, 0, 6.4, 0.3, 3, C.White)
	out:Cyl(-12, 3, 0, 0.25, 5.4, C.White, nil, { Ghost = true })
	out:Cyl(-12, 8.2, 0, 4.4, 0.6, C.Coral, Mat.Fabric, { Ghost = true })
	for i = 1, 4 do
		out:Ball(-14.8 + i * 1.15, 3.2, -0.4, 0.9, sets[i][1], nil, { Ghost = true })
	end
	out:Sign("Snacks", -12, 0.8, -1.4, 4.6, 1.4, 0, C.White, C.Coral)
	out:Interact("Need", "hungry", -12, 3.4, -1.8, { Prompt = "Essen", Object = "Snackstand", Range = 8 })
	out:Cyl(-20.4, 0, 0, 1.3, 3.4, C.White)
	out:Cyl(-20.4, 3.4, 0, 1.1, 2.6, C.Water, Mat.Glass, { T = 0.25 })
	out:Cyl(-20.4, 0, -2.2, 0.9, 0.6, C.Sky, nil, { Ghost = true })
	out:Interact("Need", "thirsty", -20.4, 3.2, -1.6, { Prompt = "Trinken", Object = "Wasserspender", Range = 8 })
	out:Box(12, 0, 0, 5.6, 2, 3.4, C.Yellow)
	for i, color in { C.Red, C.Sky, C.Lilac, C.Mint } do
		out:Ball(9 + i * 1.2, 1.5 + (i % 2) * 0.5, if i % 2 == 0 then -0.5 else 0.5, 1.7, color, nil, { Ghost = true })
	end
	out:Sign("Spielkiste", 12, 0.4, -1.8, 4.6, 1.2, 0, C.White, C.Purple)
	out:Interact("Need", "play", 12, 3, -1.6, { Prompt = "Spielen", Object = "Spielkiste", Range = 8 })
	sidePlants(b, 20, -24, C.LeafDark)
end

local function lab(map: Kit.Kit)
	local area = WorldLayout.Areas.lab
	local center = area.Center + Vector3.new(-5, 0, 0)
	local b = map:Sub("Lab", CFrame.lookAt(center, center + Vector3.xAxis))
	b:Box(0, -1, -5, area.Size.Y - 1, 1.35, area.Size.X, C.Dark, Mat.Slate, { Name = "Forecourt", Shadow = false })
	local cyan, magenta = Color3.fromRGB(90, 235, 255), Color3.fromRGB(255, 96, 208)
	local wall = Color3.fromRGB(74, 66, 112)
	Buildings.Shell(b, {
		W = 38, D = 40, H = 14, Wall = wall, Trim = C.Dark, Roof = "Flat", RoofColor = C.Dark,
		Floor = Color3.fromRGB(62, 58, 88), FloorMaterial = Mat.DiamondPlate, SideWindows = 3,
		Sign = "🧪 Neon-Labor", SignColor = magenta:Lerp(C.Dark, 0.35),
		Lamps = { Vector3.new(-10, 0, -8), Vector3.new(10, 0, -8) },
	})
	-- neon lines on the facade and glowing dome
	for i, y in { 10.8, 14.9 } do
		b:Box(0, y, -20.9, 39, 0.35, 0.3, if i == 2 then magenta else cyan, Mat.Neon, { Ghost = true, Name = "NeonLine" })
	end
	for _, x in { -19.3, 19.3 } do
		b:Box(x, 1, -20.9, 0.4, 13, 0.4, magenta, Mat.Neon, { Ghost = true })
	end
	b:Ball(0, 5, 4, 24, cyan, Mat.Glass, { T = 0.45, Shadow = false, Ghost = true })
	b:Cyl(0, 15.5, 4, 12.4, 1, C.Dark)
	for _, x in { -13, 13 } do -- chimneys with coloured steam
		b:Cyl(x, 15.5, 15, 2, 8, C.Metal, Mat.Metal)
		b:Cyl(x, 23, 15, 2.3, 0.6, if x < 0 then cyan else magenta, Mat.Neon, { Ghost = true })
		b:Fx("NeonSteam", x, 24, 15)
	end
	-- fusion machine: four pedestals around a ring
	b:Cyl(0, FLOOR, 6, 9, 0.5, C.Dark, Mat.DiamondPlate)
	b:Cyl(0, FLOOR, 6, 3.4, 1.2, cyan, Mat.Neon, { Ghost = true })
	b:Cyl(0, FLOOR, 6, 3, 1.4, C.White, nil, { Shadow = false })
	b:Cyl(0, FLOOR + 1.4, 6, 2.8, 8, cyan, Mat.Glass, { T = 0.7, Shadow = false })
	b:Cyl(0, FLOOR + 9.4, 6, 3.4, 1.4, C.Metal, Mat.Metal)
	b:Fx("NeonBubbles", 0, FLOOR + 2, 6, Vector3.new(3, 1, 3))
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local x, z = math.cos(a) * 7, 6 + math.sin(a) * 7
		b:Cyl(x, FLOOR + 0.5, z, 1.5, 1.6, C.White)
		b:Cyl(x, FLOOR + 2.1, z, 1.2, 0.25, if i % 2 == 0 then cyan else magenta, Mat.Neon, { Ghost = true })
		b:Beam(Vector3.new(x, FLOOR + 1.6, z), Vector3.new(math.cos(a) * 3, FLOOR + 0.9, 6 + math.sin(a) * 3), 0.5, 0.5, magenta, Mat.Neon, { Ghost = true })
	end
	local ring = b:Sub("FusionRing", CFrame.new(0, FLOOR + 6, 6))
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		ring:Box(math.cos(a) * 4.6, 0, math.sin(a) * 4.6, 0.6, 0.5, 2.9, if i % 2 == 0 then cyan else magenta, Mat.Neon, { Rot = CFrame.Angles(0, -a, 0), Ghost = true })
	end
	ring:Animate("Spin", 0.12)
	-- console and scientist
	b:Box(0, FLOOR, -6.5, 7, 3, 2.2, C.Metal, Mat.Metal)
	b:Box(0, FLOOR + 2.9, -6.7, 6.4, 1.6, 0.4, cyan, Mat.Neon, { Rot = CFrame.Angles(math.rad(-35), 0, 0), Ghost = true })
	b:Npc("lab", 5.6, FLOOR, -5.6, 0)
	b:Interact("Menu", "Fusion", 0, FLOOR + 3.6, -7.6, { Prompt = "Verschmelzen", Object = "Fusionsmaschine" })
	for _, side in { -1, 1 } do
		b:Box(side * 16.4, FLOOR, 8, 3, 4, 16, C.Metal, Mat.Metal)
		for i = 1, 4 do
			local z = 1 + i * 3.2
			b:Cyl(side * 16.2, FLOOR + 4, z, 0.9, 2.4, C.Glass, Mat.Glass, { T = 0.5, Ghost = true })
			b:Cyl(side * 16.2, FLOOR + 4, z, 0.75, 1.5, Kit.Rainbow[i + (if side == 1 then 2 else 0)], Mat.Neon, { Ghost = true })
		end
	end
	b:Sign("4 gleiche, ausgewachsene Tiere = 1 Neon-Tier", 0, FLOOR + 9.6, 18.6, 26, 2.6, 0, C.Dark, cyan)
	-- glowing orbs beside the entrance
	for _, x in { -14, 14 } do
		b:Cyl(x, 0.35, -26, 1.4, 5, C.Dark, Mat.Metal)
		local color = if x < 0 then cyan else magenta
		Kit.MakeLamp(b:Ball(x, 5, -26, 3, color, Mat.Neon, { Ghost = true }), 24, 1.4, true, color)
	end
end

function Shops.Build(map: Kit.Kit)
	eggShop(map)
	petShop(map)
	furnitureShop(map)
	market(map)
	lab(map)
end

return Shops
