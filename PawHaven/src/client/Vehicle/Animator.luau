--!strict
--[[
	Animates all vehicles near the camera for every player: spinning wheels, steering, pedals, waving parts, dust and
	rider poses. Works from the replicated velocity, so nothing extra is sent over the network.
]]
local RiderPose = require(script.Parent.RiderPose)

type Joint = { Motor: Motor6D, Type: string, Radius: number, Steers: boolean, Phase: number }
type Entry = {
	Model: Model,
	Chassis: BasePart,
	Driver: any,
	Pose: string,
	Joints: { Joint },
	Travel: number, -- distance rolled
	Steer: number,
	Dust: ParticleEmitter?,
}

local MAX_DISTANCE = 250
local WHEEL_BASE = 7
local MAX_ANGLE = math.rad(32)

local Animator = {}
local entries: { [Model]: Entry } = {}

local function read(model: Model): Entry?
	local chassis = model.PrimaryPart
	local driver = model:FindFirstChild("DriverSeat")
	if not chassis or not driver then
		return nil -- not streamed in completely
	end
	local joints: { Joint } = {}
	for _, part in model:GetChildren() do
		if part:GetAttribute("JointRoot") then
			local motor = part:FindFirstChildOfClass("Motor6D")
			if motor then
				table.insert(joints, {
					Motor = motor,
					Type = (part:GetAttribute("JointType") :: string?) or "",
					Radius = (part:GetAttribute("Radius") :: number?) or 1,
					Steers = part:GetAttribute("Steers") == true,
					Phase = (part:GetAttribute("Phase") :: number?) or 0,
				})
			end
		end
	end
	return {
		Model = model, Chassis = chassis, Driver = driver, Pose = (model:GetAttribute("Pose") :: string?) or "Sit",
		Joints = joints, Travel = 0, Steer = 0, Dust = nil,
	}
end

function Animator.Get(model: Model): Entry?
	local entry = entries[model]
	if not entry then
		entry = read(model) :: any
		if entry then
			entries[model] = entry
		end
	end
	return entry
end

function Animator.Forget(model: Model)
	entries[model] = nil
end

local function dust(entry: Entry, active: boolean)
	local emitter = entry.Dust
	if not emitter then
		if not active then
			return
		end
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(0, -entry.Chassis.Size.Y / 2 - 0.6, entry.Chassis.Size.Z / 2 - 0.5)
		attachment.Parent = entry.Chassis
		local new = Instance.new("ParticleEmitter")
		new.Texture = "rbxasset://textures/particles/smoke_main.dds"
		new.Color = ColorSequence.new(Color3.fromRGB(235, 228, 215))
		new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3.5) })
		new.Lifetime = NumberRange.new(0.5, 0.9)
		new.Speed = NumberRange.new(1, 3)
		new.SpreadAngle = Vector2.new(60, 60)
		new.Rate = 24
		new.Parent = attachment
		entry.Dust = new
		emitter = new
	end
	(emitter :: ParticleEmitter).Enabled = active
end

-- localSteer: input of the local driver (+1 = right); others are estimated from their yaw rate.
function Animator.Step(entry: Entry, dt: number, now: number, cameraPosition: Vector3, localSteer: number?)
	local chassis = entry.Chassis
	local cf = chassis.CFrame
	if (cf.Position - cameraPosition).Magnitude > MAX_DISTANCE then
		return
	end
	local velocity = if chassis.Anchored then Vector3.zero else chassis.AssemblyLinearVelocity
	local speed = velocity:Dot(cf.LookVector)
	entry.Travel += speed * dt

	local wanted = 0 -- positive = left
	if localSteer then
		wanted = -localSteer * MAX_ANGLE
	elseif not chassis.Anchored and math.abs(speed) > 2 then
		wanted = math.clamp(math.atan(chassis.AssemblyAngularVelocity.Y * WHEEL_BASE / speed), -MAX_ANGLE, MAX_ANGLE)
	end
	entry.Steer += (wanted - entry.Steer) * math.min(1, dt * 10)

	for _, joint in entry.Joints do
		local kind = joint.Type
		if kind == "Wheel" then
			-- rolling forward (-Z) is a negative turn about the axle (+X)
			local spin = CFrame.Angles(-entry.Travel / joint.Radius % (2 * math.pi), 0, 0)
			joint.Motor.Transform = if joint.Steers then CFrame.Angles(0, entry.Steer, 0) * spin else spin
		elseif kind == "Steer" then
			joint.Motor.Transform = CFrame.Angles(0, entry.Steer, 0)
		elseif kind == "Column" then
			joint.Motor.Transform = CFrame.Angles(0, 0, entry.Steer * 3)
		elseif kind == "Crank" then
			joint.Motor.Transform = CFrame.Angles(-entry.Travel * 0.4 % (2 * math.pi), 0, 0)
		elseif kind == "Wave" then
			local t = now * 3.2 - joint.Phase
			joint.Motor.Transform = CFrame.new(0, math.sin(t) * 0.14, 0) * CFrame.Angles(math.cos(t) * 0.09, 0, 0)
		end
	end

	local side = velocity:Dot(cf.RightVector)
	dust(entry, math.abs(side) > 11 and math.abs(velocity.Y) < 25)

	if entry.Pose ~= "Sit" then
		local humanoid = entry.Driver.Occupant :: Humanoid?
		local character = humanoid and humanoid.Parent
		if character then
			RiderPose.Apply(character :: Model, entry.Pose, entry.Travel * 0.4)
		end
	end
end

return Animator
