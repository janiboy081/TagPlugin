--!strict
--[[
	A pet that runs across the loading screens: the player's own companion, or a random puppy, kitten or bunny.
	Default: it runs over a row of paw prints from left to right, Set(0..1) says how far; the prints behind it light up.
	Scroll = true: it runs on the spot in the middle and the prints pass below.
	Species that fly (PetLooks.Flight) flap low above the prints instead of running.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PetLooks = require(ReplicatedStorage.Shared.Config.PetLooks)
local PetModelBuilder = require(ReplicatedStorage.Shared.Builders.PetModelBuilder)
local PetMath = require(ReplicatedStorage.Shared.PetMath)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local Flight = require(Client.PetRender.Flight)
local Rig = require(Client.PetRender.Rig)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(script.Parent.Widgets)

local HEIGHT, VIEW, PRINT, GAP = 170, 150, 26, 44
local STRIDE = 11 -- radians per second
local FLY_HEIGHT = 0.22 -- of the pet's height
local FALLBACK = { "puppy", "kitten", "bunny" }

export type PetRun = { Frame: Frame, Set: (number) -> (), Destroy: () -> () }

local PetRun = {}

local function petModel(): (Model, string)
	local data = ClientData.Get()
	for uid in data.EquippedPets or {} do
		local pet = data.Pets[uid]
		if pet then
			local ok, model = pcall(PetModelBuilder.Build, pet.Id, pet.Kind, PetMath.Age(pet.Xp))
			if ok then
				return model, pet.Id
			end
		end
	end
	local id = FALLBACK[math.random(#FALLBACK)]
	return PetModelBuilder.Build(id, "Normal", 3), id
end

local function paint(print: Frame, transparency: number)
	for _, blob in print:GetChildren() do
		if blob:IsA("Frame") then
			blob.BackgroundTransparency = transparency
		end
	end
end

function PetRun.Build(width: number, scroll: boolean, props: { [string]: any }): PetRun
	local all: { [string]: any } = { Name = "PetRun", BackgroundTransparency = 1, Size = UDim2.fromOffset(width, HEIGHT), ClipsDescendants = scroll }
	for key, value in props do
		all[key] = value
	end
	local frame = UIKit.New("Frame", all)
	local count = width // GAP
	local prints: { Frame } = {}
	for i = 1, count do
		prints[i] = Widgets.Paw(PRINT, if i % 2 == 0 then Theme.Colors.Secondary else Theme.Colors.Primary, 0.75, { Name = "Print", AnchorPoint = Vector2.new(0.5, 1), Rotation = 90, Parent = frame })
	end

	local view = UIKit.New("ViewportFrame", {
		Name = "Pet", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(VIEW, VIEW), ZIndex = 2, Position = UDim2.fromScale(0.5, 0),
		Ambient = Color3.fromRGB(190, 190, 200), LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-1, -1.5, 0.6), Parent = frame,
	})
	local model, id = petModel()
	local rig = Rig.Read(model)
	model.Parent = view
	local size = model:GetExtentsSize()
	local reach = math.max(size.X, size.Y, size.Z)
	local flight = Flight.Read(rig, PetLooks[id])
	if flight then
		flight.Air, flight.Open, flight.Height = 1, 1, rig.Height * FLY_HEIGHT
		reach = math.max(reach, rig.Height * (1 + FLY_HEIGHT), flight.Span * 1.5)
	end
	local camera = UIKit.New("Camera", { FieldOfView = 30, Parent = view })
	local middle = Vector3.new(0, rig.Height * (if flight then 0.52 + FLY_HEIGHT else 0.52), 0)
	-- seen from its right side and a little from the front, so it runs to the right
	camera.CFrame = CFrame.lookAt(middle + Vector3.new(1, 0.22, -0.55).Unit * reach * 2.35, middle)
	view.CurrentCamera = camera

	local progress, shown, lit, time = 0, 0, 0, 0
	local pose: { [string]: CFrame } = {}
	local parts: { BasePart }, cframes: { CFrame } = {}, {}
	-- both set the pose and return the root transform
	local function run(phase: number): CFrame
		local swing = math.sin(phase) * 0.75
		pose.LegFL, pose.LegBR = CFrame.Angles(swing, 0, 0), CFrame.Angles(swing, 0, 0)
		pose.LegFR, pose.LegBL = CFrame.Angles(-swing, 0, 0), CFrame.Angles(-swing, 0, 0)
		pose.LegL, pose.LegR = pose.LegFL, pose.LegFR
		pose.Head = CFrame.Angles(math.sin(phase * 2 + 0.8) * 0.06, 0, 0)
		pose.Tail = CFrame.Angles(0, math.sin(phase) * 0.45, 0)
		pose.EarR = CFrame.Angles(math.sin(phase * 2) * 0.16, 0, 0)
		pose.EarL = pose.EarR
		local flap = math.sin(phase * 1.4) * 0.5
		pose.WingR, pose.WingL = CFrame.Angles(0, 0, flap), CFrame.Angles(0, 0, -flap)
		local hop = math.abs(math.sin(phase)) * 0.09 * rig.Height
		return CFrame.new(0, hop, 0) * CFrame.Angles(math.sin(phase * 2) * 0.05, 0, 0)
	end
	local function fly(f: Flight.Flight, dt: number): CFrame
		table.clear(pose) -- Apply adds to the pose
		Flight.Step(f, dt, true)
		return Flight.Apply(f, pose, rig.Height, 0)
	end
	local function step(dt: number)
		time += dt
		local root = if flight then fly(flight, dt) else run(time * STRIDE)
		local n = Rig.Solve(rig, root, pose, 1, parts, cframes, 0)
		for i = 1, n do
			parts[i].CFrame = cframes[i]
		end

		if scroll then
			for i, print in prints do
				local x = (i * GAP - time * 170) % (count * GAP)
				print.Position = UDim2.fromOffset(x, HEIGHT - (if i % 2 == 0 then 18 else 5))
				-- fades at both ends
				paint(print, 1 - 0.85 * math.clamp(math.min(x, count * GAP - x) / 90, 0, 1))
			end
			return
		end
		shown += (progress - shown) * math.min(1, dt * 6)
		view.Position = UDim2.fromOffset(shown * width, 0)
		local reached = math.floor(shown * count + 0.5)
		while lit < reached do
			lit += 1
			paint(prints[lit], 0)
		end
	end
	if not scroll then
		for i, print in prints do
			print.Position = UDim2.fromOffset((i - 0.5) * width / count, HEIGHT - (if i % 2 == 0 then 18 else 5))
		end
	end
	step(0)
	local connection = RunService.RenderStepped:Connect(step)
	return {
		Frame = frame,
		Set = function(value: number)
			progress = math.clamp(value, 0, 1)
		end,
		Destroy = function()
			connection:Disconnect()
			frame:Destroy()
		end,
	}
end

return PetRun
