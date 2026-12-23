--!strict
--[[
	Stroking pets: tap or click a pet (your own or somebody else's) or use the hand button in the HUD.
	The server decides; here are the input and the pose of the stroking player, which every client draws for itself.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent
local PetRenderController = require(script.Parent.PetRenderController)
local SoundController = require(script.Parent.SoundController)
local StrokePose = require(Client.PetRender.StrokePose)
local Toast = require(Client.Toast)

local RANGE = 60 -- from the camera; the server checks the distance between the characters
local TAP_TIME, TAP_MOVE = 0.35, 12 -- longer or farther: the player turns the camera

local StrokeController = {}
local localPlayer = Players.LocalPlayer
local busy = false

function StrokeController.Stroke(uid: string)
	if busy or localPlayer:GetAttribute("TitleScreen") then
		return
	end
	busy = true
	if Toast.Call("Pet_Stroke", uid) then
		SoundController.Play("Stroke")
	end
	busy = false
end

-- Screen position without the top bar inset, as InputObject.Position has it.
function StrokeController.Tap(x: number, y: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local ray = camera:ScreenPointToRay(x, y)
	local uid = PetRenderController.Pick(ray.Origin, ray.Direction, RANGE)
	if uid then
		StrokeController.Stroke(uid)
	end
end

function StrokeController.Start()
	local started: { [InputObject]: { Time: number, At: Vector3 } } = {}
	UserInputService.InputBegan:Connect(function(input, processed)
		local kind = input.UserInputType
		if not processed and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			started[input] = { Time = os.clock(), At = input.Position }
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local tap = started[input]
		started[input] = nil
		if tap and os.clock() - tap.Time < TAP_TIME and (input.Position - tap.At).Magnitude < TAP_MOVE then
			StrokeController.Tap(input.Position.X, input.Position.Y)
		end
	end)
	-- after the Animator, before the physics step
	RunService.PreSimulation:Connect(function()
		PetRenderController.EachStroke(function(userId, weight, time, height, position)
			local player = Players:GetPlayerByUserId(userId)
			local character = player and player.Character
			if character then
				StrokePose.Apply(character, weight, time, height, position)
			end
		end)
	end)
end

return StrokeController
