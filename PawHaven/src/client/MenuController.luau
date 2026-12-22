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
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Theme = require(script.Parent.UI.Theme)
local UIKit = require(script.Parent.UI.UIKit)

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
	end
	local window = UIKit.Panel({
		Name = "Window",
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = if menu.Backdrop then 1 else 0,
		AnchorPoint = if menu.Bottom then Vector2.new(0.5, 1) else Vector2.new(0.5, 0.5),
		Position = if menu.Bottom then UDim2.new(0.5, 0, 1, -bottom) else UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		Radius = Theme.Corner.Window,
		Parent = root,
	})
	if not menu.Backdrop then
		UIKit.Stroke(Theme.Colors.Shade, 3, 0.88).Parent = window
	end
	if not menu.Bare then
		UIKit.Text({
			Style = "Title",
			Text = menu.Icon .. "  " .. menu.Title,
			TextColor3 = if menu.Backdrop then Theme.Colors.TextOnColor else Theme.Colors.Text,
			Position = UDim2.fromOffset(24, 14),
			Size = UDim2.new(1, -110, 0, 40),
			Parent = window,
		})
		UIKit.Button({
			Name = "Close",
			Text = "✕",
			Color = Theme.Colors.Danger,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -16, 0, 14),
			Size = UDim2.fromOffset(44, 40),
			Parent = window,
			OnClick = MenuController.Close,
		})
	end
	local content = UIKit.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = if menu.Bare then UDim2.new() else UDim2.fromOffset(20, 64),
		Size = if menu.Bare then UDim2.fromScale(1, 1) else UDim2.new(1, -40, 1, -84),
		Parent = window,
	})
	local scale = UIKit.New("UIScale", { Scale = 0.6, Parent = window })
	-- phones have fewer design pixels in height: shrink the window until it fits
	local camera = workspace.CurrentCamera
	local topBar = GuiService:GetGuiInset()
	local screen = ((if camera then camera.ViewportSize else Vector2.new(1280, 720)) - topBar) / UIKit.ScreenScale()
	local fit = math.min(1, (screen.X - 24) / size.X, (screen.Y - bottom - 16) / size.Y)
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
