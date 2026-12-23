--!strict
--[[
	Arcade driving model as pure functions: (state, ground, input) -> wanted acceleration. No instances, so it is
	covered by tests/vehicles.spec.luau with a small integrator.

	The vehicle is one box that floats on a virtual spring ("raycast suspension"); wheels are decoration.
	Units: studs, seconds. The caller multiplies the result with the assembly mass, so the numbers below do not
	depend on the weight of the vehicle or its passengers.

	Suspension  a = g + K*e - C*(vy - vy_ground)     e = wanted height - height
	  K = 120 -> natural frequency sqrt(K) = 11 rad/s (1.7 Hz), C = 22 = 2*sqrt(K) -> critically damped, no bouncing.
	  Forces are held for one frame: stable while C*dt + K*dt^2 < 2, i.e. down to 15 fps; C is limited to 1/dt below.
	  vy_ground is the vertical speed the slope demands, so climbing causes no height error.
	  The spring only pushes (a >= 0). Over a crest gravity (196) pulls the vehicle down and it may take off.
	Lateral grip  a = -v_side * rate, limited by GRIP. A curve needs v*yawRate: at 60 studs/s and 1.5 rad/s that is
	  90 studs/s^2, close to the limit of 105..150 (by handling): fast cars slide a little, the hand brake slides a lot.
]]
export type Input = { Throttle: number, Steer: number, Drift: boolean } -- Steer: +1 = right
export type Values = { Speed: number, Acceleration: number, Handling: number }
export type Ground = { Height: number, Normal: Vector3, Water: boolean } -- Height: ground Y below the centre
export type State = {
	Position: Vector3,
	Velocity: Vector3,
	Yaw: number, -- actual yaw of the body
	Heading: number, -- wanted yaw
	Up: Vector3, -- smoothed body up vector
	Steer: number, -- smoothed input
}

local Dynamics = {}

local K, C = 120, 22
local MAX_LIFT = 900 -- studs/s^2 (4.6 g): soft landing, no catapult on steep ramps
local REACH = 0.6 -- the spring lets go of the ground this far above the ride height
local COAST = 14
local REVERSE = 0.35
local WATER_SPEED = 0.45
local MAX_HEADING_LEAD = math.rad(20)

function Dynamics.YawOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

function Dynamics.LookOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- Yaw rate in rad/s. Zero at standstill (a car cannot turn on the spot), lower at high speed.
-- Handling 5: 2.4 rad/s at most; at 50 studs/s 1.5 rad/s = radius 32 studs, at 20 studs/s 1.95 = radius 10.
function Dynamics.YawRate(speed: number, handling: number): number
	local v = math.abs(speed)
	local rate = (1.6 + 0.16 * handling) * math.min(1, v / 10) / (1 + v / 90)
	return if speed < 0 then -rate else rate
end

local function longitudinal(speed: number, throttle: number, values: Values, dt: number): number
	local top = values.Speed
	local brake = math.max(60, values.Acceleration * 2)
	if throttle > 0.05 then
		if speed < -1 then
			return brake
		elseif speed < top * throttle then
			-- fades out towards the top speed; never overshoots within one frame
			local a = values.Acceleration * (1 - (math.max(speed, 0) / top) ^ 3 * 0.85)
			return math.min(a, (top * throttle - speed) / dt)
		end
		return math.max(-COAST * 2, (top * throttle - speed) / dt)
	elseif throttle < -0.05 then
		if speed > 1 then
			return -brake
		end
		local back = -top * REVERSE * -throttle
		return if speed > back then math.max(-values.Acceleration * 0.7, (back - speed) / dt) else math.min(COAST * 2, (back - speed) / dt)
	end
	local drag = COAST + math.abs(speed) * 0.3
	return if speed > 0 then math.max(-drag, -speed / dt) else math.min(drag, -speed / dt)
end

-- Advances Heading, Up and Steer in `state` and returns the acceleration (world space) that has to be applied
-- in addition to gravity. ground = nil: airborne. ride = wanted height of the body centre above the ground.
-- lean: bank angle in radians per (studs/s * rad/s), positive leans into the curve (bikes), negative outwards (cars).
function Dynamics.Step(state: State, ground: Ground?, input: Input, values: Values, ride: number, lean: number, gravity: number, dt: number): Vector3
	local throttle = math.clamp(input.Throttle, -1, 1)
	state.Steer += (math.clamp(input.Steer, -1, 1) - state.Steer) * (1 - math.exp(-9 * dt))

	local contact = ground
	if contact and state.Position.Y - contact.Height > ride + REACH then
		contact = nil
	end
	local normal = if contact then contact.Normal else Vector3.yAxis
	local top: Values = values
	if contact and contact.Water then
		top = { Speed = values.Speed * WATER_SPEED, Acceleration = values.Acceleration * 0.6, Handling = values.Handling }
	end

	local flat = Dynamics.LookOf(state.Yaw)
	local forward = (flat - normal * flat:Dot(normal)).Unit
	local right = forward:Cross(normal)
	local speed = state.Velocity:Dot(forward)
	local side = state.Velocity:Dot(right)

	-- heading: may lead the real yaw only a little, so a vehicle that is stuck at a wall does not wind up
	local yawRate = Dynamics.YawRate(speed, values.Handling) * state.Steer * (if input.Drift then 1.35 else 1)
	if not contact then
		yawRate *= 0.4
	end
	local lead = wrap(state.Heading - yawRate * dt - state.Yaw)
	state.Heading = state.Yaw + math.clamp(lead, -MAX_HEADING_LEAD, MAX_HEADING_LEAD)

	local bank = math.clamp(yawRate * speed * lean, -0.45, 0.45)
	local wantedUp = (normal + right * math.tan(bank)).Unit
	state.Up = state.Up:Lerp(wantedUp, 1 - math.exp(-(if contact then 12 else 2) * dt)).Unit

	if not contact then
		return forward * (longitudinal(speed, throttle, top, dt) * 0.12)
	end

	local grip = if input.Drift then 45 else 90 + values.Handling * 6
	local rate = math.min(if input.Drift then 2.5 else 10, 0.8 / dt)
	local acceleration = forward * longitudinal(speed, if input.Drift then math.min(throttle, 0.6) else throttle, top, dt)
		+ right * math.clamp(-side * rate, -grip, grip)
	-- Steeper than 45 degrees: the drive fades and the vehicle slides back down.
	if normal.Y < 0.7 then
		local downhill = (Vector3.new(0, -1, 0) + normal * normal.Y).Unit
		acceleration = acceleration * 0.3 + downhill * 90
	end

	local groundVy = -(normal.X * state.Velocity.X + normal.Z * state.Velocity.Z) / normal.Y
	local e = math.clamp(contact.Height + ride - state.Position.Y, -REACH, 3)
	local lift = gravity + K * e - math.min(C, 1 / dt) * (state.Velocity.Y - groundVy)
	return acceleration + Vector3.new(0, math.clamp(lift, 0, MAX_LIFT), 0)
end

return Dynamics
