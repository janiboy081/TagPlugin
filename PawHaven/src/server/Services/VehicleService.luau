--!strict
--[[
	Vehicles: ownership, spawning, seats, upgrades, plausibility checks.

	Division of work: a vehicle nobody drives is anchored by the server (no physics cost, cannot be pushed around).
	When the owner sits down it is set free and network ownership goes to their client, which applies the forces
	(Client/Vehicle/Drive). The server watches the replicated position: distance per time is limited by a budget,
	flying is limited by ground contact; violations put the vehicle back to the last good place.
]]
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleMath = require(ReplicatedStorage.Shared.VehicleMath)
local VehicleModelBuilder = require(ReplicatedStorage.Shared.Builders.VehicleModelBuilder)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local VehicleUpgrades = require(ReplicatedStorage.Shared.Config.VehicleUpgrades)
local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InteractionService = require(script.Parent.InteractionService)
local NotifyService = require(script.Parent.NotifyService)

type Access = "Everyone" | "Friends" | "Nobody"
type Active = {
	Owner: Player,
	Uid: string,
	Id: string,
	Model: Model,
	Chassis: BasePart,
	Driver: any, -- VehicleSeat
	Seats: { any },
	Ride: number, -- height of the chassis centre above the ground while driving
	MaxSpeed: number,
	Driving: boolean,
	Last: Vector3,
	Good: CFrame, -- last plausible place with ground contact
	Budget: number, -- studs the vehicle may still cover
	AirTime: number,
	Strikes: number,
	Distance: number, -- not yet booked into the stats
	IdleSince: number,
	HeldUntil: number, -- anchored after a violation
}

local TICK = 0.5
local COOLDOWN = 3
local INTERIOR_Y = 1000 -- houses are built above this height
local MAX_OWNED = 200
local VEHICLE_GROUP, CHARACTER_GROUP = "PawVehicles", "PawCharacters"

-- Tolerance of the speed check. The budget refills with 1.3x top speed and holds up to 3 s, so position updates that
-- arrive in one burst after a lag spike (<= 3 s) are fine while a permanent 1.3x speed hack is the most one can gain.
local SPEED_TOLERANCE, SPEED_EXTRA, BUDGET_SECONDS = 1.3, 8, 3
local MAX_AIR_TIME = 6
local AIR_HEIGHT = 30
local MAX_STRIKES = 4
local ABANDON_SECONDS, ABANDON_DISTANCE = 120, 200

local VehicleService = {}
local active: { [Player]: Active } = {}
local lastSpawn: { [Player]: number } = {}
local friendCache: { [string]: { Value: boolean, Time: number } } = {}

-- Ownership ---------------------------------------------------------------------------------------

function VehicleService.Owns(player: Player, vehicleId: string): boolean
	local data = DataService.Get(player)
	if data then
		for _, vehicle in data.Vehicles do
			if vehicle.Id == vehicleId then
				return true
			end
		end
	end
	return false
end

-- Adds a vehicle to the garage. nil if the id is unknown, the vehicle is already owned or the data is not loaded.
function VehicleService.Grant(player: Player, vehicleId: string): string?
	local data = DataService.Get(player)
	if not data or not Vehicles[vehicleId] or VehicleService.Owns(player, vehicleId) then
		return nil
	end
	local count = 0
	for _ in data.Vehicles do
		count += 1
	end
	if count >= MAX_OWNED then
		return nil
	end
	local uid = DataService.NewUid()
	data.Vehicles[uid] = { Uid = uid, Id = vehicleId, Upgrades = {} }
	DataService.MarkDirty(player, "Vehicles", uid)
	if count == 0 then
		data.Settings.FavoriteVehicle = uid
		DataService.MarkDirty(player, "Settings", "FavoriteVehicle")
	end
	return uid
end

local function owned(player: Player, uid: string): Types.VehicleData?
	local data = DataService.Get(player)
	local vehicle = if data then data.Vehicles[uid] else nil
	return if vehicle and Vehicles[vehicle.Id] then vehicle else nil
end

-- Geometry ----------------------------------------------------------------------------------------

-- Solid ground and water surfaces; ignores characters, vehicles and everything without collisions. Water counts for
-- every vehicle: cars float (slowly), so nobody loses a vehicle at the bottom of the sea.
local function groundParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = false
	params.RespectCanCollide = true
	local ignore: { Instance } = {}
	local folder = workspace:FindFirstChild("Vehicles")
	if folder then
		table.insert(ignore, folder)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return params
end

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root :: BasePart, humanoid
	end
	return nil, nil
end

-- Upright pose on the ground below `cf`, following gentle slopes. nil if there is no ground.
local function standOn(cf: CFrame, ride: number, params: RaycastParams): CFrame?
	local hit = workspace:Raycast(cf.Position + Vector3.new(0, 2, 0), Vector3.new(0, -60, 0), params)
	if not hit then
		return nil
	end
	local up = if hit.Normal.Y > 0.75 then hit.Normal else Vector3.yAxis
	local look = cf.LookVector
	look -= up * look:Dot(up)
	if look.Magnitude < 0.05 then
		look = Vector3.zAxis - up * up.Z
	end
	local position = hit.Position + up * ride
	return CFrame.lookAt(position, position + look.Unit, up)
end

-- Tries places around the player: in front first, then the sides, near before far.
local ANGLES = { 0, 45, -45, 90, -90, 135, -135, 180 }
local function findSpot(root: BasePart, size: Vector3, ride: number): CFrame?
	local params = groundParams()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	overlap.RespectCanCollide = true
	overlap.MaxParts = 1
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	local eye = root.Position + Vector3.new(0, 1.5, 0)
	local near = math.max(size.X, size.Z) / 2 + 3
	for _, distance in { near, near + 6, near + 14 } do
		for _, angle in ANGLES do
			local dir = CFrame.Angles(0, math.rad(angle), 0) * look
			local spot = eye + dir * distance
			-- no wall between the player and the spot, open sky (at least 14 studs) above it
			if not workspace:Raycast(eye, dir * distance, params) and not workspace:Raycast(spot, Vector3.new(0, 14, 0), params) then
				local cf = standOn(CFrame.lookAt(spot, spot + look), ride, params)
				if cf and math.abs(cf.Position.Y - ride - (root.Position.Y - 3)) < 8 then
					-- slightly smaller and higher than the chassis, so that bumpy ground does not count
					local box = cf * CFrame.new(0, 0.8, 0)
					if #workspace:GetPartBoundsInBox(box, size * Vector3.new(1, 0.6, 1), overlap) == 0 then
						return cf
					end
				end
			end
		end
	end
	return nil
end

-- Seats -------------------------------------------------------------------------------------------

local function playerOf(humanoid: Humanoid?): Player?
	return if humanoid and humanoid.Parent then Players:GetPlayerFromCharacter(humanoid.Parent :: Model) else nil
end

local function unseat(seat: any)
	local humanoid = seat.Occupant :: Humanoid?
	-- Break the weld at once: otherwise moving the character in the same frame would drag the vehicle along.
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	if humanoid then
		humanoid.Sit = false
	end
end

local function sit(car: Active, seat: any, humanoid: Humanoid)
	seat:Sit(humanoid)
	local pose = car.Model:GetAttribute("Pose")
	if seat == car.Driver and (pose == "Stand" or pose == "Scooter") then
		-- Lift standing riders so that their feet touch the deck (= upper side of the seat).
		task.spawn(function()
			local weld = seat:WaitForChild("SeatWeld", 1)
			local root = humanoid.Parent and humanoid.Parent:FindFirstChild("HumanoidRootPart") :: BasePart?
			if weld and weld:IsA("Weld") and root and seat.Occupant == humanoid then
				weld.C0 = CFrame.new(0, seat.Size.Y / 2 + humanoid.HipHeight + root.Size.Y / 2, 0)
				weld.C1 = CFrame.identity
			end
		end)
	end
end

local function flushDistance(car: Active)
	local studs = math.floor(car.Distance)
	if studs > 0 then
		car.Distance -= studs
		DataService.AddStat(car.Owner, "DistanceDriven", studs)
	end
end

local function park(car: Active)
	car.Driving = false
	car.IdleSince = os.clock()
	car.Chassis.Anchored = true
	car.Chassis.CFrame = standOn(car.Chassis.CFrame, car.Ride, groundParams()) or car.Good
	flushDistance(car)
end

local function release(car: Active)
	car.Chassis.Anchored = false
	car.Chassis.AssemblyLinearVelocity = Vector3.zero
	car.Chassis.AssemblyAngularVelocity = Vector3.zero
	-- Ownership is refused while anything in the assembly is still anchored (e.g. a frozen character).
	local ok, err = pcall(function()
		if (car.Chassis :: any):CanSetNetworkOwnership() then
			car.Chassis:SetNetworkOwner(car.Owner)
		end
	end)
	if not ok then
		warn("[Vehicle] network owner:", err)
	end
end

local function startDriving(car: Active)
	car.Driving = true
	car.Last = car.Chassis.Position
	car.Good = car.Chassis.CFrame
	car.Budget = car.MaxSpeed
	car.AirTime = 0
	if os.clock() >= car.HeldUntil then
		release(car)
	end
end

-- Puts someone who left a seat next to the vehicle instead of inside of it.
local function stepOut(car: Active, humanoid: Humanoid)
	local character = humanoid.Parent :: Model?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root or humanoid.Health <= 0 or humanoid.SeatPart or not car.Model.Parent then
		return
	end
	-- Far away: another system (door, map) has already moved the player.
	if (root.Position - car.Chassis.Position).Magnitude > 14 then
		return
	end
	local params = groundParams()
	local cf = car.Chassis.CFrame
	local x = car.Chassis.Size.X / 2 + 2.2
	for _, side in { -1, 1 } do
		local out = cf.RightVector * side * x
		if not workspace:Raycast(cf.Position + Vector3.new(0, 2, 0), out * 1.3, params) then
			local spot = cf.Position + out
			local hit = workspace:Raycast(spot + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
			if hit then
				local at = hit.Position + Vector3.new(0, 3.2, 0)
				character:PivotTo(CFrame.lookAt(at, at + cf.LookVector * Vector3.new(1, 0, 1)))
				return
			end
		end
	end
end

local function onOccupant(car: Active, seat: any, before: Humanoid?)
	local humanoid = seat.Occupant :: Humanoid?
	if seat == car.Driver then
		if humanoid and playerOf(humanoid) ~= car.Owner then
			unseat(seat)
		elseif humanoid and not car.Driving then
			startDriving(car)
		elseif not humanoid and car.Driving then
			park(car)
		end
	end
	if before and not humanoid then
		stepOut(car, before)
	end
end

local function areFriends(a: Player, b: Player): boolean -- may yield
	local key = `{math.min(a.UserId, b.UserId)}_{math.max(a.UserId, b.UserId)}`
	local cached = friendCache[key]
	if cached and os.clock() - cached.Time < 60 then
		return cached.Value
	end
	local ok, value = pcall(function()
		return (a :: any):IsFriendsWithAsync(b.UserId)
	end)
	if ok then
		friendCache[key] = { Value = value, Time = os.clock() }
	end
	return ok and value
end

local function accessOf(owner: Player): Access
	local data = DataService.Get(owner)
	local access = if data then data.Settings.VehicleAccess else nil
	return if access == "Everyone" or access == "Nobody" then access else "Friends"
end

local function board(player: Player, part: BasePart)
	local car: Active? = nil
	for _, candidate in active do
		if candidate.Chassis == part then
			car = candidate
		end
	end
	if not car then
		return
	end
	if player ~= car.Owner then
		local access = accessOf(car.Owner)
		if access == "Nobody" or (access == "Friends" and not areFriends(player, car.Owner)) then
			NotifyService.Send(player, `{car.Owner.DisplayName} nimmt gerade niemanden mit.`, "info")
			return
		end
	end
	local _, humanoid = rootOf(player)
	if active[car.Owner] ~= car or not humanoid or humanoid.SeatPart then
		return -- something changed while asking for the friendship
	end
	if player == car.Owner then
		if not car.Driver.Occupant then
			sit(car, car.Driver, humanoid)
		end
		return
	end
	for _, seat in car.Seats do
		if not seat.Occupant then
			sit(car, seat, humanoid)
			return
		end
	end
	NotifyService.Send(player, "Hier ist leider kein Platz mehr frei.", "info")
end

-- Spawning ----------------------------------------------------------------------------------------

function VehicleService.Despawn(player: Player): boolean
	local car = active[player]
	if not car then
		return false
	end
	active[player] = nil
	flushDistance(car)
	unseat(car.Driver)
	for _, seat in car.Seats do
		unseat(seat)
	end
	car.Model:Destroy()
	if player.Parent then
		player:SetAttribute("SpawnedVehicle", nil)
	end
	return true
end

-- Makes the player leave whatever vehicle they sit in. Call this before teleporting a character.
function VehicleService.Exit(player: Player)
	for _, car in active do
		local seats = table.clone(car.Seats)
		table.insert(seats, car.Driver)
		for _, seat in seats do
			if playerOf(seat.Occupant) == player then
				unseat(seat)
			end
		end
	end
end

local function applyValues(car: Active, vehicle: Types.VehicleData)
	local values = VehicleMath.Effective(vehicle.Id, vehicle.Upgrades)
	car.MaxSpeed = values.Speed
	car.Model:SetAttribute("Speed", values.Speed)
	car.Model:SetAttribute("Acceleration", values.Acceleration)
	car.Model:SetAttribute("Handling", values.Handling)
end

function VehicleService.Spawn(player: Player, uid: string): (boolean, any)
	local vehicle = owned(player, uid)
	if not vehicle then
		return false, "Dieses Fahrzeug gehört dir nicht."
	end
	local root, humanoid = rootOf(player)
	if not root or not humanoid then
		return false, "Das geht gerade nicht."
	end
	if root.Position.Y > INTERIOR_Y then
		return false, "Drinnen kannst du nicht fahren. Geh erst nach draußen!"
	end
	local remaining = COOLDOWN - (os.clock() - (lastSpawn[player] or -math.huge))
	if remaining > 0 then
		return false, `Noch {math.ceil(remaining)} Sekunden, dann ist es bereit.`
	end
	local current = active[player]
	if humanoid.SeatPart and not (current and current.Driver.Occupant == humanoid) then
		return false, "Steh zuerst auf."
	end

	local def = Vehicles[vehicle.Id]
	local model = VehicleModelBuilder.Build(vehicle.Id, VehicleMath.PaintColor(vehicle.Color))
	local chassis = model.PrimaryPart :: BasePart
	local ride = (model:GetAttribute("RideHeight") :: number) + (def.Hover or 0)
	local cf = findSpot(root, chassis.Size, ride)
	if not cf then
		model:Destroy()
		return false, "Hier ist zu wenig Platz. Geh ein Stück ins Freie."
	end
	VehicleService.Despawn(player)
	lastSpawn[player] = os.clock()

	VehicleModelBuilder.MakePhysical(model, cf)
	model.Name = "Vehicle_" .. player.UserId
	model:SetAttribute("OwnerId", player.UserId)
	model:SetAttribute("Uid", uid)
	model:SetAttribute("Ride", ride)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	chassis.CollisionGroup = VEHICLE_GROUP
	-- InteractionService turns the tag into a prompt; the attributes have to exist before the tag.
	chassis:SetAttribute("InteractType", "Vehicle")
	chassis:SetAttribute("InteractId", uid)
	chassis:SetAttribute("PromptText", "Einsteigen")
	chassis:SetAttribute("ObjectText", def.Name)
	chassis:SetAttribute("Range", 9)
	chassis:AddTag("Interact")
	local horn = Instance.new("Sound")
	horn.Name = "Horn"
	horn.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	horn.PlaybackSpeed = if def.Type == "Car" then 0.55 else 1.3
	horn.Volume = 0.6
	horn.RollOffMaxDistance = 120
	horn.Parent = chassis

	local driver: any, seats: { any } = nil, {}
	for _, child in model:GetChildren() do
		if child:IsA("VehicleSeat") then
			driver = child
		elseif child:IsA("Seat") then
			table.insert(seats, child)
		end
	end
	local car: Active = {
		Owner = player, Uid = uid, Id = vehicle.Id, Model = model, Chassis = chassis, Driver = driver, Seats = seats,
		Ride = ride, MaxSpeed = 0, Driving = false, Last = cf.Position, Good = cf, Budget = 0, AirTime = 0,
		Strikes = 0, Distance = 0, IdleSince = os.clock(), HeldUntil = 0,
	}
	applyValues(car, vehicle)
	model.Parent = workspace:FindFirstChild("Vehicles")
	active[player] = car
	for _, seat in { driver, table.unpack(seats) } do
		local before: Humanoid? = nil
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local previous = before
			before = seat.Occupant
			if active[player] == car then
				onOccupant(car, seat, previous)
			end
		end)
	end
	player:SetAttribute("SpawnedVehicle", uid)
	Bus.Fire("VehicleSpawned", player, { Id = vehicle.Id })
	sit(car, driver, humanoid)
	return true
end

-- Workshop ----------------------------------------------------------------------------------------

function VehicleService.Upgrade(player: Player, uid: string, stat: string, level: number): (boolean, any)
	local vehicle = owned(player, uid)
	if not vehicle then
		return false, "Dieses Fahrzeug gehört dir nicht."
	end
	local current = VehicleMath.Level(vehicle.Upgrades, stat)
	if current >= VehicleMath.MAX_LEVEL then
		return false, "Mehr geht nicht: Das ist schon die höchste Stufe."
	elseif level ~= current + 1 then
		return false, "Diese Stufe ist gerade nicht dran."
	end
	local price = VehicleMath.UpgradePrice(vehicle.Id, level)
	if not price or not EconomyService.TrySpend(player, "Cash", price, "vehicle_upgrade") then
		return false, "Dafür hast du nicht genug Geld."
	end
	vehicle.Upgrades[stat] = level
	DataService.MarkDirty(player, "Vehicles", uid)
	local car = active[player]
	if car and car.Uid == uid then
		applyValues(car, vehicle)
	end
	return true, level
end

function VehicleService.Paint(player: Player, uid: string, paintId: string): (boolean, any)
	local vehicle = owned(player, uid)
	if not vehicle then
		return false, "Dieses Fahrzeug gehört dir nicht."
	end
	local paint = VehicleUpgrades.Paints[paintId]
	if paintId ~= VehicleMath.FACTORY and not paint then
		return false, "Diese Farbe gibt es nicht."
	end
	if (vehicle.Color or VehicleMath.FACTORY) == paintId then
		return false, "Diese Farbe hat es schon."
	end
	if paint and not EconomyService.TrySpend(player, paint.Currency, paint.Price, "vehicle_paint") then
		return false, if paint.Currency == "Gems" then "Dafür hast du nicht genug Edelsteine." else "Dafür hast du nicht genug Geld."
	end
	vehicle.Color = if paint then paintId else nil
	DataService.MarkDirty(player, "Vehicles", uid)
	local car = active[player]
	if car and car.Uid == uid then
		VehicleModelBuilder.Paint(car.Model, VehicleMath.PaintColor(vehicle.Color) or Vehicles[vehicle.Id].Color)
	end
	return true, paintId
end

-- Plausibility ------------------------------------------------------------------------------------

-- Puts the vehicle back to the last good place. Holding it anchored for a moment makes the server state win.
local function putBack(car: Active, strike: boolean)
	if strike then
		car.Strikes += 1
		if car.Strikes >= MAX_STRIKES then
			local owner = car.Owner
			VehicleService.Despawn(owner)
			lastSpawn[owner] = os.clock() + 10 -- longer break
			NotifyService.Send(owner, "Dein Fahrzeug wurde zurück in die Garage gebracht.", "info")
			return
		end
	end
	car.Chassis.Anchored = true
	car.Chassis.CFrame = car.Good
	car.Last = car.Good.Position
	car.Budget = car.MaxSpeed
	car.AirTime = 0
	car.HeldUntil = os.clock() + 0.5
	task.delay(0.55, function()
		if active[car.Owner] == car and car.Driving and os.clock() >= car.HeldUntil then
			release(car)
		end
	end)
end

function VehicleService._check(car: Active, dt: number, params: RaycastParams)
	local position = car.Chassis.Position
	if position ~= position then -- NaN
		putBack(car, true)
		return
	end
	if position.Y > INTERIOR_Y - 100 then
		-- A door or another system moved the driver into an interior together with the vehicle.
		VehicleService.Despawn(car.Owner)
		return
	end
	if os.clock() < car.HeldUntil then
		return
	end
	local step = (position - car.Last) * Vector3.new(1, 0, 1)
	local distance = step.Magnitude
	local allowed = car.MaxSpeed * SPEED_TOLERANCE + SPEED_EXTRA
	car.Budget = math.min(car.Budget + allowed * dt, allowed * BUDGET_SECONDS)
	if distance > car.Budget then
		putBack(car, true)
		return
	end
	car.Budget -= distance
	car.Last = position
	car.Strikes = math.max(0, car.Strikes - dt / 60)
	-- Creeping and jitter do not count, faster than possible does not either.
	if distance > 0.5 then
		car.Distance += math.min(distance, car.MaxSpeed * 1.1 * dt * 2)
		if car.Distance >= 100 then
			flushDistance(car)
		end
	end
	if workspace:Raycast(position + Vector3.new(0, 1, 0), Vector3.new(0, -AIR_HEIGHT, 0), params) then
		car.AirTime = 0
		car.Good = CFrame.new(position) * CFrame.Angles(0, select(2, car.Chassis.CFrame:ToOrientation()), 0)
	else
		car.AirTime += dt
		if car.AirTime > MAX_AIR_TIME or position.Y < -80 then
			putBack(car, position.Y >= -80) -- falling off the map is no cheating
		end
	end
end

local function watch(dt: number)
	local params: RaycastParams? = nil
	for player, car in table.clone(active) do
		local data = DataService.Get(player)
		if not car.Model.Parent or not data or not data.Vehicles[car.Uid] then
			VehicleService.Despawn(player)
		elseif car.Driving then
			local shared = params or groundParams()
			params = shared
			VehicleService._check(car, dt, shared)
		else
			local busy = false
			for _, seat in car.Seats do
				busy = busy or seat.Occupant ~= nil
			end
			local root = rootOf(player)
			local near = root ~= nil and (root.Position - car.Chassis.Position).Magnitude < ABANDON_DISTANCE
			if busy or near then
				car.IdleSince = os.clock()
			elseif os.clock() - car.IdleSince > ABANDON_SECONDS then
				VehicleService.Despawn(player)
			end
		end
	end
end

-- Setup -------------------------------------------------------------------------------------------

local function onCharacter(player: Player, character: Model)
	local function assign(d: Instance)
		if d:IsA("BasePart") then
			d.CollisionGroup = CHARACTER_GROUP
		end
	end
	character.DescendantAdded:Connect(assign)
	for _, d in character:GetDescendants() do
		assign(d)
	end
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		humanoid.Died:Once(function()
			VehicleService.Despawn(player)
		end)
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		VehicleService.Despawn(player) -- respawned without dying (reset, LoadCharacter)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

function VehicleService.Init()
	if not workspace:FindFirstChild("Vehicles") then
		local folder = Instance.new("Folder")
		folder.Name = "Vehicles"
		folder.Parent = workspace
	end
	-- Vehicles pass through players and each other: nobody can be rammed, flung or blocked in.
	PhysicsService:RegisterCollisionGroup(VEHICLE_GROUP)
	PhysicsService:RegisterCollisionGroup(CHARACTER_GROUP)
	PhysicsService:CollisionGroupSetCollidable(VEHICLE_GROUP, VEHICLE_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(VEHICLE_GROUP, CHARACTER_GROUP, false)

	InteractionService.Register("Vehicle", board)
	DataService.AddReleaseHook(function(player)
		VehicleService.Despawn(player) -- books the remaining distance before the final save
	end)

	Net.OnFunction("Vehicle_Spawn", VehicleService.Spawn)
	Net.OnFunction("Vehicle_Despawn", function(player)
		if VehicleService.Despawn(player) then
			return true
		end
		return false, "Es ist kein Fahrzeug unterwegs."
	end)
	Net.OnFunction("Vehicle_Upgrade", VehicleService.Upgrade)
	Net.OnFunction("Vehicle_Paint", VehicleService.Paint)
	Net.OnFunction("Vehicle_Favorite", function(player, uid)
		local data = DataService.Get(player)
		if not data or not owned(player, uid) then
			return false, "Dieses Fahrzeug gehört dir nicht."
		end
		data.Settings.FavoriteVehicle = uid
		DataService.MarkDirty(player, "Settings", "FavoriteVehicle")
		return true
	end)
	Net.OnFunction("Vehicle_Access", function(player, access)
		local data = DataService.Get(player)
		if not data then
			return false, "Deine Daten werden noch geladen."
		end
		data.Settings.VehicleAccess = access
		DataService.MarkDirty(player, "Settings", "VehicleAccess")
		return true
	end)
	Net.OnEvent("Vehicle_Horn", function(player)
		local car = active[player]
		local horn = car and car.Driving and car.Chassis:FindFirstChild("Horn") :: Sound?
		if horn then
			horn:Play()
		end
	end)
end

function VehicleService.Start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		VehicleService.Despawn(player)
		lastSpawn[player] = nil
	end)
	task.spawn(function()
		while true do
			local dt = task.wait(TICK)
			watch(math.min(dt, 2))
		end
	end)
end

return VehicleService
