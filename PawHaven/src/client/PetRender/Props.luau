--!strict
--[[
	Things pets use while they act: a bowl with the food that is eaten bite by bite, or the toy they chase.
	Props belong to one action and live inside the pet model; the controller moves them with its bulk move.
]]
local Animator = require(script.Parent.Animator)
local PropModels = require(script.Parent.PropModels)
local Rig = require(script.Parent.Rig)

local Props = {}

local CRUMBS = 5
local GRAVITY = 16
local DEFAULT_ITEM: { [string]: string } = { Eat = "kibble", Drink = "food_water", Play = "toy_ball" }

type Piece = { Part: BasePart, Size: Vector3, Offset: CFrame }
type Crumb = { Part: BasePart, From: Vector3, Velocity: Vector3, Age: number }

export type Prop = {
	Kind: string,
	Fly: boolean, -- toy that stays in the air
	Bites: number,
	Pieces: { Piece }, -- food or toy
	Bowl: { Piece },
	Crumbs: { Crumb },
	Spot: Vector3, -- where the mouth meets the food, relative to the pet's place on the ground
	Size: number,
	Total: number, -- bites until the bowl is empty; 0 = refills
	Scale: number,
	Step: (self: Prop, base: CFrame, anim: Animator.State, dt: number, parts: { BasePart }, cframes: { CFrame }, count: number) -> number,
	Destroy: (self: Prop) -> (),
}

local Prop = {}
Prop.__index = Prop

local function newPart(parent: Instance, spec: PropModels.Spec, size: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = "Prop"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = spec.Color
	part.Transparency = spec.Transparency or 0
	if spec.Shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif spec.Shape == "Sphere" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Size = size
	part.Parent = parent
	return part
end

local function pieces(parent: Instance, specs: { PropModels.Spec }, size: number): { Piece }
	local out = {}
	for _, spec in specs do
		local full = spec.Size * size
		table.insert(out, { Part = newPart(parent, spec, full), Size = full, Offset = CFrame.new(spec.At * size) * spec.Rotation })
	end
	return out
end

-- Finds out how far this creature has to bend to reach a bowl on the ground. Returns the angle for Animator.State.Reach
-- and the distance from its center to the mouth while it stands.
function Props.Fit(rig: Rig.Rig, anim: Animator.State): (number, number)
	local reach = 0.3
	local front = 1
	for step = 0, 11 do
		reach = 0.3 + step * 0.1
		local mouth = Props.Spot(rig, anim, if step == 0 then 0 else reach)
		if step == 0 then
			front = math.max(0.4, -mouth.Z)
		elseif mouth.Y <= 0.14 * rig.Height + 0.12 then
			break
		end
	end
	return reach, front
end

-- Mouth position in the deepest moment of a bite, relative to the pet's place on the ground
function Props.Spot(rig: Rig.Rig, anim: Animator.State, reach: number): Vector3
	local still = table.clone(anim)
	still.Time, still.Seed, still.Phase, still.Move, still.Rest, still.Turn = 0, 0, 0, 0, 0, 0
	still.Action, still.ActionWeight, still.ActionTime = "Eat", 1, Animator.MEAL_INTRO + Animator.BITE * 0.4
	still.ActionLeft, still.Reach, still.Height, still.Flight = nil, reach, rig.Height, nil
	local pose: Animator.Pose = {}
	Rig.Solve(rig, Animator.Pose(still, pose), pose, 1, {}, {}, 0)
	return Rig.Mouth(rig)
end

local function newProp(kind: string, size: number, spot: Vector3): Prop
	return setmetatable({
		Kind = kind, Fly = false, Bites = 0, Pieces = {}, Bowl = {}, Crumbs = {}, Spot = spot, Size = size, Total = 0, Scale = 1,
	}, Prop) :: any
end

-- The prop of an action, nil if it has none
function Props.For(action: string, itemId: string?, rig: Rig.Rig, anim: Animator.State, details: boolean): Prop?
	local default = DEFAULT_ITEM[action]
	if not default then
		return nil
	end
	local id = if itemId and PropModels.Has(itemId) then itemId else default
	local height = rig.Height
	if action == "Play" then
		local toy = newProp(action, math.clamp(height * 0.3, 0.55, 1), Vector3.zero)
		toy.Pieces = pieces(rig.Model, PropModels.Get(id), toy.Size)
		toy.Fly = PropModels.Flies(id)
		return toy
	end

	local spot = Props.Spot(rig, anim, anim.Reach or 0.6)
	local radius = math.clamp(height * 0.2, 0.4, 0.75)
	-- creatures with a long neck or a high mouth get a stand below the bowl
	local rim = math.max(0.22, spot.Y - 0.08)
	local meal = newProp(action, radius * 1.75, Vector3.new(spot.X, rim, spot.Z - radius * 0.25))
	meal.Bowl = pieces(rig.Model, PropModels.Bowl(radius, rim), 1)
	meal.Pieces = pieces(rig.Model, PropModels.Get(id), if action == "Drink" then radius * 2 else meal.Size)
	local left = anim.ActionLeft
	meal.Total = if left then math.max(1, math.floor((left - Animator.MEAL_INTRO) / Animator.BITE)) else 0
	if details then
		local color = PropModels.CrumbColor(id)
		for i = 1, CRUMBS do
			local part = newPart(rig.Model, { Shape = "Sphere", Size = Vector3.one, At = Vector3.zero, Rotation = CFrame.identity, Color = color }, Vector3.one * (0.07 + i % 3 * 0.025))
			part.Transparency = 1
			table.insert(meal.Crumbs, { Part = part, From = Vector3.zero, Velocity = Vector3.zero, Age = 9 })
		end
	end
	return meal
end

function Prop:Destroy()
	for _, list in { self.Pieces, self.Bowl, self.Crumbs } :: { { any } } do
		for _, piece in list do
			piece.Part:Destroy()
		end
	end
end

-- base: the pet's place on the ground. Returns the new bulk move count.
function Prop:Step(base: CFrame, anim: Animator.State, dt: number, parts: { BasePart }, cframes: { CFrame }, count: number): number
	local function place(list: { Piece }, at: CFrame, scale: number)
		for _, piece in list do
			count += 1
			parts[count] = piece.Part
			cframes[count] = at * CFrame.new(piece.Offset.Position * scale) * piece.Offset.Rotation
		end
	end
	local function resize(list: { Piece }, scale: number)
		for _, piece in list do
			piece.Part.Size = piece.Size * scale
		end
	end
	-- props pop up and shrink away together with the action
	local shown = math.max(0.05, math.min(1, anim.ActionWeight * 1.3))

	if self.Kind == "Play" then
		local at, spin = Animator.Toy(anim, self.Size)
		if self.Scale ~= shown then
			self.Scale = shown
			resize(self.Pieces, shown)
		end
		local turn = if self.Fly then CFrame.Angles(0, spin, 0) else CFrame.Angles(-spin, spin * 0.3, 0)
		place(self.Pieces, base * CFrame.new(at) * turn, shown)
		return count
	end

	local t = anim.ActionTime
	local bites = Animator.Bites(anim)
	if (anim.ActionLeft or 99) <= 0 then
		bites = self.Bites
	end
	local spot: Vector3 = self.Spot
	if bites > self.Bites then
		self.Bites = bites
		for i, crumb in self.Crumbs :: { Crumb } do
			local a = bites * 2.1 + i * 2 * math.pi / CRUMBS
			crumb.Age = 0
			crumb.From = spot + Vector3.new(0, 0.08, 0)
			crumb.Velocity = Vector3.new(math.sin(a) * 1.5, 3 + i % 3 * 0.7, math.cos(a) * 1.5)
			crumb.Part.Transparency = 0
		end
	end
	-- an endless bowl (feeding station) is filled again after four bites
	local eaten = if self.Total > 0 then math.min(1, bites / self.Total) else bites % 4 / 4
	local drink = self.Kind == "Drink"
	local rest = shown * (if drink then 1 - eaten * 0.35 else 1 - eaten * 0.85)
	if self.Total > 0 and eaten >= 1 then
		rest = 0.02
	end
	local scale = self.Scale + (rest - self.Scale) * (1 - math.exp(-14 * dt))
	if math.abs(scale - self.Scale) > 1e-3 then
		self.Scale = scale
		resize(self.Pieces, scale)
	end
	resize(self.Bowl, if shown < 1 then shown else 1)
	-- the food drops into the bowl
	local fall = math.clamp(t / (Animator.MEAL_INTRO * 0.8), 0, 1)
	local drop = if drink then 0 else (1 - fall * fall) * 2.2
	place(self.Bowl, base * CFrame.new(spot.X, 0, spot.Z), if shown < 1 then shown else 1)
	place(self.Pieces, base * CFrame.new(spot + Vector3.new(0, drop - (if drink then eaten * 0.1 else 0), 0)) * CFrame.Angles(0, drop * 2, 0), self.Scale)

	for _, crumb in self.Crumbs :: { Crumb } do
		if crumb.Age < 1 then
			crumb.Age += dt
			local age = crumb.Age
			local p = crumb.From + crumb.Velocity * age - Vector3.new(0, GRAVITY / 2 * age * age, 0)
			count += 1
			parts[count] = crumb.Part
			cframes[count] = base * CFrame.new(p.X, math.max(0.04, p.Y), p.Z)
			if age >= 1 then
				crumb.Part.Transparency = 1
			end
		end
	end
	return count
end

return Props
