--!strict
--[[
	Kit - small drawing API for vehicle models. Coordinates: ground = Y 0, front = -Z, right = +X, studs.

	Every part is a direct child of the model. Attributes used later:
	  Paint (number)    part follows the body colour; value = shade (-1 dark .. 0 pure .. 1 light)
	  Joint (string)    name of the moving group the part belongs to (default: fixed to the chassis)
	  JointRoot (bool)  pivot part of that group
	  JointType         "Wheel" (spins about X), "Steer" (turns about Y), "Column" (turns about Z),
	                    "Crank" (spins about X like the wheels, slower), "Wave" (soft flapping about X)
	  Radius, Steers, Phase   parameters of the group
]]
export type Opts = {
	P: number?, -- paint shade
	C: Color3?, -- fixed colour
	M: Enum.Material?,
	T: number?, -- transparency
	R: Vector3?, -- rotation in degrees (Orientation order)
	J: string?, -- joint group
	Name: string?,
}

local Kit = {}
Kit.__index = Kit

export type Kit = typeof(setmetatable({} :: { Model: Model, Color: Color3, Pose: string }, Kit))

local rgb = Color3.fromRGB
Kit.DARK = rgb(48, 46, 58)
Kit.TIRE = rgb(38, 36, 44)
Kit.METAL = rgb(196, 202, 212)
Kit.GLASS = rgb(176, 226, 245)
Kit.LEATHER = rgb(122, 82, 62)
Kit.CREAM = rgb(250, 240, 222)
Kit.LAMP = rgb(255, 246, 205)
Kit.TAIL = rgb(235, 60, 60)

function Kit.Shade(color: Color3, shade: number): Color3
	return if shade < 0 then color:Lerp(Color3.new(0, 0, 0), -shade) else color:Lerp(Color3.new(1, 1, 1), shade)
end

function Kit.new(id: string, color: Color3): Kit
	local model = Instance.new("Model")
	model.Name = id
	return setmetatable({ Model = model, Color = color, Pose = "Sit" }, Kit)
end

local function finish(self: Kit, part: BasePart, name: string, size: Vector3, cf: CFrame, opts: Opts)
	part.Name = opts.Name or name
	part.Size = size
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = opts.M or Enum.Material.SmoothPlastic
	part.Transparency = opts.T or 0
	part.CastShadow = part.Transparency < 0.3 and size.X * size.Y * size.Z > 1
	if opts.C then
		part.Color = opts.C
	else
		local shade = opts.P or 0
		part.Color = Kit.Shade(self.Color, shade)
		part:SetAttribute("Paint", shade)
	end
	if opts.J then
		part:SetAttribute("Joint", opts.J)
	end
	part.Parent = self.Model
end

local function place(pos: Vector3, rot: Vector3?): CFrame
	local r = rot or Vector3.zero
	return CFrame.new(pos) * CFrame.fromOrientation(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
end

local function shaped(shape: Enum.PartType)
	return function(self: Kit, size: Vector3, pos: Vector3, opts: Opts?): Part
		local part = Instance.new("Part")
		part.Shape = shape
		finish(self, part, "Part", size, place(pos, opts and opts.R), opts or {})
		return part
	end
end

Kit.Box = shaped(Enum.PartType.Block)
Kit.Ball = shaped(Enum.PartType.Ball)
Kit.Wedge = shaped(Enum.PartType.Wedge) -- thin edge towards -Z, tall side towards +Z

-- Cylinder along X by default. axis: "X" | "Y" | "Z"
function Kit.Cyl(self: Kit, length: number, diameter: number, pos: Vector3, axis: string?, opts: Opts?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	local o = opts or ({} :: Opts)
	local rot = o.R or (if axis == "Y" then Vector3.new(0, 0, 90) elseif axis == "Z" then Vector3.new(0, 90, 0) else nil)
	finish(self, part, "Part", Vector3.new(length, diameter, diameter), place(pos, rot), o)
	return part
end

-- Cylinder between two points (frames, spokes, handle bars).
function Kit.Tube(self: Kit, a: Vector3, b: Vector3, diameter: number, opts: Opts?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	local d = b - a
	-- lookAt along the tube, then turn the cylinder axis (X) onto the look direction
	local up = if math.abs(d.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	finish(self, part, "Tube", Vector3.new(d.Magnitude, diameter, diameter), cf, opts or {})
	return part
end

-- Stretched sphere: a Block with a sphere mesh keeps independent axes (Part balls are always round).
function Kit.Egg(self: Kit, size: Vector3, pos: Vector3, opts: Opts?): Part
	local part = Instance.new("Part")
	finish(self, part, "Egg", size, place(pos, opts and opts.R), opts or {})
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Invisible collision box and assembly root; the only part with mass. bottom = ground clearance.
function Kit.Chassis(self: Kit, size: Vector3, bottom: number, mass: number)
	local part = Instance.new("Part")
	finish(self, part, "Chassis", size, CFrame.new(0, bottom + size.Y / 2, 0), { T = 1, C = Kit.DARK })
	part.Massless = false
	part.CanCollide = true
	part.CanQuery = true
	part.RootPriority = 127 -- stays the root when characters are welded to the seats
	-- Friction 0 with a high weight: the box slides along walls instead of sticking or climbing.
	local density = math.clamp(mass / (size.X * size.Y * size.Z), 0.01, 100)
	part.CustomPhysicalProperties = PhysicalProperties.new(density, 0, 0, 100, 100)
	self.Model.PrimaryPart = part
	self.Model:SetAttribute("RideHeight", bottom + size.Y / 2)
end

-- Pivot of a moving group. Parts join it with opts.J = name.
function Kit.Joint(self: Kit, name: string, kind: string, pos: Vector3, rot: Vector3?, attributes: { [string]: any }?)
	local part = Instance.new("Part")
	finish(self, part, "Pivot_" .. name, Vector3.new(0.2, 0.2, 0.2), place(pos, rot), { T = 1, C = Kit.DARK, J = name })
	part:SetAttribute("JointRoot", true)
	part:SetAttribute("JointType", kind)
	for key, value in attributes or {} do
		part:SetAttribute(key, value)
	end
end

--[[
	Wheel with tyre, rim and visible spokes (so that spinning can be seen).
	style: "Car" (five spokes), "Bike" (thin, wire spokes), "Wood" (carriage wheel)
]]
function Kit.Wheel(self: Kit, name: string, pos: Vector3, radius: number, width: number, style: string, steers: boolean, rim: Color3?)
	self:Joint(name, "Wheel", pos, nil, { Radius = radius, Steers = steers })
	local rimColor = rim or Kit.METAL
	local d = radius * 2
	if style == "Bike" then
		-- ring made of short tubes: a thin tyre you can look through
		local segments = 10
		local last = pos + Vector3.new(0, 0, -(radius - width / 2))
		for i = 1, segments do
			local a = i / segments * math.pi * 2
			local p = pos + Vector3.new(0, math.sin(a), -math.cos(a)) * (radius - width / 2)
			local out = (p - last).Unit * width * 0.2
			self:Tube(last - out, p + out, width, { C = Kit.TIRE, J = name })
			last = p
		end
		for i = 0, 2 do
			local a = i / 3 * math.pi
			local dir = Vector3.new(0, math.sin(a), math.cos(a)) * (radius - width)
			self:Tube(pos - dir, pos + dir, 0.08, { C = rimColor, J = name, M = Enum.Material.Metal })
		end
		self:Cyl(width * 1.6, 0.4, pos, "X", { C = rimColor, J = name, M = Enum.Material.Metal })
		return
	end
	local side = if pos.X >= 0 then 1 else -1
	local wood = style == "Wood"
	self:Cyl(width, d, pos, "X", { C = if wood then Kit.LEATHER else Kit.TIRE, J = name, M = if wood then Enum.Material.Wood else Enum.Material.Rubber })
	self:Cyl(width + 0.06, d * (if wood then 0.8 else 0.66), pos, "X", { C = Kit.Shade(rimColor, -0.45), J = name })
	local spokes = if wood then 4 else 3
	for i = 0, spokes - 1 do
		local a = i / spokes * 180
		self:Box(Vector3.new(0.14, d * (if wood then 0.8 else 0.62), radius * 0.22), pos + Vector3.new(side * (width / 2 + 0.04), 0, 0), {
			C = rimColor,
			J = name,
			R = Vector3.new(a, 0, 0),
			M = if wood then Enum.Material.Wood else Enum.Material.Metal,
		})
	end
	self:Cyl(width + 0.3, radius * 0.5, pos, "X", { C = rimColor, J = name })
end

-- Four car wheels plus dark wheel wells.
function Kit.CarWheels(self: Kit, x: number, front: number, rear: number, radius: number, width: number, style: string?, rim: Color3?)
	for _, side in { -1, 1 } do
		local s = if side < 0 then "L" else "R"
		for _, axle in { { "F", front }, { "B", rear } } :: { { any } } do
			local pos = Vector3.new(side * x, radius, axle[2])
			self:Wheel("Wheel" .. axle[1] .. s, pos, radius, width, style or "Car", axle[1] == "F", rim)
			if style ~= "Wood" then
				self:Cyl(width * 0.7, radius * 2 + 0.6, pos - Vector3.new(side * width * 0.45, -0.1, 0), "X", { C = Kit.DARK })
			end
		end
	end
end

-- y = height of the seating surface. The seat part itself is invisible; it looks towards -Z.
function Kit.Seat(self: Kit, x: number, y: number, z: number, driver: boolean?)
	local seat: any = if driver then Instance.new("VehicleSeat") else Instance.new("Seat")
	finish(self, seat, if driver then "DriverSeat" else "PassengerSeat", Vector3.new(1.6, 0.4, 1.6), CFrame.new(x, y - 0.2, z), { T = 1, C = Kit.DARK })
	if driver then
		-- Only used for the built-in chase camera; the legacy motor stays off.
		seat.MaxSpeed = 0
		seat.Torque = 0
		seat.TurnSpeed = 0
		seat.HeadsUpDisplay = false
	end
end

-- Cushion with a back rest under / behind a seat position.
function Kit.Cushion(self: Kit, x: number, y: number, z: number, width: number, color: Color3?, back: number?)
	local c = color or Kit.CREAM
	self:Box(Vector3.new(width, 0.5, 1.9), Vector3.new(x, y - 0.25, z), { C = c, M = Enum.Material.Fabric })
	local h = back or 2.4
	if h > 0 then
		self:Box(Vector3.new(width, h, 0.45), Vector3.new(x, y + h / 2 - 0.1, z + 1.15), { C = c, M = Enum.Material.Fabric, R = Vector3.new(6, 0, 0) })
	end
end

-- Steering wheel in front of a seat; turns with the front wheels.
function Kit.SteeringWheel(self: Kit, x: number, y: number, z: number, color: Color3?)
	local rot = Vector3.new(-25, 0, 0)
	self:Joint("Column", "Column", Vector3.new(x, y, z), rot)
	local c = color or Kit.DARK
	local cf = place(Vector3.new(x, y, z), rot)
	for i = 0, 7 do
		local a, b = i / 8 * math.pi * 2, (i + 1) / 8 * math.pi * 2
		self:Tube(cf * Vector3.new(math.cos(a) * 0.62, math.sin(a) * 0.62, 0), cf * Vector3.new(math.cos(b) * 0.62, math.sin(b) * 0.62, 0), 0.17, { C = c, J = "Column" })
	end
	self:Tube(cf * Vector3.new(-0.6, 0, 0), cf * Vector3.new(0.6, 0, 0), 0.15, { C = c, J = "Column" })
	self:Tube(cf * Vector3.new(0, 0, 0), cf * Vector3.new(0, 0, -1), 0.18, { C = Kit.DARK })
end

-- Round lights at the front (warm) or rear (red), mirrored.
function Kit.Lamps(self: Kit, x: number, y: number, z: number, diameter: number, color: Color3)
	for _, side in { -1, 1 } do
		self:Cyl(0.24, diameter + 0.24, Vector3.new(side * x, y, z), "Z", { C = Kit.METAL, M = Enum.Material.Metal })
		self:Cyl(0.32, diameter, Vector3.new(side * x, y, z), "Z", { C = color, M = Enum.Material.Neon })
	end
end

return Kit
