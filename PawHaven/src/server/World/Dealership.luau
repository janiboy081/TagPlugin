--!strict
-- Vehicle dealer: glass showroom with podiums and a display lot with flags.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local VehicleModelBuilder = require(Shared.Builders.VehicleModelBuilder)
local WorldLayout = require(Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local Buildings = require(script.Parent.Buildings)
local C, Mat = Kit.C, Enum.Material
local FLOOR = Buildings.FLOOR

local Dealership = {}

-- The most impressive vehicle of each type first, then the others.
local function pick(count: number): { string }
	local ids = {}
	for id in Vehicles do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return Vehicles[a].Order > Vehicles[b].Order
	end)
	local out: { string }, used: { [string]: boolean } = {}, {}
	for _, unique in { true, false } do
		for _, id in ids do
			if #out < count and not table.find(out, id) and not (unique and used[Vehicles[id].Type]) then
				used[Vehicles[id].Type] = true
				table.insert(out, id)
			end
		end
	end
	return out
end

function Dealership.Build(map: Kit.Kit)
	local c = WorldLayout.Areas.dealership.Center
	local d = map:Sub("Dealership", CFrame.lookAt(c, c - Vector3.xAxis)) -- local -Z = west, +X = north
	d:Box(0, -1, 0, 89, 1.15, 109, C.Walk, Mat.Concrete, { Name = "Lot", Shadow = false })
	d:Box(0, -1, -29, 18, 1.2, 51, C.Asphalt, Mat.Asphalt, { Name = "Road", Shadow = false })
	local b = d:At(0, 0, 21)
	Buildings.Shell(b, {
		W = 72, D = 40, H = 15, Wall = C.White, Trim = C.Blue, Roof = "Flat", RoofColor = C.Blue, DoorW = 14,
		Floor = C.Cream, FloorMaterial = Mat.Marble, SideWindows = 3, Sign = "🚗 Räderwerk Autohaus", SignColor = C.Blue,
		Lamps = { Vector3.new(-24, 0, -4), Vector3.new(0, 0, -4), Vector3.new(24, 0, -4) },
	})
	-- giant wheel on the roof
	local wheel = b:Sub("RoofWheel", CFrame.new(0, 26, -14))
	wheel:Cyl(0, -1.2, 0, 8, 2.4, C.Dark, nil, { Rot = CFrame.Angles(math.pi / 2, 0, 0), Ghost = true })
	wheel:Cyl(0, -1.4, 0, 5, 2.8, C.Stone, Mat.Metal, { Rot = CFrame.Angles(math.pi / 2, 0, 0), Ghost = true })
	for i = 1, 3 do
		wheel:Box(0, -4.6, 0, 1.4, 9.2, 3, C.Yellow, nil, { Rot = CFrame.Angles(0, 0, i * math.pi / 3), Ghost = true })
	end
	wheel:Animate("Spin", 0.05, Vector3.zAxis)
	b:Box(0, 16.5, -14, 4, 2, 5, C.Blue)

	local ids = pick(7)
	local function podium(k: Kit.Kit, id: string, x: number, z: number, y: number, yaw: number, limit: Vector3)
		local vehicle = Vehicles[id]
		k:Cyl(x, y, z, 7.2, 0.9, C.Blue, nil, { Name = "Podium" })
		k:Cyl(x, y, z, 6.8, 1.1, C.White, nil, { Name = "Podium", Shadow = false })
		Buildings.Display(k, function()
			return VehicleModelBuilder.Build(id)
		end, x, y + 1.1, z, yaw, limit)
		local price = `{vehicle.Price} {if vehicle.Currency == "Gems" then "💎" else "💵"}`
		k:Sign(`{vehicle.Name} · {price}`, x, y + 1, z - 7.6, 6.4, 1.2, 0, C.Dark, C.White)
		k:Interact("Menu", "VehicleShop", x, y + 3, z - 8.4, { Prompt = "Ansehen", Object = vehicle.Name, Range = 9 })
	end
	podium(b, ids[1], -25, -6, FLOOR, 30, Vector3.new(9, 8, 12))
	podium(b, ids[2], 25, -6, FLOOR, -30, Vector3.new(9, 8, 12))
	podium(b, ids[3], -26, 11.6, FLOOR, 30, Vector3.new(8, 7, 11))
	podium(b, ids[4], 26, 11.6, FLOOR, -30, Vector3.new(8, 7, 11))
	for i, x in { -33, -17, 17 } do
		podium(d, ids[4 + i], x, -28, 0.15, if x < 0 then 25 else -25, Vector3.new(9, 8, 12))
	end
	Buildings.Counter(b, 0, 9, 14, C.Blue, C.White)
	b:Npc("dealer", 0, FLOOR, 12.5, 0)
	b:Interact("Menu", "VehicleShop", 0, FLOOR + 4, 8, { Prompt = "Beraten lassen", Object = "Räderwerk Autohaus" })
	b:Box(0, FLOOR, -6, 9, 0.08, 26, C.Sky, Mat.Fabric, { Ghost = true })
	Buildings.PlantPot(b, -11, 17)
	Buildings.PlantPot(b, 11, 17)

	-- garage gate: own vehicles
	local g = d:Sub("GarageKiosk", CFrame.new(34, 0.15, -30))
	g:Box(0, 0, 3, 16, 9, 1, C.White)
	g:Box(0, 0, 2.4, 12, 7.6, 0.4, C.Metal, Mat.CorrodedMetal, { Ghost = true })
	g:Sign("🅿️ Deine Garage", 0, 9, 3, 16, 2.4, 0, C.Blue)
	g:Box(-5, 0, -2, 1.6, 4, 1.2, C.Blue)
	g:Box(-5, 2.4, -2.6, 1.2, 1.2, 0.2, C.Mint, Mat.Neon, { Ghost = true })
	g:Interact("Menu", "Vehicles", -5, 3, -3.4, { Prompt = "Fahrzeug holen", Object = "Deine Garage" })

	-- flags along the street, tyre stacks behind the building
	for i, x in { -40, -28, -16, 16, 28, 40 } do
		d:Cyl(x, 0.15, -51, 0.25, 15, C.White, Mat.Metal, { Shadow = false })
		d:Box(x + 1.8, 9.4, -51, 3.4, 5.4, 0.15, Kit.Rainbow[i], Mat.Fabric, { Ghost = true })
	end
	for i, at in { { 38, 45.4 }, { 41.6, 45.4 }, { -40, 47 }, { -36, 47 }, { -38, 50.6 } } do
		for k = 0, 2 - i % 2 do
			d:Cyl(at[1], 0.15 + k * 1.1, at[2], 1.6, 1, C.Dark, nil, { Shadow = false })
		end
	end
end

return Dealership
