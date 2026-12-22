--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
if not workspace:GetAttribute("ServerReady") then
	workspace:GetAttributeChangedSignal("ServerReady"):Wait()
end

local Loader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loader"))
local ClientData = require(script.Parent:WaitForChild("ClientData"))
ClientData.Load()

-- Menus register themselves with the MenuController in Init.
Loader.Run({ script.Parent:WaitForChild("Controllers"), script.Parent:WaitForChild("Menus") })
