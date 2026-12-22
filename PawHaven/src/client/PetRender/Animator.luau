--!strict
--[[
	Procedural animation: pure math, writes local joint transforms into a reused pose table.
	Conventions (creature faces -Z): +X rotation = nose up / leg forward / tail down, wings: +Z lifts the right one.
	All angles are radians, distances are fractions of the creature height.
	Winged species fly while they move, see Flight.
]]
local Flight = require(script.Parent.Flight)

export type State = {
	Gait: string,
	Lazy: boolean,
	FlatFluke: boolean,
	Hover: number,
	HoverMove: number,
	Height: number,
	Seed: number,
	Time: number,
	Phase: number, -- walk cycle, advances with the distance covered
	Move: number, -- 0 standing .. 1 moving
	Action: string, -- last action, keeps its value while it fades out
	ActionWeight: number,
	ActionTime: number,
	ActionLeft: number?, -- seconds until the action ends; nil = open end
	Run: number?, -- 0 trotting .. 1 galloping
	Turn: number?, -- turning speed, -1 right .. 1 left
	Rest: number?, -- seconds of standing around; idle habits start after a while
	Reach: number?, -- how far the head bends down to the bowl (radians), see Props.Fit
	Fly: boolean?, -- plays with a toy that stays in the air
	Flight: Flight.Flight?, -- species that flies
}
export type Pose = { [string]: CFrame }

local Animator = {}

local sin, cos, abs, max, min, pi = math.sin, math.cos, math.abs, math.max, math.min, math.pi
local rot = CFrame.Angles

local function shift(y: number): CFrame
	return CFrame.new(0, y, 0)
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Full turn per `period`, resting briefly in between; 0 at the start and the end of each cycle.
local function turn(time: number, period: number): number
	return smooth(min(1, (time % period) / (period * 0.85))) * 2 * pi
end

-- 0..1..0 bump between from and to
local function bump(x: number, from: number, to: number): number
	return if x <= from or x >= to then 0 else sin((x - from) / (to - from) * pi)
end

-- Eases from 0 to 1 between from and to
local function ramp(x: number, from: number, to: number): number
	return smooth(math.clamp((x - from) / (to - from), 0, 1))
end

-- Meals: the food arrives, a few bites with chewing in between, a happy end.
Animator.MEAL_INTRO = 0.6
Animator.BITE = 1
local FINALE = 0.8

-- How deep the head is in the bowl, 0..1
function Animator.Dip(s: State): number
	local t = s.ActionTime - Animator.MEAL_INTRO
	if t < 0 or (s.ActionLeft or 99) < FINALE then
		return 0
	end
	local x = (t % Animator.BITE) / Animator.BITE
	return ramp(x, 0, 0.25) * (1 - ramp(x, 0.6, 0.8))
end

-- Bites taken so far
function Animator.Bites(s: State): number
	return max(0, math.floor((s.ActionTime - Animator.MEAL_INTRO) / Animator.BITE + 0.6))
end

-- Play: crouch in front of the toy, chase it in a circle, jump after it.
local PLAY = 5
local CHASE_FROM, CHASE_TO, JUMP_TO = 1, 3.3, 4.3
local TOY_LEAD = 1.15 -- radians the toy is ahead of the pet

local function playRadius(h: number): number
	return max(1, min(0.8 * h, 2.2))
end

local function onCircle(radius: number, a: number): Vector3
	return Vector3.new(radius * (1 - cos(a)), 0, -radius * sin(a))
end

local function chase(t: number): number
	return ramp(t % PLAY, CHASE_FROM, CHASE_TO) * 2 * pi
end

-- Center of the toy relative to the pet's place on the ground, and its spin.
function Animator.Toy(s: State, size: number): (Vector3, number)
	local h, t = s.Height, s.ActionTime % PLAY
	local a = chase(t)
	local at = onCircle(playRadius(h), a + TOY_LEAD)
	local running = bump(t, CHASE_FROM, CHASE_TO)
	local toss = bump(t, CHASE_TO, JUMP_TO)
	local y = size * 0.5 + abs(sin(t * 9)) * 0.3 * h * running + toss * 1.15 * h
	if s.Fly then
		y += (0.55 + sin(t * 2.4) * 0.08) * h * (1 - toss * 0.4)
	elseif t < CHASE_FROM then
		y += abs(sin(t * 12)) * 0.05 * h
	end
	-- tossed towards the pet, which jumps below it
	return at * (1 - toss * 0.55) + Vector3.new(0, y, 0), a * 2.5 + toss * 5
end

-- Is the creature blinking? Sleeping, showering and stroked pets keep their eyes shut.
function Animator.EyesClosed(s: State): boolean
	if s.ActionWeight > 0.5 then
		if s.Action == "Sleep" or s.Action == "Shower" or s.Action == "Stroke" then
			return true
		elseif (s.Action == "Eat" or s.Action == "Drink") and (s.ActionLeft or 99) < FINALE then
			return true
		end
	end
	local period = if s.Lazy then 2.6 else 3.7
	return (s.Time + s.Seed * 5) % period < (if s.Lazy then 0.24 else 0.13)
end

-- Wings on the ground; `open` unfolds those of flying species
local function wings(s: State, pose: Pose, lift: number, sweep: number, open: number?)
	if s.Flight then
		if (open or 0) > 0 then
			Flight.Wings(s.Flight, pose, max(open or 0, s.Flight.Open), max(0.05, lift), 0, sweep, 0)
		end
		return
	end
	pose.WingR = rot(0, -sweep, lift)
	pose.WingL = rot(0, sweep, -lift)
end

local function arms(pose: Pose, right: CFrame, left: CFrame)
	pose.ArmR = right
	pose.ArmL = left
end

local function chain(pose: Pose, names: { string }, time: number, amount: number, vertical: boolean?)
	for i, name in names do
		local a = sin(time - i * 0.9) * amount
		pose[name] = if vertical then rot(a, 0, 0) else rot(0, a, 0)
	end
end

local TAIL = { "Tail", "Tail2", "Tail3", "Tail4" }
local SEGMENTS = { "Seg1", "Seg2", "Seg3", "Seg4", "Seg5" }

-- Trot: diagonal pairs, almost a four-beat walk when slow. Gallop: front pair and back pair. A foot is lifted while it
-- swings forward and pushes on the ground while it moves back.
local function legs(pose: Pose, move: number, run: number, phase: number, h: number)
	local late = (1 - move) * 0.5 * pi
	local swing, reach = 0.6 * move, 0.92 * move
	local function leg(trot: number, gallop: number): CFrame
		local angle = sin(phase + trot) * swing * (1 - run) + sin(phase + gallop) * reach * run
		local lift = max(0, cos(phase + trot)) * (1 - run) + max(0, cos(phase + gallop)) * run
		return CFrame.new(0, lift * 0.055 * h * move, 0) * rot(angle, 0, 0)
	end
	pose.LegFL, pose.LegFR = leg(0, 0), leg(pi, -0.55)
	pose.LegBR, pose.LegBL = leg(late, pi - 0.25), leg(pi + late, pi - 0.8)
	pose.LegL, pose.LegR = leg(0, 0), leg(pi, pi)
	for i = 1, 3 do
		local lift = sin(phase * 1.6 + i * 2.1) * swing * 0.5
		pose["Leg" .. i .. "R"] = rot(0, lift, max(0, lift) * 0.8)
		pose["Leg" .. i .. "L"] = rot(0, lift, min(0, lift) * 0.8)
	end
end

local function add(pose: Pose, name: string, cf: CFrame)
	pose[name] = (pose[name] or CFrame.identity) * cf
end

local function crouch(pose: Pose, drop: number, front: number, back: number)
	local down = shift(-drop)
	for _, side in { "L", "R" } do
		add(pose, "LegF" .. side, down * rot(front, 0, 0))
		add(pose, "LegB" .. side, down * rot(back, 0, 0))
	end
end

-- Little habits of waiting pets, a different one every few seconds: { gaits with four legs, all others }
local HABITS = { { "Sit", "Stretch", "Scratch", "Sniff", "Yawn", "Shake" }, { "Yawn", "Shake", "Hop", "Look" } }
local HABIT_EVERY, HABIT_TIME = 7, 3.2

-- Name of the current habit and its progress 0..1
function Animator.Habit(s: State): (string?, number)
	local rest = (s.Rest or 0) - 3 - s.Seed * 4
	if rest < 0 or s.ActionWeight > 0.05 then
		return nil, 0
	end
	local x = (rest % HABIT_EVERY) / HABIT_TIME
	if x >= 1 then
		return nil, 0
	end
	local list = HABITS[if s.Gait == "walk" or s.Gait == "hop" then 1 else 2]
	-- whole steps through the list: never the same habit twice in a row
	return list[(math.floor(rest / HABIT_EVERY) + math.floor(s.Seed * 97)) % #list + 1], x
end

local function habit(s: State, pose: Pose): CFrame
	local name, x = Animator.Habit(s)
	if not name then
		return CFrame.identity
	end
	local h, t = s.Height, x * HABIT_TIME
	local w = min(1, x * 6, (1 - x) * 6)
	w = smooth(w) * (1 - s.Move)
	if name == "Sit" then
		for _, side in { "L", "R" } do
			add(pose, "LegB" .. side, shift(-0.1 * h * w) * rot(1.25 * w, 0, 0))
		end
		add(pose, "Body", shift(-0.035 * h * w) * rot(0.34 * w, 0, 0))
		add(pose, "Head", rot(-0.2 * w, 0, sin(t * 1.8) * 0.2 * w))
	elseif name == "Stretch" then
		crouch(pose, 0, 0.75 * w, -0.2 * w)
		add(pose, "Body", shift(-0.05 * h * w) * rot(-0.26 * w, 0, 0))
		add(pose, "Head", rot(0.42 * w, 0, 0))
		add(pose, "Mouth", rot(-0.35 * w, 0, 0))
		add(pose, "Tail", rot(-0.4 * w, 0, 0))
	elseif name == "Scratch" then
		local kick = sin(t * 26) * 0.22
		add(pose, "LegBR", rot((1.35 + kick) * w, 0, 0.35 * w))
		add(pose, "LegBL", shift(-0.05 * h * w) * rot(0.7 * w, 0, 0))
		add(pose, "Body", rot(0.2 * w, 0, 0.1 * w))
		add(pose, "Head", rot(-0.05 * w, -0.35 * w, (-0.4 + kick * 0.25) * w))
	elseif name == "Sniff" then
		add(pose, "Body", rot(-0.12 * w, 0, 0))
		add(pose, "Head", rot((-0.6 + sin(t * 17) * 0.04) * w, sin(t * 2) * 0.35 * w, 0))
	elseif name == "Yawn" then
		local open = bump(x, 0.15, 0.85)
		add(pose, "Head", rot(0.3 * open, 0, 0.06 * open))
		add(pose, "Mouth", rot(-0.75 * open, 0, 0))
	elseif name == "Shake" then
		local shake = sin(t * 30) * bump(x, 0.1, 0.6)
		add(pose, "Head", rot(0, shake * 0.12, shake * 0.3))
		add(pose, "Body", rot(0, 0, -shake * 0.1))
		add(pose, "EarR", rot(0, 0, shake * 0.5))
		add(pose, "EarL", rot(0, 0, shake * 0.5))
	elseif name == "Hop" then
		return shift(abs(sin(t * 5)) * 0.12 * h * bump(x, 0, 0.75))
	elseif name == "Look" then
		add(pose, "Head", rot(0.1 * w, sin(t * 2) * 0.6 * w, 0.12 * w))
	end
	return CFrame.identity
end

-- Locomotion and idle; returns the root transform (without world position).
local function base(s: State, pose: Pose): CFrame
	local flight = s.Flight
	local air = if flight then Flight.Weight(flight) else 0
	local t, move, phase, h = s.Time + s.Seed * 10, s.Move * (1 - air), s.Phase, s.Height
	local idle = (1 - s.Move) * (1 - air)
	local slow = if s.Lazy then 0.6 else 1
	local breath = sin(t * 2.2 * slow)
	local gait = s.Gait
	local bodyY = breath * 0.008 * h * idle
	local bodyRot = CFrame.identity
	local root = CFrame.identity
	local run, bend = (s.Run or 0) * move, (s.Turn or 0) * max(move, air)
	-- busy pets do not look around
	local calm = idle * (1 - s.ActionWeight)
	local hover = s.Hover + (s.HoverMove - s.Hover) * move
	if hover > 0 then
		hover += sin(t * 1.9) * 0.16 * min(1, hover)
	end

	-- look around now and then; lively pets tilt their head
	local glance = sin(t * 0.43 * slow) * max(0, sin(t * 0.31)) * 0.6 * calm
	local tilt = if s.Lazy then 0 else max(0, sin(t * 0.57 + 2) - 0.8) * 1.1 * calm
	local nod = breath * 0.025 * idle - (if s.Lazy then 0.07 * idle else 0)

	legs(pose, move, run, phase, h)
	chain(pose, TAIL, t * (if s.Lazy then 1.7 else 5.5) + phase * 0.3, ((if s.Lazy then 0.16 else 0.26) + 0.1 * move) * (1 - 0.7 * air))
	local twitch = max(0, sin(t * 0.9 + 1) - 0.93) * sin(t * 38) * 5 * idle
	local earFlop = abs(sin(phase)) * 0.16 * move
	pose.EarR = rot(-earFlop - 0.25 * run, 0, twitch - earFlop * 0.6)
	pose.EarL = rot(-earFlop - 0.25 * run, 0, earFlop * 0.6)
	pose.Mouth = CFrame.identity
	pose.Fin = rot(0, sin(t * 11) * 0.3, 0)
	arms(pose, rot(sin(phase) * 0.6 * move, 0, breath * 0.05), rot(-sin(phase) * 0.6 * move, 0, -breath * 0.05))
	wings(s, pose, breath * 0.05 + abs(sin(phase)) * 0.12 * move, 0)

	if gait == "walk" then
		-- trot bobs twice per stride, gallop leaps once and rocks from the back to the front legs
		local trot = move - run
		bodyY += abs(sin(phase)) * 0.035 * h * trot
		bodyRot = rot(sin(phase * 2) * 0.025 * trot - sin(phase + 0.5) * 0.12 * run, 0, sin(phase) * 0.035 * trot)
		root = shift(max(0, sin(phase - 0.6)) * 0.13 * h * run)
		nod += sin(phase * 2 + 0.6) * 0.05 * trot + sin(phase + 0.2) * 0.1 * run
		add(pose, "Tail", rot(-0.25 * run, 0, 0))
	elseif gait == "hop" then
		local arc = abs(sin(phase * 0.5))
		root = shift(arc * 0.24 * h * move)
		bodyRot = rot(cos(phase * 0.5) * (if sin(phase * 0.5) >= 0 then 1 else -1) * 0.22 * move, 0, 0)
		local stretch = (arc - 0.35) * move
		pose.LegFL, pose.LegFR = rot(stretch * 0.9, 0, 0), rot(stretch * 0.9, 0, 0)
		pose.LegBL, pose.LegBR = rot(-stretch * 1.1, 0, 0), rot(-stretch * 1.1, 0, 0)
	elseif gait == "waddle" then
		root = rot(0, sin(phase) * 0.08 * move, sin(phase) * 0.13 * move)
		bodyY += abs(cos(phase)) * 0.03 * h * move
	elseif gait == "scuttle" then
		root = shift(abs(sin(phase * 1.6)) * 0.03 * h * move) * rot(0, sin(phase * 0.5) * 0.12 * move, 0)
		local snap = max(0, sin(t * 1.4)) * 0.3
		arms(pose, rot(0, 0, snap + sin(phase) * 0.2 * move), rot(0, 0, -snap * 0.7 + sin(phase) * 0.2 * move))
	elseif gait == "slither" then
		chain(pose, SEGMENTS, t * 1.4 + phase * 0.8, 0.12 + 0.26 * move)
		root = rot(0, sin(phase * 0.8 + 0.6) * 0.14 * move, 0)
		bodyRot = rot(breath * 0.03, 0, sin(t * 0.9) * 0.05)
	elseif gait == "swim" then
		local stroke = t * 3 + phase * 0.7
		chain(pose, TAIL, stroke, 0.2 + 0.2 * move, s.FlatFluke)
		root = if s.FlatFluke then rot(sin(stroke) * 0.07 * (0.5 + move), 0, 0) else rot(0, sin(stroke + 1) * 0.08 * (0.5 + move), sin(t * 1.3) * 0.05)
		wings(s, pose, sin(t * 3.1) * 0.3, move * 0.3)
	elseif gait == "float" then
		bodyRot = rot(-0.14 * move, 0, sin(t * 1.3) * 0.05)
		arms(pose, rot(0, 0, sin(t * 2.2) * 0.35), rot(0, 0, -sin(t * 2.2 + 0.7) * 0.35))
		for i = 1, 6 do
			local a = (i * 60 - 30) * pi / 180
			local curl = sin(t * 2.4 + i * 1.7 + phase * 0.6) * 0.24 - 0.35 * move
			-- lift each arm around the axis perpendicular to its direction
			pose["Arm" .. i] = CFrame.fromAxisAngle(Vector3.new(cos(a), 0, -sin(a)), -curl)
		end
		chain(pose, TAIL, t * 2.2, 0.2)
	end
	pose.Body = shift(bodyY) * bodyRot
	-- into the curve: the head looks ahead, the body leans, the tail swings out
	pose.Head = rot(nod, glance + bend * 0.45, tilt)
	add(pose, "Tail", rot(0, bend * 0.5, 0))
	root = shift(hover) * rot(0, 0, bend * 0.16) * root * habit(s, pose)
	return if flight then Flight.Apply(flight, pose, h, bend) * root else root
end

-- Adds the action on top. w fades in and out.
local function act(s: State, pose: Pose, w: number): CFrame
	local action, t, h = s.Action, s.ActionTime, s.Height
	local airborne = s.Hover > 0
	local landing = if airborne then -s.Hover * w else 0
	local function put(name: string, cf: CFrame)
		add(pose, name, cf)
	end

	if action == "Eat" or action == "Drink" then
		local dip = Animator.Dip(s) * w
		local up = 1 - dip
		local finale = if (s.ActionLeft or 99) < FINALE then w else 0
		local waiting = if t < Animator.MEAL_INTRO then w else 0
		local eating = if finale > 0 or waiting > 0 then 0 else w
		local rate = if action == "Eat" then 20 else 13
		local reach = s.Reach or 0.6
		-- bends down on the front legs; creatures without a neck tip over as a whole
		crouch(pose, 0, 0.3 * dip, 0)
		put("Body", shift(-0.03 * h * dip) * rot(-0.35 * reach * dip, 0, 0))
		put("Head", rot(-0.65 * reach * dip + sin(t * rate) * 0.05 * dip, 0, sin(t * 11) * 0.05 * up * eating))
		-- snapping in the bowl, chewing above it
		put("Mouth", rot(-abs(sin(t * rate * (if dip > 0.5 then 1 else 0.6))) * (0.5 * dip + 0.22 * up) * eating, 0, 0))
		put("Tail", rot(0, sin(t * 15) * 0.3 * (waiting + finale), 0))
		-- looks forward to the food, licks its lips and hops afterwards
		put("Head", rot(0.2 * waiting + 0.16 * finale, 0, sin(t * 9) * 0.14 * finale))
		return shift(landing + abs(sin(t * 8)) * 0.09 * h * (waiting + finale))
	elseif action == "Sleep" then
		local snore = sin(t * 1.6)
		crouch(pose, 0.1 * h * w, 1.15 * w, 1.15 * w)
		put("Body", shift((-0.1 + snore * 0.008) * h * w))
		put("Head", rot((-0.34 + snore * 0.03) * w, 0, 0.16 * w))
		put("Tail", rot(0.2 * w, 0.5 * w, 0))
		return shift(landing) * rot(0, 0, 0.04 * w)
	elseif action == "Shower" then
		local shake = max(0, sin(t * 1.5)) * sin(t * 34)
		put("Head", rot(0.14 * w, 0, shake * 0.22 * w))
		return rot(0, shake * 0.1 * w, shake * 0.12 * w)
	elseif action == "Play" then
		local x = t % PLAY
		local ready = ramp(x, 0, 0.25) * (1 - ramp(x, 0.85, CHASE_FROM + 0.1)) * w
		local running = min(1, bump(x, CHASE_FROM, CHASE_TO) * 1.6) * w
		local jump = bump(x, CHASE_TO + 0.1, JUMP_TO) * w
		local proud = ramp(x, JUMP_TO, JUMP_TO + 0.1) * (1 - ramp(x, PLAY - 0.15, PLAY)) * w
		-- play bow: chest down, bottom up and wiggling
		crouch(pose, 0, 0.85 * ready, -0.15 * ready)
		put("Body", shift(-0.05 * h * ready) * rot(-0.3 * ready, 0, sin(t * 17) * 0.07 * ready))
		put("Head", rot(0.35 * ready - 0.12 * running + 0.4 * jump, 0, sin(t * 10) * 0.2 * proud))
		put("Tail", rot(0, sin(t * 18) * 0.45 * w, 0))
		if running > 0 then
			local stride = t * 15
			for name, offset in { LegFL = 0, LegFR = -0.55, LegBL = pi - 0.8, LegBR = pi - 0.25, LegL = 0, LegR = pi } :: { [string]: number } do
				put(name, rot(sin(stride + offset) * 0.85 * running, 0, 0))
			end
			put("Body", shift(max(0, sin(stride)) * 0.05 * h * running) * rot(-sin(stride + 0.5) * 0.1 * running, 0, 0))
		end
		-- jump: front paws reach for the toy
		put("LegFL", rot(1.1 * jump, 0, 0))
		put("LegFR", rot(1.1 * jump, 0, 0))
		put("LegBL", rot(-0.6 * jump, 0, 0))
		put("LegBR", rot(-0.6 * jump, 0, 0))
		put("Body", rot(0.4 * jump, 0, 0))
		put("Mouth", rot(-0.6 * jump, 0, 0))
		arms(pose, rot(0, 0, 0.9 * jump + sin(t * 9) * 0.3 * w), rot(0, 0, -0.9 * jump + sin(t * 9) * 0.3 * w))
		if jump + proud > 0.01 then
			wings(s, pose, (0.6 + sin(t * 16) * 0.5) * max(jump, proud), 0, max(jump, proud))
		end
		local a = chase(t)
		local up = jump * 0.5 * h + abs(sin(t * 8)) * 0.09 * h * proud
		return CFrame.new(onCircle(playRadius(h), a) * w + Vector3.new(0, up, 0)) * rot(0, -a, 0) * rot(0, 0, -0.14 * running)
	elseif action == "Stroke" then
		-- presses its head into the hand, leans against it, wags and drums with a hind leg
		local speed = if s.Lazy then 0.7 else 1
		local sway = sin(t * 3.4 * speed)
		crouch(pose, 0.02 * h * w, 0, 0)
		put("Body", shift(-0.02 * h * w) * rot((0.05 + sin(t * 6.8 * speed) * 0.02) * w, 0, sway * 0.07 * w))
		put("Head", rot((0.2 + sin(t * 6.8 * speed) * 0.07) * w, sway * 0.14 * w, sway * 0.24 * w))
		put("EarR", rot(-0.3 * w, 0, -0.35 * w))
		put("EarL", rot(-0.3 * w, 0, 0.35 * w))
		put("Tail", rot(0, sin(t * 14 * speed) * 0.4 * w, 0))
		if s.Gait == "walk" or s.Gait == "hop" then
			put("LegBR", rot((0.25 + sin(t * 24) * 0.2) * bump(t % 2.2, 0.8, 2) * w, 0, 0))
		end
		arms(pose, rot(0, 0, sin(t * 7) * 0.3 * w), rot(0, 0, -sin(t * 7) * 0.3 * w))
		wings(s, pose, (0.12 + sin(t * 7) * 0.12) * w, 0, (0.14 + sin(t * 7) * 0.08) * w)
		return shift(landing * 0.6) * rot(0, 0, sway * 0.05 * w)
	elseif action == "Sit" or action == "Trick_sit" then
		if s.Gait == "walk" or s.Gait == "hop" then
			local down = shift(-0.1 * h * w)
			put("LegBL", down * rot(1.25 * w, 0, 0))
			put("LegBR", down * rot(1.25 * w, 0, 0))
			put("Body", shift(-0.035 * h * w) * rot(0.36 * w, 0, 0))
			put("Head", rot(-0.26 * w, 0, 0))
			put("Tail", rot(-0.3 * w, 0, 0))
		else
			put("Body", shift(-0.05 * h * w))
			put("Head", rot(0.12 * w, 0, 0))
		end
		return shift(landing)
	elseif action == "Trick_jump" then
		local cycle = (t % 1) / 0.8
		local arc = if cycle < 1 then 4 * cycle * (1 - cycle) else 0
		crouch(pose, 0, 0.5 * arc * w, -0.6 * arc * w)
		put("Body", rot((0.5 - min(cycle, 1)) * 0.5 * arc * w, 0, 0))
		wings(s, pose, 0.4 + sin(t * 18) * 0.5, 0, w)
		return shift(arc * 0.55 * h * w)
	elseif action == "Trick_spin" then
		put("Tail", rot(0, -0.5 * w, 0))
		return shift(abs(sin(t * pi)) * 0.1 * h * w) * rot(0, turn(t, 1) * w, 0)
	elseif action == "Trick_roll" then
		-- rolls around its own center; lifted while upside down, because the head is farther from the center than the feet
		local angle = turn(t, 1.5) * w
		local center = 0.42 * h
		crouch(pose, 0, 0.8 * w, -0.8 * w)
		return shift(landing + center + abs(sin(angle / 2)) * 0.2 * h) * rot(0, 0, angle) * shift(-center)
	elseif action == "Trick_dance" then
		local beat = t * 7
		put("Head", rot(0, sin(beat * 0.5) * 0.3 * w, sin(beat) * 0.2 * w))
		put("Tail", rot(0, sin(beat * 2) * 0.4 * w, 0))
		put("LegFL", rot(max(0, sin(beat)) * 0.9 * w, 0, 0))
		put("LegFR", rot(max(0, -sin(beat)) * 0.9 * w, 0, 0))
		arms(pose, rot(0, 0, (0.6 + sin(beat) * 0.5) * w), rot(0, 0, (-0.6 + sin(beat) * 0.5) * w))
		wings(s, pose, sin(beat * 2) * 0.5, 0, 0.8 * w)
		return shift(abs(sin(beat)) * 0.08 * h * w) * rot(0, sin(beat * 0.5) * 0.45 * w, sin(beat) * 0.12 * w)
	end
	return CFrame.identity
end

function Animator.Pose(s: State, pose: Pose): CFrame
	local root = base(s, pose)
	if s.ActionWeight > 0.001 then
		root *= act(s, pose, smooth(s.ActionWeight))
	end
	return root
end

-- Eggs float beside the owner and wobble more the closer they are to hatching.
function Animator.EggPose(time: number, progress: number): CFrame
	local burst = max(0, sin(time * 1.7)) ^ 3
	local wobble = sin(time * 22) * burst * (0.05 + 0.2 * progress)
	return shift(1.5 + sin(time * 1.8) * 0.16) * rot(wobble * 0.5, sin(time * 0.6) * 0.3, wobble)
end

return Animator
