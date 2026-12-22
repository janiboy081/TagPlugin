--!strict
--[[
	First picture after joining, shown before anything else has been replicated. That is why it needs no other module.
	Sky and logo stand exactly where Hud/Title puts them, so the change to the real title screen is not visible.
	Main.client removes it as soon as the title screen exists.
]]
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")

local LAST_RESORT = 60 -- never lock anybody behind it
local CORAL, LAGOON, CREAM, INK = Color3.fromRGB(255, 122, 89), Color3.fromRGB(64, 178, 191), Color3.fromRGB(255, 244, 222), Color3.fromRGB(62, 48, 74)
local PAW = { { 0.5, 0.68, 0.56, 0.48 }, { 0.14, 0.42, 0.23, 0.29 }, { 0.37, 0.2, 0.24, 0.32 }, { 0.63, 0.2, 0.24, 0.32 }, { 0.86, 0.42, 0.23, 0.29 } }
local TITLE = Font.new("rbxasset://fonts/families/FredokaOne.json")

local function frame(parent: Instance, props: { [string]: any }, radius: number?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for key, value in props do
		(f :: any)[key] = value
	end
	if radius then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(radius, 0)
		corner.Parent = f
	end
	f.Parent = parent
	return f
end

local function paw(parent: Instance, size: number, color: Color3, position: UDim2, rotation: number): Frame
	local f = frame(parent, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = position, Size = UDim2.fromOffset(size, size), Rotation = rotation })
	for _, p in PAW do
		frame(f, { BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromScale(p[3], p[4]) }, 0.5)
	end
	return f
end

local function text(parent: Instance, content: string, size: number, color: Color3, props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = TITLE
	label.Text = content
	label.TextSize = size
	label.TextColor3 = color
	for key, value in props do
		(label :: any)[key] = value
	end
	label.Parent = parent
	return label
end

local gui = Instance.new("ScreenGui")
gui.Name = "Splash"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local sky = frame(gui, { Name = "Sky", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1) })
local gradient = Instance.new("UIGradient")
gradient.Rotation = 90
gradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 196, 220)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(190, 232, 226)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 233, 196)),
})
gradient.Parent = sky

local center = frame(gui, { Name = "Center", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 590), ZIndex = 2 })
local scale = Instance.new("UIScale")
scale.Parent = center

local emblem = paw(center, 132, CORAL, UDim2.fromScale(0.5, 0), 0)
frame(emblem, { BackgroundColor3 = CREAM, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(0.17, 0.28), ZIndex = 3 }, 0.4)
for i, word in { "Paw", "Haven" } do
	local right = i == 2
	local label = text(center, word, 96, if right then LAGOON else CORAL, {
		TextXAlignment = if right then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
		Position = UDim2.new(if right then 0.42 else 0, if right then 3 else 0, 0, 128),
		Size = UDim2.new(if right then 0.58 else 0.42, -3, 0, 104),
	})
	local outline = Instance.new("UIStroke")
	outline.Color = CREAM
	outline.Thickness = 7
	outline.Parent = label
end
local steps: { Frame } = {}
for i = 1, 5 do
	steps[i] = paw(center, 34, if i % 2 == 0 then LAGOON else CORAL, UDim2.new(0.5, (i - 3) * 62, 0, if i % 2 == 0 then 372 else 394), 90)
end
text(center, "PawHaven wird geladen …", 22, INK, { Position = UDim2.fromOffset(0, 452), Size = UDim2.new(1, 0, 0, 32) })

gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- paw prints walk by, one after the other
local time = 0
local connection = RunService.RenderStepped:Connect(function(dt: number)
	time += dt
	local camera = workspace.CurrentCamera
	if camera then
		scale.Scale = math.clamp(math.min(camera.ViewportSize.X / 1280, camera.ViewportSize.Y / 720), 0.5, 1.6)
	end
	for i, step in steps do
		local visible = math.clamp(math.sin(time * 3.4 - i * 0.75) + 0.6, 0.15, 1)
		for _, part in step:GetChildren() do
			(part :: Frame).BackgroundTransparency = 1 - visible
		end
	end
end)
gui.Destroying:Once(function()
	connection:Disconnect()
end)
task.delay(LAST_RESORT, function()
	gui:Destroy()
end)
