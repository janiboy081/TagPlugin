--!strict
-- The title scene: sky, sun, drifting clouds, hills with little houses, rising paw prints and the logotype.
-- Everything is made of frames and text. Only builds and animates; the flow is in IntroController.
local RunService = game:GetService("RunService")

local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local Widgets = require(script.Parent.Widgets)

local New = UIKit.New
local PILL = Theme.Corner.Pill
local CORAL, LAGOON, CREAM = Theme.Colors.Primary, Theme.Colors.Secondary, Color3.fromRGB(255, 244, 222)

type Drift = { Frame: Frame, X: number, Y: number, SpeedX: number, SpeedY: number, Sway: number }
export type Title = {
	Gui: ScreenGui,
	Root: Frame,
	Center: Frame, -- 620 x 590, logo in the upper 300 pixels, the rest is free for buttons
	Logo: Frame,
	Destroy: () -> (),
}

local Title = {}

local function blob(parent: Instance, color: Color3, x: number, y: number, w: number, h: number, z: number?): Frame
	return New("Frame", {
		BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h),
		ZIndex = z or 1, Parent = parent,
	}, { UIKit.Corner(PILL) })
end

local function cloud(parent: Instance, width: number): Frame
	local frame = New("Frame", { Name = "Cloud", BackgroundTransparency = 1, Size = UDim2.fromOffset(width, width * 0.5), Parent = parent })
	for _, b in { { 0.5, 0.72, 1, 0.5 }, { 0.35, 0.45, 0.42, 0.75 }, { 0.62, 0.36, 0.48, 0.72 } } do
		blob(frame, Color3.new(1, 1, 1), b[1], b[2], b[3], b[4])
	end
	return frame
end

-- Upper part of a large circle whose highest point is `top` pixels above the lower edge.
local function hill(parent: Instance, color: Color3, x: number, diameter: number, top: number, z: number)
	New("Frame", {
		BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 1, -top), Size = UDim2.fromOffset(diameter, diameter),
		ZIndex = z, Parent = parent,
	}, { New("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
end

local function house(parent: Instance, x: number, bottom: number, size: number, wall: Color3, roof: Color3)
	local frame = New("Frame", {
		Name = "House", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, 1, -bottom),
		Size = UDim2.fromOffset(size, size), ZIndex = 4, Parent = parent,
	})
	New("Frame", {
		BackgroundColor3 = roof, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(0.76, 0.76),
		Rotation = 45, Parent = frame,
	}, { UIKit.Corner(8) })
	New("Frame", {
		BackgroundColor3 = wall, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.86, 0.56),
		ZIndex = 2, Parent = frame,
	}, { UIKit.Corner(6) })
	New("Frame", {
		BackgroundColor3 = Color3.fromRGB(150, 104, 72), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.36, 1),
		Size = UDim2.fromScale(0.2, 0.36), ZIndex = 3, Parent = frame,
	}, { UIKit.Corner(5) })
	New("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 226, 130), Position = UDim2.fromScale(0.58, 0.58), Size = UDim2.fromScale(0.2, 0.2), ZIndex = 3, Parent = frame,
	}, { UIKit.Corner(5) })
end

-- Paw print whose big pad is a little home with door and window.
local function emblem(parent: Instance)
	local paw = Widgets.Paw(132, CORAL, 0, {
		Name = "Emblem", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Parent = parent,
	})
	New("Frame", {
		BackgroundColor3 = CREAM, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromScale(0.17, 0.28),
		ZIndex = 3, Parent = paw,
	}, { UIKit.Corner(11) })
	New("Frame", { BackgroundColor3 = LAGOON, Position = UDim2.fromScale(0.53, 0.77), Size = UDim2.fromScale(0.03, 0.03), ZIndex = 4, Parent = paw }, { UIKit.Corner(PILL) })
end

local function word(parent: Instance, text: string, color: Color3, right: boolean)
	-- shadow first, then the letters with a thick cream outline
	for layer = 1, 2 do
		local label = UIKit.Text({
			Name = text, Text = text, FontFace = Theme.Fonts.Title, TextSize = 96, TextWrapped = false,
			TextColor3 = if layer == 1 then Theme.Colors.Shade else color,
			TextTransparency = if layer == 1 then 0.75 else 0,
			TextXAlignment = if right then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
			Position = UDim2.new(if right then 0.42 else 0, if right then 3 else 0, 0, if layer == 1 then 136 else 128),
			Size = UDim2.new(if right then 0.58 else 0.42, -3, 0, 104),
			ZIndex = layer, Parent = parent,
		})
		if layer == 2 then
			New("UIStroke", { Color = CREAM, Thickness = 7, LineJoinMode = Enum.LineJoinMode.Round, Parent = label })
		end
	end
end

function Title.Build(animated: boolean): Title
	local gui, root = UIKit.Screen("TitleScreen", 15) -- above the HUD, below menus, so that the settings can be opened
	gui.IgnoreGuiInset = true

	local sky = New("Frame", { Name = "Sky", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = root }, {
		New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 196, 220)),
				ColorSequenceKeypoint.new(0.6, Color3.fromRGB(190, 232, 226)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 233, 196)),
			}),
		}),
	})
	New("TextButton", { Name = "ClickBlocker", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
	New("Frame", {
		Name = "Sun", BackgroundColor3 = Color3.fromRGB(255, 221, 120), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.85, 0.18),
		Size = UDim2.fromOffset(130, 130), Parent = sky,
	}, { UIKit.Corner(PILL), UIKit.Stroke(Color3.fromRGB(255, 240, 190), 14, 0.55) })

	local drifts: { Drift } = {}
	local function drift(frame: Frame, x: number, y: number, speedX: number, speedY: number, sway: number)
		frame.Position = UDim2.fromScale(x, y)
		table.insert(drifts, { Frame = frame, X = x, Y = y, SpeedX = speedX, SpeedY = speedY, Sway = sway })
	end
	drift(cloud(sky, 220), 0.05, 0.1, 0.008, 0, 0)
	drift(cloud(sky, 150), 0.42, 0.04, 0.012, 0, 0)
	drift(cloud(sky, 260), 0.72, 0.24, 0.006, 0, 0)
	drift(cloud(sky, 130), 0.2, 0.36, 0.014, 0, 0)

	hill(sky, Color3.fromRGB(172, 224, 166), 0.52, 1000, 165, 1)
	hill(sky, Color3.fromRGB(150, 214, 150), 0.18, 1100, 200, 2)
	hill(sky, Color3.fromRGB(134, 204, 140), 0.86, 1200, 215, 2)
	house(sky, 0.1, 184, 92, Color3.fromRGB(255, 246, 226), CORAL)
	house(sky, 0.21, 192, 74, Color3.fromRGB(255, 232, 214), Color3.fromRGB(150, 104, 240))
	house(sky, 0.8, 205, 82, Color3.fromRGB(240, 250, 246), LAGOON)
	house(sky, 0.92, 202, 98, Color3.fromRGB(255, 244, 214), Color3.fromRGB(250, 183, 62))
	hill(sky, Color3.fromRGB(110, 190, 122), 0.5, 3200, 120, 5)

	if animated then
		for i = 1, 8 do
			local color = if i % 2 == 0 then CORAL else LAGOON
			local paw = Widgets.Paw(26 + (i * 13) % 26, color, 0.6, { Rotation = (i * 47) % 60 - 30, ZIndex = 6, Parent = sky })
			drift(paw, (i - 0.5) / 8, (i * 0.37) % 1, 0, -0.035 - (i % 3) * 0.012, 0.012)
		end
	end

	local center = New("Frame", {
		Name = "Center", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(620, 590), ZIndex = 2, Parent = root,
	})
	local logo = New("Frame", { Name = "Logo", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 290), Parent = center })
	emblem(logo)
	word(logo, "Paw", CORAL, false)
	word(logo, "Haven", LAGOON, true)
	local ribbon = UIKit.Text({
		Text = "Ein Zuhause für kleine Pfoten", FontFace = Theme.Fonts.Bold, TextSize = 19, TextColor3 = Theme.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = CREAM,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 246), Size = UDim2.fromOffset(310, 36), Parent = logo,
	})
	UIKit.Corner(PILL).Parent = ribbon

	local connection: RBXScriptConnection? = nil
	if animated then
		local time = 0
		connection = RunService.RenderStepped:Connect(function(dt)
			time += dt
			for i, d in drifts do
				d.X = if d.X > 1.05 then -0.25 else d.X + d.SpeedX * dt
				d.Y = if d.Y < -0.1 then 1.02 else d.Y + d.SpeedY * dt
				d.Frame.Position = UDim2.fromScale(d.X + math.sin(time + i) * d.Sway, d.Y)
			end
			logo.Position = UDim2.fromOffset(0, math.sin(time * 1.4) * 5)
		end)
	end
	return {
		Gui = gui, Root = root, Center = center, Logo = logo,
		Destroy = function()
			if connection then
				connection:Disconnect()
			end
			gui:Destroy()
		end,
	}
end

return Title
