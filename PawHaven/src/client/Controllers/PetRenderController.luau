--!strict
--[[
	Renders every entry of ReplicatedStorage.PetState (pets and carried eggs) as a local model in workspace.LocalPets.
	One shared RenderStepped loop: follow the owner -> pose -> workspace:BulkMoveTo for all parts at once.
	Distance (camera): > 80 studs updates every 4th frame, > 150 studs the model is taken out of the world.
]]
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local EggModelBuilder = require(Shared.Builders.EggModelBuilder)
local PetModelBuilder = require(Shared.Builders.PetModelBuilder)
local Eggs = require(Shared.Config.Eggs)
local PetLooks = require(Shared.Config.PetLooks)
local Pets = require(Shared.Config.Pets)
local ClientData = require(script.Parent.Parent.ClientData)
local DetailController = require(script.Parent.DetailController)
local Animator = require(script.Parent.Parent.PetRender.Animator)
local Effects = require(script.Parent.Parent.PetRender.Effects)
local Flight = require(script.Parent.Parent.PetRender.Flight)
local Props = require(script.Parent.Parent.PetRender.Props)
local Rig = require(script.Parent.Parent.PetRender.Rig)
local SoundController = require(script.Parent.SoundController)

local HIDE_DISTANCE = 150
local REDUCED_DISTANCE = 80
local TELEPORT_DISTANCE = 60
local EGG_SCALE = 0.5
local GROUND_INTERVAL = 0.12
local GROUND_INTERVAL_IDLE = 0.6
local MAX_DROP = 9 -- the pet stays at the owner's height if the ground is farther below (bridges, flying)
local GROW_TIME = 0.5
local MEGA_INTERVAL = 1 / 15
local FLY_SPEED = 2.5 -- winged pets take off when they are faster and land when they slow down
local LANDED = 0.12 -- flight height (0..1) at which actions start
local STROKE_LEASH = 9 -- the pet stops being stroked when the hand is farther away

type Pet = {
	State: Instance,
	OwnerId: number,
	Slot: number,
	IsEgg: boolean,
	Look: string, -- identifies the model that is currently built
	Rig: Rig.Rig?,
	Tag: Effects.Tag?,
	SetAura: ((boolean) -> ())?,
	Emote: Effects.Emote?,
	Anim: Animator.State,
	Pose: Animator.Pose,
	Progress: number,
	Speed: number,
	Action: string,
	ActionUntil: number,
	ActionItem: string?, -- food or toy that belongs to the action
	Prop: Props.Prop?,
	PropDone: boolean, -- the prop of the running action was already shown
	StrokeBy: number, -- UserId of the player who strokes the pet
	StrokeSpot: Vector3?, -- in front of that player, chosen when the stroking starts
	Front: number, -- distance from the center to the mouth
	Placed: boolean, -- false: jump to the owner in the next step
	Goal: Vector3,
	Position: Vector3, -- on the ground
	Velocity: Vector3,
	Yaw: number,
	GroundY: number,
	GroundTarget: number,
	NextRay: number,
	Pending: number, -- accumulated time of skipped frames
	Grow: number, -- 0..1 progress of the scale animation
	GrowFrom: number,
	Connection: RBXScriptConnection?,
}

local PetRenderController = {}

local pets: { [Instance]: Pet } = {}
local folder: Folder
local megaParts: { [BasePart]: number } = {}
local rayParams = RaycastParams.new()
local filterTimer, megaTimer, frame = 0, 0, 0
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}
local bulkSize = 0
local lowDetail, showOthers = false, true

-- Models ------------------------------------------------------------------------------------------

local function dropEmote(pet: Pet)
	if pet.Emote then
		pet.Emote:Destroy()
		pet.Emote = nil
	end
end

local function dropProp(pet: Pet)
	if pet.Prop then
		pet.Prop:Destroy()
		pet.Prop = nil
	end
end

local function dropModel(pet: Pet)
	dropEmote(pet)
	dropProp(pet)
	if pet.Rig then
		pet.Rig.Model:Destroy() -- also when it is currently out of the world
	end
	pet.Rig, pet.Tag, pet.SetAura = nil, nil, nil
end

local function refreshTag(pet: Pet)
	local tag = pet.Tag
	if not tag then
		return
	end
	local state = pet.State
	if pet.IsEgg then
		local egg = Eggs[state:GetAttribute("EggId") :: string]
		tag.Set(egg.Name, if pet.Progress >= 1 then "Bereit zum Schlüpfen!" else `{math.floor(pet.Progress * 100)} %`, Color3.fromRGB(255, 236, 170))
	else
		tag.Set(Effects.PetTexts((state:GetAttribute("PetId") :: any) or "", state:GetAttribute("Kind") :: any or "Normal",
			state:GetAttribute("Age") :: any or 1, state:GetAttribute("DisplayName") :: any))
	end
	tag.Gui.MaxDistance = if lowDetail then 35 else 60
end

local function buildModel(pet: Pet, look: string)
	local state = pet.State
	local oldHeight = if pet.Rig then pet.Rig.Height else nil
	dropModel(pet)
	pet.Look = look
	if look == "" then
		return
	end
	local model: Model
	local color: Color3
	if pet.IsEgg then
		local eggId = state:GetAttribute("EggId") :: string
		model = EggModelBuilder.Build(eggId)
		color = Eggs[eggId].Look.Accent
	else
		local petId = state:GetAttribute("PetId") :: string
		local kind: any, age: any = state:GetAttribute("Kind"), state:GetAttribute("Age")
		model = PetModelBuilder.Build(petId, kind, age)
		local info = PetLooks[petId]
		color = info.Neon
		local anim = pet.Anim
		anim.Gait = info.Gait
		anim.Lazy = Pets[petId].Lazy
		anim.FlatFluke = info.FlatFluke == true
		anim.Hover = info.Hover or 0
		anim.HoverMove = info.HoverMove or anim.Hover
		pet.Speed = Pets[petId].Speed
	end
	model.Name = state.Name
	local rig = Rig.Read(model)
	pet.Rig = rig
	pet.Anim.Height = rig.Height
	pet.Pose = {}
	if not pet.IsEgg then
		pet.Anim.Flight = Flight.Read(rig, PetLooks[state:GetAttribute("PetId") :: string], pet.Anim.Flight)
		pet.Anim.Reach, pet.Front = Props.Fit(rig, pet.Anim)
	end
	local height = rig.Height * (if pet.IsEgg then EGG_SCALE else 1)
	pet.Tag = Effects.Tag(model, rig.Body, height)
	if not pet.IsEgg then
		local setAura = Effects.Aura(rig.Body, PetLooks[model:GetAttribute("PetId") :: string], model:GetAttribute("Kind") :: string, height / 3)
		setAura(not lowDetail)
		pet.SetAura = setAura
	end
	pet.Grow = 0
	pet.GrowFrom = if oldHeight then math.clamp(oldHeight / rig.Height, 0.5, 1) * 0.9 else 0.3
	Effects.Burst(rig.Body, color)
	refreshTag(pet)
end

-- Reads all attributes; called once and after every change.
local function readState(pet: Pet)
	local state = pet.State
	pet.OwnerId = (state:GetAttribute("OwnerId") :: any) or 0
	pet.Slot = (state:GetAttribute("Slot") :: any) or 1
	pet.Progress = math.clamp((state:GetAttribute("Progress") :: any) or 0, 0, 1)
	pet.Action = (state:GetAttribute("Action") :: any) or ""
	pet.ActionUntil = (state:GetAttribute("ActionUntil") :: any) or 0
	pet.ActionItem = state:GetAttribute("ActionItem") :: any
	pet.StrokeBy = (state:GetAttribute("StrokeBy") :: any) or 0
	local look = ""
	if pet.IsEgg then
		local eggId = state:GetAttribute("EggId") :: any
		look = if Eggs[eggId] then eggId else ""
	else
		local petId = state:GetAttribute("PetId") :: any
		if PetLooks[petId] and Pets[petId] then
			look = `{petId}/{state:GetAttribute("Kind")}/{state:GetAttribute("Age")}`
		end
	end
	if look ~= pet.Look then
		buildModel(pet, look)
	else
		refreshTag(pet)
	end
end

local function addState(state: Instance)
	if pets[state] or not state:IsA("Configuration") then
		return
	end
	local seed = math.random()
	local pet: Pet = {
		State = state, OwnerId = 0, Slot = 1, IsEgg = string.sub(state.Name, 1, 4) == "egg_", Look = "",
		Anim = {
			Gait = "walk", Lazy = false, FlatFluke = false, Hover = 0, HoverMove = 0, Height = 1, Seed = seed, Time = 0, Phase = 0, Move = 0,
			Action = "", ActionWeight = 0, ActionTime = 0, Run = 0, Turn = 0, Rest = 0,
		},
		Pose = {}, Progress = 0, Speed = 1, Action = "", ActionUntil = 0, PropDone = false, StrokeBy = 0, Front = 1, Placed = false, Goal = Vector3.zero, Position = Vector3.zero,
		Velocity = Vector3.zero, Yaw = 0, GroundY = 0, GroundTarget = 0, NextRay = 0, Pending = 0, Grow = 1, GrowFrom = 1,
	}
	pets[state] = pet
	readState(pet)
	local queued = false
	pet.Connection = state.AttributeChanged:Connect(function()
		-- Kind and Age often change together: rebuild once
		if not queued then
			queued = true
			task.defer(function()
				queued = false
				if pets[state] == pet then
					readState(pet)
				end
			end)
		end
	end)
end

local function removeState(state: Instance)
	local pet = pets[state]
	if pet then
		pets[state] = nil
		if pet.Connection then
			pet.Connection:Disconnect()
		end
		dropModel(pet)
	end
end

-- Following ---------------------------------------------------------------------------------------

local function refreshFilter()
	local ignore: { Instance } = { folder }
	for _, name in { "Vehicles" } do
		local other = workspace:FindFirstChild(name)
		if other then
			table.insert(ignore, other)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
end

-- Root part and height of the feet of a player; nil while the character is missing or streamed out.
local function rootOf(userId: number): (BasePart?, number)
	local player = Players:GetPlayerByUserId(userId)
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return nil, 0
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local half = root.Size.Y / 2
	local hip = if humanoid then humanoid.HipHeight else 0
	-- R6 has HipHeight 0 and legs as long as the torso
	return root, root.Position.Y - (if hip > 0.1 then hip + half else half * 3)
end

local function angleTo(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

local function findGround(pet: Pet, feet: number, now: number, moving: boolean)
	if now < pet.NextRay then
		return
	end
	pet.NextRay = now + (if moving then GROUND_INTERVAL else GROUND_INTERVAL_IDLE)
	local p = pet.Position
	-- starts just above the owner's hips: stays below ceilings and upper floors
	local hit = workspace:Raycast(Vector3.new(p.X, feet + 3.5, p.Z), Vector3.new(0, -3.5 - MAX_DROP, 0), rayParams)
	pet.GroundTarget = if hit then hit.Position.Y else feet
end

-- The pet comes to the player who strokes it and stays there. Returns the hand's side of the spot or nil.
local function strokeSpot(pet: Pet): (Vector3?, BasePart?)
	local hand = rootOf(pet.StrokeBy)
	if not hand then
		return nil, nil
	end
	local at = Vector3.new(hand.Position.X, 0, hand.Position.Z)
	local spot = pet.StrokeSpot
	if not spot then
		local look = Vector3.new(hand.CFrame.LookVector.X, 0, hand.CFrame.LookVector.Z)
		look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
		spot = at + look * (1.5 + pet.Front)
		pet.StrokeSpot = spot
	end
	if ((spot :: Vector3) - at).Magnitude > STROKE_LEASH then
		return nil, nil
	end
	return spot, hand
end

-- Moves the pet; returns the horizontal speed.
local function follow(pet: Pet, root: BasePart, feet: number, dt: number, now: number, acting: boolean): number
	local origin = root.Position
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-flat.Z, 0, flat.X)
	local target: Vector3
	if pet.IsEgg then
		target = origin - right * 2.6 + flat * 0.2
	else
		-- vehicles are wide: keep more distance to larger assemblies
		-- spread wings need room beside the owner
		local flight = pet.Anim.Flight
		local side = 3.2 + (if flight then math.max(0, flight.Span - 2) * flight.Open * 0.8 else 0)
		target = origin + right * (if pet.Slot == 2 then -side else side) - flat * 2.6
	end
	target = Vector3.new(target.X, 0, target.Z)

	local flatPosition = Vector3.new(pet.Position.X, 0, pet.Position.Z)
	local ownerFlat = Vector3.new(origin.X, 0, origin.Z)
	if not pet.Placed or (ownerFlat - flatPosition).Magnitude > TELEPORT_DISTANCE or math.abs(pet.GroundY - feet) > TELEPORT_DISTANCE then
		pet.Placed = true
		pet.Goal, pet.Position, pet.Velocity = target, Vector3.new(target.X, feet, target.Z), Vector3.zero
		pet.Yaw = math.atan2(-flat.X, -flat.Z)
		pet.NextRay = 0
		findGround(pet, feet, now, true)
		pet.GroundY = pet.GroundTarget
		return 0
	end

	-- small steps and turning on the spot of the owner do not make the pet run around
	local velocity = root.AssemblyLinearVelocity
	local ownerVelocity = Vector3.new(velocity.X, 0, velocity.Z)
	local ownerMoves = ownerVelocity.Magnitude > 1.5
	local spot, hand: BasePart? = nil, nil
	if acting and pet.Action == "Stroke" then
		spot, hand = strokeSpot(pet)
	end
	if spot then
		pet.Goal = spot
	elseif acting then
		if (ownerFlat - flatPosition).Magnitude > 22 then
			pet.Goal = target
		end
	elseif ownerMoves or pet.IsEgg or (target - pet.Goal).Magnitude > 5 then
		pet.Goal = target
	end

	-- critically damped spring; stiffer when far behind, so pets keep up with vehicles
	local offset = flatPosition - pet.Goal
	local omega = math.clamp(3.2 * pet.Speed + offset.Magnitude * 0.35, 3, 14)
	local decay = math.exp(-omega * dt)
	local temp = (pet.Velocity + offset * omega) * dt
	pet.Velocity = (pet.Velocity - temp * omega) * decay
	local new = pet.Goal + (offset + temp) * decay
	local speed = pet.Velocity.Magnitude

	local wanted: number? = nil
	if speed > 1.2 then
		wanted = math.atan2(-pet.Velocity.X, -pet.Velocity.Z)
	elseif hand or not ownerMoves and not pet.IsEgg then
		local toOwner = (if hand then hand.Position * Vector3.new(1, 0, 1) else ownerFlat) - new -- waits looking at the owner
		if toOwner.Magnitude > 0.5 then
			wanted = math.atan2(-toOwner.X, -toOwner.Z)
		end
	end
	local turned = if wanted then angleTo(pet.Yaw, wanted) * (1 - math.exp(-9 * dt)) else 0
	pet.Yaw += turned
	local anim = pet.Anim
	local turn = math.clamp(turned / math.max(dt, 1e-3) / 4, -1, 1)
	anim.Turn = (anim.Turn or 0) + (turn - (anim.Turn or 0)) * (1 - math.exp(-7 * dt))

	pet.Position = Vector3.new(new.X, pet.Position.Y, new.Z)
	if pet.IsEgg then
		pet.GroundTarget = feet
	else
		findGround(pet, feet, now, speed > 0.5)
	end
	pet.GroundY += (pet.GroundTarget - pet.GroundY) * (1 - math.exp(-14 * dt))
	pet.Position = Vector3.new(new.X, pet.GroundY, new.Z)
	return speed
end

-- Frame -------------------------------------------------------------------------------------------

-- Returns true as soon as the pet has something to do; flying pets land before they start.
local function updateAction(pet: Pet, dt: number): boolean
	local anim = pet.Anim
	local now = workspace:GetServerTimeNow()
	local active = pet.Action ~= "" and (pet.ActionUntil == 0 or now < pet.ActionUntil)
	if active and pet.Action == "Stroke" and not strokeSpot(pet) then
		active = false -- the player walked away
	elseif pet.Action ~= "Stroke" then
		pet.StrokeSpot = nil
	end
	local requested = active
	if active and anim.Action ~= pet.Action then
		if anim.ActionWeight > 0.05 or anim.Flight and anim.Flight.Air > LANDED then
			active = false -- fade out the old action and land first
		else
			anim.Action = pet.Action
			anim.ActionTime = 0
			pet.PropDone = false
		end
	end
	anim.ActionLeft = if not active then 0 elseif pet.ActionUntil > 0 then pet.ActionUntil - now else nil
	anim.ActionWeight = math.clamp(anim.ActionWeight + (if active then dt else -dt) * 4, 0, 1)
	if active or anim.ActionWeight > 0 then
		anim.ActionTime += dt
	else
		anim.Action = ""
	end
	return requested
end

-- Bowl, food or toy of the running action
local function stepProp(pet: Pet, rig: Rig.Rig, base: CFrame, acting: boolean, near: boolean, dt: number)
	local anim = pet.Anim
	local prop = pet.Prop
	if acting and near and not prop and not pet.PropDone and anim.Action == pet.Action then
		prop = Props.For(anim.Action, pet.ActionItem, rig, anim, not lowDetail)
		pet.Prop, pet.PropDone = prop, true
		anim.Fly = prop ~= nil and prop.Fly
	elseif prop and (anim.ActionWeight <= 0 or not near) then
		dropProp(pet)
		prop = nil
	end
	if prop then
		local bites = prop.Bites
		bulkSize = prop:Step(base, anim, dt, bulkParts, bulkCFrames, bulkSize)
		if prop.Bites > bites and pet.OwnerId == Players.LocalPlayer.UserId then
			SoundController.Play(if anim.Action == "Drink" then "Slurp" else "Bite")
		end
	end
end

local function stepPet(pet: Pet, rig: Rig.Rig, root: BasePart, feet: number, dt: number, now: number, near: boolean)
	local anim = pet.Anim
	local acting = not pet.IsEgg and updateAction(pet, dt)
	local speed = follow(pet, root, feet, dt, now, acting)
	anim.Time += dt
	if anim.Flight then
		Flight.Step(anim.Flight, dt, speed > FLY_SPEED and not acting)
	end
	local move, run = math.clamp(speed / 7, 0, 1), math.clamp((speed - 9) / 5, 0, 1)
	anim.Move += (move - anim.Move) * (1 - math.exp(-10 * dt))
	anim.Run = (anim.Run or 0) + (run - (anim.Run or 0)) * (1 - math.exp(-6 * dt))
	anim.Rest = if move > 0.1 or anim.ActionWeight > 0.05 then 0 else (anim.Rest or 0) + dt
	-- short legs step faster; capped, otherwise fast rides look like flicker
	anim.Phase += math.min(speed * 2.6 / math.max(1, rig.Height), 17) * dt

	local scale = 1
	if pet.Grow < 1 then
		pet.Grow = math.min(1, pet.Grow + dt / GROW_TIME)
		local x = pet.Grow - 1
		scale = pet.GrowFrom + (1 - pet.GrowFrom) * (1 + 2.7 * x * x * x + 1.7 * x * x) -- back-out easing
	end
	if pet.IsEgg then
		scale *= EGG_SCALE
	end
	Rig.SetScale(rig, scale)

	local base = CFrame.new(pet.Position) * CFrame.Angles(0, pet.Yaw, 0)
	if pet.IsEgg then
		bulkSize = Rig.Solve(rig, base * Animator.EggPose(anim.Time + anim.Seed * 9, pet.Progress), pet.Pose, scale, bulkParts, bulkCFrames, bulkSize)
		return
	end
	bulkSize = Rig.Solve(rig, base * Animator.Pose(anim, pet.Pose), pet.Pose, scale, bulkParts, bulkCFrames, bulkSize)
	stepProp(pet, rig, base, acting, near, dt)
	if near then
		Rig.SetEyes(rig, Animator.EyesClosed(anim))
	end

	local emote = pet.Emote
	if acting and near and not emote and anim.ActionWeight > 0.4 then
		emote = Effects.Emote(rig.Model, rig.Body, anim.Action, rig.Height, lowDetail)
		pet.Emote = emote
	elseif emote and not acting then
		dropEmote(pet)
		emote = nil
	end
	if emote then
		bulkSize = Effects.StepEmote(emote, anim.Time, pet.Position + Vector3.new(0, rig.Height * 0.4, 0), bulkParts, bulkCFrames, bulkSize)
	end
end

local function cycleMega(now: number)
	for part, phase in megaParts do
		part.Color = Color3.fromHSV((now * 0.14 + phase) % 1, 0.62, 1)
	end
end

local function step(dt: number)
	dt = math.min(dt, 0.25)
	local now = os.clock()
	frame += 1
	filterTimer -= dt
	if filterTimer <= 0 then
		filterTimer = 1
		refreshFilter()
	end
	megaTimer -= dt
	if megaTimer <= 0 then
		megaTimer = MEGA_INTERVAL
		cycleMega(now)
	end

	local camera = workspace.CurrentCamera
	local viewer = if camera then camera.CFrame.Position else Vector3.zero
	local me = Players.LocalPlayer.UserId
	local last = bulkSize
	bulkSize = 0
	local index = 0
	for _, pet in pets do
		index += 1
		local rig = pet.Rig
		if not rig then
			continue
		end
		local root, feet = rootOf(pet.OwnerId)
		local visible = root ~= nil and (showOthers or pet.OwnerId == me)
		local distance = 0
		if root and visible then
			distance = (root.Position - viewer).Magnitude
			-- own pets are never culled (the camera may be far away in cutscenes and menus)
			visible = distance <= HIDE_DISTANCE or pet.OwnerId == me
		end
		if not visible or not root then
			if rig.Model.Parent then
				dropEmote(pet)
				dropProp(pet)
				rig.Model.Parent = nil
				pet.Placed = false
			end
			continue
		end
		pet.Pending += dt
		local near = distance <= REDUCED_DISTANCE
		local every = if near then (if lowDetail then 2 else 1) else 4
		if rig.Model.Parent and (frame + index) % every ~= 0 then
			continue
		end
		local elapsed = pet.Pending
		pet.Pending = 0
		stepPet(pet, rig, root, feet, elapsed, now, near)
		if not rig.Model.Parent then
			rig.Model.Parent = folder
		end
	end
	for i = bulkSize + 1, last do
		bulkParts[i] = nil :: any
		bulkCFrames[i] = nil :: any
	end
	if bulkSize > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function applySettings()
	local settings: any = ClientData.Get().Settings or {}
	lowDetail = DetailController.IsLow()
	showOthers = settings.ShowOtherPets ~= false
	for _, pet in pets do
		if pet.SetAura then
			pet.SetAura(not lowDetail)
		end
		dropEmote(pet)
		refreshTag(pet)
	end
end

-- Public ------------------------------------------------------------------------------------------

-- The local model of an equipped pet (uid) or carried egg ("egg_<userId>"); nil if it does not exist.
function PetRenderController.GetModel(name: string): Model?
	for state, pet in pets do
		if state.Name == name and pet.Rig then
			return pet.Rig.Model
		end
	end
	return nil
end

-- The visible pet hit by a ray (pets have no collision): the closest one within `range` studs.
function PetRenderController.Pick(origin: Vector3, direction: Vector3, range: number): string?
	local best, found = range, nil :: string?
	direction = direction.Unit
	for state, pet in pets do
		local rig = pet.Rig
		if rig and rig.Model.Parent and not pet.IsEgg then
			local to = rig.Body.Position - origin
			local along = to:Dot(direction)
			-- generous radius: small pets are hard to hit with a finger
			local radius = math.max(1.2, rig.Height * 0.55)
			if along > 0 and along < best and (to - direction * along).Magnitude < radius then
				best, found = along, state.Name
			end
		end
	end
	return found
end

-- Calls visit(userId, weight, time, height, position) for every pet that is being stroked right now.
function PetRenderController.EachStroke(visit: (number, number, number, number, Vector3) -> ())
	for _, pet in pets do
		local rig, anim = pet.Rig, pet.Anim
		if rig and rig.Model.Parent and anim.Action == "Stroke" and anim.ActionWeight > 0 then
			visit(pet.StrokeBy, anim.ActionWeight, anim.ActionTime, rig.Height, pet.Position)
		end
	end
end

function PetRenderController.Init()
	folder = Instance.new("Folder")
	folder.Name = "LocalPets"
	folder.Parent = workspace
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.RespectCanCollide = true -- zone parts are invisible and not solid
	rayParams.IgnoreWater = false -- pets swim on the surface
end

function PetRenderController.Start()
	-- also colors Mega pets inside ViewportFrames of the menus
	local function addMega(part: Instance)
		if part:IsA("BasePart") then
			megaParts[part] = (part:GetAttribute("GlowPhase") :: any) or 0
		end
	end
	CollectionService:GetInstanceAddedSignal(PetModelBuilder.MEGA_TAG):Connect(addMega)
	CollectionService:GetInstanceRemovedSignal(PetModelBuilder.MEGA_TAG):Connect(function(part)
		megaParts[part :: any] = nil
	end)
	for _, part in CollectionService:GetTagged(PetModelBuilder.MEGA_TAG) do
		addMega(part)
	end

	ClientData.OnChanged("Settings", applySettings)
	DetailController.Changed:Connect(applySettings)
	applySettings()
	RunService.RenderStepped:Connect(step)
	task.spawn(function()
		local states = ReplicatedStorage:WaitForChild("PetState")
		states.ChildAdded:Connect(addState)
		states.ChildRemoved:Connect(removeState)
		for _, state in states:GetChildren() do
			addState(state)
		end
	end)
end

return PetRenderController
