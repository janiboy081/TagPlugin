--!strict
--[[
	Kit - collects part specs and joints of one creature before any Instance is created.
	All coordinates are in creature space: origin on the ground below the body, facing -Z, +X = right side.
	Every part belongs to a group (= joint name). Joints form a tree below "Root".
]]
export type PartSpec = {
	Name: string,
	Group: string,
	Shape: string, -- "Sphere" (ellipsoid) | "Block" | "Cylinder" (axis X) | "Wedge"
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	Glow: boolean?, -- becomes neon for Neon/Mega pets
}
export type Joint = { Name: string, Parent: string, Pivot: Vector3 }

export type Options = {
	Name: string?,
	Rot: Vector3?, -- degrees, applied as CFrame.Angles(x, y, z)
	Shape: string?,
	Glow: boolean?,
	Material: Enum.Material?,
	Transparency: number?,
}

export type Kit = {
	Parts: { PartSpec },
	Joints: { Joint },
	Joint: (self: Kit, name: string, parent: string, pivot: Vector3) -> (),
	Add: (self: Kit, group: string, size: Vector3, position: Vector3, color: Color3, options: Options?) -> (),
	Pair: (self: Kit, group: string, size: Vector3, position: Vector3, color: Color3, options: Options?) -> (),
}

local Kit = {}
Kit.__index = Kit

function Kit.new(): Kit
	return (setmetatable({ Parts = {}, Joints = {} }, Kit) :: any) :: Kit
end

function Kit:Joint(name: string, parent: string, pivot: Vector3)
	table.insert(self.Joints, { Name = name, Parent = parent, Pivot = pivot })
end

function Kit:Add(group: string, size: Vector3, position: Vector3, color: Color3, options: Options?)
	local o: Options = options or {}
	local rot = o.Rot or Vector3.zero
	table.insert(self.Parts, {
		Name = o.Name or group,
		Group = group,
		Shape = o.Shape or "Sphere",
		Size = size,
		CFrame = CFrame.new(position) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z)),
		Color = color,
		Material = o.Material,
		Transparency = o.Transparency,
		Glow = o.Glow,
	})
end

-- Adds the part on both sides. `position`/`Rot` describe the right side (+X); a group name ending in "*"
-- becomes "...R" / "...L".
function Kit:Pair(group: string, size: Vector3, position: Vector3, color: Color3, options: Options?)
	local o: Options = table.clone(options or {} :: any)
	local rot = o.Rot or Vector3.zero
	local base = string.gsub(group, "%*$", "")
	local split = base ~= group
	self:Add(if split then base .. "R" else group, size, position, color, o)
	o.Rot = Vector3.new(rot.X, -rot.Y, -rot.Z)
	self:Add(if split then base .. "L" else group, size, Vector3.new(-position.X, position.Y, position.Z), color, o)
end

return Kit
