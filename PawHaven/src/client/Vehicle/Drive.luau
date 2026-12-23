--!strict
--[[
	Drives one vehicle on the client that owns it physically: samples the ground with four rays, asks Dynamics for the
	acceleration and applies it through one VectorForce and one AlignOrientation (both created here, never replicated).
]]
local Players = game:GetService("Players")
local Dynamics = require(script.Parent.Dynamics)

export type Drive = {
	Model: Model,
	Chassis: BasePart,
	State: Dynamics.State,
	Speed: number, -- signed forward speed of the last step
	Step: (self: Drive, input: Dynamics.Input, dt: number) -> (),
	Recover: (self: Drive) -> (),
	Destroy: (self: Drive) -> (),
}

local MAX_STEP = 1.7 -- higher edges are walls, not ground
local MAX_DROP = 3
local RAY_START = 3.5 -- above the chassis centre: high enough for a 45 degree ramp ahead, below bridges
local WATER_SINK = 0.9 -- wheels dip into the water
local LEAN = { Ride = 0.0035, Scooter = 0.003, Stand = 0.003 } :: { [string]: number }

local Drive = {}
Drive.__index = Drive

function Drive.new(model: Model): Drive
	local chassis = model.PrimaryPart :: BasePart
	local attachment = Instance.new("Attachment")
	attachment.Name = "DriveAttachment"
	attachment.Parent = chassis

	local force = Instance.new("VectorForce")
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true -- riders move the centre of mass; the force must not tip the vehicle over
	force.Force = Vector3.zero
	force.Parent = chassis

	-- Responsiveness 35: follows a turn of 2.5 rad/s about 4 degrees behind.
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.RigidityEnabled = false
	align.Responsiveness = 35
	align.MaxAngularVelocity = 20
	align.CFrame = chassis.CFrame.Rotation
	align.Parent = chassis

	local yaw = Dynamics.YawOf(chassis.CFrame.LookVector)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = false
	local self = setmetatable({
		Model = model,
		Chassis = chassis,
		Speed = 0,
		State = {
			Position = chassis.Position, Velocity = Vector3.zero, Yaw = yaw, Heading = yaw, Up = Vector3.yAxis, Steer = 0,
		},
		_attachment = attachment,
		_force = force,
		_align = align,
		_params = params,
		_filterAge = math.huge,
		_tipped = 0,
		_ride = (model:GetAttribute("Ride") :: number?) or 2.5,
		_hover = ((model:GetAttribute("Ride") :: number?) or 0) - ((model:GetAttribute("RideHeight") :: number?) or 0),
		_lean = LEAN[(model:GetAttribute("Pose") :: string?) or ""],
	}, Drive)
	if not self._lean then
		self._lean = if self._hover > 0.1 then 0.0025 else -0.0006 -- hovering things bank, cars roll outwards a bit
	end
	return self :: any
end

local function refreshFilter(self: any)
	self._filterAge = 0
	local ignore: { Instance } = { workspace:FindFirstChild("Vehicles") or self.Model }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	self._params.FilterDescendantsInstances = ignore
end

-- Fits a plane through the ground below the four corners.
local corner = { nil, nil, nil, nil } :: { number? } -- FL, FR, BL, BR; reused every frame
function Drive._ground(self: any): Dynamics.Ground?
	local chassis = self.Chassis :: BasePart
	local position, size = chassis.Position, chassis.Size
	local look = Dynamics.LookOf(self.State.Yaw)
	local right = look:Cross(Vector3.yAxis)
	local halfX = math.max(size.X / 2 * 0.9, 1)
	-- look ahead in driving direction so that the nose is up before it reaches a kerb
	local ahead = math.clamp(self.Speed * 0.07, -4, 4)
	local zFront = size.Z / 2 * 0.9 + math.max(ahead, 0)
	local zBack = -size.Z / 2 * 0.9 + math.min(ahead, 0)
	local base = position.Y - self._ride
	local highest = base + MAX_STEP + self._hover
	local water, count, sum = false, 0, 0
	local top = Vector3.new(0, RAY_START, 0)
	local down = Vector3.new(0, -(RAY_START + self._ride + MAX_DROP), 0)
	local fallback: number? = nil
	for i = 1, 4 do
		local z = if i <= 2 then zFront else zBack
		local x = if i % 2 == 1 then -halfX else halfX
		local hit = workspace:Raycast(position + look * z + right * x + top, down, self._params)
		corner[i] = nil
		if hit and hit.Normal.Y > 0.45 then
			local y = hit.Position.Y
			if hit.Material == Enum.Material.Water then
				water = true
				if self._hover < 0.1 then
					y -= WATER_SINK
				end
			end
			-- a ramp may be higher at the far end of the look-ahead than a kerb
			local n = hit.Normal.Y
			local rise = math.sqrt(math.max(0, 1 - n * n)) / n * math.abs(z) * 1.2
			if y <= highest + rise then
				corner[i] = y
				count += 1
				sum += y
			else
				fallback = math.min(fallback or y, y)
			end
		end
	end
	if count == 0 then
		-- pressed into the ground by a hard landing: everything looks like a wall
		return if fallback then { Height = fallback, Normal = Vector3.yAxis, Water = water } else nil
	end
	local mean = sum / count
	-- a corner without ground (cliff edge) takes the value of its neighbours, so the nose does not dive
	local fl = corner[1] or corner[2] or mean
	local fr = corner[2] or corner[1] or mean
	local bl = corner[3] or corner[4] or mean
	local br = corner[4] or corner[3] or mean
	local slopeZ = ((fl + fr) - (bl + br)) / 2 / (zFront - zBack)
	local slopeX = ((fr + br) - (fl + bl)) / 2 / (halfX * 2)
	local normal = (Vector3.yAxis - look * slopeZ - right * slopeX).Unit
	return { Height = (bl + br) / 2 - slopeZ * zBack, Normal = normal, Water = water }
end

function Drive.Step(self: any, input: Dynamics.Input, dt: number)
	local chassis = self.Chassis :: BasePart
	local state = self.State :: Dynamics.State
	local cf = chassis.CFrame
	state.Position = cf.Position
	state.Velocity = chassis.AssemblyLinearVelocity
	state.Yaw = Dynamics.YawOf(cf.LookVector)
	if chassis.Anchored or dt <= 0 then -- not released by the server yet, or held after a correction
		state.Heading = state.Yaw
		state.Up = cf.UpVector
		self.Speed = 0
		self._force.Force = Vector3.zero
		self._align.CFrame = cf.Rotation
		return
	end
	self._filterAge += dt
	if self._filterAge > 1 then
		refreshFilter(self)
	end

	local model = self.Model :: Model
	local values = {
		Speed = (model:GetAttribute("Speed") :: number?) or 30,
		Acceleration = (model:GetAttribute("Acceleration") :: number?) or 20,
		Handling = (model:GetAttribute("Handling") :: number?) or 5,
	}
	local ground = Drive._ground(self)
	local acceleration = Dynamics.Step(state, ground, input, values, self._ride, self._lean, workspace.Gravity, dt)
	self.Speed = state.Velocity:Dot(cf.LookVector)

	-- F = m*a with the whole assembly (chassis 24..90 plus riders). Torque: the biggest vehicle (mass 90, 16 studs)
	-- has an inertia of about 90/12*(16^2+7^2) = 2300; 2500*mass still turns it with ~100 rad/s^2.
	local mass = chassis.AssemblyMass
	self._force.Force = acceleration * mass
	self._align.MaxTorque = mass * 2500
	local look = Dynamics.LookOf(state.Heading)
	look -= state.Up * look:Dot(state.Up)
	self._align.CFrame = CFrame.lookAt(Vector3.zero, look, state.Up)

	self._tipped = if cf.UpVector.Y < 0.3 then self._tipped + dt else 0
	if self._tipped > 1.5 then
		Drive.Recover(self)
	end
end

-- Upright again at the same place. The driver owns the physics, so this replicates like any other movement.
function Drive.Recover(self: any)
	local chassis = self.Chassis :: BasePart
	self._tipped = 0
	if chassis.Anchored then
		return
	end
	chassis.CFrame = CFrame.new(chassis.Position + Vector3.new(0, 2, 0)) * CFrame.Angles(0, self.State.Yaw, 0)
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	self.State.Up = Vector3.yAxis
end

function Drive.Destroy(self: any)
	self._force:Destroy()
	self._align:Destroy()
	self._attachment:Destroy()
end

return Drive
