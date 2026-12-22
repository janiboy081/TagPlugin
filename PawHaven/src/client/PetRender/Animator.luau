--!strict
--[[
	Procedural animation: pure math, writes local joint transforms into a reused pose table.
	Conventions (creature faces -Z): +X rotation = nose up / leg forward / tail down, wings: +Z lifts the right one.
	All angles are radians, distances are fractions of the creature height.
]]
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

-- Is the creature blinking? Sleeping and showering pets keep their eyes shut.
function Animator.EyesClosed(s: State): boolean
	if s.ActionWeight > 0.5 and (s.Action == "Sleep" or s.Action == "Shower") then
		return true
	end
	local period = if s.Lazy then 2.6 else 3.7
	return (s.Time + s.Seed * 5) % period < (if s.Lazy then 0.24 else 0.13)
end

local function wings(pose: Pose, lift: number, sweep: number)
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

local function legs(pose: Pose, swing: number, phase: number)
	local a, b = sin(phase) * swing, sin(phase + pi) * swing
	pose.LegFL, pose.LegBR, pose.LegFR, pose.LegBL = rot(a, 0, 0), rot(a, 0, 0), rot(b, 0, 0), rot(b, 0, 0)
	pose.LegL, pose.LegR = rot(a, 0, 0), rot(b, 0, 0)
	for i = 1, 3 do
		local lift = sin(phase * 1.6 + i * 2.1) * swing * 0.5
		pose["Leg" .. i .. "R"] = rot(0, lift, max(0, lift) * 0.8)
		pose["Leg" .. i .. "L"] = rot(0, lift, min(0, lift) * 0.8)
	end
end

-- Locomotion and idle; returns the root transform (without world position).
local function base(s: State, pose: Pose): CFrame
	local t, move, phase, h = s.Time + s.Seed * 10, s.Move, s.Phase, s.Height
	local idle = 1 - move
	local slow = if s.Lazy then 0.6 else 1
	local breath = sin(t * 2.2 * slow)
	local gait = s.Gait
	local bodyY = breath * 0.008 * h * idle
	local bodyRot = CFrame.identity
	local root = CFrame.identity
	local hover = s.Hover + (s.HoverMove - s.Hover) * move
	if hover > 0 then
		hover += sin(t * 1.9) * 0.16 * min(1, hover)
	end

	-- look around now and then; lively pets tilt their head
	local glance = sin(t * 0.43 * slow) * max(0, sin(t * 0.31)) * 0.6 * idle
	local tilt = if s.Lazy then 0 else max(0, sin(t * 0.57 + 2) - 0.8) * 1.1 * idle
	local nod = breath * 0.025 * idle - (if s.Lazy then 0.07 * idle else 0)

	legs(pose, 0.62 * move, phase)
	chain(pose, TAIL, t * (if s.Lazy then 1.7 else 5.5) + phase * 0.3, (if s.Lazy then 0.16 else 0.26) + 0.1 * move)
	local twitch = max(0, sin(t * 0.9 + 1) - 0.93) * sin(t * 38) * 5 * idle
	local earFlop = abs(sin(phase)) * 0.16 * move
	pose.EarR = rot(-earFlop, 0, twitch - earFlop * 0.6)
	pose.EarL = rot(-earFlop, 0, earFlop * 0.6)
	pose.Mouth = CFrame.identity
	pose.Fin = rot(0, sin(t * 11) * 0.3, 0)
	arms(pose, rot(sin(phase) * 0.6 * move, 0, breath * 0.05), rot(-sin(phase) * 0.6 * move, 0, -breath * 0.05))
	wings(pose, breath * 0.05 + abs(sin(phase)) * 0.12 * move, 0)

	if gait == "walk" then
		bodyY += abs(sin(phase)) * 0.035 * h * move
		bodyRot = rot(sin(phase * 2) * 0.025 * move, 0, sin(phase) * 0.035 * move)
		nod += sin(phase * 2 + 0.6) * 0.05 * move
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
		wings(pose, sin(t * 3.1) * 0.3, move * 0.3)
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
	elseif gait == "fly" then
		-- folded wings hang down: raise them for flapping only while in the air
		wings(pose, move * (1.35 + sin(t * 15) * 0.6), 0)
		bodyRot = rot(-0.3 * move, 0, 0)
		pose.LegL, pose.LegR = rot(-0.9 * move, 0, 0), rot(-0.9 * move, 0, 0)
		nod += 0.25 * move
	elseif gait == "hover" then
		local beat = sin(t * (7 + 3 * move))
		wings(pose, beat * 0.55, 0.12)
		root = shift(-beat * 0.03 * h)
		bodyRot = rot(-0.2 * move, 0, 0)
		pose.LegL, pose.LegR = rot(-0.6, 0, 0), rot(-0.6, 0, 0)
		nod += 0.16 * move
	end
	pose.Body = shift(bodyY) * bodyRot
	pose.Head = rot(nod, glance, tilt)
	return shift(hover) * root
end

-- Adds the action on top. w fades in and out.
local function act(s: State, pose: Pose, w: number): CFrame
	local action, t, h = s.Action, s.ActionTime, s.Height
	local airborne = s.Hover > 0
	local landing = if airborne then -s.Hover * w else 0
	local function add(name: string, cf: CFrame)
		pose[name] = (pose[name] or CFrame.identity) * cf
	end
	local function crouch(drop: number, front: number, back: number)
		local down = shift(-drop * h * w)
		add("LegFL", down * rot(front * w, 0, 0))
		add("LegFR", down * rot(front * w, 0, 0))
		add("LegBL", down * rot(back * w, 0, 0))
		add("LegBR", down * rot(back * w, 0, 0))
	end

	if action == "Eat" or action == "Drink" then
		local rate = if action == "Eat" then 9 else 5
		add("Head", rot((-0.42 + sin(t * rate) * 0.09) * w, 0, 0))
		add("Mouth", rot(-abs(sin(t * rate)) * 0.35 * w, 0, 0))
		add("Body", rot(-0.1 * w, 0, 0))
	elseif action == "Sleep" then
		local snore = sin(t * 1.6)
		crouch(0.1, 1.15, 1.15)
		add("Body", shift((-0.1 + snore * 0.008) * h * w))
		add("Head", rot((-0.34 + snore * 0.03) * w, 0, 0.16 * w))
		add("Tail", rot(0.2 * w, 0.5 * w, 0))
		return shift(landing) * rot(0, 0, 0.04 * w)
	elseif action == "Shower" then
		local shake = max(0, sin(t * 1.5)) * sin(t * 34)
		add("Head", rot(0.14 * w, 0, shake * 0.22 * w))
		return rot(0, shake * 0.1 * w, shake * 0.12 * w)
	elseif action == "Play" then
		local jump = abs(sin(t * 4.2))
		add("Tail", rot(0, sin(t * 16) * 0.4 * w, 0))
		add("Head", rot(0.15 * w, 0, sin(t * 4.2) * 0.12 * w))
		wings(pose, sin(t * 14) * 0.5, 0)
		return shift(jump * 0.28 * h * w) * rot(0, turn(t, 3) * w, 0)
	elseif action == "Sit" or action == "Trick_sit" then
		if s.Gait == "walk" or s.Gait == "hop" then
			local down = shift(-0.1 * h * w)
			add("LegBL", down * rot(1.25 * w, 0, 0))
			add("LegBR", down * rot(1.25 * w, 0, 0))
			add("Body", shift(-0.035 * h * w) * rot(0.36 * w, 0, 0))
			add("Head", rot(-0.26 * w, 0, 0))
			add("Tail", rot(-0.3 * w, 0, 0))
		else
			add("Body", shift(-0.05 * h * w))
			add("Head", rot(0.12 * w, 0, 0))
		end
		return shift(landing)
	elseif action == "Trick_jump" then
		local cycle = (t % 1) / 0.8
		local arc = if cycle < 1 then 4 * cycle * (1 - cycle) else 0
		crouch(0, 0.5 * arc, -0.6 * arc)
		add("Body", rot((0.5 - min(cycle, 1)) * 0.5 * arc * w, 0, 0))
		wings(pose, 0.4 + sin(t * 18) * 0.5, 0)
		return shift(arc * 0.55 * h * w)
	elseif action == "Trick_spin" then
		add("Tail", rot(0, -0.5 * w, 0))
		return shift(abs(sin(t * pi)) * 0.1 * h * w) * rot(0, turn(t, 1) * w, 0)
	elseif action == "Trick_roll" then
		-- rolls around its own center; lifted while upside down, because the head is farther from the center than the feet
		local angle = turn(t, 1.5) * w
		local center = 0.42 * h
		crouch(0, 0.8, -0.8)
		return shift(landing + center + abs(sin(angle / 2)) * 0.2 * h) * rot(0, 0, angle) * shift(-center)
	elseif action == "Trick_dance" then
		local beat = t * 7
		add("Head", rot(0, sin(beat * 0.5) * 0.3 * w, sin(beat) * 0.2 * w))
		add("Tail", rot(0, sin(beat * 2) * 0.4 * w, 0))
		add("LegFL", rot(max(0, sin(beat)) * 0.9 * w, 0, 0))
		add("LegFR", rot(max(0, -sin(beat)) * 0.9 * w, 0, 0))
		arms(pose, rot(0, 0, (0.6 + sin(beat) * 0.5) * w), rot(0, 0, (-0.6 + sin(beat) * 0.5) * w))
		wings(pose, sin(beat * 2) * 0.5, 0)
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
