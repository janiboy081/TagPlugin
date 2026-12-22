--!strict
--[[
	Flying for species with a Flight entry in PetLooks: take-off, wing beat, gliding, landing and folding the wings.
	Read() measures the wings once per model, Step() advances the state, the rest writes joint transforms.
	Wing axes: X = from the shoulder to the tip, Y = up, Z = trailing edge. The left wing is the mirror image.
	  Wing, Wing2, Wing3  move at the shoulder: arm or one feather each
	  Hand, Hand2         outer wing; hidden in the arm while folded, swings out around its wrist
]]
local Rig = require(script.Parent.Rig)

type Pose = { [string]: CFrame }
type Segment = {
	Name: string,
	Side: number, -- 1 right, -1 left
	Folded: CFrame, -- joint transform on the ground
	Inverse: CFrame, -- built wing axes -> model axes
	Back: number, -- sweep of the open wing
	Lag: number, -- trailing feathers follow the beat late
}
type Hand = {
	Name: string,
	Side: number,
	Rest: CFrame, -- wing axes of the arm it is hidden in
	Inverse: CFrame,
	Stow: number, -- angle between arm and hidden hand
	Bend: number,
}

export type Flight = {
	Height: number, -- studs above the ground
	Beat: number, -- wing beats per second
	Glide: number, -- 0 always flapping .. 1 long glides
	Tail: number, -- angle that lays the tail straight behind the body
	TailBend: number, -- the same for the further links
	Bird: boolean, -- two legs
	RestOpen: number, -- how far the wings open now and then while standing
	Neck: Vector3?, -- from the neck base to the head; long necks are stretched forward
	Span: number, -- from the body to the tip of one open wing
	Shoulder: number, -- height above the feet
	Segments: { Segment },
	Hands: { Hand },
	Air: number, -- 0 on the ground .. 1 cruising
	Speed: number, -- change of Air per second
	Climb: number, -- Speed without sudden changes: 1 climbing .. -1 braking
	Open: number, -- 0 folded .. 1 spread
	Phase: number, -- wing beat; 0 = wings up, pi = wings down
	Time: number,
}

local Flight = {}

local sin, cos, max, min, pi = math.sin, math.cos, math.max, math.min, math.pi
local rot = CFrame.Angles
local clamp = math.clamp

-- Per wing type (degrees). Folded = { back, up, pitch } per segment, Back = sweep when open, Stow = see Hand
type Kind = { Folded: { Vector3 }?, Back: { number }, Stow: number? }
local KINDS: { [string]: Kind } = {
	Feather = { Folded = { Vector3.new(80, 14, 82), Vector3.new(82, 2, 80), Vector3.new(84, -10, 78) }, Back = { 2, 22, 46 }, Stow = 180 },
	Bat = { Folded = { Vector3.new(80, 14, 82), Vector3.new(82, 2, 80) }, Back = { -2, 18 }, Stow = 180 },
	Moth = { Folded = { Vector3.new(58, 14, 24), Vector3.new(74, 4, 20) }, Back = { -8, 34 }, Stow = 180 },
	Fold = { Back = { 4 }, Stow = nil :: number? }, -- built with folded wings, hands differ
	Voxel = { Folded = { Vector3.new(80, 0, 78) }, Back = { 4 }, Stow = 0 },
}
local HAND_SWEEP = 0.22
-- Elevation of the first link and bend of the others as built by Features.Tail (degrees)
local TAILS: { [string]: { number } } = { Stub = { 0, 0 }, Curl = { 0, 0 }, Fan = { 110, 0 }, Straight = { 22, 12 }, Bushy = { 38, 12 }, Long = { 22, 28 }, Hair = { -18, -28 }, Voxel = { 35, 0 } }

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

function Flight.Read(rig: Rig.Rig, look: any, old: Flight?): Flight?
	local config = look.Flight
	if not config then
		return nil
	end
	local type_: string = look.Wings.Type or "Voxel"
	local kind = KINDS[type_]
	local tail = look.Tail or { Type = "Stub" }
	local straight = TAILS[tail.Type or "Voxel"]
	local angle: number = if tail.Type == "Fan" then straight[1] else tail.Angle or straight[1]
	-- first part of every group: its rotation is the wing's
	local first: { [string]: number } = {}
	for i, group in rig.PartGroup do
		local name = rig.Groups[group].Name
		first[name] = first[name] or i
	end
	local f: Flight = {
		Height = config.Height, Beat = config.Beat, Glide = config.Glide or 0,
		Tail = math.rad(angle), TailBend = math.rad(straight[2]),
		Bird = rig.Has.LegR == true, RestOpen = if type_ == "Moth" then 0.45 else 0,
		Segments = {}, Hands = {}, Span = 0, Shoulder = 0,
		Air = if old then old.Air else 0, Speed = if old then old.Speed else 0, Climb = 0, Open = if old then old.Open else 0,
		Phase = if old then old.Phase else 0, Time = if old then old.Time else math.random() * 9,
	}
	local neck = first.Neck
	if neck then
		f.Neck = rig.PartOffset[neck].Position * 2.2
	end
	for _, name in { "Wing", "Hand" } do
		local i = first[name .. "R"]
		if i then
			local size = rig.PartSize[i]
			f.Span += max(size.X, size.Y, size.Z) * 0.85
		end
	end
	local group = rig.PartGroup[first.WingR]
	while group > 0 do -- the root pivot is on the ground
		f.Shoulder += rig.Groups[group].Offset.Y
		group = rig.Groups[group].Parent
	end
	for side = -1, 1, 2 do
		local letter = if side == 1 then "R" else "L"
		for n, back in kind.Back do
			local name = (if n == 1 then "Wing" else "Wing" .. n) .. letter
			local axes = rig.PartOffset[first[name]].Rotation
			local folded = CFrame.identity
			if kind.Folded then
				local a = kind.Folded[n] * (pi / 180)
				folded = rot(0, -side * a.X, 0) * rot(0, 0, side * a.Y) * rot(a.Z, 0, 0) * axes:Inverse()
			else
				axes *= rot(0, 0, -side * pi / 2) -- a hanging plate: its Y axis is the length
			end
			table.insert(f.Segments, { Name = name, Side = side, Folded = folded, Inverse = axes:Inverse(), Back = math.rad(back), Lag = (n - 1) * 0.3 })
		end
		local arm = f.Segments[#f.Segments].Inverse
		for n = 1, 2 do
			local name = (if n == 1 then "Hand" else "Hand" .. n) .. letter
			local part = first[name]
			if part then
				local built = arm * rig.PartOffset[part].Rotation.RightVector
				local stow = if kind.Stow then math.rad(kind.Stow) else math.atan2(side * built.Z, built.X)
				local axes = rig.PartOffset[part].Rotation * rot(0, side * stow, 0)
				table.insert(f.Hands, { Name = name, Side = side, Rest = axes, Inverse = axes:Inverse(), Stow = stow, Bend = if kind.Stow == 0 then 0.6 else 1 })
			end
		end
	end
	return f
end

-- Critically damped: rises quickly, touches the ground gently.
function Flight.Step(f: Flight, dt: number, flying: boolean)
	local target, omega = if flying then 1 else -0.05, if flying then 3.6 else 4.2
	local offset = f.Air - target
	local decay = math.exp(-omega * dt)
	local temp = (f.Speed + offset * omega) * dt
	f.Speed = (f.Speed - temp * omega) * decay
	f.Air = target + (offset + temp) * decay
	if f.Air <= 0 then
		f.Air = 0
		f.Speed = max(0, f.Speed)
	end
	f.Climb += (clamp(f.Speed, -1, 1) - f.Climb) * (1 - math.exp(-9 * dt))
	f.Open = clamp(f.Open + (if flying or f.Air > 0.04 then 4 else -2.6) * dt, 0, 1)
	f.Time += dt
	if f.Open > 0 then
		local effort = math.abs(f.Climb)
		f.Phase = (f.Phase + dt * 2 * pi * f.Beat * (1 + 0.45 * effort)) % (2 * pi)
	else
		f.Phase = 0 -- the next take-off starts with a downstroke
	end
end

-- 0 standing .. 1 in the air: how much the flying pose replaces the walking one
function Flight.Weight(f: Flight): number
	return smooth(min(1, f.Air * 3))
end

-- lift: angle above the horizon, drag: speed of the beat (feathers and tips stay behind), sweep: pulls the wings back,
-- twist: leading edge up
function Flight.Wings(f: Flight, pose: Pose, open: number, lift: number, drag: number, sweep: number, twist: number)
	for _, s in f.Segments do
		local spread = rot(0, 0, s.Side * (lift + s.Lag * drag)) * rot(0, -s.Side * (s.Back + sweep), 0) * rot(twist, 0, 0) * s.Inverse
		pose[s.Name] = s.Folded:Lerp(spread, open)
	end
	for _, h in f.Hands do
		local swing = (h.Stow - HAND_SWEEP) * open - sweep * 1.4 * open
		pose[h.Name] = h.Rest * rot(0, 0, h.Side * drag * 0.55 * h.Bend * open) * rot(0, h.Side * swing, 0) * h.Inverse
	end
end

local function add(pose: Pose, name: string, cf: CFrame)
	pose[name] = (pose[name] or CFrame.identity) * cf
end

-- Adds the flying pose; h = height of the creature, bend = turning speed (-1 right .. 1 left). Returns the root transform.
function Flight.Apply(f: Flight, pose: Pose, h: number, bend: number): CFrame
	local open = smooth(f.Open)
	if f.Air <= 0 and f.Open <= 0 then
		pose.Neck = CFrame.identity
		local idle = f.RestOpen * (0.5 - 0.5 * cos(f.Time * 1.3))
		Flight.Wings(f, pose, idle, 0.9 * idle, 0, 0, 0)
		return CFrame.identity
	end
	local w = Flight.Weight(f)
	local climb, brake = max(0, f.Climb), max(0, -f.Climb) * w
	local effort = max(climb, brake)
	local glide = f.Glide * (1 - effort) * smooth(clamp(sin(f.Time * 1.15) * 1.6 + 0.3, 0, 1))

	local trail = smooth(min(1, f.Air))
	local height = trail * f.Height
	-- strong beats while climbing and braking; close to the ground the tips stay above it
	local up = 0.95 + 0.25 * effort
	local down = -min(0.85, 0.75 * math.asin(min(1, (f.Shoulder + height) / f.Span)))
	local beat = (up - down) / 2 * (1 - glide) * open
	local middle = (up + down) / 2 * (1 - glide) + 0.2 * glide
	local a = f.Phase
	local wave, speed = cos(a), sin(a) -- speed > 0: downstroke
	Flight.Wings(f, pose, open, middle + beat * wave, beat * speed, max(0, -speed) * beat * 0.3 + brake * 0.1, 0.06 - speed * beat * 0.28 + brake * 0.25)

	local pitch = w * ((if f.Bird then -0.24 else -0.1) * (1 - effort) + 0.16 * climb) + 0.45 * brake
	-- legs trail behind, before touching down they reach forward
	local tuck = w * (1 - 1.35 * brake)
	if f.Bird then
		local leg = CFrame.new(0, 0.05 * h * w, 0) * rot(-1.25 * tuck, 0, 0)
		add(pose, "LegR", leg)
		add(pose, "LegL", leg)
	else
		local front, back = CFrame.new(0, 0.05 * h * w, 0) * rot(-0.85 * tuck, 0, 0), CFrame.new(0, 0.04 * h * w, 0) * rot(-1.05 * tuck, 0, 0)
		add(pose, "LegFR", front)
		add(pose, "LegFL", front)
		add(pose, "LegBR", back)
		add(pose, "LegBL", back)
	end
	add(pose, "Head", rot(-pitch * 0.85, 0, 0))
	-- rudder: streams behind, steers, brakes when landing
	add(pose, "Tail", rot(f.Tail * trail * (1 - 0.35 * brake) + 0.3 * brake - speed * beat * 0.1 * w, bend * 0.3 * w, 0))
	local bendTail = rot(f.TailBend * trail * (1 - 0.35 * brake), 0, 0)
	add(pose, "Tail2", bendTail)
	add(pose, "Tail3", bendTail)
	local neck = f.Neck
	if neck then
		local stretched = rot(-1.05 * w * (1 - 0.7 * brake), 0, 0)
		local moved = CFrame.new(stretched * neck - neck)
		pose.Head *= moved
		pose.Neck = moved:Inverse() * stretched
	end
	-- the body sinks while the wings go up
	local bob = -wave * beat * 0.075 * h * w
	return CFrame.new(0, height + max(bob, -height) + 0.45 * h, 0) * rot(pitch, 0, clamp(bend * 1.8, -1, 1) * 0.5 * w) * CFrame.new(0, -0.45 * h, 0)
end

return Flight
