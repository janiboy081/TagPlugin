--!strict
--[[
	Small part-building helper for furniture and houses.
	All shapes take (width, height, depth) first and then (x, y, z), where x/z is the centre and y the UNDERSIDE
	of the part, relative to the bottom centre of the model. Front = -Z. Optional rotation in degrees turns the
	part around its own centre.
]]
export type Shape = (
	w: number, h: number, d: number,
	x: number, y: number, z: number,
	color: Color3, material: Enum.Material?,
	rx: number?, ry: number?, rz: number?
) -> Part

export type Builder = {
	Model: Model,
	Box: Shape,
	Wedge: Shape, -- slope faces the front (-Z), the high side is at +Z
	Ball: Shape, -- ellipsoid
	-- (diameter, height, x, y, z, ...) standing cylinder
	Cyl: (dia: number, h: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?, rx: number?, ry: number?, rz: number?) -> Part,
	-- (diameter, depth, x, y, z, ...) coin whose flat side faces the front
	Disc: (dia: number, depth: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?) -> Part,
	-- (diameter, length, x, y, z, ...) lying cylinder along X
	Roll: (dia: number, length: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?) -> Part,
	Light: (part: BasePart, range: number, brightness: number, color: Color3) -> PointLight,
}

local M = Enum.Material

local Kit = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

Kit.C = {
	Wood = rgb(196, 140, 90),
	DarkWood = rgb(128, 86, 58),
	LightWood = rgb(232, 204, 164),
	White = rgb(250, 250, 252),
	Cream = rgb(255, 244, 222),
	Black = rgb(44, 40, 52),
	Metal = rgb(188, 194, 204),
	Gold = rgb(250, 200, 90),
	Glass = rgb(186, 226, 250),
	Water = rgb(90, 180, 245),
	Leaf = rgb(92, 178, 98),
	DarkLeaf = rgb(58, 140, 82),
	Soil = rgb(104, 74, 56),
	Clay = rgb(214, 128, 92),
	Red = rgb(238, 92, 92),
	Orange = rgb(255, 150, 80),
	Yellow = rgb(255, 208, 84),
	Green = rgb(112, 204, 124),
	Blue = rgb(92, 158, 244),
	Purple = rgb(164, 116, 240),
	Pink = rgb(255, 150, 186),
	Stone = rgb(170, 170, 182),
	Warm = rgb(255, 214, 150),
}

function Kit.Darker(color: Color3, amount: number?): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount or 0.25)
end

function Kit.Lighter(color: Color3, amount: number?): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount or 0.35)
end

-- base = bottom centre of the model in world space
function Kit.new(name: string, base: CFrame): Builder
	local model = Instance.new("Model")
	model.Name = name

	local function place(part: Part, h: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?, rotation: CFrame): Part
		part.Anchored = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Color = color
		part.Material = material or M.SmoothPlastic
		part.CFrame = base * CFrame.new(x, y + h / 2, z) * rotation
		-- tiny pieces neither block players nor cost shadow time
		local small = part.Size.X * part.Size.Y * part.Size.Z < 0.6
		part.CanCollide = not small
		part.CastShadow = not small
		part.CanTouch = false
		part.Parent = model
		return part
	end
	local function turn(rx: number?, ry: number?, rz: number?): CFrame
		return CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end

	local builder: Builder = {
		Model = model,
		Box = function(w, h, d, x, y, z, color, material, rx, ry, rz)
			local part = Instance.new("Part")
			part.Size = Vector3.new(w, h, d)
			return place(part, h, x, y, z, color, material, turn(rx, ry, rz))
		end,
		Wedge = function(w, h, d, x, y, z, color, material, rx, ry, rz)
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Wedge
			part.Size = Vector3.new(w, h, d)
			return place(part, h, x, y, z, color, material, turn(rx, ry, rz))
		end,
		Ball = function(w, h, d, x, y, z, color, material, rx, ry, rz)
			local part = Instance.new("Part")
			part.Size = Vector3.new(w, h, d)
			if w == h and h == d then
				part.Shape = Enum.PartType.Ball
			else
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = part
			end
			return place(part, h, x, y, z, color, material, turn(rx, ry, rz))
		end,
		Cyl = function(dia, h, x, y, z, color, material, rx, ry, rz)
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(h, dia, dia)
			return place(part, h, x, y, z, color, material, turn(rx, ry, rz) * CFrame.Angles(0, 0, math.rad(90)))
		end,
		Disc = function(dia, depth, x, y, z, color, material)
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(depth, dia, dia)
			return place(part, dia, x, y, z, color, material, CFrame.Angles(0, math.rad(90), 0))
		end,
		Roll = function(dia, length, x, y, z, color, material)
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(length, dia, dia)
			return place(part, dia, x, y, z, color, material, CFrame.identity)
		end,
		Light = function(part, range, brightness, color)
			local light = Instance.new("PointLight")
			light.Range = range
			light.Brightness = brightness
			light.Color = color
			light.Shadows = false
			light.Parent = part
			return light
		end,
	}
	return builder
end

return Kit
