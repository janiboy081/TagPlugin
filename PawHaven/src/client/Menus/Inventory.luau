--!strict
-- Inventory: pets (search, filter, sorting, virtualised grid) and all stackable items.
-- args: { Tab: "Pets"|"Eggs"|"Food"|"Gifts"|"Furniture" }?
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local ClientData = require(Client.ClientData)
local Eggs = require(Shared.Config.Eggs)
local Items = require(Shared.Config.Items)
local Live = require(Client.UI.Pet.Live)
local Maid = require(Shared.Util.Maid)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local Needs = require(Shared.Config.Needs)
local PetActions = require(Client.UI.Pet.PetActions)
local PetCard = require(Client.UI.Pet.PetCard)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetRules = require(Shared.PetRules)
local Rarities = require(Shared.Config.Rarities)
local TableUtil = require(Shared.Util.TableUtil)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)
local VirtualGrid = require(Client.UI.Pet.VirtualGrid)

local WIDTH, HEIGHT = 1040, 576 -- content area
local SIDE = 290
local CELL = Vector2.new(135, 160)

local TABS = {
	{ Id = "Pets", Text = "🐾 Haustiere" },
	{ Id = "Eggs", Text = "🥚 Eier" },
	{ Id = "Food", Text = "🍎 Essen & Spielzeug" },
	{ Id = "Gifts", Text = "🎁 Geschenke" },
	{ Id = "Furniture", Text = "🛋️ Möbel" },
}
local ITEM_TABS: { [string]: { Categories: { string }, Empty: string, Button: string?, Menu: string? } } = {
	Eggs = {
		Categories = { "Egg" },
		Empty = "Du hast gerade kein Ei. Im Ei-Shop wartet bestimmt dein nächster Freund!",
		Button = "🥚 Zum Ei-Shop",
		Menu = "EggShop",
	},
	Food = {
		Categories = { "Food", "Toy" },
		Empty = "Dein Rucksack ist leer. Im Supermarkt gibt es Leckereien und Spielzeug.",
		Button = "🛒 Zum Supermarkt",
		Menu = "Shop",
	},
	Gifts = {
		Categories = { "Gift" },
		Empty = "Keine Geschenke da. Schau bei den täglichen Belohnungen vorbei!",
		Button = "📅 Tägliche Belohnung",
		Menu = "Daily",
	},
	Furniture = {
		Categories = { "Furniture" },
		Empty = "Keine Möbel im Lager. Im Möbelhaus findest du schöne Stücke für dein Zuhause.",
		Button = "🛋️ Zum Möbelhaus",
		Menu = "FurnitureShop",
	},
}

-- Remembered while the game runs, so that the way back from the pet details leads to the same list.
local state = { Tab = "Pets", Search = "", Rarity = nil :: string?, Sort = "Rarity" }

local function emptyHint(parent: Instance, width: number, icon: string, text: string, buttonText: string?, onClick: (() -> ())?): Frame
	local holder = UIKit.New("Frame", {
		Name = "Empty",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, 200),
		Parent = parent,
	})
	UIKit.Text({ Text = icon, TextSize = 56, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 70), Parent = holder })
	UIKit.Text({
		Text = text,
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 78),
		Size = UDim2.new(1, 0, 0, 50),
		Parent = holder,
	})
	if buttonText then
		UIKit.Button({
			Text = buttonText,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(230, 46),
			Parent = holder,
			OnClick = onClick,
		})
	end
	return holder
end

-- Pets ---------------------------------------------------------------------------------------------

local function buildPets(page: Frame, maid: Maid.Maid)
	local refresh: () -> ()
	local searchBox = UIKit.TextInput({
		Name = "Search",
		PlaceholderText = "🔍 Name oder Tierart",
		Text = state.Search,
		Size = UDim2.fromOffset(210, 42),
		Parent = page,
	})

	local grid: VirtualGrid.Grid
	local chips = UIKit.New("Frame", {
		Name = "Rarities",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(222, 1),
		Size = UDim2.fromOffset(604, 40),
		Parent = page,
	}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }) })
	local chipButtons: { [string]: TextButton } = {}
	local function paintChips()
		for id, chip in chipButtons do
			local active = (state.Rarity or "All") == id
			local color = if id == "All" then Theme.Colors.Secondary else Rarities.Info[id].Color
			chip.BackgroundColor3 = if active then color else color:Lerp(Color3.new(1, 1, 1), 0.8)
			chip.TextColor3 = if active then Theme.Colors.TextOnColor else color:Lerp(Theme.Colors.Shade, 0.45)
		end
	end
	local widths = { All = 58, Common = 108, Uncommon = 126, Rare = 80, UltraRare = 114, Legendary = 88 }
	for i, id in { "All", "Common", "Uncommon", "Rare", "UltraRare", "Legendary" } do
		chipButtons[id] = UIKit.Button({
			Name = "Rarity_" .. id,
			Text = if id == "All" then "Alle" else Rarities.Info[id].Name,
			TextSize = 15,
			Size = UDim2.fromOffset((widths :: any)[id], 40),
			LayoutOrder = i,
			Parent = chips,
			OnClick = function()
				state.Rarity = if id == "All" then nil else id
				paintChips()
				grid.ScrollToTop()
				refresh()
			end,
		})
	end
	paintChips()

	local sortButton: TextButton
	sortButton = UIKit.Button({
		Name = "Sort",
		Text = "⇅ " .. PetInfo.SortNames[state.Sort],
		Color = Theme.Colors.SurfaceAlt,
		TextColor3 = Theme.Colors.Text,
		TextSize = 16,
		Position = UDim2.fromOffset(WIDTH - 200, 1),
		Size = UDim2.fromOffset(200, 40),
		Parent = page,
		OnClick = function()
			local i = table.find(PetInfo.Sorts, state.Sort) or 1
			state.Sort = PetInfo.Sorts[i % #PetInfo.Sorts + 1]
			sortButton.Text = "⇅ " .. PetInfo.SortNames[state.Sort]
			grid.ScrollToTop()
			refresh()
		end,
	})

	local gridHeight = HEIGHT - 50 - 52 - 50
	local area = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.fromOffset(WIDTH, gridHeight),
		Parent = page,
	})
	grid = VirtualGrid.new(maid, {
		Parent = area,
		Size = Vector2.new(WIDTH, gridHeight),
		Cell = CELL,
		Key = function(pet)
			return pet.Uid
		end,
		Signature = function(pet)
			return PetInfo.Signature(pet, ClientData.Get().EquippedPets[pet.Uid] == true)
		end,
		Build = function(pet, props)
			return PetCard.Build(pet, ClientData.Get().EquippedPets[pet.Uid] == true, props, function()
				MenuController.Open("PetDetails", { Uid = pet.Uid })
			end)
		end,
	})

	local counter = UIKit.Text({
		Name = "Counter",
		FontFace = Theme.Fonts.Bold,
		TextColor3 = Theme.Colors.TextSoft,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 1, 0),
		Size = UDim2.fromOffset(480, 42),
		Parent = page,
	})
	UIKit.Button({
		Text = "✨ Neon-Labor",
		Color = Theme.Colors.Mega,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(170, 42),
		Parent = page,
		OnClick = function()
			MenuController.Open("Fusion")
		end,
	})
	UIKit.Button({
		Text = "📖 Sammelbuch",
		Color = Theme.Colors.Secondary,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -180, 1, 0),
		Size = UDim2.fromOffset(170, 42),
		Parent = page,
		OnClick = function()
			MenuController.Open("Journal")
		end,
	})

	local empty: Frame? = nil
	local function render()
		local data = ClientData.Get()
		local total = TableUtil.Count(data.Pets)
		local list = PetInfo.List(data, { Search = state.Search, Rarity = state.Rarity, Sort = state.Sort })
		counter.Text = if #list == total
			then `{total} von {PetRules.InventoryLimit} Haustieren`
			else `{#list} Treffer · insgesamt {total} von {PetRules.InventoryLimit}`
		grid.SetItems(list)
		if empty then
			empty:Destroy()
			empty = nil
		end
		if total == 0 then
			empty = emptyHint(area, 460, "🐣", "Noch kein Haustier? Kümmere dich um dein Ei im Brutkasten, dann schlüpft bald dein erster Freund!", "🥚 Meine Eier", function()
				MenuController.Open("Inventory", { Tab = "Eggs" })
			end)
		elseif #list == 0 then
			empty = emptyHint(area, 460, "🔍", "Kein Haustier passt zu deiner Suche.", "Filter zurücksetzen", function()
				state.Search, state.Rarity = "", nil
				searchBox.Text = ""
				paintChips()
				refresh()
			end)
		end
	end
	refresh = Live.Watch(maid, { "Pets", "EquippedPets" }, render)
	maid:Add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if state.Search ~= searchBox.Text then
			state.Search = searchBox.Text
			grid.ScrollToTop()
			refresh()
		end
	end))
	render()
end

-- Items -------------------------------------------------------------------------------------------

local function sideButton(parent: Instance, y: number, text: string, color: Color3, onClick: () -> ()): TextButton
	return UIKit.Button({
		Text = text,
		Color = color,
		TextSize = 17,
		Position = UDim2.new(0, 14, 1, y),
		Size = UDim2.new(1, -28, 0, 46),
		Parent = parent,
		OnClick = onClick,
	})
end

local function openGift(itemId: string)
	local ok, rewards = Toast.Call("Gift_Open", itemId)
	if ok and type(rewards) == "table" then
		if #rewards > 0 then
			Toast.Show("Im Geschenk war: " .. table.concat(rewards, ", "), "reward")
		end
	end
end

-- Buttons at the bottom of the side panel, depending on the item. Returns the used height.
local function buildActions(side: Frame, category: string, itemId: string): number
	local data = ClientData.Get()
	if category == "Egg" then
		local incubator = PetInfo.Incubator(data)
		if incubator then
			sideButton(side, -60, "Brutkasten belegt", Theme.Colors.Disabled, function()
				Toast.Show("Es kann immer nur ein Ei im Brutkasten liegen.", "info")
			end)
		else
			sideButton(side, -60, "🔥 In den Brutkasten", Theme.Colors.Primary, function()
				if Toast.Call("Egg_Incubate", itemId) then
					Toast.Show("Dein Ei liegt warm. Erfülle Bedürfnisse, damit es schlüpft!", "success")
				end
			end)
		end
		return 60
	elseif category == "Food" or category == "Toy" then
		local equipped = PetInfo.Equipped(data)
		if #equipped == 0 then
			sideButton(side, -60, "🐾 Tier mitnehmen", Theme.Colors.Secondary, function()
				MenuController.Open("Inventory", { Tab = "Pets" })
			end)
			return 60
		end
		for i, pet in equipped do
			local favorite = PetInfo.Species(pet.Id).FavoriteFood == itemId
			local button = sideButton(
				side,
				-8 - 52 * (#equipped - i + 1),
				(if favorite then "💛 " else "") .. "An " .. PetInfo.DisplayName(pet),
				if favorite then Theme.Colors.Warning else Theme.Colors.Success,
				function()
					local ok, message = Toast.Call("Pet_UseItem", pet.Uid, itemId)
					if ok and type(message) == "string" then
						Toast.Show(message, "success")
					end
				end
			)
			button.TextTruncate = Enum.TextTruncate.AtEnd
		end
		return 8 + 52 * #equipped
	elseif category == "Gift" then
		sideButton(side, -60, "🎁 Öffnen!", Theme.Colors.Primary, function()
			openGift(itemId)
		end)
		return 60
	end
	sideButton(side, -60, "🏠 Im Haus aufstellen", Theme.Colors.Secondary, function()
		MenuController.Open("Housing")
	end)
	return 60
end

-- The egg that is currently warming, shown above the egg list.
local function buildIncubatorStrip(parent: Instance, width: number)
	local incubator = PetInfo.Incubator(ClientData.Get())
	local strip = UIKit.Panel({
		Name = "Incubator",
		BackgroundColor3 = Theme.Colors.Warning:Lerp(Color3.new(1, 1, 1), 0.78),
		Size = UDim2.fromOffset(width, 84),
		Parent = parent,
	})
	if not incubator then
		UIKit.Text({
			Text = "🔥 Dein Brutkasten ist leer. Wähle unten ein Ei aus und lege es hinein.",
			FontFace = Theme.Fonts.Bold,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(1, -40, 1, 0),
			Position = UDim2.fromOffset(20, 0),
			Parent = strip,
		})
		return
	end
	UIKit.ModelView({ Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(68, 68), Parent = strip }, ModelPreview.For(incubator.EggId))
	UIKit.Text({
		Text = `{Eggs[incubator.EggId].Name} im Brutkasten`,
		FontFace = Theme.Fonts.Bold,
		TextWrapped = false,
		Position = UDim2.fromOffset(90, 12),
		Size = UDim2.fromOffset(width - 90 - 190, 24),
		Parent = strip,
	})
	local bar, set = UIKit.ProgressBar({
		Color = Theme.Colors.Warning,
		BackgroundColor3 = Theme.Colors.Surface,
		Position = UDim2.fromOffset(90, 44),
		Size = UDim2.fromOffset(width - 90 - 190, 22),
		Parent = strip,
	})
	bar.Name = "Progress"
	set(incubator.Fraction, if incubator.Ready then "Bereit!" else `{incubator.Done} / {incubator.Total} Aufgaben`)
	UIKit.Button({
		Text = if incubator.Ready then "🐣 Ausbrüten!" else "Herausnehmen",
		Color = if incubator.Ready then Theme.Colors.Primary else Theme.Colors.Surface,
		TextColor3 = if incubator.Ready then Theme.Colors.TextOnColor else Theme.Colors.Text,
		TextSize = 16,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(156, 46),
		Parent = strip,
		OnClick = function()
			if incubator.Ready then
				(require(Client.Controllers.HatchController) :: any).Hatch()
			else
				PetActions.CancelEgg()
			end
		end,
	})
end

local function buildItems(page: Frame, maid: Maid.Maid, tab: string)
	local config = ITEM_TABS[tab]
	local listWidth = WIDTH - SIDE - 14
	local pageHeight = HEIGHT - 50
	local top = if tab == "Eggs" then 94 else 0
	local selected: string? = nil
	local listArea = UIKit.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(listWidth, pageHeight), Parent = page })
	local side = UIKit.Panel({
		Name = "Side",
		Position = UDim2.fromOffset(WIDTH - SIDE, 0),
		Size = UDim2.fromOffset(SIDE, pageHeight),
		Parent = page,
	})
	local grid: VirtualGrid.Grid
	local render: () -> ()
	grid = VirtualGrid.new(maid, {
		Parent = listArea,
		Position = UDim2.fromOffset(0, top),
		Size = Vector2.new(listWidth, pageHeight - top),
		Cell = Vector2.new(132, 160),
		Key = function(item)
			return item.Entry.Id
		end,
		Signature = function(item)
			return `{item.Count}|{item.Entry.Id == selected}`
		end,
		Build = function(item, props)
			props.BackgroundColor3 = if item.Entry.Id == selected
				then Theme.Colors.Secondary:Lerp(Color3.new(1, 1, 1), 0.75)
				else Theme.Colors.Surface
			return UIKit.ItemCard({
				Id = item.Entry.Id,
				Count = item.Count,
				Props = props,
				OnClick = function()
					selected = item.Entry.Id
					render()
				end,
			})
		end,
	})

	local empty: Frame? = nil
	local strip = UIKit.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(listWidth, 84), Visible = tab == "Eggs", Parent = listArea })
	render = function()
		local items = PetInfo.Items(ClientData.Get(), config.Categories)
		local current = nil
		for _, item in items do
			if item.Entry.Id == selected then
				current = item
			end
		end
		current = current or items[1]
		selected = if current then current.Entry.Id else nil
		grid.SetItems(items)
		if empty then
			empty:Destroy()
			empty = nil
		end
		strip:ClearAllChildren()
		if tab == "Eggs" then
			buildIncubatorStrip(strip, listWidth)
		end
		side:ClearAllChildren()
		UIKit.Corner(Theme.Corner.Card).Parent = side
		side.Visible = current ~= nil
		if not current then
			empty = emptyHint(listArea, 460, "🎒", config.Empty, config.Button, function()
				MenuController.Open(config.Menu :: string)
			end)
			return
		end

		local entry = current.Entry
		local rarity = Rarities.Info[entry.Rarity] or Rarities.Info.Common
		local art = UIKit.Panel({
			BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.72),
			Position = UDim2.fromOffset(14, 14),
			Size = UDim2.new(1, -28, 0, 176),
			Parent = side,
		})
		local model = ModelPreview.For(entry.Id)
		if model then
			UIKit.ModelView({ Parent = art }, model, true)
		else
			UIKit.Text({ Text = entry.Icon, TextSize = 90, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = art })
		end
		UIKit.Text({
			Style = "Heading",
			Text = entry.Name,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(14, 198),
			Size = UDim2.new(1, -28, 0, 28),
			Parent = side,
		})
		PetCard.Pill({
			Text = rarity.Name,
			Color = rarity.Color,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 230),
			Size = UDim2.fromOffset(124, 24),
			Parent = side,
		})
		local lines = { entry.Description, `Du hast {current.Count} Stück.` }
		local item = Items[entry.Id]
		if item and item.PetXp > 0 then
			local need = if item.Restores then Needs[item.Restores] else nil
			table.insert(lines, (if need then `{need.Icon} Hilft gegen: {need.Name}\n` else "") .. `⭐ {item.PetXp} Erfahrung für dein Tier`)
		elseif Eggs[entry.Id] then
			table.insert(lines, `🔥 {Eggs[entry.Id].HatchTasks} Aufgaben bis zum Schlüpfen`)
		end
		local used = buildActions(side, entry.Category, entry.Id)
		UIKit.Text({
			Text = table.concat(lines, "\n"),
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			LineHeight = 1.15,
			Position = UDim2.fromOffset(16, 266),
			Size = UDim2.new(1, -32, 1, -266 - used - 8),
			Parent = side,
		})
	end
	Live.Watch(maid, { "Inventory", "Incubator", "EquippedPets" }, render)
	render()
end

-- Menu --------------------------------------------------------------------------------------------

local Menu = {}

function Menu.Init()
	MenuController.Register({
		Name = "Inventory",
		Title = "Inventar",
		Icon = "🎒",
		Size = Vector2.new(WIDTH + 40, HEIGHT + 84),
		Open = function(content, maid, args)
			if type(args) == "table" and (args.Tab == "Pets" or ITEM_TABS[args.Tab]) then
				state.Tab = args.Tab
			end
			local page = UIKit.New("Frame", {
				Name = "Page",
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(0, 50),
				Size = UDim2.fromOffset(WIDTH, HEIGHT - 50),
				Parent = content,
			})
			local pageMaid: Maid.Maid = maid:Add(Maid.new() :: any)
			local ready = false
			local _, select = UIKit.Tabs({ Name = "Tabs", Parent = content }, TABS, function(id)
				if not ready then
					return -- UIKit.Tabs selects the first tab on its own
				end
				state.Tab = id
				pageMaid:Clean()
				page:ClearAllChildren()
				if id == "Pets" then
					buildPets(page, pageMaid)
				else
					buildItems(page, pageMaid, id)
				end
			end)
			ready = true
			select(state.Tab)
		end,
	})
end

return Menu
