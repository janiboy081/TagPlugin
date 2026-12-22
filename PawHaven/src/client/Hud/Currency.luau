--!strict
-- Cash and Gems in the upper right corner: counts up and down, shows every change as a small popup.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local ClientData = require(script.Parent.Parent.ClientData)
local MenuController = require(script.Parent.Parent.MenuController)
local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local Widgets = require(script.Parent.Widgets)

local WIDTH, HEIGHT, GAP = 176, 46, 8
local COUNT = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FLOAT = TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Currency = {}
Currency.Height = HEIGHT * 2 + GAP

local function buildPill(parent: Frame, key: string, icon: string, color: Color3, y: number)
	local pill = UIKit.New("TextButton", {
		Name = key,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Colors.Surface,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, y),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Parent = parent,
	}, { UIKit.Corner(Theme.Corner.Pill), UIKit.Stroke(color, 3) })
	UIKit.Interactive(pill)
	pill.Activated:Connect(function()
		MenuController.Toggle("Premium")
	end)
	Widgets.Disc(icon, Widgets.Tint(color, 0.7), 36, { Position = UDim2.fromOffset(5, 5), Parent = pill })
	local label = UIKit.Text({
		Name = "Amount",
		FontFace = Theme.Fonts.Title,
		TextSize = 20,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(44, 0),
		Size = UDim2.new(1, -82, 1, 0),
		Parent = pill,
	})
	local plus = UIKit.Text({
		Text = "+",
		FontFace = Theme.Fonts.Title,
		TextSize = 20,
		TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0,
		BackgroundColor3 = color,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		Parent = pill,
	})
	UIKit.Corner(Theme.Corner.Pill).Parent = plus

	local shown = UIKit.New("NumberValue", { Name = "Shown", Parent = pill }) :: NumberValue
	local function render()
		label.Text = Format.Short(math.floor(shown.Value + 0.5))
	end
	shown:GetPropertyChangedSignal("Value"):Connect(render)

	local current: number = (ClientData.Get() :: any)[key]
	shown.Value = current
	render()

	ClientData.OnChanged(key, function(value: number)
		local delta = value - current
		if delta == 0 then
			return
		end
		current = value
		UIKit.Tween(shown, COUNT, { Value = value })
		local popup = UIKit.Text({
			Name = "Popup",
			Text = (if delta > 0 then "+" else "–") .. Format.Short(math.abs(delta)),
			FontFace = Theme.Fonts.Title,
			TextSize = 22,
			TextWrapped = false,
			TextColor3 = if delta > 0 then color else Theme.Colors.Danger,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -WIDTH - 10, 0, y + 10),
			Size = UDim2.fromOffset(120, 26),
			Parent = parent,
		})
		local stroke = UIKit.New("UIStroke", { Color = Theme.Colors.Surface, Thickness = 3, Parent = popup })
		UIKit.Tween(popup, FLOAT, { Position = UDim2.new(1, -WIDTH - 10, 0, y - 6), TextTransparency = 1 })
		UIKit.Tween(stroke, FLOAT, { Transparency = 1 })
		task.delay(FLOAT.Time, function()
			popup:Destroy()
		end)
	end)
end

-- Returns the holder (anchored to the upper right corner of root).
function Currency.Build(root: Frame): Frame
	local holder = UIKit.New("Frame", {
		Name = "Currency",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 10),
		Size = UDim2.fromOffset(WIDTH, Currency.Height),
		Parent = root,
	}) :: Frame
	buildPill(holder, "Cash", "💵", Theme.Colors.Cash, 0)
	buildPill(holder, "Gems", "💎", Theme.Colors.Gems, HEIGHT + GAP)
	return holder
end

return Currency
