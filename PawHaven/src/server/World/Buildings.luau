--!strict
-- Shared walk-in building shell plus shop fittings. Local -Z is the entrance side.
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material

export type Shell = {
	W: number,
	D: number,
	H: number,
	Wall: Color3,
	Trim: Color3,
	Floor: Color3?,
	FloorMaterial: Enum.Material?,
	Roof: "Flat" | "Gable",
	RoofColor: Color3,
	Sign: string?,
	SignColor: Color3?,
	Awning: { Color3 }?, -- stripe colours
	DoorW: number?,
	SideWindows: number?, -- windows per side wall
	BackDoor: boolean?,
	Lamps: { Vector3 }?, -- ceiling lamps (y ignored)
}

local FLOOR = 0.5

local Buildings = {}
Buildings.FLOOR = FLOOR

function Buildings.Lamp(b: Kit.Kit, x: number, y: number, z: number, range: number?)
	local lamp = b:Cyl(x, y, z, 1.6, 0.4, C.Glow, Mat.Neon, { Name = "CeilingLamp", Ghost = true })
	Kit.MakeLamp(lamp, range or 30, 0.8, true)
end

-- Two roof panels plus stepped gable fillers. Ridge runs along local X.
function Buildings.Gable(b: Kit.Kit, y: number, w: number, d: number, rise: number, color: Color3, wall: Color3)
	local over = 2
	local run = d / 2 + over
	local slope = math.atan2(rise, d / 2)
	local length = run / math.cos(slope)
	for _, side in { -1, 1 } do
		-- centre of the panel lies half way between eaves and ridge
		local cz = side * run / 2
		local cy = y + rise - (run / 2) * math.tan(slope)
		b:Box(0, cy - 0.5, cz, w + over * 2, 1, length + 0.6, color, Mat.Slate, {
			Name = "Roof",
			Rot = CFrame.Angles(side * slope, 0, 0),
		})
		for _, end_ in { -1, 1 } do
			b:Wedge(end_ * (w / 2 - 0.5), y, side * d / 4, 1, rise - 0.4, d / 2, wall, nil, {
				Rot = CFrame.Angles(0, if side == 1 then math.pi else 0, 0),
			})
		end
	end
	b:Box(0, y + rise - 0.1, 0, w + over * 2 + 0.4, 0.9, 1.4, color:Lerp(C.Dark, 0.2), Mat.Slate)
end

function Buildings.Shell(b: Kit.Kit, s: Shell)
	local w, d, h = s.W, s.D, s.H
	local t = 1
	local doorW = s.DoorW or 10
	b:Box(0, -1, 0, w + 2, 1 + FLOOR, d + 2, s.Floor or C.LightWood, s.FloorMaterial or Mat.WoodPlanks, { Name = "Floor", Shadow = false })

	-- front: door in the middle, a big shop window on both sides
	local winW = (w - doorW) / 2 - 5
	local openings: { Kit.Opening } = { { C = w / 2, W = doorW, Y0 = 0, Y1 = 9.5 } }
	if winW > 3 then
		local offset = doorW / 2 + 2.5 + winW / 2
		table.insert(openings, { C = w / 2 - offset, W = winW, Y0 = 2.5, Y1 = 9.5, Glass = true })
		table.insert(openings, { C = w / 2 + offset, W = winW, Y0 = 2.5, Y1 = 9.5, Glass = true })
	end
	b:Wall(-w / 2, -d / 2 + t / 2, w / 2, -d / 2 + t / 2, FLOOR, h, t, s.Wall, nil, openings)
	b:Wall(-w / 2, d / 2 - t / 2, w / 2, d / 2 - t / 2, FLOOR, h, t, s.Wall, nil, if s.BackDoor
		then { { C = w / 2, W = 8, Y0 = 0, Y1 = 9 } }
		else nil)
	local sides: { Kit.Opening } = {}
	local n = s.SideWindows or 2
	for i = 1, n do
		table.insert(sides, { C = (d - 2 * t) * (i - 0.5) / n, W = math.min(8, d / n - 4), Y0 = 4, Y1 = 9.5, Glass = true })
	end
	for _, side in { -1, 1 } do
		b:Wall(side * (w / 2 - t / 2), -d / 2 + t, side * (w / 2 - t / 2), d / 2 - t, FLOOR, h, t, s.Wall, nil, sides)
		-- corner posts
		for _, end_ in { -1, 1 } do
			b:Box(side * w / 2, 0, end_ * d / 2, 1.8, h + FLOOR + 0.2, 1.8, s.Trim)
		end
		-- door frame
		b:Box(side * (doorW / 2 + 0.4), FLOOR, -d / 2 + 0.3, 0.8, 9.5, 1.6, s.Trim)
	end
	b:Box(0, FLOOR + 9.5, -d / 2 + 0.3, doorW + 1.6, 0.8, 1.7, s.Trim)
	-- base board around the building
	b:Box(-(w + doorW) / 4 - 0.4, 0, -d / 2 - 0.1, (w - doorW) / 2 - 0.8, 1.8, 0.8, s.Trim, nil, { Shadow = false })
	b:Box((w + doorW) / 4 + 0.4, 0, -d / 2 - 0.1, (w - doorW) / 2 - 0.8, 1.8, 0.8, s.Trim, nil, { Shadow = false })
	b:Box(0, 0, -d / 2 - 3.4, doorW, 0.62, 4.6, C.Coral:Lerp(s.Trim, 0.4), Mat.Fabric, { Name = "Doormat", Shadow = false })

	local top = FLOOR + h
	if s.Roof == "Gable" then
		b:Box(0, top, 0, w - 0.4, 0.6, d - 0.4, C.Cream, nil, { Name = "Ceiling" })
		Buildings.Gable(b, top, w, d, d * 0.32, s.RoofColor, s.Wall)
	else
		b:Box(0, top, 0, w + 2, 1, d + 2, s.RoofColor, nil, { Name = "Roof" })
		for _, side in { -1, 1 } do
			b:Box(0, top + 1, side * (d / 2 + 0.5), w + 2, 1.6, 1, s.Trim)
			b:Box(side * (w / 2 + 0.5), top + 1, 0, 1, 1.6, d, s.Trim)
		end
	end
	if s.Awning then
		local stripes = math.floor(w / 4)
		local stripe = w / stripes
		for i = 1, stripes do
			b:Box((i - 0.5) * stripe - w / 2, 10.1, -d / 2 - 2.3, stripe, 0.4, 5.4, s.Awning[(i - 1) % #s.Awning + 1], Mat.Fabric, {
				Rot = CFrame.Angles(math.rad(-18), 0, 0),
				Ghost = true,
			})
		end
	end
	if s.Sign then
		-- in front of the eaves, otherwise the roof covers the text
		b:Sign(s.Sign, 0, top - 2.6, -d / 2 - (if s.Roof == "Gable" then 2.7 else 1.3), math.min(w - 6, 26), 4, 0, s.SignColor or s.Trim)
	end
	for _, at in s.Lamps or { Vector3.new(-w / 4, 0, 0), Vector3.new(w / 4, 0, 0) } do
		Buildings.Lamp(b, at.X, top - 0.45, at.Z)
	end
end

-- Counter with a till, 3.6 high, running along local X. The customer stands at -Z.
function Buildings.Counter(b: Kit.Kit, x: number, z: number, w: number, color: Color3, top: Color3?)
	b:Box(x, FLOOR, z, w, 3.1, 2.4, color)
	b:Box(x, FLOOR + 3.1, z, w + 0.6, 0.4, 3, top or C.LightWood, Mat.Wood)
	b:Box(x + w / 2 - 1.8, FLOOR + 3.5, z, 1.8, 1.1, 1.4, C.Dark)
	b:Box(x + w / 2 - 1.8, FLOOR + 4.5, z - 0.1, 1.6, 0.9, 0.2, C.Mint, Mat.Neon, { Rot = CFrame.Angles(math.rad(-20), 0, 0), Ghost = true })
end

-- Shelf filled with colourful goods; open side is local -Z.
function Buildings.Shelf(b: Kit.Kit, x: number, z: number, w: number, yaw: number, rng: Random, frame: Color3, goods: { Color3 }, y: number?)
	local s = b:At(x, y or FLOOR, z, yaw)
	s:Box(0, 0, 0.8, w, 7, 0.4, frame, Mat.Wood)
	for level = 0, 2 do
		s:Box(0, 0.4 + level * 2.2, 0, w, 0.3, 2, frame, Mat.Wood)
		local items = math.floor(w / 2)
		for i = 1, items do
			local color = goods[rng:NextInteger(1, #goods)]
			local px, py = (i - (items + 1) / 2) * 2, 0.7 + level * 2.2
			local tall = rng:NextNumber(0.9, 1.5)
			if rng:NextInteger(1, 3) == 1 then
				s:Cyl(px, py, -0.1, 0.55, tall, color, nil, { Ghost = true })
			else
				s:Box(px, py, -0.1, rng:NextNumber(1, 1.5), tall, 1, color, nil, { Ghost = true })
			end
		end
	end
	s:Box(-w / 2, 0, 0, 0.3, 7.2, 2.1, frame, Mat.Wood)
	s:Box(w / 2, 0, 0, 0.3, 7.2, 2.1, frame, Mat.Wood)
end

function Buildings.PlantPot(b: Kit.Kit, x: number, z: number, y: number?, color: Color3?)
	local base = y or FLOOR
	b:Cyl(x, base, z, 1.1, 1.8, color or C.Coral)
	b:Box(x, base + 1.4, z, 2.6, 2.2, 2.6, C.Leaf, nil, { Ghost = true, Tag = "Knobs" })
	b:Box(x, base + 3.6, z, 1.7, 1.2, 1.7, C.LeafLight, nil, { Ghost = true, Tag = "Knobs" })
end

function Buildings.Table(b: Kit.Kit, x: number, z: number, w: number, d: number, h: number, color: Color3, y: number?)
	local base = y or FLOOR
	b:Box(x, base + h - 0.4, z, w, 0.4, d, color, Mat.Wood)
	b:Box(x, base, z, 0.8, h - 0.4, math.min(d - 1, 2), color:Lerp(C.Dark, 0.2), Mat.Wood)
end

-- Display model from another builder: scaled to `height` (or `width`), standing with its underside on y.
function Buildings.Display(b: Kit.Kit, build: () -> Model, x: number, y: number, z: number, yaw: number, limit: Vector3)
	local ok, model = pcall(build)
	if not ok or typeof(model) ~= "Instance" then
		warn("[World] display model failed:", model)
		return
	end
	local size = model:GetExtentsSize()
	local scale = math.min(limit.X / math.max(size.X, 0.1), limit.Y / math.max(size.Y, 0.1), limit.Z / math.max(size.Z, 0.1))
	if scale < 0.98 or scale > 1.02 then
		model:ScaleTo(model:GetScale() * scale)
	end
	model:PivotTo(b.Origin * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0))
	local box, extents = model:GetBoundingBox()
	-- bounding box orientation follows the pivot, so half its height reaches the ground
	local offset = (b.Origin * Vector3.new(x, y, z)).Y - (box.Position.Y - extents.Y / 2)
	model:PivotTo(CFrame.new(0, offset, 0) * model:GetPivot())
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			if d:IsA("Seat") or d:IsA("VehicleSeat") then
				(d :: any).Disabled = true
			end
		elseif d:IsA("ProximityPrompt") or d:IsA("Script") then
			d:Destroy()
		end
	end
	model.Name = "Display"
	model.Parent = b.Parent
end

return Buildings
