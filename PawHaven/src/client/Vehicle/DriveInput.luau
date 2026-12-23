--!strict
-- Collects keyboard, gamepad and touch input for driving. Only listens between Start and Stop.
local UserInputService = game:GetService("UserInputService")
local Dynamics = require(script.Parent.Dynamics)

export type Control = "Gas" | "Brake" | "Left" | "Right" | "Drift"

local Key = Enum.KeyCode
local KEYS: { [Enum.KeyCode]: Control } = {
	[Key.W] = "Gas", [Key.Up] = "Gas",
	[Key.S] = "Brake", [Key.Down] = "Brake",
	[Key.A] = "Left", [Key.Left] = "Left",
	[Key.D] = "Right", [Key.Right] = "Right",
	[Key.LeftShift] = "Drift", [Key.ButtonX] = "Drift",
}
local DEAD_ZONE = 0.15

local DriveInput = {}
local held: { [Control]: { [any]: boolean } } = {}
local analog = { Gas = 0, Brake = 0, Steer = 0 }
local connections: { RBXScriptConnection } = {}
local result: Dynamics.Input = { Throttle = 0, Steer = 0, Drift = false }

-- source: any unique value per key or finger, so two keys for the same control do not cancel each other
function DriveInput.Set(control: Control, source: any, down: boolean)
	local sources = held[control]
	if not sources then
		sources = {}
		held[control] = sources
	end
	sources[source] = if down then true else nil :: any
end

local function reset()
	table.clear(held)
	analog.Gas, analog.Brake, analog.Steer = 0, 0, 0
end

local function on(control: Control): number
	local sources = held[control]
	return if sources and next(sources) ~= nil then 1 else 0
end

function DriveInput.Read(): Dynamics.Input
	result.Throttle = math.max(on("Gas"), analog.Gas) - math.max(on("Brake"), analog.Brake)
	result.Steer = math.clamp(on("Right") - on("Left") + analog.Steer, -1, 1)
	result.Drift = on("Drift") > 0
	return result
end

local function onAnalog(input: InputObject)
	if input.KeyCode == Key.Thumbstick1 then
		local x = input.Position.X
		-- squared curve: fine control in the middle
		analog.Steer = if math.abs(x) < DEAD_ZONE then 0 else x * math.abs(x)
	elseif input.KeyCode == Key.ButtonR2 then
		analog.Gas = input.Position.Z
	elseif input.KeyCode == Key.ButtonL2 then
		analog.Brake = input.Position.Z
	end
end

function DriveInput.Start()
	DriveInput.Stop()
	table.insert(connections, UserInputService.InputBegan:Connect(function(input)
		-- "processed" is ignored on purpose: the default controls also claim WASD. Typing is what must not steer.
		local control = KEYS[input.KeyCode]
		if control and not UserInputService:GetFocusedTextBox() then
			DriveInput.Set(control, input.KeyCode, true)
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		local control = KEYS[input.KeyCode]
		if control then
			DriveInput.Set(control, input.KeyCode, false)
		elseif input.KeyCode == Key.ButtonR2 or input.KeyCode == Key.ButtonL2 or input.KeyCode == Key.Thumbstick1 then
			onAnalog(input)
		end
	end))
	table.insert(connections, UserInputService.InputChanged:Connect(onAnalog))
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(reset))
end

function DriveInput.Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	reset()
end

return DriveInput
