--!strict
-- Small interface parts shared by HUD, main menu, profile, settings and map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Roles = require(ReplicatedStorage.Shared.Config.Roles)
local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)

type Props = { [string]: any }
local New = UIKit.New
local WHITE = Color3.new(1, 1, 1)

local Widgets = {}

-- Pastel version of a colour for large areas.
function Widgets.Tint(color: Color3, amount: number?): Color3
	return color:Lerp(WHITE, amount or 0.8)
end

function Widgets.Avatar(userId: number, props: Props): ImageLabel
	local all: Props = {
		BackgroundColor3 = Widgets.Tint(Theme.Colors.Secondary, 0.65),
		Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`,
	}
	for k, v in props do
		all[k] = v
	end
	return New("ImageLabel", all, { UIKit.Corner(Theme.Corner.Pill), UIKit.Stroke(Theme.Colors.Surface, 3) })
end

-- Coloured circle with an emoji.
function Widgets.Disc(icon: string, color: Color3, size: number, props: Props?): Frame
	local all: Props = { BackgroundColor3 = color, Size = UDim2.fromOffset(size, size) }
	for k, v in props or {} do
		all[k] = v
	end
	return New("Frame", all, {
		UIKit.Corner(Theme.Corner.Pill),
		UIKit.Bevel(0.9),
		UIKit.Text({
			Text = icon,
			TextSize = math.floor(size * 0.52),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = false,
			Size = UDim2.fromScale(1, 1),
		}),
	})
end

-- Red counter in the upper right corner of its parent. Returns set(count); 0 hides it.
function Widgets.Badge(parent: Instance, position: UDim2): (number) -> ()
	local label = UIKit.Text({
		Name = "Badge",
		Text = "",
		FontFace = Theme.Fonts.Title,
		TextSize = 14,
		TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Colors.Danger,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(24, 24),
		Visible = false,
		ZIndex = 5,
		Parent = parent,
	})
	UIKit.Corner(Theme.Corner.Pill).Parent = label
	UIKit.Stroke(Theme.Colors.Surface, 2).Parent = label
	local scale = New("UIScale", { Parent = label })
	local shown = 0
	return function(count: number)
		if count == shown then
			return
		end
		label.Visible = count > 0
		label.Text = if count > 9 then "9+" else tostring(count)
		if count > shown then
			scale.Scale = 0.4
			UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
		end
		shown = count
	end
end

-- Level circle + progress bar + role line.
function Widgets.LevelBar(props: Props, role: string?, level: number, progress: number): Frame
	local info = Roles.Get(role)
	local all: Props = { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40) }
	for k, v in props do
		all[k] = v
	end
	local frame = New("Frame", all)
	Widgets.Disc("", info.Color, 40, { Name = "LevelDisc", Parent = frame })
	UIKit.Text({
		Text = tostring(level),
		FontFace = Theme.Fonts.Title,
		TextSize = 18,
		TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(40, 40),
		ZIndex = 2,
		Parent = frame,
	})
	UIKit.Text({
		Text = `{info.Icon} {info.Name} · Level {level}`,
		FontFace = Theme.Fonts.Bold,
		TextSize = 14,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(48, 0),
		Size = UDim2.new(1, -48, 0, 20),
		Parent = frame,
	})
	local _, set = UIKit.ProgressBar({
		Color = info.Color,
		Position = UDim2.fromOffset(48, 24),
		Size = UDim2.new(1, -48, 0, 12),
		Parent = frame,
	})
	set(progress)
	return frame
end

-- Row of exclusive options. onSelect only fires for clicks on another option. Returns (frame, set(id)).
function Widgets.Choice(props: Props, options: { { Id: string, Text: string } }, selected: string?, onSelect: (string) -> ()): (Frame, (string?) -> ())
	local all: Props = { BackgroundColor3 = Theme.Colors.SurfaceAlt, Size = UDim2.fromOffset(300, 44) }
	for k, v in props do
		all[k] = v
	end
	local frame = New("Frame", all, { UIKit.Corner(Theme.Corner.Button), UIKit.Padding(4) })
	local buttons: { [string]: TextButton } = {}
	local current = selected
	local function render()
		for id, button in buttons do
			local active = id == current
			button.BackgroundColor3 = if active then Theme.Colors.Secondary else Theme.Colors.SurfaceAlt
			button.TextColor3 = if active then Theme.Colors.TextOnColor else Theme.Colors.TextSoft
		end
	end
	for i, option in options do
		buttons[option.Id] = New("TextButton", {
			Text = option.Text,
			FontFace = Theme.Fonts.Title,
			TextSize = 16,
			AutoButtonColor = false,
			Position = UDim2.fromScale((i - 1) / #options, 0),
			Size = UDim2.fromScale(1 / #options, 1),
			Parent = frame,
		}, { UIKit.Corner(10) })
		UIKit.Interactive(buttons[option.Id])
		buttons[option.Id].Activated:Connect(function()
			if current ~= option.Id then
				current = option.Id
				render()
				onSelect(option.Id)
			end
		end)
	end
	render()
	return frame, function(id: string?)
		current = id
		render()
	end
end

-- 0..1 slider with step buttons (also usable with a gamepad). onChange fires for every movement by the player.
function Widgets.Slider(props: Props, maid: Maid.Maid, initial: number, onChange: (number) -> ()): (Frame, (number) -> ())
	local all: Props = { BackgroundTransparency = 1, Size = UDim2.fromOffset(340, 44) }
	for k, v in props do
		all[k] = v
	end
	local frame = New("Frame", all)
	local value = initial
	local track = New("TextButton", {
		Name = "Track",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(52, 0),
		Size = UDim2.new(1, -156, 1, 0),
		Parent = frame,
	})
	local rail = New("Frame", {
		BackgroundColor3 = Theme.Colors.SurfaceAlt,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 14),
		Parent = track,
	}, { UIKit.Corner(Theme.Corner.Pill) })
	local fill = New("Frame", { BackgroundColor3 = Theme.Colors.Secondary, Parent = rail }, { UIKit.Corner(Theme.Corner.Pill) })
	local knob = New("Frame", {
		Name = "Knob",
		BackgroundColor3 = Theme.Colors.Surface,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(28, 28),
		ZIndex = 2,
		Parent = rail,
	}, { UIKit.Corner(Theme.Corner.Pill), UIKit.Stroke(Theme.Colors.Secondary, 4) })
	local label = UIKit.Text({
		Name = "Value",
		FontFace = Theme.Fonts.Title,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(1, -52, 0, 0),
		Size = UDim2.new(0, 52, 1, 0),
		Parent = frame,
	})
	local function render()
		fill.Size = UDim2.fromScale(value, 1)
		knob.Position = UDim2.fromScale(value, 0.5)
		label.Text = `{math.floor(value * 100 + 0.5)} %`
	end
	local function change(new: number)
		new = math.floor(math.clamp(new, 0, 1) * 100 + 0.5) / 100
		if new ~= value then
			value = new
			render()
			onChange(value)
		end
	end
	for _, step in { { Text = "–", X = UDim2.new(), By = -0.1 }, { Text = "+", X = UDim2.new(1, -96, 0, 0), By = 0.1 } } do
		UIKit.Button({
			Text = step.Text,
			Color = Theme.Colors.SurfaceAlt,
			TextColor3 = Theme.Colors.Text,
			Position = step.X + UDim2.fromOffset(0, 2),
			Size = UDim2.fromOffset(40, 40),
			Parent = frame,
			OnClick = function()
				change(value + step.By)
			end,
		})
	end

	local dragging = false
	local function follow(input: InputObject)
		local width = track.AbsoluteSize.X
		if width > 0 then
			change((input.Position.X - track.AbsolutePosition.X) / width)
		end
	end
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	track.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			follow(input)
		end
	end)
	maid:Add(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			follow(input)
		end
	end))
	maid:Add(UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			dragging = false
		end
	end))
	render()
	return frame, function(new: number)
		if not dragging then
			value = math.clamp(new, 0, 1)
			render()
		end
	end
end

-- Paw print drawn from circles. Used by the logo and the title background.
function Widgets.Paw(size: number, color: Color3, transparency: number, props: Props?): Frame
	local all: Props = { BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size) }
	for k, v in props or {} do
		all[k] = v
	end
	local paw = New("Frame", all)
	for _, blob in { { 0.5, 0.68, 0.56, 0.48 }, { 0.14, 0.42, 0.23, 0.29 }, { 0.37, 0.2, 0.24, 0.32 }, { 0.63, 0.2, 0.24, 0.32 }, { 0.86, 0.42, 0.23, 0.29 } } do
		New("Frame", {
			BackgroundColor3 = color,
			BackgroundTransparency = transparency,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(blob[1], blob[2]),
			Size = UDim2.fromScale(blob[3], blob[4]),
			Parent = paw,
		}, { UIKit.Corner(Theme.Corner.Pill) })
	end
	return paw
end

return Widgets
