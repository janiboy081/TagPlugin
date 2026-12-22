--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Plain splash until the player data has arrived; IntroController takes over with the real title screen.
local splash = Instance.new("ScreenGui")
splash.Name = "Splash"
splash.IgnoreGuiInset = true
splash.ResetOnSpawn = false
splash.DisplayOrder = 1000
local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundColor3 = Color3.fromRGB(64, 178, 191)
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.FredokaOne
label.TextSize = 48
label.Text = "PawHaven wird geladen …"
label.Parent = splash
splash.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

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
task.delay(10, function()
	splash:Destroy()
end)

-- Menus register themselves with the MenuController in Init.
Loader.Run({ script.Parent:WaitForChild("Controllers"), script.Parent:WaitForChild("Menus") })
splash:Destroy()
