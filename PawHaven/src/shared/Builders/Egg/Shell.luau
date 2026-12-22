--!strict
-- Shape of the eggs and the small ornaments they are decorated with. Used by Patterns and EggModelBuilder.
local v3 = Vector3.new

local Shell = {}
Shell.WIDTH = 2.55
Shell.SEAM = 1.25 -- height of the widest point, where the halves meet
Shell.TOP = 2.05 -- radius upwards
-- The tapered upper part is made of ellipsoids that grow out of the round one: a single tall ellipsoid would also
-- reach through the bottom of the egg. { center height, radius, half height }
Shell.CONES = { { 1.5, 1.262, 1.5 }, { 1.85, 1.16, 1.45 } }
local WIDTH, SEAM, TOP = Shell.WIDTH, Shell.SEAM, Shell.TOP

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

export type Context = { Top: Model, Bottom: Model }

function Shell.Light(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

function Shell.Dark(color: Color3, amount: number): Color3
	return color:Lerp(BLACK, amount)
end

-- shape: "Sphere" (ellipsoid) or "Block"
function Shell.Part(parent: Instance, name: string, shape: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?, transparency: number?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = size.Magnitude > 1.2
	part.Material = material or Enum.Material.SmoothPlastic
	part.Color = color
	part.Transparency = transparency or 0
	if shape == "Sphere" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

-- Radius of the egg at a height above the ground
function Shell.Radius(y: number): number
	local radius = WIDTH / 2 * math.sqrt(math.max(0, 1 - ((y - SEAM) / SEAM) ^ 2))
	for _, cone in Shell.CONES do
		radius = math.max(radius, cone[2] * math.sqrt(math.max(0, 1 - ((y - cone[1]) / cone[3]) ^ 2)))
	end
	return radius
end

-- Point and outward frame (-Z = outwards, Y = up along the shell) on the egg.
-- t: -1 (bottom) .. 1 (tip), angle in degrees (0 = front, positive = left side of the picture seen from the front).
function Shell.At(t: number, angle: number): CFrame
	local a = math.rad(angle)
	local ry = if t >= 0 then TOP else SEAM
	local y = SEAM + t * ry
	local ring = Shell.Radius(y)
	local slope = (Shell.Radius(y - 0.02) - Shell.Radius(y + 0.02)) / 0.04
	local position = v3(math.sin(a) * ring, y, -math.cos(a) * ring)
	local normal = v3(math.sin(a), slope, -math.cos(a)).Unit
	local up = if math.abs(normal.Y) > 0.98 then v3(0, 0, 1) else v3(0, 1, 0)
	return CFrame.lookAt(position, position + normal, up)
end

function Shell.Half(ctx: Context, t: number): Model
	return if t >= 0 then ctx.Top else ctx.Bottom
end

local function spin(degrees: number): CFrame
	return CFrame.Angles(0, 0, math.rad(degrees))
end
Shell.Spin = spin

-- One ellipsoid lying on the shell. size: width, height, thickness; roll in degrees; out = studs in front of the shell
function Shell.Dot(ctx: Context, t: number, angle: number, size: Vector3, color: Color3, options: { Name: string?, Roll: number?, Out: number?, Material: Enum.Material?, Transparency: number?, Shape: string? }?): Part
	local o = options or {} :: any
	return Shell.Part(Shell.Half(ctx, t), o.Name or "Dot", o.Shape or "Sphere", size, Shell.At(t, angle) * CFrame.new(0, 0, -(o.Out or 0)) * spin(o.Roll or 0), color, o.Material, o.Transparency)
end

-- Smooth raised ring around the egg: a flat ellipsoid that is a little wider than the shell, so both edges are clean.
function Shell.Ring(ctx: Context, t: number, height: number, out: number, color: Color3, material: Enum.Material?)
	local y = SEAM + t * (if t >= 0 then TOP else SEAM)
	local width = (Shell.Radius(y) + out) * 2
	-- most of the ellipsoid is inside of the egg, about a third of its height is visible
	Shell.Part(Shell.Half(ctx, t), "Ring", "Sphere", v3(width, height * 2.2, width), CFrame.new(0, y, 0), color, material)
end

-- Soft reflections, always from the same light at the upper side of the front
function Shell.Gloss(ctx: Context, strength: number?)
	local transparency = 1 - (strength or 0.55)
	Shell.Dot(ctx, 0.6, 42, v3(0.34, 0.74, 0.05), WHITE, { Name = "Gloss", Roll = 16, Transparency = transparency })
	Shell.Dot(ctx, 0.28, 50, v3(0.16, 0.2, 0.05), WHITE, { Name = "Gloss", Roll = 10, Transparency = transparency })
end

-- Petals around a middle; long and narrow petals make a star or a starfish.
function Shell.Flower(parent: Instance, at: CFrame, count: number, length: number, width: number, petal: Color3, middle: Color3?, material: Enum.Material?)
	for i = 1, count do
		Shell.Part(parent, "Petal", "Sphere", v3(width, length, 0.12), at * spin(i / count * 360) * CFrame.new(0, length * 0.42, 0), petal, material)
	end
	if middle then
		Shell.Part(parent, "Middle", "Sphere", v3(width * 0.9, width * 0.9, 0.2), at * CFrame.new(0, 0, -0.03), middle, material)
	end
end

function Shell.Heart(parent: Instance, at: CFrame, size: number, color: Color3)
	for _, side in { -1, 1 } do
		Shell.Part(parent, "Heart", "Sphere", v3(size * 0.56, size, 0.14), at * CFrame.new(side * size * 0.17, 0, 0) * spin(side * -38), color)
	end
end

function Shell.Mushroom(parent: Instance, at: CFrame, size: number, cap: Color3)
	local up = at * CFrame.Angles(math.rad(-90), 0, 0) -- Y = outwards
	Shell.Part(parent, "Stem", "Sphere", v3(0.36, 0.9, 0.36) * size, up * CFrame.new(0, 0.2 * size, 0), Color3.fromRGB(255, 243, 222))
	Shell.Part(parent, "Cap", "Sphere", v3(1, 0.62, 1) * size, up * CFrame.new(0, 0.62 * size, 0), cap)
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + 0.5
		Shell.Part(parent, "Spot", "Sphere", v3(0.22, 0.1, 0.22) * size, up * CFrame.new(math.cos(a) * 0.27 * size, 0.86 * size, math.sin(a) * 0.27 * size), WHITE)
	end
end

return Shell
