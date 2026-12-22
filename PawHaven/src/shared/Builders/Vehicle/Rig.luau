--!strict
--[[
	Turns an anchored display model into one physical assembly.

	Everything hangs on the Chassis part: fixed parts by Weld, moving groups by Motor6D (Transform is animated on
	the clients, which is free of physics and network cost). All parts except the chassis are massless and do not
	collide, so mass and shape are those of one simple box no matter how detailed the model is.
	The model stays anchored through the chassis; unanchoring only that part sets the vehicle free.
]]
local Rig = {}

local function weld(className: "Weld" | "Motor6D", a: BasePart, b: BasePart): any
	local joint: any = Instance.new(className)
	joint.Part0 = a
	joint.Part1 = b
	joint.C0 = a.CFrame:ToObjectSpace(b.CFrame) -- C1 stays identity, so Transform turns about b's own axes
	joint.Name = if className == "Motor6D" then "Joint_" .. (b:GetAttribute("Joint") :: string) else "Weld"
	joint.Parent = b
	return joint
end

function Rig.Assemble(model: Model)
	local chassis = model.PrimaryPart :: BasePart
	local roots: { [string]: BasePart } = {}
	local parts: { BasePart } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= chassis then
			table.insert(parts, child)
			if child:GetAttribute("JointRoot") then
				roots[child:GetAttribute("Joint") :: string] = child
			end
		end
	end
	for _, part in parts do
		local group = part:GetAttribute("Joint") :: string?
		if part:GetAttribute("JointRoot") then
			weld("Motor6D", chassis, part)
		else
			weld("Weld", (group and roots[group]) or chassis, part)
		end
	end
	chassis.Anchored = true
	for _, part in parts do
		part.Anchored = false
	end
end

return Rig
