--!strict
--[[
	Reads the joint attributes written by PetModelBuilder and turns a pose (group name -> local CFrame) into part CFrames.
	Models without joints (eggs) get a single "Root" group. The root pivot is on the ground below the body.
]]
type Group = { Name: string, Parent: number, Offset: Vector3 }

export type Rig = {
	Model: Model,
	Body: BasePart,
	Groups: { Group }, -- parents always come before their children; 1 = Root
	Has: { [string]: boolean },
	Parts: { BasePart },
	PartGroup: { number },
	PartOffset: { CFrame },
	PartSize: { Vector3 },
	Eyes: { number }, -- part indices
	World: { CFrame },
	GroundOffset: number,
	Height: number,
	EyesClosed: boolean,
	Scale: number, -- scale the part sizes currently have
}

local Rig = {}

function Rig.Read(model: Model): Rig
	local body = assert(model.PrimaryPart, "pet model without PrimaryPart")
	local origin = body.Position
	local ground: number = (model:GetAttribute("GroundOffset") :: any) or body.Size.Y / 2
	local pivots: { [string]: Vector3 } = { Root = Vector3.new(0, -ground, 0) }
	local parents: { [string]: string } = {}
	for name, value in model:GetAttributes() do
		local kind, group = string.sub(name, 1, 2), string.sub(name, 3)
		if kind == "J_" then
			pivots[group] = value :: any
		elseif kind == "P_" then
			parents[group] = value :: any
		end
	end

	local groups: { Group } = { { Name = "Root", Parent = 0, Offset = Vector3.zero } }
	local index: { [string]: number } = { Root = 1 }
	local function addGroup(name: string): number
		local known = index[name]
		if known then
			return known
		end
		local parentName = parents[name] or "Root"
		local parent = addGroup(parentName)
		table.insert(groups, { Name = name, Parent = parent, Offset = pivots[name] - pivots[parentName] })
		index[name] = #groups
		return #groups
	end
	local has: { [string]: boolean } = {}
	for name in pivots do
		addGroup(name)
		has[name] = true
	end

	local rig: Rig = {
		Model = model, Body = body, Groups = groups, Has = has, Parts = {}, PartGroup = {}, PartOffset = {}, PartSize = {}, Eyes = {},
		World = table.create(#groups, CFrame.identity), GroundOffset = ground,
		Height = (model:GetAttribute("Height") :: any) or model:GetExtentsSize().Y, EyesClosed = false, Scale = 1,
	}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local group: string = (part:GetAttribute("Group") :: any) or "Root"
			if not index[group] then
				group = if index.Body then "Body" else "Root"
			end
			table.insert(rig.Parts, part)
			local i = #rig.Parts
			rig.PartGroup[i] = index[group]
			rig.PartOffset[i] = CFrame.new(part.Position - origin - pivots[group]) * part.CFrame.Rotation
			rig.PartSize[i] = part.Size
			if group == "Eyes" then
				table.insert(rig.Eyes, i)
			end
		end
	end
	return rig
end

-- Appends all part CFrames to the shared bulk move arrays, returns the new count.
function Rig.Solve(rig: Rig, root: CFrame, pose: { [string]: CFrame }, scale: number, parts: { BasePart }, cframes: { CFrame }, count: number): number
	local world = rig.World
	for i, group in rig.Groups do
		local base = if i == 1 then root else world[group.Parent] * CFrame.new(group.Offset * scale)
		local own = pose[group.Name]
		world[i] = if own then base * own else base
	end
	for i, part in rig.Parts do
		count += 1
		parts[count] = part
		local offset = rig.PartOffset[i]
		if scale ~= 1 then
			offset = CFrame.new(offset.Position * scale) * offset.Rotation
		end
		cframes[count] = world[rig.PartGroup[i]] * offset
	end
	return count
end

-- Where the mouth is after the last Solve. Creatures without a mouth joint: front of the body.
function Rig.Mouth(rig: Rig): Vector3
	for i, group in rig.Groups do
		if group.Name == "Mouth" then
			return rig.World[i].Position
		end
	end
	local body = rig.World[1] * CFrame.new(0, rig.GroundOffset, -rig.Body.Size.Z / 2)
	return body.Position
end

-- Part sizes only change during a grow animation and when the eyes open or close.
function Rig.SetScale(rig: Rig, scale: number)
	if rig.Scale == scale then
		return
	end
	rig.Scale = scale
	for i, part in rig.Parts do
		part.Size = rig.PartSize[i] * scale
	end
	rig.EyesClosed = false
end

function Rig.SetEyes(rig: Rig, closed: boolean)
	if rig.EyesClosed == closed then
		return
	end
	rig.EyesClosed = closed
	for _, i in rig.Eyes do
		local part, size = rig.Parts[i], rig.PartSize[i] * rig.Scale
		part.Size = if closed then Vector3.new(size.X, size.Y * 0.14, size.Z) else size
		if part.Name == "EyeShine" or part.Name == "EyeIris" then
			part.Transparency = if closed then 1 else 0
		end
	end
end

return Rig
