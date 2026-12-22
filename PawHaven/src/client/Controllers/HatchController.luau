--!strict
--[[
	HatchController - full-screen hatching and fusion sequences.
	  HatchController.Hatch()          asks the server first; the result is only shown at the reveal
	  HatchController.PlayFusion(pet)  merge animation for the pet returned by Pet_Fuse
	Both yield until the player has closed the reveal; calls while a sequence is running are ignored.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local ClientData = require(Client.ClientData)
local Effects = require(Client.Hatch.Effects)
local Egg3D = require(Client.Hatch.Egg3D)
local Eggs = require(Shared.Config.Eggs)
local MenuController = require(Client.MenuController)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetModelBuilder = require(Shared.Builders.PetModelBuilder)
local Reveal = require(Client.Hatch.Reveal)
local SoundController = require(Client.Controllers.SoundController)
local Stage = require(Client.Hatch.Stage)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)

local WIGGLE_TIME = 3.4
local MERGE_TIME = 2.6

local HatchController = {}

local running = false

function HatchController.IsPlaying(): boolean
	return running
end

local function caption(stage: Stage.Stage, text: string): TextLabel
	return UIKit.Text({
		Name = "Caption",
		Text = text,
		FontFace = Theme.Fonts.Title,
		TextSize = 24,
		TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 200),
		Size = UDim2.fromOffset(700, 36),
		ZIndex = 6,
		Parent = stage.Root,
	})
end

-- Runs a sequence and always ends with a closed stage. If the animation breaks, the pet still exists on the server.
local function play(tint: Color3, sequence: (Stage.Stage) -> ())
	MenuController.Close()
	local stage = Stage.new(tint)
	local ok, err = xpcall(function(): any
		sequence(stage)
		return nil
	end, debug.traceback)
	if not ok then
		warn("[Hatch] sequence failed: " .. tostring(err))
	end
	stage.Close()
	running = false
end

-- Shows the reveal and yields until it was closed.
local function reveal(stage: Stage.Stage, pet: Types.PetData, title: string, isNew: boolean)
	local thread = coroutine.running()
	Reveal.Show(stage, pet, title, isNew, function()
		task.defer(thread)
	end)
	coroutine.yield()
end

local function hatchSequence(stage: Stage.Stage, eggId: string, pet: Types.PetData, isNew: boolean)
	local look = Eggs[eggId].Look
	local egg = Egg3D.new(stage.View, eggId, look.Base, look.Accent)
	stage.Frame(egg.Center, egg.Radius * 1.7)
	local text = caption(stage, "Da bewegt sich etwas ...")
	local hint = UIKit.Text({
		Name = "SkipHint",
		Style = "Small",
		Text = "Tippen zum Überspringen",
		TextColor3 = Theme.Colors.TextOnColor,
		TextTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 270),
		Size = UDim2.fromOffset(300, 20),
		ZIndex = 6,
		Parent = stage.Root,
	})

	local motion = Effects.Motion(look.HatchEffect)
	local time, stageOfCrack = 0, 0
	stage.Wait(WIGGLE_TIME, function(p, dt)
		time += dt
		egg.Pose(motion(p, time))
		-- three visible cracks, each with a jolt
		local wanted = if p > 0.82 then 3 elseif p > 0.58 then 2 elseif p > 0.32 then 1 else 0
		if wanted > stageOfCrack then
			stageOfCrack = wanted
			egg.Crack(wanted / 3)
			stage.Shake(4 + wanted * 3)
			SoundController.Play("Pop")
			text.Text = if wanted == 1 then "Es knackt!" elseif wanted == 2 then "Gleich ist es so weit ..." else "Jetzt!"
		end
	end)
	text:Destroy()
	hint:Destroy()

	egg.Break()
	Effects.Burst(look.HatchEffect, stage, look.Base, look.Accent)
	SoundController.Play("Open")
	stage.Wait(0.55, function(_, dt)
		egg.Fly(dt)
	end)
	egg.Destroy()
	reveal(stage, pet, if isNew then "Eine neue Art für dein Sammelbuch!" else "Dein Ei ist geschlüpft!", isNew)
end

local function fusionSequence(stage: Stage.Stage, pet: Types.PetData)
	local before = if pet.Kind == "Mega" then "Neon" else "Normal"
	local color = PetInfo.KindColors[pet.Kind] or Theme.Colors.Mega
	local pets: { { Model: Model, Offset: CFrame } } = {}
	local radius = 1
	for i = 1, 4 do
		local model = PetModelBuilder.Build(pet.Id, before, 6)
		local box, size = model:GetBoundingBox()
		radius = math.max(radius, size.Magnitude / 2)
		pets[i] = { Model = model, Offset = box:Inverse() * model:GetPivot() }
		model.Parent = stage.View
	end
	stage.Frame(Vector3.zero, radius * 3.4)
	local text = caption(stage, "Vier Freunde werden eins ...")
	local angle, sparkle = 0, 0
	stage.Wait(MERGE_TIME, function(p, dt)
		-- the circle turns faster and tightens; the pets rise a little
		angle += dt * (0.8 + p * p * 13)
		local distance = radius * 1.9 * (1 - p ^ 3)
		for i, entry in pets do
			local a = angle + i * math.pi / 2
			entry.Model:PivotTo(CFrame.new(math.sin(a) * distance, math.sin(p * math.pi) * radius * 0.4, -math.cos(a) * distance) * CFrame.Angles(0, -a, 0) * entry.Offset)
		end
		sparkle += dt * (6 + p * 34)
		while sparkle >= 1 do
			sparkle -= 1
			local s = math.random() * math.pi * 2
			stage.Particles.Emit({ Shape = "Text", Text = "✦", Color = color:Lerp(Color3.new(1, 1, 1), math.random() * 0.7), Width = 14 + math.random() * 20, X = math.cos(s) * 260, Y = math.sin(s) * 200, VX = -math.cos(s) * 420, VY = -math.sin(s) * 320, Spin = 200, Life = 0.6 })
		end
	end)
	text:Destroy()
	for _, entry in pets do
		entry.Model:Destroy()
	end
	SoundController.Play("Open")
	Effects.Burst("Pop", stage, color:Lerp(Color3.new(1, 1, 1), 0.5), color)
	stage.Wait(0.25)
	reveal(stage, pet, if pet.Kind == "Mega" then "Ein Mega-Neon-Tier ist entstanden!" else "Ein Neon-Tier ist entstanden!", false)
end

function HatchController.Hatch()
	if running then
		return
	end
	local incubator = PetInfo.Incubator(ClientData.Get())
	if not incubator then
		Toast.Show("Dein Brutkasten ist leer. Lege zuerst ein Ei hinein!", "info")
		return
	elseif not incubator.Ready then
		Toast.Show(`Dein Ei braucht noch {incubator.Total - incubator.Done} Aufgaben.`, "info")
		return
	end
	running = true
	local ok, result = Toast.Call("Egg_Hatch")
	if not ok then
		running = false
		return
	end
	play(Eggs[result.EggId].Look.Accent, function(stage)
		hatchSequence(stage, result.EggId, result.Pet, result.IsNew == true)
	end)
end

function HatchController.PlayFusion(pet: Types.PetData)
	if running then
		return
	end
	running = true
	play(PetInfo.KindColors[pet.Kind] or Theme.Colors.Mega, function(stage)
		fusionSequence(stage, pet)
	end)
end

return HatchController
