--!strict
--[[
	Kit - building blocks of the procedural world.

	A Kit is a parent instance plus a local coordinate system. All methods take local coordinates where
	x, z = centre of the piece and y = its BOTTOM edge, so things are easy to stack:
		local shop = map:Sub("Shop", CFrame.lookAt(centre, street))  -- local -Z is the front
		shop:Box(0, 0, 0, 10, 1, 8, Kit.C.Wood)
	Pieces are anchored; small ones neither cast shadows nor take part in touch events.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Studs = require(ReplicatedStorage.Shared.Util.Studs)
local Blocky = require(script.Parent.Blocky)

local C = {
	White = Color3.fromRGB(250, 247, 240),
	Cream = Color3.fromRGB(255, 240, 214),
	Stone = Color3.fromRGB(196, 196, 204),
	DarkStone = Color3.fromRGB(128, 130, 146),
	Asphalt = Color3.fromRGB(88, 90, 106),
	Walk = Color3.fromRGB(226, 218, 206),
	Paving = Color3.fromRGB(240, 222, 196),
	PavingAlt = Color3.fromRGB(228, 196, 160),
	Wood = Color3.fromRGB(186, 132, 88),
	DarkWood = Color3.fromRGB(124, 82, 56),
	LightWood = Color3.fromRGB(226, 186, 136),
	Metal = Color3.fromRGB(96, 104, 124),
	Leaf = Color3.fromRGB(112, 196, 96),
	LeafDark = Color3.fromRGB(70, 156, 90),
	LeafLight = Color3.fromRGB(160, 216, 104),
	Pine = Color3.fromRGB(58, 134, 100),
	Hedge = Color3.fromRGB(88, 170, 84),
	Coral = Color3.fromRGB(255, 122, 89),
	Red = Color3.fromRGB(236, 86, 92),
	Pink = Color3.fromRGB(255, 158, 196),
	Yellow = Color3.fromRGB(255, 208, 84),
	Orange = Color3.fromRGB(255, 164, 72),
	Mint = Color3.fromRGB(142, 224, 190),
	Teal = Color3.fromRGB(64, 178, 191),
	Sky = Color3.fromRGB(134, 206, 250),
	Blue = Color3.fromRGB(84, 146, 240),
	Purple = Color3.fromRGB(158, 116, 236),
	Lilac = Color3.fromRGB(206, 182, 250),
	Glass = Color3.fromRGB(190, 232, 250),
	Water = Color3.fromRGB(86, 190, 240),
	Glow = Color3.fromRGB(255, 232, 170),
	Dark = Color3.fromRGB(52, 48, 68),
	Sand = Color3.fromRGB(246, 222, 164),
	Dirt = Color3.fromRGB(196, 156, 110),
	Rock = Color3.fromRGB(150, 146, 160),
}

export type Opts = {
	Smooth: boolean?, -- no studs
	Name: string?,
	Rot: CFrame?, -- applied around the centre of the piece
	T: number?, -- transparency
	Ghost: boolean?, -- no collisions
	Shadow: boolean?,
	Tag: string?,
	Attr: { [string]: any }?,
}

export type Opening = { C: number, W: number, Y0: number, Y1: number, Glass: boolean? } -- C = distance from the wall start

export type Fill = { Kind: string, CFrame: CFrame, Size: Vector3, Material: Enum.Material }

local Kit = {}
Kit.__index = Kit
Kit.C = C
-- crowns of cherry, autumn and jacaranda trees
Kit.Tints = { Cherry = Color3.fromRGB(240, 134, 192), Autumn = Color3.fromRGB(226, 122, 38), Lilac = Color3.fromRGB(148, 102, 226) }
Kit.Rainbow = { C.Coral, C.Yellow, C.Mint, C.Sky, C.Lilac, C.Pink }
-- Every terrain operation is recorded here in order (used by the tests and the map preview).
Kit.Fills = {} :: { Fill }

export type Kit = typeof(setmetatable({} :: { Parent: Instance, Origin: CFrame }, Kit))

local Mat = Enum.Material
local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinders point along X by default

function Kit.new(parent: Instance, origin: CFrame): Kit
	return setmetatable({ Parent = parent, Origin = origin }, Kit)
end

-- New model below this one with its own coordinate system (cf is relative to the current origin).
function Kit.Sub(self: Kit, name: string, cf: CFrame?): Kit
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = self.Parent
	return Kit.new(model, if cf then self.Origin * cf else self.Origin)
end

-- Same instance, other coordinate system.
function Kit.At(self: Kit, x: number, y: number, z: number, yawDegrees: number?): Kit
	return Kit.new(self.Parent, self.Origin * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yawDegrees or 0), 0))
end

local function finish(self: Kit, part: BasePart, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?, opts: Opts?)
	part.Anchored = true
	part.Size = size
	part.CFrame = self.Origin * cf
	part.Color = color
	part.Material = material or Mat.SmoothPlastic
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth -- new parts start with studs on top and inlets below
	part.BottomSurface = Enum.SurfaceType.Smooth
	local shadow = math.max(size.X, size.Y, size.Z) >= 7 and size.Y >= 1
	if opts then
		if opts.Name then
			part.Name = opts.Name
		end
		if opts.T then
			part.Transparency = opts.T
			shadow = shadow and opts.T < 0.3
		end
		if opts.Ghost then
			part.CanCollide = false
			part.CanQuery = false
		end
		if opts.Shadow ~= nil then
			shadow = opts.Shadow
		end
		if opts.Attr then
			for key, value in opts.Attr do
				part:SetAttribute(key, value)
			end
		end
		if opts.Tag then
			part:AddTag(opts.Tag)
		end
	end
	if not shadow then
		part.CastShadow = false
	end
	if not (opts and opts.Smooth) then
		if opts and opts.Tag == "Knobs" then
			-- whole studs, otherwise the pattern is cut off at the edges
			part.Size = Vector3.new(math.ceil(size.X), math.ceil(size.Y), math.ceil(size.Z))
		end
		Studs.Apply(part)
	end
	part.Parent = self.Parent
end

function Kit.Box(self: Kit, x: number, y: number, z: number, w: number, h: number, d: number, color: Color3, material: Enum.Material?, opts: Opts?): Part
	local part = Instance.new("Part")
	local cf = CFrame.new(x, y + h / 2, z)
	finish(self, part, if opts and opts.Rot then cf * opts.Rot else cf, Vector3.new(w, h, d), color, material, opts)
	return part
end

-- Upright cylinder.
function Kit.Cyl(self: Kit, x: number, y: number, z: number, radius: number, h: number, color: Color3, material: Enum.Material?, opts: Opts?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	local cf = CFrame.new(x, y + h / 2, z)
	if opts and opts.Rot then
		cf *= opts.Rot
	end
	finish(self, part, cf * UP, Vector3.new(h, radius * 2, radius * 2), color, material, opts)
	return part
end

function Kit.Ball(self: Kit, x: number, y: number, z: number, diameter: number, color: Color3, material: Enum.Material?, opts: Opts?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	finish(self, part, CFrame.new(x, y + diameter / 2, z), Vector3.one * diameter, color, material, opts)
	return part
end

-- Wedge rising towards local +Z (before yaw).
function Kit.Wedge(self: Kit, x: number, y: number, z: number, w: number, h: number, d: number, color: Color3, material: Enum.Material?, opts: Opts?): WedgePart
	local part = Instance.new("WedgePart")
	local cf = CFrame.new(x, y + h / 2, z)
	finish(self, part, if opts and opts.Rot then cf * opts.Rot else cf, Vector3.new(w, h, d), color, material, opts)
	return part
end

-- Straight bar between two points (rails, ropes, branches, ramps). w = width, h = thickness.
function Kit.Beam(self: Kit, from: Vector3, to: Vector3, w: number, h: number, color: Color3, material: Enum.Material?, opts: Opts?): Part
	local part = Instance.new("Part")
	local delta = to - from
	local up = if math.abs(delta.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	finish(self, part, CFrame.lookAt((from + to) / 2, to, up), Vector3.new(w, h, delta.Magnitude), color, material, opts)
	return part
end

--[[
	Wall along X or Z from (x1, z1) to (x2, z2) with rectangular openings (doors, windows).
	The wall is split into full pieces, sills and lintels; `Glass` openings get a pane.
]]
function Kit.Wall(self: Kit, x1: number, z1: number, x2: number, z2: number, y: number, h: number, thick: number, color: Color3, material: Enum.Material?, openings: { Opening }?)
	local along = if x1 ~= x2 then Vector3.xAxis else Vector3.zAxis
	local length = math.max(math.abs(x2 - x1), math.abs(z2 - z1))
	local start = Vector3.new(math.min(x1, x2), 0, math.min(z1, z2))
	local function piece(a: number, b: number, y0: number, y1: number, c: Color3, m: Enum.Material?, t: number, opts: Opts?)
		if b - a < 0.05 or y1 - y0 < 0.05 then
			return
		end
		local mid = start + along * ((a + b) / 2)
		if along.X == 1 then
			self:Box(mid.X, y + y0, mid.Z, b - a, y1 - y0, t, c, m, opts)
		else
			self:Box(mid.X, y + y0, mid.Z, t, y1 - y0, b - a, c, m, opts)
		end
	end
	local list = table.clone(openings or {})
	table.sort(list, function(a: Opening, b: Opening)
		return a.C < b.C
	end)
	local cursor = 0
	for _, o in list do
		local a, b = o.C - o.W / 2, o.C + o.W / 2
		piece(cursor, a, 0, h, color, material, thick)
		piece(a, b, 0, o.Y0, color, material, thick)
		piece(a, b, o.Y1, h, color, material, thick)
		if o.Glass then
			piece(a, b, o.Y0, o.Y1, C.Glass, Mat.Glass, 0.3, { T = 0.55, Shadow = false })
		end
		cursor = b
	end
	piece(cursor, length, 0, h, color, material, thick)
end

-- Board with text on its local -Z side (rotate with yaw). both = text on both sides.
function Kit.Sign(self: Kit, text: string, x: number, y: number, z: number, w: number, h: number, yaw: number?, background: Color3?, textColor: Color3?, both: boolean?): Part
	local board = self:Box(x, y, z, w, h, 0.4, background or C.DarkWood, nil, {
		Name = "Sign",
		Rot = CFrame.Angles(0, math.rad(yaw or 0), 0),
		Shadow = false,
		Smooth = true,
	})
	for _, face in if both then { Enum.NormalId.Front, Enum.NormalId.Back } else { Enum.NormalId.Front } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 32
		gui.LightInfluence = 0.4
		gui.MaxDistance = 220
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.04, 0.08)
		label.Size = UDim2.fromScale(0.92, 0.84)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = textColor or C.White
		label.Text = text
		label.Parent = gui
		gui.Parent = board
	end
	return board
end

export type InteractOpts = { Prompt: string?, Object: string?, Hold: number?, Range: number? }

-- Turns an existing part into an interactable (see InteractionService).
function Kit.MakeInteract(part: BasePart, interactType: string, id: string, opts: InteractOpts?)
	local o: InteractOpts = opts or {}
	part:SetAttribute("InteractType", interactType)
	part:SetAttribute("InteractId", id)
	part:SetAttribute("PromptText", o.Prompt)
	part:SetAttribute("ObjectText", o.Object)
	part:SetAttribute("HoldTime", o.Hold)
	part:SetAttribute("Range", o.Range)
	part:AddTag("Interact")
end

-- Invisible interactable at a point (y = height of the prompt).
function Kit.Interact(self: Kit, interactType: string, id: string, x: number, y: number, z: number, opts: InteractOpts?): Part
	local part = self:Box(x, y - 0.5, z, 1, 1, 1, C.White, nil, { Name = "Interact_" .. id, T = 1, Ghost = true })
	Kit.MakeInteract(part, interactType, id, opts)
	return part
end

-- Marker for a character that every client renders itself (NpcController). y = floor, yaw 0 looks to local -Z.
function Kit.Npc(self: Kit, npcId: string, x: number, y: number, z: number, yaw: number?)
	self:Box(x, y, z, 1, 1, 1, C.White, nil, {
		Name = "Npc_" .. npcId,
		Rot = CFrame.Angles(0, math.rad(yaw or 0), 0),
		T = 1,
		Ghost = true,
		Tag = "NpcSpot",
		Attr = { NpcId = npcId },
	})
end

-- Pet that lives here, rendered and animated by the clients. radius = how far it wanders.
function Kit.PetSpot(self: Kit, petId: string, x: number, y: number, z: number, radius: number, age: number?)
	self:Box(x, y, z, 1, 1, 1, C.White, nil, {
		Name = "Pet_" .. petId,
		T = 1,
		Ghost = true,
		Tag = "PetSpot",
		Attr = { PetId = petId, Radius = radius, Age = age or 3 },
	})
end

-- Emitter for a client effect (AmbienceController.Effects).
function Kit.Fx(self: Kit, effect: string, x: number, y: number, z: number, size: Vector3?): Part
	local s = size or Vector3.one
	return self:Box(x, y, z, s.X, s.Y, s.Z, C.White, nil, {
		Name = "Fx_" .. effect,
		T = 1,
		Ghost = true,
		Tag = "WorldFx",
		Attr = { Effect = effect },
	})
end

-- Tags a glowing part as lamp. indoor = always on, otherwise only at night.
function Kit.MakeLamp(part: BasePart, range: number, brightness: number, indoor: boolean?, color: Color3?)
	part:SetAttribute("LightRange", range)
	part:SetAttribute("LightBrightness", brightness)
	part:SetAttribute("Indoor", indoor or false)
	part:SetAttribute("LightColor", color or C.Glow)
	part:AddTag("Lamp")
end

-- Marks a model as moving decoration: "Spin" (axis, speed in turns per second) or "Bob" (height, period).
function Kit.Animate(self: Kit, kind: "Spin" | "Bob" | "Swing", speed: number, axis: Vector3?, amount: number?)
	local model = self.Parent :: Model
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	-- a part instead of WorldPivot: it survives tools/Map.luau and moves along when the model is moved in Studio
	model.PrimaryPart = self:Box(0, -0.1, 0, 0.2, 0.2, 0.2, C.White, nil, { Name = "Pivot", T = 1, Ghost = true })
	model:SetAttribute("Motion", kind)
	model:SetAttribute("Speed", speed)
	model:SetAttribute("Axis", axis or Vector3.yAxis)
	model:SetAttribute("Amount", amount or 1)
	model:AddTag("Moving")
end

-- PLANTS AND STREET FURNITURE ---------------------------------------------------------------------

-- All models are in Blocky; these methods choose size and variant. Every call takes a fixed number of random values.

function Kit.Tree(self: Kit, x: number, z: number, scale: number, rng: Random, tint: Color3?, y: number?)
	local s = scale * rng:NextNumber(0.9, 1.15)
	Blocky.Tree(self:At(x, y or 0, z, rng:NextNumber(0, 360)), s, rng:NextInteger(1, 600), tint)
end

function Kit.Pine(self: Kit, x: number, z: number, scale: number, rng: Random, y: number?)
	local s = scale * rng:NextNumber(0.85, 1.2)
	Blocky.Pine(self:At(x, y or 0, z, rng:NextNumber(0, 360)), s, rng:NextNumber(0, 0.12))
end

-- petals = colour of the blossoms
function Kit.Bush(self: Kit, x: number, z: number, size: number, color: Color3?, y: number?, petals: Color3?)
	Blocky.Bush(self:At(x, y or 0, z, x * 37 + z * 53), size, color or Blocky.Palette.Leaf[1], petals)
end

function Kit.Hedge(self: Kit, x: number, z: number, w: number, d: number, h: number?)
	self:Box(x, 0, z, w, h or 3.5, d, Blocky.Palette.Leaf[3], nil, { Name = "Hedge", Shadow = false, Tag = "Knobs" })
end

-- Flower with leaves; kind chooses the colour (5 = tulip)
function Kit.Flower(self: Kit, x: number, z: number, height: number, kind: number, y: number?)
	local f = self:At(x, y or 0, z, x * 71 + z * 29)
	local petals = Blocky.Palette.Petals
	local index = (kind - 1) % #petals + 1
	Blocky.Flower(f, height, petals[index], index == 5)
	Blocky.Leaves(f, height * 0.6)
end

function Kit.Grass(self: Kit, x: number, z: number, size: number, y: number?)
	Blocky.Grass(self:At(x, y or 0, z, x * 41 + z * 67), size)
end

function Kit.Mushroom(self: Kit, x: number, z: number, size: number, color: Color3, glow: boolean?, y: number?): BasePart
	return Blocky.Mushroom(self:At(x, y or 0, z, x * 31 + z * 17), size, color, glow)
end

function Kit.Rock(self: Kit, x: number, z: number, size: number, moss: boolean?, y: number?)
	Blocky.Rock(self:At(x, y or 0, z, x * 13 + z * 7), size, moss)
end

function Kit.Ruin(self: Kit, x: number, z: number, length: number, yaw: number, y: number?)
	Blocky.Ruin(self:At(x, y or 0, z, yaw), length)
end

function Kit.Stump(self: Kit, x: number, z: number, size: number, y: number?)
	Blocky.Stump(self:At(x, y or 0, z, x * 13 + z * 7), size)
end

function Kit.Log(self: Kit, x: number, z: number, length: number, yaw: number, y: number?)
	Blocky.Log(self:At(x, y or 0, z, yaw), length)
end

function Kit.Barrel(self: Kit, x: number, z: number, size: number?, y: number?)
	Blocky.Barrel(self:At(x, y or 0, z), size or 2.8)
end

function Kit.Crate(self: Kit, x: number, z: number, size: number?, yaw: number?, y: number?)
	Blocky.Crate(self:At(x, y or 0, z, yaw), size or 2.8)
end

-- Wooden post with a hanging lantern
function Kit.LanternPost(self: Kit, x: number, z: number, yaw: number?, y: number?)
	Kit.MakeLamp(Blocky.LanternPost(self:At(x, y or 0, z, yaw)), 26, 1.2)
end

-- Raised bed with a row of flowers. count flowers in the given colours.
function Kit.FlowerBed(self: Kit, x: number, z: number, w: number, d: number, rng: Random, colors: { Color3 }?, y: number?)
	local base = y or 0
	local palette = colors or Kit.Rainbow
	self:Box(x, base, z, w, 0.9, d, Blocky.Palette.Wood, Mat.WoodPlanks, { Shadow = false })
	self:Box(x, base + 0.1, z, w - 0.6, 1, d - 0.6, Blocky.Palette.Leaf[3], nil, { Shadow = false })
	local long = math.max(w, d)
	local count = math.clamp(math.floor(long / 1.6), 3, 9)
	for i = 1, count do
		local t = (i - 0.5) / count - 0.5
		local side = rng:NextNumber(-0.25, 0.25)
		local px = if w >= d then x + t * (w - 1) else x + side * w
		local pz = if w >= d then z + side * d else z + t * (d - 1)
		local height = 1.5 + rng:NextNumber(0, 0.5)
		rng:NextNumber()
		Blocky.Flower(self:At(px, base + 0.9, pz, i * 67), height, palette[(i - 1) % #palette + 1], i % 4 == 0)
	end
end

-- Bench, sitting direction local -Z before yaw. Two seats.
function Kit.Bench(self: Kit, x: number, z: number, yaw: number, y: number?)
	local b = self:At(x, y or 0, z, yaw)
	Blocky.Bench(b)
	for _, sx in { -1.5, 1.5 } do
		b:Seat(sx, 1.85, -0.1, 2, 1.8)
	end
end

-- Invisible seat, the character faces local -Z.
function Kit.Seat(self: Kit, x: number, y: number, z: number, w: number, d: number)
	local seat = Instance.new("Seat")
	finish(self, seat, CFrame.new(x, y + 0.1, z), Vector3.new(w, 0.2, d), C.Wood, nil, { Name = "Seat", T = 1 })
	seat.CanTouch = true
	seat.CanCollide = false
end

function Kit.StreetLamp(self: Kit, x: number, z: number, y: number?)
	local bulb = Blocky.StreetLamp(self:At(x, y or 0, z))
	Kit.MakeLamp(bulb, 34, 1.3)
end

-- Post with direction boards. entries = { { text, worldTarget } }, boards point towards the target.
function Kit.Signpost(self: Kit, x: number, z: number, entries: { { Text: string, To: Vector3 } }, y: number?)
	local base = y or 0
	self:Box(x, base, z, 0.7, 6.8 + #entries * 1.3, 0.7, Blocky.Palette.DarkWood, Mat.Wood)
	self:Box(x, base, z, 1.3, 0.8, 1.3, Blocky.Palette.DarkWood, Mat.Wood)
	local origin = self.Origin * Vector3.new(x, 0, z)
	for i, entry in entries do
		local dir = entry.To - origin
		-- local X of the board points to the target; a rotated square forms the arrow tip
		local yaw = math.deg(math.atan2(-dir.Z, dir.X))
		local board = self:At(x, base + 6 + (#entries - i) * 1.3, z, yaw)
		local color = Blocky.Palette.Wood:Lerp(C.Dark, 0.12 + i % 2 * 0.12)
		board:Sign(entry.Text, 3, 0, 0, 6, 1.15, 0, color, C.White, true)
		board:Box(6, 0.17, 0, 0.8, 0.8, 0.36, color, nil, { Rot = CFrame.Angles(0, 0, math.rad(45)), Ghost = true })
	end
end

-- Trodden path along points (local x, z in a Vector2 list) with a square slab at every bend.
function Kit.Path(self: Kit, points: { Vector2 }, width: number, color: Color3, material: Enum.Material?, y: number?)
	local top = y or 0.15
	for i, p in points do
		local before, q = points[i - 1], points[i + 1]
		-- the slab lies along the middle direction of both pieces
		local along = (if before then (p - before).Unit else Vector2.zero) + (if q then (q - p).Unit else Vector2.zero)
		self:Box(p.X, top - 1, p.Y, width, 1, width, color, material, { Name = "Path", Shadow = false, Rot = CFrame.Angles(0, math.atan2(along.X, along.Y), 0) })
		if q then
			self:Beam(Vector3.new(p.X, top - 0.53, p.Y), Vector3.new(q.X, top - 0.53, q.Y), width, 1, color, material, { Name = "Path", Shadow = false })
		end
	end
end

-- Fence with posts every ~6 studs between two local points on flat ground.
function Kit.Fence(self: Kit, x1: number, z1: number, x2: number, z2: number, color: Color3, height: number?, y: number?)
	local h, base = height or 3, y or 0
	local a, b = Vector3.new(x1, base, z1), Vector3.new(x2, base, z2)
	local count = math.max(1, math.round((b - a).Magnitude / 6))
	for i = 0, count do
		local p = a:Lerp(b, i / count)
		self:Box(p.X, base, p.Z, 0.9, h + 0.5, 0.9, color, Mat.Wood)
	end
	for _, level in { 0.45, 0.9 } do
		local up = Vector3.new(0, h * level, 0)
		self:Beam(a + up, b + up, 0.45, 0.6, color, Mat.Wood, { Shadow = false })
	end
end

-- TERRAIN -----------------------------------------------------------------------------------------

function Kit.FillBlock(cf: CFrame, size: Vector3, material: Enum.Material)
	table.insert(Kit.Fills, { Kind = "Block", CFrame = cf, Size = size, Material = material })
	workspace.Terrain:FillBlock(cf, size, material)
end

-- Blocks of all hills: top height, centre and half size.
local steps: { { Y: number, X: number, Z: number, W: number, D: number } } = {}

--[[
	Hill of stacked studded blocks, shaped like the cap of a ball with this radius. step = height of one block, up to 2 can
	be walked. Returns nothing; GroundHeight knows the result.
]]
function Kit.Hill(self: Kit, x: number, z: number, radius: number, height: number, step: number, color: Color3, base: number?)
	local bottom = base or 0
	local center = height - radius
	local count = math.max(1, math.round((height - bottom) / step))
	local h = (height - bottom) / count
	local at = self.Origin:PointToWorldSpace(Vector3.new(x, 0, z)) -- GroundHeight works with places in the world
	for i = 1, count do
		local top = bottom + i * h
		local r = math.sqrt(math.max(0, radius ^ 2 - (top - h / 2 - center) ^ 2))
		local function even(n: number): number
			return math.max(2, math.round(n / 2) * 2)
		end
		local tone = color:Lerp(if i % 2 == 0 then C.White else C.LeafDark, 0.05)
		for _, block in { { 2, 0.9 }, { 0.9, 2 }, { 1.52, 1.52 } } do
			local w, d = even(r * block[1]), even(r * block[2])
			local low = if i == 1 then 2 else 0
			self:Box(x, top - h - low, z, w, h + low, d, tone, Mat.Grass, { Name = "Hill", Shadow = false })
			table.insert(steps, { Y = at.Y + top, X = at.X, Z = at.Z, W = w / 2, D = d / 2 })
		end
	end
end

-- Height of the hills built so far at this place.
function Kit.GroundHeight(x: number, z: number): number
	local best = 0
	for _, s in steps do
		if s.Y > best and math.abs(x - s.X) < s.W and math.abs(z - s.Z) < s.D then
			best = s.Y
		end
	end
	return best
end

function Kit.FillBall(center: Vector3, radius: number, material: Enum.Material)
	table.insert(Kit.Fills, { Kind = "Ball", CFrame = CFrame.new(center), Size = Vector3.one * radius * 2, Material = material })
	workspace.Terrain:FillBall(center, radius, material)
end

-- Upright cylinder.
function Kit.FillCylinder(center: Vector3, radius: number, height: number, material: Enum.Material)
	table.insert(Kit.Fills, { Kind = "Cylinder", CFrame = CFrame.new(center), Size = Vector3.new(radius * 2, height, radius * 2), Material = material })
	workspace.Terrain:FillCylinder(CFrame.new(center), height, radius, material)
end

return Kit
