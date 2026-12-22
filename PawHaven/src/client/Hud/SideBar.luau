--!strict
--[[
	Buttons at the right edge below the currency: the important ones large with a label, the others as small round
	buttons. PC: one column. Touch: one large and two small rows, so the jump button stays free.
]]
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent
local Currency = require(Client.Hud.Currency)
local EmoteController = require(Client.Controllers.EmoteController)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(Client.Hud.Widgets)

export type Layout = { Columns: number, Big: Vector2, Small: Vector2, Size: Vector2, Scale: number }

local SideBar = {}

local BIG = {
	{ Menu = "Premium", Text = "Shop", Icon = "🛍️", Color = Color3.fromRGB(255, 104, 160) },
	{ Menu = "Tasks", Text = "Aufgaben", Icon = "📋", Color = Color3.fromRGB(250, 183, 62) },
	{ Menu = "Housing", Text = "Haus", Icon = "🏠", Color = Color3.fromRGB(78, 190, 112) },
	{ Menu = "Trade", Text = "Handeln", Icon = "🤝", Color = Color3.fromRGB(150, 104, 240) },
}
local SMALL = {
	{ Menu = "Daily", Icon = "🎁", Color = Color3.fromRGB(250, 183, 62) },
	{ Menu = "Journal", Icon = "📖", Color = Color3.fromRGB(255, 122, 89) },
	{ Menu = "Map", Icon = "🗺️", Color = Color3.fromRGB(64, 178, 191) },
	{ Menu = "Vehicles", Icon = "🚗", Color = Color3.fromRGB(66, 150, 245) },
	{ Menu = "Album", Icon = "📒", Color = Color3.fromRGB(150, 104, 240) },
	{ Menu = "@Emotes", Icon = "😀", Color = Color3.fromRGB(64, 178, 191) },
	{ Menu = "Settings", Icon = "⚙️", Color = Color3.fromRGB(134, 120, 146) },
	{ Menu = "Main", Icon = "☰", Color = Color3.fromRGB(255, 104, 160) },
}
SideBar.Top = 10 + Currency.Height + 14

function SideBar.Layout(viewport: Vector2, touch: boolean): Layout
	if not touch then
		local big, small = Vector2.new(96, 77), Vector2.new(48, 48)
		return { Columns = 1, Big = big, Small = small, Size = Vector2.new(96, #BIG * big.Y + #SMALL / 2 * small.Y), Scale = 1 }
	end
	local big, small = Vector2.new(68, 72), Vector2.new(68, 60)
	local screenScale = math.clamp(math.min(viewport.X / 1280, viewport.Y / 720), 0.5, 1.6)
	return {
		Columns = 4, Big = big, Small = small, Size = Vector2.new(#BIG * big.X, big.Y + #SMALL / 4 * small.Y),
		Scale = math.clamp(40 / (54 * screenScale), 1, 1.25),
	}
end

-- Returns (frame, setBadge(menuName, count)).
function SideBar.Build(root: Frame): (Frame, (string, number) -> ())
	local side = UIKit.New("Frame", {
		Name = "SideBar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, SideBar.Top), Parent = root,
	}) :: Frame
	local scale = UIKit.New("UIScale", { Parent = side })
	local buttons: { [string]: { Button: TextButton, Disc: Frame, Badge: (number) -> () } } = {}

	local function add(item: any, label: string?)
		local button = UIKit.New("TextButton", {
			Name = item.Menu:gsub("@", ""), Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Parent = side,
		}) :: TextButton
		local size = if label then 50 else 40
		local disc = Widgets.Disc(item.Icon, item.Color, size, {
			Name = "Disc", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Parent = button,
		})
		UIKit.Stroke(Theme.Colors.Surface, 3).Parent = disc
		if item.Menu == "Main" then
			(disc:FindFirstChildOfClass("TextLabel") :: TextLabel).TextColor3 = Theme.Colors.TextOnColor
		end
		if label then
			local text = UIKit.Text({
				Name = "Label", Text = label, FontFace = Theme.Fonts.Title, TextSize = 14, TextColor3 = Theme.Colors.TextOnColor,
				TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 18), ZIndex = 2, Parent = button,
			})
			UIKit.New("UIStroke", { Color = Theme.Colors.Shade, Thickness = 2, Transparency = 0.2, Parent = text })
		end
		UIKit.Interactive(button)
		button.Activated:Connect(function()
			if item.Menu == "@Emotes" then
				EmoteController.Toggle()
			else
				MenuController.Toggle(item.Menu)
			end
		end)
		buttons[item.Menu] = { Button = button, Disc = disc, Badge = Widgets.Badge(button, UDim2.new(0.5, size / 2 - 3, 0, 9)) }
	end
	for _, item in BIG do
		add(item, item.Text)
	end
	for _, item in SMALL do
		add(item)
	end

	local function relayout()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local layout = SideBar.Layout(viewport, UserInputService.TouchEnabled and not GuiService:IsTenFootInterface())
		side.Size = UDim2.fromOffset(layout.Size.X, layout.Size.Y)
		scale.Scale = layout.Scale
		for i, item in BIG do
			local button = buttons[item.Menu].Button
			button.Size = UDim2.fromOffset(layout.Big.X, layout.Big.Y)
			button.Position = UDim2.fromOffset((i - 1) % layout.Columns * layout.Big.X, (i - 1) // layout.Columns * layout.Big.Y)
		end
		local perRow = if layout.Columns == 1 then 2 else 4
		local top = math.ceil(#BIG / layout.Columns) * layout.Big.Y
		for i, item in SMALL do
			local button = buttons[item.Menu].Button
			button.Size = UDim2.fromOffset(layout.Small.X, layout.Small.Y)
			button.Position = UDim2.fromOffset((i - 1) % perRow * layout.Small.X, top + (i - 1) // perRow * layout.Small.Y)
			buttons[item.Menu].Disc.Size = if perRow == 4 then UDim2.fromOffset(52, 52) else UDim2.fromOffset(40, 40)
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
	return side, function(menu: string, count: number)
		if buttons[menu] then
			buttons[menu].Badge(count)
		end
	end
end

return SideBar
