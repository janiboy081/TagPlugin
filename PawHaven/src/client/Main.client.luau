--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- The first picture comes from ReplicatedFirst (src/first/Splash); IntroController takes over with the title screen.
local function removeSplash()
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local splash = gui and gui:FindFirstChild("Splash")
	if splash then
		splash:Destroy()
	end
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end
if not workspace:GetAttribute("ServerReady") then
	workspace:GetAttributeChangedSignal("ServerReady"):Wait()
end

local Loader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loader"))
local ClientData = require(script.Parent:WaitForChild("ClientData"))
ClientData.Load()

-- Never let the splash block the game, even if a module hangs while starting.
task.delay(10, removeSplash)

-- Menus register themselves with the MenuController in Init.
Loader.Run({ script.Parent:WaitForChild("Controllers"), script.Parent:WaitForChild("Menus") })
removeSplash()
