--!strict
-- Poses for riders that do not sit like in a chair. Overwrites the joint transforms after the Animator ran
-- (call it in PreSimulation). R15 only; other rigs keep the normal sitting animation.
local RiderPose = {}

type Joints = { [string]: any }
local cache: { [Model]: Joints } = setmetatable({}, { __mode = "k" }) :: any

local NAMES = { "Hip", "Knee", "Shoulder", "Elbow" }
local LIMBS = { Hip = "UpperLeg", Knee = "LowerLeg", Shoulder = "UpperArm", Elbow = "LowerArm" } :: { [string]: string }

local function jointsOf(character: Model): Joints
	local joints = cache[character]
	if not joints then
		joints = {}
		local complete = true
		for _, side in { "Left", "Right" } do
			for _, name in NAMES do
				local limb = character:FindFirstChild(side .. LIMBS[name])
				local joint = limb and limb:FindFirstChild(side .. name)
				if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
					joints[side .. name] = joint
				else
					complete = false
				end
			end
		end
		if complete then
			cache[character] = joints
		else
			return {}
		end
	end
	return joints
end

-- Positive X angles swing a hanging limb forward (-Z), negative ones bend it backwards.
local function set(joint: any, x: number, z: number?)
	if joint then
		joint.Transform = CFrame.Angles(math.rad(x), 0, math.rad(z or 0))
	end
end

-- crank: pedal angle in radians
function RiderPose.Apply(character: Model, pose: string, crank: number)
	local j = jointsOf(character)
	if pose == "Ride" then
		local swing = math.sin(crank) * 20
		set(j.LeftHip, 62 + swing)
		set(j.RightHip, 62 - swing)
		set(j.LeftKnee, -72 - swing)
		set(j.RightKnee, -72 + swing)
		for _, side in { "Left", "Right" } do
			set(j[side .. "Shoulder"], 62)
			set(j[side .. "Elbow"], 12)
		end
	elseif pose == "Scooter" then
		set(j.LeftHip, 12)
		set(j.RightHip, -10)
		set(j.LeftKnee, -14)
		set(j.RightKnee, -8)
		for _, side in { "Left", "Right" } do
			set(j[side .. "Shoulder"], 58)
			set(j[side .. "Elbow"], 14)
		end
	elseif pose == "Stand" then
		set(j.LeftHip, 16)
		set(j.RightHip, -14)
		set(j.LeftKnee, -18)
		set(j.RightKnee, -10)
		set(j.LeftShoulder, 8, -32)
		set(j.RightShoulder, 8, 32)
		set(j.LeftElbow, 12)
		set(j.RightElbow, 12)
	end
end

return RiderPose
