--!strict
--[[
	UIKit - building blocks for every interface. All sizes are in "design pixels" for a 1280x720 screen;
	ScreenGuis created by UIKit.Screen scale automatically for phone, tablet and PC.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local ModelPreview = require(ReplicatedStorage.Shared.Builders.ModelPreview)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

type Props = { [string]: any }

local UIKit = {}

-- Creates an instance. Children are parented first, Parent is set last.
function UIKit.New(className: string, props: Props?, children: { Instance }?): any
	local instance = Instance.new(className :: any) :: any
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
	end
	local parent = nil
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			instance[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	if (className == "TextLabel" or className == "TextButton") and instance.Text ~= "" then
		Icons.Attach(instance)
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end
local New = UIKit.New

function UIKit.Tween(instance: Instance, info: TweenInfo, goal: Props): Tween
	local tween = TweenService:Create(instance, info, goal)
	tween:Play()
	return tween
end

function UIKit.Corner(radius: number): UICorner
	return New("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function UIKit.Stroke(color: Color3, thickness: number?, transparency: number?): UIStroke
	return New("UIStroke", {
		Color = color,
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Makes a coloured shape look like a thick button: soft shading and a dark lower edge from `edge` (0..1) on.
function UIKit.Bevel(edge: number): UIGradient
	local lip = Color3.fromRGB(186, 172, 200)
	return New("UIGradient", {
		Name = "Bevel",
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(edge - 0.01, Color3.fromRGB(240, 234, 244)),
			ColorSequenceKeypoint.new(edge, lip), ColorSequenceKeypoint.new(1, lip),
		}),
	})
end

-- White letters with a dark outline, for coloured backgrounds. props as for UIKit.Text (no emojis).
function UIKit.Headline(props: Props): TextLabel
	local all: Props = { Style = "Title", TextColor3 = Theme.Colors.TextOnColor, TextWrapped = false }
	for k, v in props do
		all[k] = v
	end
	local label = UIKit.Text(all)
	New("UIStroke", { Color = Theme.Colors.Ink, Thickness = 3, LineJoinMode = Enum.LineJoinMode.Round, Parent = label })
	return label
end

function UIKit.Padding(all: number, horizontal: number?): UIPadding
	local h = horizontal or all
	return New("UIPadding", {
		PaddingTop = UDim.new(0, all),
		PaddingBottom = UDim.new(0, all),
		PaddingLeft = UDim.new(0, h),
		PaddingRight = UDim.new(0, h),
	})
end

-- props: any UIListLayout property. Default vertical, 8 px gap, sorted by LayoutOrder.
function UIKit.List(props: Props?): UIListLayout
	local all: Props = { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }
	for k, v in props or {} do
		all[k] = v
	end
	return New("UIListLayout", all)
end

function UIKit.Grid(cellSize: UDim2, gap: number?): UIGridLayout
	local g = gap or 10
	return New("UIGridLayout", {
		CellSize = cellSize,
		CellPadding = UDim2.fromOffset(g, g),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

-- Factor between design pixels and the current screen.
function UIKit.ScreenScale(): number
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return math.clamp(math.min(size.X / 1280, size.Y / 720), 0.5, 1.6)
end

-- ScreenGui with a full-size, auto-scaled root Frame. Returns (gui, root). Put everything into root.
-- layer: value of Theme.Layer
function UIKit.Screen(name: string, layer: number): (ScreenGui, Frame)
	local gui = New("ScreenGui", {
		Name = name,
		DisplayOrder = layer,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local scale = New("UIScale")
	local root = New("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		Parent = gui,
	}, { scale })
	local function update()
		local s = UIKit.ScreenScale()
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	update()
	local camera = workspace.CurrentCamera
	if camera then
		local connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		gui.Destroying:Once(function()
			connection:Disconnect()
		end)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui, root
end

-- Text label. props: any TextLabel property plus Style = "Title"|"Heading"|"Body"|"Small"
function UIKit.Text(props: Props): TextLabel
	local style: string = props.Style or "Body"
	local textSize: number = (Theme.TextSize :: any)[style]
	local all: Props = {
		BackgroundTransparency = 1,
		FontFace = if style == "Title" or style == "Heading" then Theme.Fonts.Title else Theme.Fonts.Body,
		TextSize = textSize,
		TextColor3 = if style == "Small" then Theme.Colors.TextSoft else Theme.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Size = UDim2.new(1, 0, 0, textSize + 6),
	}
	for k, v in props do
		if k ~= "Style" then
			all[k] = v
		end
	end
	local label = New("TextLabel", all)
	if label.Text == "" then
		Icons.Attach(label) -- gets its text later
	end
	return label
end

-- Rounded plain frame. props: any Frame property plus Radius, Stroke (Color3)
function UIKit.Panel(props: Props, children: { Instance }?): Frame
	local all: Props = { BackgroundColor3 = Theme.Colors.Surface }
	for k, v in props do
		if k ~= "Radius" and k ~= "Stroke" then
			all[k] = v
		end
	end
	local frame = New("Frame", all, children)
	UIKit.Corner(props.Radius or Theme.Corner.Card).Parent = frame
	if props.Stroke then
		UIKit.Stroke(props.Stroke).Parent = frame
	end
	return frame
end

-- Hover/press feedback for any GuiButton. Every click plays the UI sound through the "UIClick" attribute.
-- area: larger invisible button around it (UIKit.TouchArea) that behaves the same.
function UIKit.Interactive(button: GuiButton, area: GuiButton?)
	local scale = New("UIScale", { Name = "PressScale", Parent = button })
	local function to(value: number)
		UIKit.Tween(scale, Theme.Tween.Fast, { Scale = value })
	end
	for _, source in { button, area } :: { GuiButton } do
		source.MouseEnter:Connect(function()
			to(1.04)
		end)
		source.MouseLeave:Connect(function()
			to(1)
		end)
		source.MouseButton1Down:Connect(function()
			to(0.94)
		end)
		source.MouseButton1Up:Connect(function()
			to(1)
		end)
		source.Activated:Connect(function()
			local player = Players.LocalPlayer
			player:SetAttribute("UIClick", ((player:GetAttribute("UIClick") :: number?) or 0) + 1)
		end)
	end
end

-- Invisible button that reaches beyond the edges of a small one, so that fingers hit it.
function UIKit.TouchArea(button: GuiButton, left: number, top: number, right: number, bottom: number): TextButton
	return New("TextButton", {
		Name = "TouchArea", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, ZIndex = 5,
		Position = UDim2.fromOffset(-left, -top), Size = UDim2.new(1, left + right, 1, top + bottom), Parent = button,
	})
end

-- props: Text, Color?, TextColor3?, Style?, OnClick (runs in its own thread; the button ignores clicks
-- while it is still running), Touch? = { left, top, right, bottom } (extra touch area on touch screens), plus any
-- TextButton property.
function UIKit.Button(props: Props): TextButton
	local color = props.Color or Theme.Colors.Primary
	local all: Props = {
		AutoButtonColor = false,
		BackgroundColor3 = color,
		TextColor3 = Theme.Colors.TextOnColor,
		FontFace = Theme.Fonts.Title,
		TextSize = 18,
		Size = UDim2.fromOffset(160, 44),
	}
	for k, v in props do
		if k ~= "Color" and k ~= "OnClick" and k ~= "Style" and k ~= "Touch" then
			all[k] = v
		end
	end
	local button = New("TextButton", all, {
		UIKit.Corner(Theme.Corner.Button),
	}) :: TextButton
	New("UIStroke", {
		Name = "Edge",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Theme.Colors.Shade,
		Transparency = 0.45,
		Thickness = 2.5,
		Parent = button,
	})
	UIKit.Bevel(0.86).Parent = button
	if button.Text == "" then
		Icons.Attach(button)
	end
	local reach = props.Touch
	local area = if reach and UIKit.IsTouch() then UIKit.TouchArea(button, reach[1], reach[2], reach[3], reach[4]) else nil
	UIKit.Interactive(button, area)
	if props.OnClick then
		local busy = false
		local function click()
			if busy or button:GetAttribute("Disabled") then
				return
			end
			busy = true
			local ok, err = pcall(props.OnClick :: () -> ())
			busy = false
			if not ok then
				warn("[UI]", err)
			end
		end
		button.Activated:Connect(click)
		if area then
			area.Activated:Connect(click)
		end
	end
	return button
end

-- The same red close button for every window. props: Position, OnClick and any TextButton property.
function UIKit.CloseButton(props: Props): TextButton
	local all: Props = {
		Name = "Close", Text = "✕", TextSize = 18, Color = Theme.Colors.Danger, Size = UDim2.fromOffset(42, 42),
		Touch = { 4, 20, 24, 20 }, -- little on the left, where other buttons may stand
	}
	for k, v in props do
		all[k] = v
	end
	local button = UIKit.Button(all)
	local edge = button:FindFirstChild("Edge") :: UIStroke
	edge.Color = Theme.Colors.Surface
	edge.Transparency = 0
	edge.Thickness = 3
	return button
end

-- Greys a UIKit.Button out and blocks its OnClick.
function UIKit.SetEnabled(button: TextButton, enabled: boolean, color: Color3?)
	button:SetAttribute("Disabled", not enabled)
	button.BackgroundColor3 = if enabled then color or Theme.Colors.Primary else Theme.Colors.Disabled
end

-- Vertical scrolling area with automatic canvas size.
function UIKit.Scroll(props: Props): ScrollingFrame
	local all: Props = {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Theme.Colors.TextSoft,
		ScrollBarImageTransparency = 0.4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}
	for k, v in props do
		all[k] = v
	end
	local frame = New("ScrollingFrame", all)
	-- room for strokes and hover scaling, and for the scroll bar on the right
	New("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 14),
		Parent = frame,
	})
	return frame
end

-- Returns (frame, setValue(0..1, label?)).
function UIKit.ProgressBar(props: Props): (Frame, (number, string?) -> ())
	local color = props.Color or Theme.Colors.Success
	local all: Props = { BackgroundColor3 = Theme.Colors.SurfaceAlt, Size = UDim2.new(1, 0, 0, 18), ClipsDescendants = true }
	for k, v in props do
		if k ~= "Color" then
			all[k] = v
		end
	end
	local bar = New("Frame", all, { UIKit.Corner(Theme.Corner.Pill) })
	local fill = New("Frame", {
		BackgroundColor3 = color,
		Size = UDim2.fromScale(0, 1),
		Parent = bar,
	}, { UIKit.Corner(Theme.Corner.Pill), UIKit.Bevel(0.8) })
	local label = UIKit.Text({
		Style = "Small",
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Colors.Text,
		Text = "",
		ZIndex = 2,
		Parent = bar,
	})
	return bar, function(value: number, text: string?)
		UIKit.Tween(fill, Theme.Tween.Normal, { Size = UDim2.fromScale(math.clamp(value, 0, 1), 1) })
		if text then
			label.Text = text
		end
	end
end

-- Row of tabs. tabs = { {Id, Text} }. Calls onSelect(id) for clicks and once for the first tab.
-- Returns (frame, select(id)).
function UIKit.Tabs(props: Props, tabs: { { Id: string, Text: string } }, onSelect: (string) -> ()): (Frame, (string) -> ())
	local all: Props = { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40) }
	for k, v in props do
		all[k] = v
	end
	local frame = New("Frame", all, {
		UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }),
	})
	local buttons: { [string]: TextButton } = {}
	local function select(id: string)
		for tabId, button in buttons do
			local active = tabId == id
			button.BackgroundColor3 = if active then Theme.Colors.Secondary else Theme.Colors.SurfaceAlt
			button.TextColor3 = if active then Theme.Colors.TextOnColor else Theme.Colors.Text
		end
		onSelect(id)
	end
	for i, tab in tabs do
		buttons[tab.Id] = UIKit.Button({
			Text = tab.Text,
			TextSize = 16,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 60, 1, 0),
			LayoutOrder = i,
			Touch = { 4, 10, 4, 8 },
			Parent = frame,
			OnClick = function()
				select(tab.Id)
			end,
		})
		UIKit.Padding(0, 14).Parent = buttons[tab.Id]
	end
	if tabs[1] then
		select(tabs[1].Id)
	end
	return frame, select
end

function UIKit.TextInput(props: Props): TextBox
	local all: Props = {
		BackgroundColor3 = Theme.Colors.SurfaceAlt,
		FontFace = Theme.Fonts.Body,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Theme.Colors.Text,
		PlaceholderColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Text = "",
		Size = UDim2.new(1, 0, 0, 42),
	}
	for k, v in props do
		all[k] = v
	end
	return New("TextBox", all, { UIKit.Corner(Theme.Corner.Button), UIKit.Padding(0, 14) })
end

-- Switch. Returns (button, set(value)). onChange only fires for clicks.
function UIKit.Toggle(props: Props, initial: boolean, onChange: (boolean) -> ()): (TextButton, (boolean) -> ())
	local all: Props = { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(58, 32) }
	for k, v in props do
		all[k] = v
	end
	local value = initial
	local button = New("TextButton", all, { UIKit.Corner(Theme.Corner.Pill) })
	local knob = New("Frame", {
		BackgroundColor3 = Theme.Colors.Surface,
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(24, 24),
		Parent = button,
	}, { UIKit.Corner(Theme.Corner.Pill) })
	local function render()
		UIKit.Tween(button, Theme.Tween.Fast, {
			BackgroundColor3 = if value then Theme.Colors.Success else Theme.Colors.Disabled,
		})
		UIKit.Tween(knob, Theme.Tween.Fast, {
			Position = if value then UDim2.new(1, -28, 0.5, 0) else UDim2.new(0, 4, 0.5, 0),
		})
	end
	button.Activated:Connect(function()
		value = not value
		render()
		onChange(value)
	end)
	render()
	return button, function(new: boolean)
		value = new
		render()
	end
end

-- 3D preview of a model in a ViewportFrame. Destroying the frame destroys the model.
-- opts: Spin (default false), props for the frame.
function UIKit.ModelView(props: Props, model: Model?, spin: boolean?): ViewportFrame
	local all: Props = {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(190, 190, 200),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-1, -1.5, -1),
	}
	for k, v in props do
		all[k] = v
	end
	local view = New("ViewportFrame", all)
	if not model then
		return view
	end
	model.Parent = view
	local cf, size = model:GetBoundingBox()
	local camera = New("Camera", { FieldOfView = 40, Parent = view })
	view.CurrentCamera = camera
	local distance = (size.Magnitude / 2) / math.tan(math.rad(20)) * 1.02
	local function aim(angle: number)
		local dir = CFrame.Angles(0, angle, 0) * Vector3.new(0, 0.3, -1).Unit
		camera.CFrame = CFrame.lookAt(cf.Position + dir * distance, cf.Position)
	end
	aim(math.rad(-28))
	if spin then
		local angle = math.rad(-28)
		local conn = RunService.RenderStepped:Connect(function(dt)
			angle += dt * 0.7
			aim(angle)
		end)
		view.Destroying:Connect(function()
			conn:Disconnect()
		end)
	end
	return view
end

-- Card for any catalog entry with rarity color, 3D preview or icon. Used by shops, inventories, trades.
-- opts: Id, Title?, Subtitle?, Kind?, Age?, Count?, Price?, Currency?, OnClick?, Props?
function UIKit.ItemCard(opts: Props): TextButton
	local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
	local entry = Catalog.Get(opts.Id)
	assert(entry, "unknown catalog id " .. tostring(opts.Id))
	local rarity = Rarities.Info[entry.Rarity] or Rarities.Info.Common
	local all: Props = {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Colors.Surface,
		Size = UDim2.fromOffset(132, 168),
	}
	for k, v in opts.Props or {} do
		all[k] = v
	end
	local card = New("TextButton", all, { UIKit.Corner(Theme.Corner.Card), UIKit.Stroke(rarity.Color, 3) })
	local model = ModelPreview.For(opts.Id, { Kind = opts.Kind, Age = opts.Age })
	local art = UIKit.Panel({
		BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.72),
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -66),
		Radius = 12,
		Parent = card,
	})
	if model then
		UIKit.ModelView({ Parent = art }, model)
	else
		UIKit.Text({
			Text = entry.Icon,
			TextSize = 46,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = art,
		})
	end
	UIKit.Text({
		Text = opts.Title or entry.Name,
		FontFace = Theme.Fonts.Bold,
		TextSize = 15,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 6, 1, -54),
		Size = UDim2.new(1, -12, 0, 20),
		Parent = card,
	})
	local subtitle = opts.Subtitle or rarity.Name
	local subtitleColor = rarity.Color:Lerp(Theme.Colors.Text, 0.25)
	if opts.Price then
		subtitle = (if opts.Currency == "Gems" then "💎 " else "💵 ") .. Format.Number(opts.Price)
		subtitleColor = if opts.Currency == "Gems" then Theme.Colors.Gems else Theme.Colors.Cash
	end
	UIKit.Text({
		Text = subtitle,
		Style = "Small",
		FontFace = Theme.Fonts.Bold,
		TextColor3 = subtitleColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 6, 1, -32),
		Size = UDim2.new(1, -12, 0, 20),
		Parent = card,
	})
	if opts.Count and opts.Count > 1 then
		UIKit.Text({
			Text = "x" .. opts.Count,
			FontFace = Theme.Fonts.Title,
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.new(0, 12, 0, 10),
			Size = UDim2.new(1, -26, 0, 20),
			ZIndex = 3,
			Parent = card,
		})
	end
	if opts.Kind == "Neon" or opts.Kind == "Mega" then
		UIKit.Text({
			Text = if opts.Kind == "Neon" then "NEON" else "MEGA",
			FontFace = Theme.Fonts.Title,
			TextSize = 13,
			TextColor3 = Theme.Colors.TextOnColor,
			BackgroundTransparency = 0,
			BackgroundColor3 = if opts.Kind == "Neon"
				then Theme.Colors.Neon:Lerp(Theme.Colors.Shade, 0.25)
				else Theme.Colors.Mega,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(12, 12),
			Size = UDim2.fromOffset(48, 18),
			ZIndex = 3,
			Parent = card,
		})
	end
	UIKit.Interactive(card)
	if opts.OnClick then
		card.Activated:Connect(opts.OnClick)
	end
	return card
end

-- Modal yes/no question. Yields and returns the answer.
function UIKit.Confirm(title: string, message: string, yesText: string?, danger: boolean?): boolean
	local gui, root = UIKit.Screen("Confirm", Theme.Layer.Dialog)
	local thread = coroutine.running()
	local answered = false
	local function answer(value: boolean)
		if answered then
			return
		end
		answered = true
		gui:Destroy()
		task.defer(thread, value)
	end
	New("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Colors.Shade,
		BackgroundTransparency = 0.5,
		Position = UDim2.fromScale(-0.5, -0.5),
		Size = UDim2.fromScale(2, 2),
		Parent = root,
	})
	local panel = UIKit.Panel({
		BackgroundColor3 = Theme.Colors.Background,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 230),
		Radius = Theme.Corner.Window,
		Parent = root,
	}, { UIKit.Padding(22) })
	UIKit.Text({ Style = "Title", Text = title, TextXAlignment = Enum.TextXAlignment.Center, Parent = panel })
	UIKit.Text({
		Text = message,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -100),
		Parent = panel,
	})
	UIKit.Button({
		Text = "Abbrechen",
		Color = Theme.Colors.SurfaceAlt,
		TextColor3 = Theme.Colors.Text,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.5, -6, 0, 46),
		Parent = panel,
		OnClick = function()
			answer(false)
		end,
	})
	UIKit.Button({
		Text = yesText or "Ja",
		Color = if danger then Theme.Colors.Danger else Theme.Colors.Success,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.5, -6, 0, 46),
		Parent = panel,
		OnClick = function()
			answer(true)
		end,
	})
	return coroutine.yield()
end

function UIKit.IsTouch(): boolean
	return game:GetService("UserInputService").TouchEnabled and not GuiService:IsTenFootInterface()
end

-- Small touch screen: windows take the whole height and hide the rest of the interface.
function UIKit.IsPhone(): boolean
	local camera = workspace.CurrentCamera
	return UIKit.IsTouch() and camera ~= nil and math.min(camera.ViewportSize.X, camera.ViewportSize.Y) <= 500
end

return UIKit
