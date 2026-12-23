local roblox = require("@lune/roblox")
local V3, CF = roblox.Vector3, roblox.CFrame

-- Flat ground at Y = 0, or a height function of (x, z) with slope along z.
local function terrain(sim, height, water)
	height = height or function() return 0 end
	sim.Raycast = function(origin, direction)
		if math.abs(direction.X) > 0.01 or math.abs(direction.Z) > 0.01 or direction.Y >= 0 then
			return nil
		end
		local y = height(origin.X, origin.Z)
		if not y or y > origin.Y or y < origin.Y + direction.Y then
			return nil
		end
		local d = 0.05
		local dz = ((height(origin.X, origin.Z + d) or y) - (height(origin.X, origin.Z - d) or y)) / (2 * d)
		local normal = if math.abs(dz) > 3 then V3.new(0, 1, 0) else V3.new(0, 1, -dz).Unit
		return { Position = V3.new(origin.X, y, origin.Z), Normal = normal, Distance = origin.Y - y,
			Material = if water then roblox.Enum.Material.Water else roblox.Enum.Material.Grass }
	end
end

local OTHERS = { "[World]", "[Loader]" } -- unfinished modules of other domains (a broken vehicle module fails the tests anyway)
local FAR = V3.new(3000, 3, 3000) -- away from the map, so that buildings do not matter

-- The simulated Humanoid has no Health property.
local function join(sim, name, id)
	local player = sim:AddPlayer(name, id)
	rawget(player.Character.Humanoid, "_raw").props.Health = 100
	return player
end

local function boot(Sim, vehicleId)
	local sim = Sim.new()
	terrain(sim)
	sim:StartServer()
	local player = join(sim, "Anna", 7)
	sim:MoveTo(player, FAR)
	local Service = sim:Require("Services.VehicleService")
	local uid = if vehicleId then Service.Grant(player, vehicleId) else nil
	sim:Advance(0.1)
	return sim, player, Service, uid, function()
		return sim:Require("Services.DataService").Get(player)
	end
end

local function carOf(sim, player)
	return sim.workspace:FindFirstChild("Vehicles"):FindFirstChild("Vehicle_" .. player.UserId)
end

local function rich(sim, player)
	local Economy = sim:Require("Services.EconomyService")
	Economy.Add(player, "Cash", 1000000, "test")
	Economy.Add(player, "Gems", 10000, "test")
	return Economy
end

-- Moves a driven vehicle like its client would: `speed` studs/s along +X for `seconds`.
local function drive(sim, model, speed, seconds)
	for _ = 1, math.floor(seconds / 0.1 + 0.5) do
		model.PrimaryPart.CFrame += V3.new(speed * 0.1, 0, 0)
		sim:Advance(0.1)
	end
end

return {
	["every vehicle has a valid config and a complete model"] = function(Sim)
		local sim = Sim.new()
		local Vehicles = sim:Require("Shared.Config.Vehicles")
		local Builder = sim:Require("Shared.Builders.VehicleModelBuilder")
		local Rarities = sim:Require("Shared.Config.Rarities")
		local types, count = {}, 0
		for id, def in Vehicles do
			count += 1
			types[def.Type] = (types[def.Type] or 0) + 1
			assert(Rarities.Info[def.Rarity] and def.Price > 0 and def.Handling <= 10, id)
			local model = Builder.Build(id)
			local chassis = model.PrimaryPart
			assert(chassis and chassis.Name == "Chassis" and chassis.CanCollide, id)
			local drivers, passengers, roots, parts = 0, 0, {}, 0
			for _, p in model:GetChildren() do
				parts += 1
				assert(p.Anchored, id .. ": not anchored")
				assert(p == chassis or (p.Massless and not p.CanCollide), id)
				drivers += if p.Name == "DriverSeat" then 1 else 0
				passengers += if p.Name == "PassengerSeat" then 1 else 0
				if p:GetAttribute("JointRoot") then
					assert(not roots[p:GetAttribute("Joint")], id .. ": joint defined twice")
					roots[p:GetAttribute("Joint")] = p
				end
			end
			for _, p in model:GetChildren() do
				local joint = p:GetAttribute("Joint")
				assert(not joint or roots[joint], `{id}: part belongs to unknown joint {joint}`)
			end
			assert(drivers == 1 and drivers + passengers == def.Seats, `{id}: seats {drivers}+{passengers}, config {def.Seats}`)
			assert(parts < 170, `{id}: {parts} parts`)
			local cf, size = model:GetBoundingBox()
			local bottom = cf.Position.Y - size.Y / 2
			assert(bottom > -0.35 and bottom < 0.35, `{id}: bottom at {bottom}`)
			assert(math.abs(model:GetAttribute("RideHeight") - chassis.Position.Y) < 0.001)
			Builder.MakePhysical(model, CF.new(10, 5, 10) * CF.Angles(0, 1, 0))
			for _, p in model:GetChildren() do
				if p ~= chassis then
					local w = p:FindFirstChildOfClass("Weld") or p:FindFirstChildOfClass("Motor6D")
					assert(w and not p.Anchored, id)
					-- the joint must describe exactly the built position
					local at = (w.Part0.CFrame * w.C0).Position
					assert((at - p.Position).Magnitude < 0.01, `{id}: {p.Name} displaced`)
				end
			end
			assert(chassis.Anchored)
		end
		assert(count >= 16 and types.Car >= 5 and types.Bike >= 2 and types.Scooter >= 2 and types.Special >= 5)
	end,

	["upgrade math grows and prices rise"] = function(Sim)
		local sim = Sim.new()
		local M = sim:Require("Shared.VehicleMath")
		local base, full = M.Effective("veh_sports", {}), M.Effective("veh_sports", { Speed = 5, Acceleration = 5, Handling = 99 })
		assert(full.Speed > base.Speed and full.Acceleration > base.Acceleration and full.Handling > base.Handling)
		assert(full.Speed <= 110, "too fast for the map")
		local last = 0
		for level = 1, 5 do
			local price = M.UpgradePrice("veh_sports", level)
			assert(price > last and price % 1 == 0)
			last = price
		end
		assert(M.UpgradePrice("veh_sports", 6) == nil and M.UpgradePrice("nope", 1) == nil)
		assert(M.PaintColor("factory") == nil and M.PaintColor("gold"))
	end,

	["grant once, unknown ids refused, data survives a rejoin"] = function(Sim)
		local sim, player, Service, uid, data = boot(Sim, "veh_bike")
		assert(uid and data().Vehicles[uid].Id == "veh_bike" and data().Settings.FavoriteVehicle == uid)
		assert(Service.Grant(player, "veh_bike") == nil and Service.Grant(player, "veh_none") == nil)
		rich(sim, player)
		assert(sim:Call(player, "Vehicle_Upgrade", uid, "Speed", 1))
		assert(sim:Call(player, "Vehicle_Paint", uid, "coral"))
		sim:RemovePlayer(player)
		sim:Advance(3)
		local again = join(sim, "Anna", 7)
		local vehicle = sim:Require("Services.DataService").Get(again).Vehicles[uid]
		assert(vehicle.Upgrades.Speed == 1 and vehicle.Color == "coral")
		sim:AssertClean(OTHERS)
	end,

	["spawn seats the owner, one vehicle at a time, despawn cleans up"] = function(Sim)
		local sim, player, Service, uid = boot(Sim, "veh_smallcar")
		local second = Service.Grant(player, "veh_cloud")
		local seen = {}
		sim:Require("Bus").On("VehicleSpawned", function(_, info) table.insert(seen, info.Id) end)
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		local model = carOf(sim, player)
		assert(model and model.DriverSeat.Occupant == player.Character.Humanoid)
		assert(not model.PrimaryPart.Anchored, "still parked")
		assert(player:GetAttribute("SpawnedVehicle") == uid and seen[1] == "veh_smallcar")
		local ok, message = sim:Call(player, "Vehicle_Spawn", second)
		assert(not ok and message:find("Sekunden"), "no cooldown")
		sim:Advance(4)
		assert(sim:Call(player, "Vehicle_Spawn", second))
		assert(#sim.workspace.Vehicles:GetChildren() == 1 and carOf(sim, player):GetAttribute("VehicleId") == "veh_cloud")
		assert(sim:Call(player, "Vehicle_Despawn"))
		assert(#sim.workspace.Vehicles:GetChildren() == 0 and player:GetAttribute("SpawnedVehicle") == nil)
		assert(not sim:Call(player, "Vehicle_Despawn"))
		sim:AssertClean(OTHERS)
	end,

	["spawn is refused indoors, without ground, without space and for foreign vehicles"] = function(Sim)
		local sim, player, _, uid = boot(Sim, "veh_van")
		local other = join(sim, "Ben")
		sim:MoveTo(other, FAR)
		assert(not sim:Call(other, "Vehicle_Spawn", uid), "foreign vehicle")
		assert(not sim:Call(player, "Vehicle_Spawn", "no_such_uid"))
		assert(not sim:Call(player, "Vehicle_Spawn", { 1 }))
		sim:Advance(3)
		sim:MoveTo(player, V3.new(0, 1503, 0))
		local ok, message = sim:Call(player, "Vehicle_Spawn", uid)
		assert(not ok and message:find("Drinnen"))
		sim:MoveTo(player, FAR)
		sim:Advance(2)
		terrain(sim, function() return nil end)
		assert(not sim:Call(player, "Vehicle_Spawn", uid), "spawned over the void")
		terrain(sim)
		local wall = sim._create("Part")
		wall.Size, wall.Position, wall.Anchored = V3.new(200, 30, 200), FAR, true
		wall.Parent = sim.workspace
		sim:Advance(2)
		assert(not sim:Call(player, "Vehicle_Spawn", uid), "spawned inside of a building")
		wall:Destroy()
		sim:Advance(2)
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		sim:AssertClean(OTHERS)
	end,

	["parks when the driver leaves, cleans up on death, leaving and abandonment"] = function(Sim)
		local sim, player, Service, uid = boot(Sim, "veh_bike")
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		local model = carOf(sim, player)
		model.PrimaryPart.CFrame += V3.new(0, 2, 0) -- in the air
		model.DriverSeat.Occupant = nil
		assert(model.PrimaryPart.Anchored, "not parked")
		assert(math.abs(model.PrimaryPart.Position.Y - model:GetAttribute("RideHeight")) < 0.01, "does not stand on the ground")
		sim:MoveTo(player, FAR + V3.new(600, 0, 0))
		sim:Advance(100)
		assert(carOf(sim, player), "removed too early")
		sim:Advance(30)
		assert(not carOf(sim, player), "abandoned vehicle stays")
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		player.Character.Humanoid.Died:Fire()
		assert(not carOf(sim, player))
		sim:Advance(4)
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		sim:RemovePlayer(player)
		assert(#sim.workspace.Vehicles:GetChildren() == 0)
		sim:AssertClean(OTHERS)
	end,

	["upgrades and paint are validated and paid on the server"] = function(Sim)
		local sim, player, _, uid, data = boot(Sim, "veh_bike")
		local M = sim:Require("Shared.VehicleMath")
		data().Cash = 0
		assert(not sim:Call(player, "Vehicle_Upgrade", uid, "Speed", 1), "upgrade without money")
		local Economy = rich(sim, player)
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		local model = carOf(sim, player)
		local before = model:GetAttribute("Speed")
		local cash = Economy.Balance(player, "Cash")
		assert(sim:Call(player, "Vehicle_Upgrade", uid, "Speed", 1))
		assert(Economy.Balance(player, "Cash") == cash - M.UpgradePrice("veh_bike", 1))
		assert(model:GetAttribute("Speed") > before, "spawned vehicle not updated")
		assert(not sim:Call(player, "Vehicle_Upgrade", uid, "Speed", 1), "double click paid twice")
		assert(not sim:Call(player, "Vehicle_Upgrade", uid, "Speed", 5), "levels skipped")
		sim:Advance(2)
		assert(not sim:Call(player, "Vehicle_Upgrade", uid, "Price", 1))
		assert(not sim:Call(player, "Vehicle_Upgrade", uid, "Speed", 1.5))
		assert(not sim:Call(player, "Vehicle_Upgrade", uid, "Speed", 6))
		for level = 2, 5 do
			sim:Advance(1)
			assert(sim:Call(player, "Vehicle_Upgrade", uid, "Speed", level))
		end
		assert(data().Vehicles[uid].Upgrades.Speed == 5)

		cash = Economy.Balance(player, "Cash")
		assert(not sim:Call(player, "Vehicle_Paint", uid, "invisible"))
		assert(sim:Call(player, "Vehicle_Paint", uid, "coral"))
		assert(not sim:Call(player, "Vehicle_Paint", uid, "coral"), "paid for the same colour")
		assert(Economy.Balance(player, "Cash") == cash - 150)
		sim:Advance(1)
		assert(sim:Call(player, "Vehicle_Paint", uid, "gold"))
		assert(sim:Call(player, "Vehicle_Paint", uid, "factory") and data().Vehicles[uid].Color == nil)
		local ben = join(sim, "Ben")
		assert(not sim:Call(ben, "Vehicle_Paint", uid, "coral") and not sim:Call(ben, "Vehicle_Favorite", uid))
		sim:AssertClean(OTHERS)
	end,

	["distance counts for the driver, cheating is put back and finally removed"] = function(Sim)
		local sim, player, _, uid, data = boot(Sim, "veh_smallcar")
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		local model = carOf(sim, player)
		drive(sim, model, 45, 10)
		assert(carOf(sim, player) == model and not model.PrimaryPart.Anchored)
		local driven = data().Stats.DistanceDriven or 0
		assert(driven >= 300 and driven <= 460, `distance {driven}`)
		-- a lag spike: no update for 2 s, then everything at once
		sim:Advance(2)
		model.PrimaryPart.CFrame += V3.new(90, 0, 0)
		sim:Advance(1)
		assert(model.PrimaryPart.Position.X > 3500 and not model.PrimaryPart.Anchored, "lag was punished")
		-- teleport
		local x = model.PrimaryPart.Position.X
		local before = data().Stats.DistanceDriven
		model.PrimaryPart.CFrame += V3.new(2000, 0, 0)
		sim:Advance(0.6)
		assert(math.abs(model.PrimaryPart.Position.X - x) < 5, "teleport accepted")
		assert(data().Stats.DistanceDriven - before < 100, "teleport counted as distance")
		sim:Advance(1)
		assert(not model.PrimaryPart.Anchored, "not released again")
		for _ = 1, 4 do
			if carOf(sim, player) then
				model.PrimaryPart.CFrame += V3.new(2000, 0, 0)
				sim:Advance(2)
			end
		end
		assert(not carOf(sim, player), "cheater keeps the vehicle")
		sim:AssertClean(OTHERS)
	end,

	["speed hacks and flying are stopped, interiors remove the vehicle"] = function(Sim)
		local sim, player, _, uid = boot(Sim, "veh_smallcar")
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		local model = carOf(sim, player)
		local start = model.PrimaryPart.Position.X
		drive(sim, model, 200, 5)
		assert(not carOf(sim, player) or model.PrimaryPart.Position.X - start < 750, "4x speed accepted")
		if not carOf(sim, player) then
			sim:Advance(15)
			assert(sim:Call(player, "Vehicle_Spawn", uid))
			model = carOf(sim, player)
		end
		sim:Advance(2)
		model.PrimaryPart.CFrame += V3.new(0, 200, 0)
		sim:Advance(9)
		assert(model.PrimaryPart.Position.Y < 20, "flying accepted")
		model.PrimaryPart.CFrame += V3.new(0, 1500, 0)
		sim:Advance(1)
		assert(not carOf(sim, player), "vehicle in an interior")
		sim:AssertClean(OTHERS)
	end,

	["passengers: friends only by default, access can be changed"] = function(Sim)
		local sim, player, _, uid, data = boot(Sim, "veh_smallcar")
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		local model = carOf(sim, player)
		local ben, cleo = join(sim, "Ben", 8), join(sim, "Cleo", 9)
		sim.Friends["7_9"] = true
		sim:Advance(0.5)
		local prompt = model.PrimaryPart:FindFirstChild("InteractPrompt")
		assert(prompt, "no prompt")
		local function board(who)
			sim:MoveTo(who, model.PrimaryPart.Position)
			prompt.Triggered:Fire(who)
			sim:Advance(1)
		end
		local seat = model.PassengerSeat
		board(ben)
		assert(seat.Occupant == nil, "stranger got in")
		board(cleo)
		assert(seat.Occupant == cleo.Character.Humanoid, "friend refused")
		assert(model.DriverSeat.Occupant == player.Character.Humanoid)
		seat.Occupant = nil
		assert(sim:Call(player, "Vehicle_Access", "Everyone") and data().Settings.VehicleAccess == "Everyone")
		board(ben)
		assert(seat.Occupant == ben.Character.Humanoid)
		assert(not sim:Call(player, "Vehicle_Access", "Hackers"))
		-- somebody else on the driver seat never gets the wheel
		model.DriverSeat.Occupant = nil
		model.DriverSeat:Sit(ben.Character.Humanoid)
		assert(model.PrimaryPart.Anchored)
		sim:AssertClean(OTHERS)
	end,

	["driving model: speed, braking, turning, slopes, kerbs, water"] = function(Sim)
		local sim = Sim.new()
		local player = join(sim, "Anna", 7)
		sim:StartServer()
		local client = sim:StartClient(player)
		local Drive = client.Require("Vehicle.Drive")
		local Builder = sim:Require("Shared.Builders.VehicleModelBuilder")
		local M = sim:Require("Shared.VehicleMath")
		local Vehicles = sim:Require("Shared.Config.Vehicles")

		-- integrates like the engine: force -> velocity -> position; the body follows AlignOrientation at once
		local function run(id, height, water)
			terrain(sim, height, water)
			local model = Builder.Build(id)
			local ride = model:GetAttribute("RideHeight") + (Vehicles[id].Hover or 0)
			Builder.MakePhysical(model, CF.new(0, (height and height(0, 0) or 0) + ride, 0))
			model:SetAttribute("Ride", ride)
			for stat, value in M.Effective(id, {}) do model:SetAttribute(stat, value) end
			local chassis = model.PrimaryPart
			chassis.Anchored = false
			local d = Drive.new(model)
			local car = { ride = ride, chassis = chassis, d = d, maxY = -1e9, minGap = 1e9 }
			function car.go(seconds, input, dt)
				dt = dt or 1 / 60
				for _ = 1, math.floor(seconds / dt + 0.5) do
					d:Step(input, dt)
					local a = chassis:FindFirstChildOfClass("VectorForce").Force / chassis.AssemblyMass - V3.new(0, 196.2, 0)
					local v = chassis.AssemblyLinearVelocity + a * dt
					chassis.AssemblyLinearVelocity = v
					chassis.CFrame = (chassis.CFrame - chassis.Position).Rotation + chassis.Position + v * dt
					chassis.CFrame = CF.new(chassis.Position) * chassis:FindFirstChildOfClass("AlignOrientation").CFrame
					car.maxY = math.max(car.maxY, chassis.Position.Y)
					car.minGap = math.min(car.minGap, chassis.Position.Y - (height and height(chassis.Position.X, chassis.Position.Z) or 0))
				end
				return chassis.Position, chassis.AssemblyLinearVelocity
			end
			return car
		end
		local GAS, BRAKE, IDLE = { Throttle = 1, Steer = 0, Drift = false }, { Throttle = -1, Steer = 0, Drift = false }, { Throttle = 0, Steer = 0, Drift = false }

		for id, def in Vehicles do
			for _, dt in { 1 / 60, 1 / 20 } do
				local car = run(id)
				local p = car.go(2, IDLE, dt)
				assert(math.abs(p.Y - car.ride) < 0.05 and math.abs(p.Z) < 0.1, `{id}: does not rest ({p})`)
				local _, v = car.go(8, GAS, dt)
				assert(v.Magnitude > def.Speed * 0.9 and v.Magnitude < def.Speed * 1.02, `{id}: top speed {v.Magnitude}/{def.Speed}`)
				assert(v.Z < 0, "front is not -Z")
				_, v = car.go(def.Speed / 55 + 0.3, BRAKE, dt)
				assert(v.Z > -1, `{id}: brakes too weakly {v}`)
				_, v = car.go(3, BRAKE, dt)
				assert(v.Z > def.Speed * 0.3 and v.Z < def.Speed * 0.4, `{id}: reverse {v.Z}`)
			end
		end

		local car = run("veh_smallcar")
		car.go(3, GAS)
		local before = car.chassis.Position
		car.go(0.6, { Throttle = 1, Steer = 1, Drift = false })
		assert(car.chassis.Position.X > before.X + 1, "steering right goes left")
		assert(car.chassis.CFrame.UpVector.Y > 0.95)
		local _, grip = car.go(1.5, { Throttle = 1, Steer = 1, Drift = false })
		local slideNormal = math.abs(grip:Dot(car.chassis.CFrame.RightVector))
		local _, slide = car.go(1, { Throttle = 1, Steer = 1, Drift = true })
		assert(math.abs(slide:Dot(car.chassis.CFrame.RightVector)) > slideNormal + 5, "drift does not slide")

		-- 20 degree ramp up from z = -40 on
		local slope = math.tan(math.rad(20))
		car = run("veh_van", function(_, z) return math.clamp((-40 - z) * slope, 0, 40) end)
		local p = car.go(3.2, GAS)
		assert(p.Y > 5, "does not climb")
		assert(car.minGap > car.ride - 1.6, `scrapes at the foot of the ramp: {car.minGap - car.ride}`)
		-- parked on the slope it stays
		car.go(2, BRAKE)

		-- kerb of one stud at full speed: never deeper than the ground clearance of the chassis
		car = run("veh_sports", function(_, z) return if z < -60 then 1 else 0 end)
		p = car.go(4, GAS)
		assert(math.abs(p.Y - car.ride - 1) < 0.2, "not on the kerb")
		assert(car.minGap - car.ride > -0.95, `chassis hits the kerb: {car.minGap - car.ride}`)
		assert(car.maxY < car.ride + 2.5, "kerb works like a catapult")

		-- a three stud wall is not climbed by the suspension
		car = run("veh_smallcar", function(_, z) return if z < -60 then 3 else 0 end)
		car.go(1.2, GAS)
		assert(car.maxY < car.ride + 1.2)

		-- cliff: falls, lands, rests again
		car = run("veh_buggy", function(_, z) return if z < -50 then 0 else 15 end)
		p = car.go(5, GAS)
		assert(math.abs(p.Y - car.ride) < 0.3, `did not land: {p.Y}`)

		-- water: cars crawl and float, hovering vehicles do not care
		car = run("veh_smallcar", nil, true)
		local _, v = car.go(6, GAS)
		assert(v.Magnitude < Vehicles.veh_smallcar.Speed * 0.5 and car.chassis.Position.Y < car.ride - 0.5)
		sim:AssertClean(OTHERS)
	end,

	["client drives, shows the HUD and cleans up"] = function(Sim)
		local sim, player, _, uid = boot(Sim, "veh_bike")
		local client = sim:StartClient(player)
		client.Require("MenuController").Close()
		local Input = sim.game:GetService("UserInputService")
		local E = roblox.Enum
		sim.Event(Input, "InputBegan"):Fire({ KeyCode = E.KeyCode.V, UserInputType = E.UserInputType.Keyboard }, false)
		sim:Advance(0.5)
		local model = carOf(sim, player)
		assert(model, "V does not spawn")
		assert(player:GetAttribute("Driving") == true and player.PlayerGui:FindFirstChild("DriveHud"))
		local chassis = model.PrimaryPart
		assert(chassis:FindFirstChildOfClass("VectorForce").Force.Y > 0, "no suspension force")
		sim.Event(Input, "InputBegan"):Fire({ KeyCode = E.KeyCode.W, UserInputType = E.UserInputType.Keyboard }, true)
		sim:Advance(0.2)
		local push = chassis:FindFirstChildOfClass("VectorForce").Force
		assert(push:Dot(chassis.CFrame.LookVector) > 50, "W does not accelerate")
		chassis.AssemblyLinearVelocity = chassis.CFrame.LookVector * 20
		sim.workspace.CurrentCamera.CFrame = chassis.CFrame -- far vehicles are not animated
		sim:Advance(0.3)
		local speed = player.PlayerGui.DriveHud:FindFirstChild("Speed", true)
		assert(speed.Text == "30", "speedometer shows " .. speed.Text)
		local wheel = model:FindFirstChild("Pivot_WheelF"):FindFirstChildOfClass("Motor6D")
		assert((wheel.Transform.LookVector - V3.new(0, 0, -1)).Magnitude > 0.01, "wheel does not spin")
		assert(chassis.InteractPrompt.Enabled == false, "prompt visible for the driver")
		chassis.AssemblyLinearVelocity = V3.new()
		sim:Click(player, "Aussteigen")
		assert(player.Character.Humanoid.Jump)
		model.DriverSeat.Occupant = nil
		sim:Advance(0.3)
		assert(player:GetAttribute("Driving") == false and not player.PlayerGui:FindFirstChild("DriveHud"))
		assert(not chassis:FindFirstChildOfClass("VectorForce") and chassis.InteractPrompt.Enabled)
		sim.Event(Input, "InputBegan"):Fire({ KeyCode = E.KeyCode.V, UserInputType = E.UserInputType.Keyboard }, false)
		sim:Advance(0.5)
		assert(not carOf(sim, player), "V does not put it away")
		sim:AssertClean(OTHERS)
	end,

	["touch pedals"] = function(Sim)
		local sim, player, _, uid = boot(Sim, "veh_goldkart")
		rawget(sim.game:GetService("UserInputService"), "_raw").overrides.TouchEnabled = true
		local client = sim:StartClient(player)
		assert(sim:Call(player, "Vehicle_Spawn", uid))
		sim:Advance(0.3)
		local gas = player.PlayerGui.DriveHud:FindFirstChild("Gas", true)
		assert(gas and gas.Size.X.Offset >= 80, "pedal missing or small")
		local DriveInput = client.Require("Vehicle.DriveInput")
		local finger = { UserInputType = roblox.Enum.UserInputType.Touch, KeyCode = roblox.Enum.KeyCode.World0 }
		gas.InputBegan:Fire(finger)
		assert(DriveInput.Read().Throttle == 1)
		sim.Event(sim.game:GetService("UserInputService"), "InputEnded"):Fire(finger, false)
		assert(DriveInput.Read().Throttle == 0)
		sim:AssertClean(OTHERS)
	end,

	["shop and garage menus work by clicking"] = function(Sim)
		local sim, player, Service, _, data = boot(Sim)
		rich(sim, player)
		local client = sim:StartClient(player)
		local Menu = client.Require("MenuController")
		sim:Advance(5) -- the daily reward opens by itself
		Menu.Open("Vehicles")
		sim:Click(player, "Zum Fahrzeughändler")
		assert(Menu.Current() == "VehicleShop")
		sim:Click(player, "Räder", player.PlayerGui.Menu_VehicleShop)
		sim:Click(player, "Trickrad", player.PlayerGui.Menu_VehicleShop)
		sim:Click(player, "Kaufen für", player.PlayerGui.Menu_VehicleShop)
		sim:Click(player, "Kaufen", player.PlayerGui.Confirm)
		assert(Service.Owns(player, "veh_bmx"), "not bought")
		sim:Click(player, "zur Garage", player.PlayerGui.Menu_VehicleShop)
		assert(Menu.Current() == "Vehicles")
		local gui = player.PlayerGui.Menu_Vehicles
		local uid = next(data().Vehicles)
		local up = gui:FindFirstChild("UpgradeSpeed", true)
		up.Activated:Fire()
		sim:Advance(0.5)
		assert(data().Vehicles[uid].Upgrades.Speed == 1, "upgrade")
		gui:FindFirstChild("Paint_night", true).Activated:Fire()
		sim:Click(player, "Lackieren", gui)
		assert(data().Vehicles[uid].Color == "night", "paint")
		assert(gui:FindFirstChild("Paint", true).Text == "Aktuelle Farbe")
		sim:Click(player, "Mitfahren", gui)
		assert(data().Settings.VehicleAccess == "Everyone")
		local second = Service.Grant(player, "veh_snail")
		sim:Advance(0.3)
		sim:Click(player, "Turboschnecke", gui)
		sim:Click(player, "Schnellstart wählen", gui)
		assert(data().Settings.FavoriteVehicle == second)
		sim:Click(player, "Losfahren", gui)
		sim:Advance(0.5)
		assert(carOf(sim, player):GetAttribute("VehicleId") == "veh_snail")
		assert(Menu.Current() == nil, "garage stays open while driving")
		Menu.Open("Vehicles")
		sim:Click(player, "In die Garage stellen", player.PlayerGui.Menu_Vehicles)
		assert(not carOf(sim, player))
		Menu.Close()
		sim:AssertClean(OTHERS)
	end,
}
