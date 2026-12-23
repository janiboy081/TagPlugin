--!strict
-- Compact panel at the left edge: the pets that are with you and the incubator.
local Client = script.Parent.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared

local ClientData = require(Client.ClientData)
local Eggs = require(Shared.Config.Eggs)
local HatchController = require(Client.Controllers.HatchController)
local Live = require(Client.UI.Pet.Live)
local Maid = require(Shared.Util.Maid)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetMath = require(Shared.PetMath)
local Popup = require(Client.UI.Pet.Popup)
local StrokeController = require(Client.Controllers.StrokeController)
local Theme = require(Client.UI.Theme)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)

local WIDTH = 210
local CARD_HEIGHT = 98
local EMPTY_HEIGHT = 58
local GAP = 8
local LEVEL_COLOR = Theme.Colors.Success:Lerp(Color3.new(1, 1, 1), 0.25)
local PULSE = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local PetHudController = {}

-- phone: larger cards directly below the Roblox buttons, away from the thumbstick
local PHONE_SCALE = 1.25

local root: Frame
local column: Frame
-- Cards are kept while only values change, so the 3D previews are not rebuilt every time.
local cards: { [string]: { Gui: Frame, Key: string, Update: (any) -> () } } = {}
local closeTricks: (() -> ())? = nil

local function hideTricks()
	if closeTricks then
		closeTricks()
	end
end

local function showTricks(pet: Types.PetData)
	hideTricks()
	closeTricks = Popup.Tricks(root, pet, UDim2.new(0, 16 + WIDTH * (if UIKit.IsPhone() then PHONE_SCALE else 1) + 14 + 255, 0.5, 0), false, function()
		closeTricks = nil
	end)
end

local function base(height: number): Frame
	return UIKit.Panel({
		BackgroundColor3 = Theme.Colors.Background,
		Size = UDim2.fromOffset(WIDTH, height),
	}, { UIKit.Stroke(Theme.Colors.Ink, 3) }) -- the same outline as the currency
end

local function preview(parent: Instance, color: Color3, id: string, opts: any, onClick: () -> ())
	local button = UIKit.New("TextButton", {
		Name = "Preview",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.65),
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(60, 60),
		Parent = parent,
	}, { UIKit.Corner(14), UIKit.Stroke(color, 2) })
	UIKit.ModelView({ Parent = button }, ModelPreview.For(id, opts))
	UIKit.Interactive(button)
	button.Activated:Connect(onClick)
end

local function title(parent: Instance): TextLabel
	return UIKit.Text({
		Name = "Title",
		FontFace = Theme.Fonts.Bold,
		TextSize = 15,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(76, 6),
		Size = UDim2.fromOffset(WIDTH - 84, 20),
		Text = "",
		Parent = parent,
	})
end

local function petCard(uid: string, first: Types.PetData): (Frame, (any) -> ())
	local card = base(CARD_HEIGHT)
	card.Name = "PetCard"
	local function details()
		MenuController.Open("PetDetails", { Uid = uid })
	end
	preview(card, PetInfo.Rarity(first.Id).Color, first.Id, { Kind = first.Kind, Age = PetMath.Age(first.Xp) }, details)
	local name = title(card)
	-- phone: a tap on the picture opens the details, so two larger buttons are enough
	local phone = UIKit.IsPhone()
	local count = if phone then 2 else 3
	local width = (WIDTH - 72 - 8 - 3 * (count - 1)) / count
	local function place(fromRight: number): UDim2
		return UDim2.fromOffset(WIDTH - 8 - width - fromRight * (width + 3), 28)
	end
	if not phone then
		UIKit.Button({ Name = "Details", Text = "🔍", TextSize = 20, Color = Theme.Colors.Secondary, Position = place(2), Size = UDim2.fromOffset(width, 40), Parent = card, OnClick = details })
	end
	UIKit.Button({
		Name = "Stroke",
		Text = "🤚",
		TextSize = 20,
		Color = Theme.Colors.Primary,
		Position = place(1),
		Size = UDim2.fromOffset(width, 40),
		Parent = card,
		OnClick = function()
			StrokeController.Stroke(uid)
		end,
	})
	UIKit.Button({
		Name = "Trick",
		Text = "🎪",
		TextSize = 20,
		Color = Theme.Colors.Warning,
		Position = place(0),
		Size = UDim2.fromOffset(width, 40),
		Parent = card,
		OnClick = function()
			local pet = ClientData.Get().Pets[uid]
			if closeTricks then
				hideTricks()
			elseif pet then
				showTricks(pet)
			end
		end,
	})
	local grown = PetMath.Level(first.Xp) >= PetMath.MAX_LEVEL
	local _, set = UIKit.ProgressBar({ Name = "LevelBar", Color = if grown then Theme.Colors.Warning else LEVEL_COLOR, Position = UDim2.fromOffset(8, 74), Size = UDim2.fromOffset(WIDTH - 16, 17), Parent = card })
	return card, function(pet: Types.PetData)
		name.Text = PetInfo.DisplayName(pet)
		local level = PetMath.Level(pet.Xp)
		set(PetMath.LevelProgress(pet.Xp), if level >= PetMath.MAX_LEVEL then "Ausgewachsen" else `Level {level}`)
	end
end

local function eggCard(eggId: string, ready: boolean): (Frame, (any) -> ())
	local card = base(CARD_HEIGHT)
	card.Name = "IncubatorCard"
	local egg = Eggs[eggId]
	local function openEggs()
		MenuController.Open("Inventory", { Tab = "Eggs" })
	end
	preview(card, Theme.Colors.Warning, eggId, nil, openEggs)
	title(card).Text = egg.Name
	if ready then
		-- the pulse needs its own frame: the button already has a UIScale for clicks
		local holder = UIKit.New("Frame", {
			Name = "Pulse",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(76 + (WIDTH - 84) / 2, 48),
			Size = UDim2.fromOffset(WIDTH - 92, 40),
			Parent = card,
		})
		local scale = UIKit.New("UIScale", { Scale = 0.97, Parent = holder })
		UIKit.Button({ Name = "HatchButton", Text = "Ausbrüten!", TextSize = 17, Size = UDim2.fromScale(1, 1), Parent = holder, OnClick = HatchController.Hatch })
		task.defer(function()
			if holder.Parent then
				UIKit.Tween(scale, PULSE, { Scale = 1.05 })
			end
		end)
	else
		UIKit.Text({
			Style = "Small",
			Text = "Erfülle Bedürfnisse, damit es schlüpft.",
			TextSize = 13,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(76, 28),
			Size = UDim2.fromOffset(WIDTH - 84, 42),
			Parent = card,
		})
	end
	local _, set = UIKit.ProgressBar({ Name = "EggBar", Color = Theme.Colors.Warning, Position = UDim2.fromOffset(8, 74), Size = UDim2.fromOffset(WIDTH - 16, 17), Parent = card })
	return card, function(incubator)
		set(incubator.Fraction, if incubator.Ready then "Bereit zum Schlüpfen!" else `{incubator.Done} / {incubator.Total} Aufgaben`)
	end
end

local function hintCard(name: string, icon: string, text: string, tab: string): (Frame, (any) -> ())
	local card = base(EMPTY_HEIGHT)
	card.Name = name
	local button = UIKit.New("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = card })
	UIKit.Text({ Text = icon, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 9), Size = UDim2.fromOffset(44, 40), Parent = button })
	UIKit.Text({ Text = text, FontFace = Theme.Fonts.Bold, TextSize = 14, Position = UDim2.fromOffset(54, 9), Size = UDim2.fromOffset(WIDTH - 62, 40), Parent = button })
	button.Activated:Connect(function()
		MenuController.Open("Inventory", { Tab = tab })
	end)
	return card, function() end
end

local function render()
	local data = ClientData.Get()
	local used: { [string]: boolean } = {}
	local order = 0
	local function put(id: string, key: string, value: any, build: () -> (Frame, (any) -> ()))
		order += 1
		used[id] = true
		local card = cards[id]
		if card and card.Key ~= key then
			card.Gui:Destroy()
			card = nil :: any
		end
		if not card then
			local gui, update = build()
			card = { Gui = gui, Key = key, Update = update }
			cards[id] = card
			gui.Parent = column
		end
		card.Gui.LayoutOrder = order
		card.Update(value)
	end

	local equipped = PetInfo.Equipped(data)
	for _, pet in equipped do
		put("pet_" .. pet.Uid, `{pet.Id}|{pet.Kind}|{PetMath.Age(pet.Xp)}|{PetMath.Level(pet.Xp) >= PetMath.MAX_LEVEL}`, pet, function()
			return petCard(pet.Uid, pet)
		end)
	end
	if #equipped == 0 and next(data.Pets) ~= nil then
		put("no_pet", "", nil, function()
			return hintCard("NoPet", "🐾", "Nimm ein Haustier mit!", "Pets")
		end)
	end
	local incubator = PetInfo.Incubator(data)
	if incubator then
		put("egg", `{incubator.EggId}|{incubator.Ready}`, incubator, function()
			return eggCard(incubator.EggId, incubator.Ready)
		end)
	else
		put("no_egg", "", nil, function()
			return hintCard("NoEgg", "🥚", "Brutkasten leer: Ei hineinlegen", "Eggs")
		end)
	end
	for id, card in cards do
		if not used[id] then
			card.Gui:Destroy()
			cards[id] = nil
		end
	end
end

function PetHudController.Start()
	local _, screenRoot = UIKit.Screen("PetHud", Theme.Layer.Hud)
	root = screenRoot
	local touch, phone = UIKit.IsTouch(), UIKit.IsPhone()
	column = UIKit.New("Frame", {
		Name = "Column",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, if phone then 0 else 0.5),
		-- on touch screens a little higher, away from the thumbstick
		Position = if phone then UDim2.fromOffset(16, 6) else UDim2.new(0, 16, if touch then 0.38 else 0.5, 0),
		Size = UDim2.fromOffset(WIDTH, CARD_HEIGHT * 3 + GAP * 2),
		Parent = root,
	}, { UIKit.List({ Padding = UDim.new(0, GAP), VerticalAlignment = if phone then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Center }) })
	UIKit.New("UIScale", { Scale = if phone then PHONE_SCALE else 1, Parent = column })
	Live.Watch(Maid.new(), { "Pets", "EquippedPets", "Incubator" }, render)
	MenuController.Changed:Connect(function(name)
		if name then
			hideTricks()
		end
		column.Visible = not MenuController.HidesHud()
	end)
	render()
end

return PetHudController
