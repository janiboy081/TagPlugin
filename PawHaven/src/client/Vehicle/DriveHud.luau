--!strict
-- Speedometer (bottom right) and, on touch devices, pedals and steering buttons.
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local VehicleMath = require(ReplicatedStorage.Shared.VehicleMath)
local Client = script.Parent.Parent
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)
local DriveInput = require(script.Parent.DriveInput)

export type Callbacks = { Exit: () -> (), Horn: () -> (), Recover: () -> () }
export type Hud = { Update: (speed: number, top: number) -> (), Destroy: () -> () }

local SEGMENTS = 14

local DriveHud = {}

-- Button that is active while a finger (or the mouse) holds it, even if the finger slides off.
local function hold(maid: Maid.Maid, root: Frame, text: string, caption: string, color: Color3, position: UDim2, control: DriveInput.Control)
	local button = UIKit.New("TextButton", {
		Name = control,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = color,
		BackgroundTransparency = 0.2,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(122, 122),
		Parent = root,
	}, { UIKit.Corner(Theme.Corner.Pill), UIKit.Stroke(Theme.Colors.Surface, 4, 0.3) })
	UIKit.Text({
		Text = text, TextSize = 46, FontFace = Theme.Fonts.Title, TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 1, -18), Parent = button,
	})
	UIKit.Text({
		Text = caption, TextSize = 17, FontFace = Theme.Fonts.Bold, TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 1, -40), Size = UDim2.new(1, 0, 0, 20), Parent = button,
	})
	local fingers: { [InputObject]: boolean } = {}
	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			fingers[input] = true
			DriveInput.Set(control, input, true)
			button.BackgroundTransparency = 0
		end
	end)
	maid:Add(UserInputService.InputEnded:Connect(function(input)
		if fingers[input] then
			fingers[input] = nil
			DriveInput.Set(control, input, false)
			button.BackgroundTransparency = if next(fingers) then 0 else 0.2
		end
	end))
end

function DriveHud.Show(title: string, callbacks: Callbacks): Hud
	local gui, root = UIKit.Screen("DriveHud", Theme.Layer.Hud)
	local maid = Maid.new()
	maid:Add(gui)
	local touch = UIKit.IsTouch()

	local panel = UIKit.Panel({
		Name = "Speedometer",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, if touch then -300 else -20),
		Size = UDim2.fromOffset(270, 132),
		Radius = Theme.Corner.Window,
		Stroke = Theme.Colors.Secondary,
		Parent = root,
	}, { UIKit.Padding(12, 16) })
	UIKit.Text({ Style = "Small", FontFace = Theme.Fonts.Bold, Text = title, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = panel })
	local number = UIKit.Text({
		Name = "Speed", Text = "0", TextSize = 46, FontFace = Theme.Fonts.Title, TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(0, 20), Size = UDim2.fromOffset(104, 48), Parent = panel,
	})
	UIKit.Text({ Style = "Small", Text = "km/h", Position = UDim2.fromOffset(112, 44), Size = UDim2.fromOffset(60, 20), Parent = panel })
	local bar = UIKit.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.new(0, 0, 1, -30), Size = UDim2.new(1, 0, 0, 28), Parent = panel,
	}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 4) }) })
	local segments: { Frame } = {}
	for i = 1, SEGMENTS do
		segments[i] = UIKit.New("Frame", {
			BackgroundColor3 = Theme.Colors.SurfaceAlt,
			Size = UDim2.new(1 / SEGMENTS, -4, 0, 8 + i * 1.4),
			LayoutOrder = i,
			Parent = bar,
		}, { UIKit.Corner(4) })
	end

	local actions = UIKit.New("Frame", {
		Name = "Actions", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, if touch then -442 else -162), Size = UDim2.fromOffset(400, if touch then 72 else 48), Parent = root,
	}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	local size = if touch then 72 else 48
	for i, action in
		{
			{ "📣", Theme.Colors.Warning, callbacks.Horn, "Horn" },
			{ "🔄", Theme.Colors.Secondary, callbacks.Recover, "Recover" },
			{ if touch then "🚪 Raus" else "🚪 Aussteigen", Theme.Colors.Danger, callbacks.Exit, "Exit" },
		} :: { { any } }
	do
		UIKit.Button({
			Name = action[4], Text = action[1], Color = action[2], OnClick = action[3], LayoutOrder = i,
			Size = UDim2.fromOffset(if i == 3 then 150 else size, size), Parent = actions,
		})
	end

	if touch then
		hold(maid, root, "◀", "", Theme.Colors.Secondary, UDim2.new(0, 100, 1, -110), "Left")
		hold(maid, root, "▶", "", Theme.Colors.Secondary, UDim2.new(0, 250, 1, -110), "Right")
		hold(maid, root, "▲", "Gas", Theme.Colors.Success, UDim2.new(1, -90, 1, -110), "Gas")
		hold(maid, root, "▼", "Bremse", Theme.Colors.Danger, UDim2.new(1, -230, 1, -110), "Brake")
		hold(maid, root, "💨", "Driften", Theme.Colors.Gems, UDim2.new(1, -370, 1, -110), "Drift")
	else
		UIKit.Text({
			Name = "Hint", Style = "Small", Text = "WASD fahren  ·  Umschalt driften  ·  H hupen  ·  R aufrichten  ·  Leertaste aussteigen",
			TextColor3 = Theme.Colors.TextOnColor, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.6,
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(620, 20), Parent = root,
		})
		-- enough time to read it, then it gets out of the way
		maid:Add(task.delay(8, function()
			local hint = root:FindFirstChild("Hint")
			if hint then
				hint:Destroy()
			end
		end))
	end

	local shown, lit = -1, 0
	return {
		Update = function(speed: number, top: number)
			local kmh = VehicleMath.ToKmh(speed)
			if kmh ~= shown then
				shown = kmh
				number.Text = tostring(kmh)
			end
			local now = math.clamp(math.floor(math.abs(speed) / math.max(top, 1) * SEGMENTS + 0.5), 0, SEGMENTS)
			if now ~= lit then
				lit = now
				for i, segment in segments do
					segment.BackgroundColor3 = if i > now
						then Theme.Colors.SurfaceAlt
						elseif i > SEGMENTS * 0.8 then Theme.Colors.Danger
						elseif i > SEGMENTS * 0.55 then Theme.Colors.Warning
						else Theme.Colors.Success
				end
			end
		end,
		Destroy = function()
			maid:Clean()
		end,
	}
end

return DriveHud
