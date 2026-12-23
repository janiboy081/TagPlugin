--!strict
-- The player bends (small pets: squats) down and moves the hand over the pet. Written over the Animator's transforms,
-- so call it in PreSimulation. R15 only; other rigs just stand there.
local StrokePose = {}

local JOINTS = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head", RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm",
	LeftHip = "LeftUpperLeg", RightHip = "RightUpperLeg", LeftKnee = "LeftLowerLeg", RightKnee = "RightLowerLeg",
	LeftAnkle = "LeftFoot", RightAnkle = "RightFoot",
}

local function blend(character: Model, name: string, goal: CFrame, weight: number)
	local part = character:FindFirstChild(JOINTS[name])
	local joint: any = part and part:FindFirstChild(name)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		joint.Transform = joint.Transform:Lerp(goal, weight)
	end
end

local function bend(x: number, z: number?): CFrame
	return CFrame.Angles(math.rad(x), 0, math.rad(z or 0))
end

-- height: of the pet; position: its place on the ground
function StrokePose.Apply(character: Model, weight: number, time: number, height: number, position: Vector3)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") or humanoid.SeatPart or humanoid.MoveDirection.Magnitude > 0.1 then
		return
	end
	local offset = root.CFrame:PointToObjectSpace(position)
	if offset.Z > 0 then
		return -- turned away
	end
	local w = weight * weight * (3 - 2 * weight)
	local leg = math.max(1, humanoid.HipHeight)
	-- the shoulder is about 1.8 legs above the ground, the hand reaches one leg below it
	local drop = math.clamp((1.35 * leg - height * 0.85) / leg, 0, 0.5)
	local knee = math.deg(math.acos(1 - drop))
	blend(character, "Root", CFrame.new(0, -drop * leg, 0), w)
	for _, side in { "Left", "Right" } do
		blend(character, side .. "Hip", bend(knee), w)
		blend(character, side .. "Knee", bend(-2 * knee), w)
		blend(character, side .. "Ankle", bend(knee), w)
	end
	blend(character, "Waist", bend(-20), w)
	blend(character, "Neck", bend(-12), w)
	local sway = math.sin(time * 3.4)
	blend(character, "RightShoulder", bend(66 + math.sin(time * 6.8) * 7, -14 + sway * 13), w)
	blend(character, "RightElbow", bend(16 + math.sin(time * 6.8 + 1) * 8), w)
end

return StrokePose
