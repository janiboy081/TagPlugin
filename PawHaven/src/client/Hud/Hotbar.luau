--!strict
--[[
	Bottom centre: round backpack button, five quick slots (keys 1-5), pencil for the edit mode, arrow to fold the
	bar away. A tap uses the slot; an empty slot opens the backpack to choose something for it.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local HotbarRules = require(ReplicatedStorage.Shared.HotbarRules)
local ItemInfo = require(Client.UI.ItemInfo)
local Live = require(Client.UI.Pet.Live)
local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

export type Layout = { Scale: number, Right: number? } -- Right: distance to the screen edge in real pixels

local BAG, SLOT, GAP, TOP = 72, 60, 8, 36
local MARGIN = 10 -- to the bottom of the screen
local MIN_TOUCH = 40 -- real pixels per slot on touch screens

local Hotbar = {}
Hotbar.Width = BAG + (SLOT + GAP) * HotbarRules.Slots + GAP + 38
Hotbar.Height = TOP + BAG

-- Touch: the bar sits between the thumbstick area (left 40 %) and the jump button of Roblox.
function Hotbar.Layout(viewport: Vector2, touch: boolean): Layout
	if not touch then
		return { Scale = 1 }
	end
	local screenScale = math.clamp(math.min(viewport.X / 1280, viewport.Y / 720), 0.5, 1.6) -- as in UIKit.ScreenScale
	local jump = if math.min(viewport.X, viewport.Y) <= 500 then 95 else 170
	local right = jump + 12
	local space = viewport.X * 0.6 - right
	local scale = math.clamp(MIN_TOUCH / (SLOT * screenScale), 1, 1.35)
	return { Scale = math.min(scale, space / (Hotbar.Width * screenScale)), Right = right }
end

local function currentLayout(): Layout
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return Hotbar.Layout(viewport, UserInputService.TouchEnabled and not GuiService:IsTenFootInterface())
end

-- Design pixels that the bar needs at the bottom of the screen.
function Hotbar.Space(): number
	return MARGIN + Hotbar.Height * currentLayout().Scale + 4
end

local editing = false
local render: () -> () = function() end
local busy: { [number]: boolean } = {}

function Hotbar.IsEditing(): boolean
	return editing
end

function Hotbar.SetEditing(on: boolean)
	editing = on
	render()
end

-- Tap on a slot or its number key. Yields.
function Hotbar.Use(slot: number)
	local data = ClientData.Get()
	local entry = data.Hotbar[tostring(slot)]
	local info = if entry and HotbarRules.IsValid(data, entry) then ItemInfo.Get(data, entry.Kind, entry.Id) else nil
	if not info or editing then
		MenuController.Open("Backpack", { Slot = slot })
	elseif not busy[slot] then
		busy[slot] = true
		ItemInfo.Use(info)
		busy[slot] = nil
	end
end

function Hotbar.Build(root: Frame): Frame
	local bar = UIKit.New("Frame", {
		Name = "Hotbar", BackgroundTransparency = 1, Size = UDim2.fromOffset(Hotbar.Width, Hotbar.Height), Parent = root,
	}) :: Frame
	local scale = UIKit.New("UIScale", { Parent = bar })

	local bag = UIKit.New("TextButton", {
		Name = "Backpack", Text = "🎒", TextSize = 38, FontFace = Theme.Fonts.Body, AutoButtonColor = false, BackgroundColor3 = Theme.Colors.Primary,
		Position = UDim2.fromOffset(0, TOP), Size = UDim2.fromOffset(BAG, BAG), Parent = bar,
	}, { UIKit.Corner(Theme.Corner.Pill), UIKit.Stroke(Theme.Colors.Surface, 4) }) :: TextButton
	UIKit.Interactive(bag)
	bag.Activated:Connect(function()
		MenuController.Toggle("Backpack")
	end)

	local slots = UIKit.New("Frame", {
		Name = "Slots", BackgroundTransparency = 1, Position = UDim2.fromOffset(BAG + GAP, TOP + 6),
		Size = UDim2.fromOffset((SLOT + GAP) * HotbarRules.Slots, SLOT), Parent = bar,
	}) :: Frame
	local pencil = UIKit.Button({
		Name = "Edit", Text = "✏️", TextSize = 18, Color = Theme.Colors.Surface, TextColor3 = Theme.Colors.Text,
		Position = UDim2.fromOffset(BAG + GAP + (SLOT + GAP) * HotbarRules.Slots, TOP + 18), Size = UDim2.fromOffset(38, 38), Parent = bar,
		OnClick = function()
			Hotbar.SetEditing(not editing)
		end,
	})
	local folded = false
	-- the touch area is larger than the visible pill
	local fold = UIKit.New("TextButton", {
		Name = "Fold", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(BAG + GAP + ((SLOT + GAP) * HotbarRules.Slots - GAP) / 2, 0), Size = UDim2.fromOffset(64, 38), Parent = bar,
	}) :: TextButton
	local arrow = UIKit.Text({
		Name = "Arrow", Text = "▼", TextSize = 12, FontFace = Theme.Fonts.Title, TextColor3 = Theme.Colors.TextSoft, TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0.1, BackgroundColor3 = Theme.Colors.Surface, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.fromOffset(52, 18), Parent = fold,
	})
	UIKit.Corner(Theme.Corner.Pill).Parent = arrow
	UIKit.Interactive(fold)
	fold.Activated:Connect(function()
		folded = not folded
		if folded then
			editing = false
		end
		arrow.Text = if folded then "▲" else "▼"
		render()
	end)
	local done = UIKit.Button({
		Name = "EditDone", Text = "Bearbeitung beenden", Color = Theme.Colors.Danger, Visible = false, Size = UDim2.fromOffset(250, 50), Parent = root,
		OnClick = function()
			Hotbar.SetEditing(false)
		end,
	})

	local keyboard = false
	local shown: { [number]: string } = {}
	local holders: { [number]: Frame } = {}
	for i = 1, HotbarRules.Slots do
		holders[i] = UIKit.New("Frame", {
			Name = "Slot" .. i, BackgroundTransparency = 1, Position = UDim2.fromOffset((i - 1) * (SLOT + GAP), 0),
			Size = UDim2.fromOffset(SLOT, SLOT), Parent = slots,
		})
	end

	local function buildSlot(i: number, info: ItemInfo.Info?)
		local holder = holders[i]
		holder:ClearAllChildren()
		local tile: TextButton
		if info then
			tile = ItemInfo.Tile(info, { Name = "Tile", Size = UDim2.fromScale(1, 1) }, false, function()
				Hotbar.Use(i)
			end)
			if info.Count <= 0 then
				tile.BackgroundColor3 = Theme.Colors.Disabled
			end
		else
			tile = UIKit.New("TextButton", {
				Name = "Tile", Text = if editing then "+" else "", FontFace = Theme.Fonts.Title, TextSize = 30, TextColor3 = Theme.Colors.TextSoft,
				AutoButtonColor = false, BackgroundColor3 = Theme.Colors.Background, BackgroundTransparency = 0.25, Size = UDim2.fromScale(1, 1),
			}, { UIKit.Corner(14), UIKit.Stroke(Theme.Colors.Surface, 2) })
			UIKit.Interactive(tile)
			tile.Activated:Connect(function()
				Hotbar.Use(i)
			end)
		end
		tile.Parent = holder
		if keyboard then
			UIKit.Corner(6).Parent = UIKit.Text({
				Name = "KeyHint", Text = tostring(i), FontFace = Theme.Fonts.Bold, TextSize = 12, TextColor3 = Theme.Colors.TextSoft,
				TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = Theme.Colors.Surface,
				AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 3, 1, -3), Size = UDim2.fromOffset(17, 17), ZIndex = 4, Parent = holder,
			})
		end
		if info and editing then
			UIKit.Button({
				Name = "Remove", Text = "✕", TextSize = 14, Color = Theme.Colors.Danger, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(26, 26), ZIndex = 6, Parent = holder,
				OnClick = function()
					Toast.Call("Hotbar_Clear", i)
				end,
			})
		end
	end

	render = function()
		local data = ClientData.Get()
		for i = 1, HotbarRules.Slots do
			local entry = data.Hotbar[tostring(i)]
			local info = if entry and HotbarRules.IsValid(data, entry) then ItemInfo.Get(data, entry.Kind, entry.Id) else nil
			local signature = `{editing}|{keyboard}|{if info then ItemInfo.Signature(info) else ""}`
			if shown[i] ~= signature then
				shown[i] = signature
				buildSlot(i, info)
			end
		end
		slots.Visible = not folded
		pencil.Visible = not folded
		pencil.BackgroundColor3 = if editing then Theme.Colors.Warning else Theme.Colors.Surface
		done.Visible = editing and bar.Visible
	end

	local function relayout()
		local layout = currentLayout()
		keyboard = UserInputService.KeyboardEnabled and layout.Right == nil
		scale.Scale = layout.Scale
		if layout.Right then
			bar.AnchorPoint = Vector2.new(1, 1)
			bar.Position = UDim2.new(1, -layout.Right / UIKit.ScreenScale(), 1, -MARGIN)
			-- the lower left corner belongs to the thumbstick
			done.AnchorPoint = Vector2.new(1, 1)
			done.Position = UDim2.new(1, -layout.Right / UIKit.ScreenScale(), 1, -Hotbar.Space() - 4)
		else
			bar.AnchorPoint = Vector2.new(0.5, 1)
			bar.Position = UDim2.new(0.5, 0, 1, -MARGIN)
			done.AnchorPoint = Vector2.new(0, 1)
			done.Position = UDim2.new(0, 16, 1, -20)
		end
		render()
	end
	relayout()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
	end
	local request = Live.Watch(Maid.new(), { "Hotbar", "Pets", "EquippedPets", "Inventory", "Vehicles", "Settings" }, render)
	Players.LocalPlayer:GetAttributeChangedSignal("SpawnedVehicle"):Connect(request)
	bar:GetPropertyChangedSignal("Visible"):Connect(render)
	MenuController.Changed:Connect(function(open: string?)
		bag.BackgroundColor3 = if open == "Backpack" then Theme.Colors.Secondary else Theme.Colors.Primary
	end)
	return bar
end

return Hotbar
