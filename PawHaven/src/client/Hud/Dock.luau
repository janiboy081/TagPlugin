--!strict
-- The bar with round menu buttons at the bottom of the screen.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local MenuController = require(script.Parent.Parent.MenuController)
local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local Widgets = require(script.Parent.Widgets)

export type Item = { Menu: string, Text: string, Icon: string, Color: Color3, Compact: boolean }
export type Layout = { Compact: boolean, Scale: number, Right: number? } -- Right: distance to the screen edge in real pixels

local CELL, HEIGHT, PAD = 84, 86, 10
local MIN_TOUCH = 50 -- real pixels per button on touch screens

local Dock = {}

-- The order is also the order of the number keys.
Dock.Items = {
	{ Menu = "Inventory", Text = "Haustiere", Icon = "🐾", Color = Color3.fromRGB(255, 122, 89), Compact = true },
	{ Menu = "Tasks", Text = "Aufgaben", Icon = "📋", Color = Color3.fromRGB(250, 183, 62), Compact = true },
	{ Menu = "Housing", Text = "Haus", Icon = "🏠", Color = Color3.fromRGB(78, 190, 112), Compact = true },
	{ Menu = "Vehicles", Text = "Fahrzeuge", Icon = "🚗", Color = Color3.fromRGB(66, 150, 245), Compact = false },
	{ Menu = "Trade", Text = "Handeln", Icon = "🤝", Color = Color3.fromRGB(150, 104, 240), Compact = false },
	{ Menu = "Map", Text = "Karte", Icon = "🗺️", Color = Color3.fromRGB(64, 178, 191), Compact = true },
	{ Menu = "Main", Text = "Menü", Icon = "☰", Color = Color3.fromRGB(255, 104, 160), Compact = true },
} :: { Item }

function Dock.Width(compact: boolean): number
	local n = 0
	for _, item in Dock.Items do
		if item.Compact or not compact then
			n += 1
		end
	end
	return n * CELL + PAD * 2
end

-- Touch: the bar sits between the thumbstick area (left 40 %) and the jump button of Roblox; if the full bar does
-- not fit there, only the most important buttons remain (the rest is in the main menu).
function Dock.Layout(viewport: Vector2, touch: boolean): Layout
	if not touch then
		return { Compact = false, Scale = 1 }
	end
	local screenScale = math.clamp(math.min(viewport.X / 1280, viewport.Y / 720), 0.5, 1.6) -- as in UIKit.ScreenScale
	local jump = if math.min(viewport.X, viewport.Y) <= 500 then 95 else 170
	local right = jump + 12
	local scale = math.clamp(MIN_TOUCH / (CELL * screenScale), 1, 1.25)
	local space = viewport.X * 0.6 - right
	local compact = Dock.Width(false) * scale * screenScale > space
	if compact then
		scale = math.clamp(space / (Dock.Width(true) * screenScale), 0.9, scale)
	end
	return { Compact = compact, Scale = scale, Right = right }
end

-- Returns (frame, setBadge(menuName, count)).
function Dock.Build(root: Frame): (Frame, (string, number) -> ())
	local dock = UIKit.Panel({
		Name = "Dock",
		BackgroundColor3 = Theme.Colors.Background,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(Dock.Width(false), HEIGHT),
		Radius = 30,
		Parent = root,
	})
	UIKit.Stroke(Theme.Colors.Shade, 3, 0.86).Parent = dock
	local scale = UIKit.New("UIScale", { Parent = dock })
	local row = UIKit.New("Frame", {
		Name = "Row", BackgroundTransparency = 1, Position = UDim2.fromOffset(PAD, 0), Size = UDim2.new(1, -PAD * 2, 1, 0), Parent = dock,
	}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new() }) })

	local buttons: { [string]: { Button: TextButton, Hint: TextLabel, Disc: Frame, Badge: (number) -> () } } = {}
	for i, item in Dock.Items do
		local button = UIKit.New("TextButton", {
			Name = item.Menu,
			Text = "",
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Size = UDim2.new(0, CELL, 1, 0),
			LayoutOrder = i,
			Parent = row,
		}) :: TextButton
		local disc = Widgets.Disc(item.Icon, item.Color, 52, {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 7), Parent = button,
		})
		UIKit.Stroke(Theme.Colors.Surface, 3).Parent = disc
		if item.Menu == "Main" then
			(disc:FindFirstChildOfClass("TextLabel") :: TextLabel).TextColor3 = Theme.Colors.TextOnColor
		end
		UIKit.Text({
			Name = "Label",
			Text = item.Text,
			FontFace = Theme.Fonts.Bold,
			TextSize = 14,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 62),
			Size = UDim2.new(1, 0, 0, 18),
			Parent = button,
		})
		local hint = UIKit.Text({
			Name = "KeyHint",
			Text = tostring(i),
			FontFace = Theme.Fonts.Bold,
			TextSize = 12,
			TextColor3 = Theme.Colors.TextSoft,
			TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundTransparency = 0,
			BackgroundColor3 = Theme.Colors.Surface,
			Position = UDim2.fromOffset(8, 4),
			Size = UDim2.fromOffset(18, 18),
			ZIndex = 3,
			Parent = button,
		})
		UIKit.Corner(6).Parent = hint
		UIKit.Interactive(button)
		button.Activated:Connect(function()
			MenuController.Toggle(item.Menu)
		end)
		buttons[item.Menu] = { Button = button, Hint = hint, Disc = disc, Badge = Widgets.Badge(button, UDim2.new(0.5, 24, 0, 13)) }
	end

	local function relayout()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local touch = UserInputService.TouchEnabled and not GuiService:IsTenFootInterface()
		local layout = Dock.Layout(viewport, touch)
		for _, item in Dock.Items do
			buttons[item.Menu].Button.Visible = item.Compact or not layout.Compact
			buttons[item.Menu].Hint.Visible = UserInputService.KeyboardEnabled and not touch
		end
		scale.Scale = layout.Scale
		dock.Size = UDim2.fromOffset(Dock.Width(layout.Compact), HEIGHT)
		if layout.Right then
			dock.AnchorPoint = Vector2.new(1, 1)
			dock.Position = UDim2.new(1, -layout.Right / UIKit.ScreenScale(), 1, -10)
		else
			dock.AnchorPoint = Vector2.new(0.5, 1)
			dock.Position = UDim2.new(0.5, 0, 1, -10)
		end
	end
	relayout()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
	end

	-- ring around the button of the open menu
	MenuController.Changed:Connect(function(open: string?)
		for name, entry in buttons do
			local stroke = entry.Disc:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if name == open then Theme.Colors.Text else Theme.Colors.Surface
			end
		end
	end)

	return dock, function(menu: string, count: number)
		if buttons[menu] then
			buttons[menu].Badge(count)
		end
	end
end

return Dock
