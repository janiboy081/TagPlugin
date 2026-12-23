--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Loader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loader"))

Loader.Run({ script.Parent:WaitForChild("Services") })
workspace:SetAttribute("ServerReady", true)
