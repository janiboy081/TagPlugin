--!strict
--[[
	MenuController - opens one window at a time. Menus live in Client/Menus and look like this:

		local Menu = {}
		function Menu.Init()
			MenuController.Register({
				Name = "Shop", Title = "Supermarkt", Icon = "🛒", Size = Vector2.new(860, 560),
				Open = function(content: Frame, maid, args) ... end, -- build the UI; may be called many times
			})
		end
		return Menu

	`content` is empty on every open. Everything added to `maid` is cleaned when the window closes.
	The body below the header is about Size.Y - 84 high and Size.X - 40 wide. Max. Size is 1160 x 660.

	Bare = true:   no header; `content` is the whole window and the menu draws its own title and close button.
	Bottom = fn:   the window stands at the bottom centre, fn() design pixels above the edge of the screen.
	Backdrop = c:  fills the screen behind the window with this colour; the window itself becomes invisible.

	Phones: windows are enlarged to the whole height of the screen and the other controls hide (HidesHud).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Theme = require(script.Parent.UI.Theme)
local UIKit = require(script.Parent.UI.UIKit)
local Widgets = require(script.Parent.Hud.Widgets)

export type Menu = {
	Name: string,
	Title: string,
	Icon: string,
	Size: Vector2?,
	Bare: boolean?,
	Bottom: (() -> number)?,
	Backdrop: Color3?,
	Open: (content: Frame, maid: Maid.Maid, args: any?) -> (),
}

local CLOSE_ACTION = "PawHavenCloseMenu"

local HEADER = 62 -- height of the coloured strip
local MAX_PHONE_SCALE = 1.35

local MenuController = {}
MenuController.Changed = Signal.new() -- (openMenuName?)

local menus: { [string]: Menu } = {}
local current: { Name: string, Gui: ScreenGui, Maid: Maid.Maid }? = nil

function MenuController.Register(menu: Menu)
	assert(menus[menu.Name] == nil, "duplicate menu " .. menu.Name)
	menus[menu.Name] = menu
end

function MenuController.Current(): string?
	return current and current.Name
end

-- True while a window covers the screen of a phone; controls at the edges would only be in the way.
function MenuController.HidesHud(): boolean
	return current ~= nil and UIKit.IsPhone()
end

-- Pixels below the Roblox buttons and between the notches of a phone. The HUD fills exactly this area.
local function safeArea(topBar: Vector2): Vector2
	local hud = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("Hud") :: ScreenGui?
	if hud and hud.AbsoluteSize.X > 0 then
		return hud.AbsoluteSize
	end
	local camera = workspace.CurrentCamera
	return (if camera then camera.ViewportSize else Vector2.new(1280, 720)) - topBar
end

--[[
	Scale of a window and the position of its centre relative to the middle of the area below the Roblox buttons, both
	in design pixels. screen: that area, bar: height of the strip with the Roblox buttons, barLeft: where they end.
]]
function MenuController._fit(size: Vector2, bottom: number, screen: Vector2, phone: boolean, bar: number, barLeft: number): (number, Vector2)
	local below = math.min((screen.X - 24) / size.X, (screen.Y - bottom - 16) / size.Y)
	if not phone then
		return math.min(1, below), Vector2.zero
	end
	below = math.min(MAX_PHONE_SCALE, below)
	if bottom > 0 then
		return below, Vector2.zero
	end
	-- beside the Roblox buttons the window may use the strip as well
	local full = math.min(MAX_PHONE_SCALE, (screen.X - barLeft - 24) / size.X, (screen.Y + bar - 16) / size.Y)
	if full <= below then
		return below, Vector2.zero
	end
	local left = math.max((screen.X - size.X * full) / 2, barLeft + 12)
	return full, Vector2.new(left + size.X * full / 2 - screen.X / 2, -bar / 2)
end

function MenuController.Close()
	local open = current
	if not open then
		return
	end
	current = nil
	ContextActionService:UnbindAction(CLOSE_ACTION)
	open.Maid:Clean()
	open.Gui:Destroy()
	MenuController.Changed:Fire(nil)
end

-- Coloured strip with paw prints behind the title.
local function buildHeader(window: Frame, color: Color3)
	local header = UIKit.New("Frame", {
		Name = "Header", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.new(1, 0, 0, HEADER), Parent = window,
	})
	-- taller than the strip, so that only the upper corners are round
	UIKit.New("Frame", { Name = "Fill", BackgroundColor3 = color, Size = UDim2.new(1, 0, 0, HEADER * 2), Parent = header }, {
		UIKit.Corner(Theme.Corner.Window),
		UIKit.New("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 184, 208)), Rotation = 90 }),
	})
	for i = 1, 7 do
		Widgets.Paw(if i % 2 == 0 then 34 else 44, Color3.new(1, 1, 1), 0.82, {
			Name = "Paw", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new((i - 0.4) / 7, 0, 0, if i % 2 == 0 then 44 else 18),
			Rotation = if i % 2 == 0 then 18 else -16, Parent = header,
		})
	end
	UIKit.New("Frame", {
		Name = "Line", BackgroundColor3 = Theme.Colors.Ink, Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 4), Parent = header,
	})
end

function MenuController.Open(name: string, args: any?)
	local menu = menus[name]
	if not menu then
		warn("[Menu] unknown menu", name)
		return
	end
	MenuController.Close()

	local gui, root = UIKit.Screen("Menu_" .. name, Theme.Layer.Menu)
	local maid = Maid.new()
	current = { Name = name, Gui = gui, Maid = maid }

	local size = menu.Size or Vector2.new(860, 560)
	local bottom = if menu.Bottom then menu.Bottom() else 0
	if menu.Backdrop then
		UIKit.New("Frame", {
			Name = "Backdrop", Active = true, BackgroundColor3 = menu.Backdrop, BackgroundTransparency = 0.04,
			Position = UDim2.fromScale(-0.5, -0.5), Size = UDim2.fromScale(2, 2), Parent = root,
		})
	elseif UIKit.IsPhone() and not menu.Bottom then
		UIKit.New("Frame", {
			Name = "Dim", BackgroundColor3 = Theme.Colors.Shade, BackgroundTransparency = 0.5,
			Position = UDim2.fromScale(-0.5, -0.5), Size = UDim2.fromScale(2, 2), Parent = root,
		})
	end
	local accent = Theme.Accents[name] or Theme.Colors.Secondary
	local window = UIKit.Panel({
		Name = "Window",
		BackgroundColor3 = accent:Lerp(Theme.Colors.Background, 0.84),
		BackgroundTransparency = if menu.Backdrop then 1 else 0,
		AnchorPoint = if menu.Bottom then Vector2.new(0.5, 1) else Vector2.new(0.5, 0.5),
		Position = if menu.Bottom then UDim2.new(0.5, 0, 1, -bottom) else UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		Radius = Theme.Corner.Window,
		Parent = root,
	})
	if not menu.Backdrop then
		UIKit.Stroke(Theme.Colors.Ink, 4).Parent = window
		buildHeader(window, accent)
	end
	if not menu.Bare then
		UIKit.Text({
			Name = "TitleIcon", Text = menu.Icon, TextSize = 34, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(46, 46), ZIndex = 2, Parent = window,
		})
		UIKit.Headline({
			Name = "Title", Text = menu.Title, TextSize = 30, Position = UDim2.fromOffset(72, 12), Size = UDim2.new(1, -160, 0, 40), ZIndex = 2, Parent = window,
		})
		UIKit.CloseButton({
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, if UIKit.IsPhone() then 7 else 11),
			ZIndex = 2,
			Size = if UIKit.IsPhone() then UDim2.fromOffset(52, 47) else UDim2.fromOffset(44, 40),
			Parent = window,
			OnClick = MenuController.Close,
		})
	end
	local content = UIKit.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = if menu.Bare then UDim2.new() else UDim2.fromOffset(20, 72),
		Size = if menu.Bare then UDim2.fromScale(1, 1) else UDim2.new(1, -40, 1, -84),
		Parent = window,
	})
	local scale = UIKit.New("UIScale", { Scale = 0.6, Parent = window })
	local topBar = GuiService:GetGuiInset()
	local pixel = UIKit.ScreenScale()
	local screen = safeArea(topBar) / pixel
	local fit, shift = MenuController._fit(size, bottom, screen, UIKit.IsPhone(), topBar.Y / pixel, GuiService.TopbarInset.Min.X / pixel)
	window.Position += UDim2.fromOffset(shift.X, shift.Y)
	UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = fit })

	ContextActionService:BindAction(CLOSE_ACTION, function(_, state)
		if state == Enum.UserInputState.Begin then
			MenuController.Close()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonB)

	MenuController.Changed:Fire(name)
	local ok, err = xpcall(function(): any
		menu.Open(content, maid, args)
		return nil
	end, debug.traceback)
	if not ok then
		warn(`[Menu] {name} failed to open:\n{err}`)
	end
end

function MenuController.Toggle(name: string, args: any?)
	if MenuController.Current() == name then
		MenuController.Close()
	else
		MenuController.Open(name, args)
	end
end

Net.Listen("Menu_Open", function(name, args)
	MenuController.Open(name, args)
end)

return MenuController
