--!strict
--[[
	Compact backpack above the hotbar; the game stays visible and playable around it. Left the categories, right the
	things of the chosen one. Pointing at a tile shows its card, a tap adds buttons to the card.
	args.Slot: a tap puts the thing into this slot of the hotbar instead. args.Category: category to start with.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local ClientData = require(Client.ClientData)
local Hotbar = require(Client.Hud.Hotbar)
local HotbarRules = require(Shared.HotbarRules)
local ItemInfo = require(Client.UI.ItemInfo)
local Live = require(Client.UI.Pet.Live)
local Maid = require(Shared.Util.Maid)
local MenuController = require(Client.MenuController)
local PetInfo = require(Client.UI.Pet.PetInfo)
local Rarities = require(Shared.Config.Rarities)
local Settings = require(Shared.Config.Settings)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)
local VirtualGrid = require(Client.UI.Pet.VirtualGrid)

type Info = ItemInfo.Info
type Category = { Id: string, Name: string, Icon: string, Shop: string, Items: { string }?, Big: { Menu: string, Args: any } }

local WIDTH, HEIGHT = 700, 386
local GRID_X, GRID_Y = 130, 64
local CELL = 100
local ADD = "@add" -- key of the first tile

local CATEGORIES: { Category } = {
	{ Id = "Favorites", Name = "Favoriten", Icon = "⭐", Shop = "Premium", Big = { Menu = "Inventory", Args = { Tab = "Pets" } } },
	{ Id = "Pets", Name = "Haustiere", Icon = "🐾", Shop = "PetShop", Big = { Menu = "Inventory", Args = { Tab = "Pets" } } },
	{ Id = "Eggs", Name = "Eier", Icon = "🥚", Shop = "EggShop", Items = { "Egg" }, Big = { Menu = "Inventory", Args = { Tab = "Eggs" } } },
	{ Id = "Food", Name = "Futter", Icon = "🍎", Shop = "Shop", Items = { "Food" }, Big = { Menu = "Inventory", Args = { Tab = "Food" } } },
	{ Id = "Vehicles", Name = "Fahrzeuge", Icon = "🚗", Shop = "VehicleShop", Big = { Menu = "Vehicles", Args = nil } },
	{ Id = "Toys", Name = "Spielzeug", Icon = "🎾", Shop = "Shop", Items = { "Toy" }, Big = { Menu = "Inventory", Args = { Tab = "Food" } } },
	{ Id = "Gifts", Name = "Geschenke", Icon = "🎁", Shop = "Shop", Items = { "Gift" }, Big = { Menu = "Inventory", Args = { Tab = "Gifts" } } },
	{ Id = "Furniture", Name = "Möbel", Icon = "🛋️", Shop = "FurnitureShop", Items = { "Furniture" }, Big = { Menu = "Inventory", Args = { Tab = "Furniture" } } },
}
local SORTS = PetInfo.Sorts

local Backpack = {}
local lastCategory = "Pets"

-- Everything of a category that fits the filter; what is with you comes first.
function Backpack.List(data: Types.PlayerData, categoryId: string, search: string, rarity: string?, sort: string): { Info }
	local out: { Info } = {}
	local wanted = PetInfo.Lower((search:match("^%s*(.-)%s*$") or ""))
	local function add(kind: string, id: string)
		local info = ItemInfo.Get(data, kind, id)
		if info and (rarity == nil or info.Rarity == rarity) and (wanted == "" or PetInfo.Lower(info.Name):find(wanted, 1, true) ~= nil) then
			table.insert(out, info)
		end
	end
	local favorites = categoryId == "Favorites"
	if favorites or categoryId == "Pets" then
		for _, pet in PetInfo.List(data, { Search = search, Rarity = rarity, Sort = sort }) do
			local info = if favorites and not pet.Favorite then nil else ItemInfo.Get(data, "Pet", pet.Uid)
			if info then
				table.insert(out, info)
			end
		end
	end
	if favorites or categoryId == "Vehicles" then
		for uid in data.Vehicles do
			if not favorites or data.Settings.FavoriteVehicle == uid then
				add("Vehicle", uid)
			end
		end
	end
	for _, category in CATEGORIES do
		if category.Id == categoryId and category.Items then
			for _, item in PetInfo.Items(data, category.Items) do
				add("Item", item.Entry.Id)
			end
		end
	end
	local index: { [Info]: number } = {}
	for i, info in out do
		index[info] = i
	end
	table.sort(out, function(a: Info, b: Info): boolean
		if a.Active ~= b.Active then
			return a.Active
		elseif a.Kind ~= "Pet" and b.Kind ~= "Pet" and sort == "Rarity" then
			local ra, rb = Rarities.Info[a.Rarity].Rank, Rarities.Info[b.Rarity].Rank
			if ra ~= rb then
				return ra > rb
			end
		elseif a.Kind ~= "Pet" and b.Kind ~= "Pet" and sort == "Name" and a.Name ~= b.Name then
			return PetInfo.Lower(a.Name) < PetInfo.Lower(b.Name)
		end
		return index[a] < index[b]
	end)
	return out
end

local function open(content: Frame, maid: Maid.Maid, args: any?)
	local forSlot: number? = if type(args) == "table" and type(args.Slot) == "number" then args.Slot else nil
	local category = CATEGORIES[2]
	local function findCategory(id: any)
		for _, candidate in CATEGORIES do
			if candidate.Id == id then
				category = candidate
			end
		end
	end
	findCategory(lastCategory)
	findCategory(if type(args) == "table" then args.Category else nil)
	local search, rarityIndex, sortIndex = "", 0, 1
	local render: () -> ()
	local grid: VirtualGrid.Grid

	-- header
	UIKit.Text({
		Name = "Title", Style = "Heading", Text = if forSlot then `Platz {forSlot} füllen` else "Rucksack", TextWrapped = false,
		Position = UDim2.fromOffset(18, 14), Size = UDim2.fromOffset(140, 36), Parent = content,
	})
	local rarityButton: TextButton
	rarityButton = UIKit.Button({
		Name = "Rarity", Text = "Alle", TextSize = 14, Color = Theme.Colors.TextSoft, Position = UDim2.fromOffset(164, 12), Size = UDim2.fromOffset(112, 40),
		Parent = content, OnClick = function()
			rarityIndex = (rarityIndex + 1) % (#Rarities.Order + 1)
			local info = Rarities.Info[Rarities.Order[rarityIndex]]
			rarityButton.Text = if info then info.Name else "Alle"
			rarityButton.BackgroundColor3 = if info then info.Color else Theme.Colors.TextSoft
			render()
		end,
	})
	local sortButton: TextButton
	sortButton = UIKit.Button({
		Name = "Sort", Text = "↕ " .. PetInfo.SortNames[SORTS[1]], TextSize = 14, Color = Theme.Colors.SurfaceAlt, TextColor3 = Theme.Colors.Text,
		Position = UDim2.fromOffset(284, 12), Size = UDim2.fromOffset(112, 40), Parent = content,
		OnClick = function()
			sortIndex = sortIndex % #SORTS + 1
			sortButton.Text = "↕ " .. PetInfo.SortNames[SORTS[sortIndex]]
			render()
		end,
	})
	local input = UIKit.TextInput({
		Name = "Search", PlaceholderText = "Suchen ...", Position = UDim2.fromOffset(404, 12), Size = UDim2.fromOffset(180, 40), Parent = content,
	})
	UIKit.Button({
		Name = "Large", Text = "⤢", TextSize = 20, Color = Theme.Colors.Secondary, Position = UDim2.fromOffset(592, 12), Size = UDim2.fromOffset(44, 40),
		Parent = content, OnClick = function()
			MenuController.Open(category.Big.Menu, category.Big.Args)
		end,
	})
	UIKit.Button({
		Name = "Close", Text = "✕", Color = Theme.Colors.Danger, Position = UDim2.fromOffset(644, 12), Size = UDim2.fromOffset(44, 40),
		Parent = content, OnClick = MenuController.Close,
	})

	-- info card
	local card: Frame? = nil
	local selected: Info? = nil
	local tiles: { [string]: GuiObject } = {}
	local function closeCard()
		if card then
			card:Destroy()
		end
		card, selected = nil, nil
	end

	local function put(info: Info, slot: number)
		if Toast.Call("Hotbar_Set", slot, info.Kind, info.Id) then
			Toast.Show(`{info.Name} liegt jetzt auf Platz {slot}.`, "success")
		end
	end

	local function showCard(info: Info, withButtons: boolean)
		closeCard()
		if withButtons then
			selected = info
		end
		local canPin = info.Kind ~= "Item" or HotbarRules.IsHotbarItem(info.Id)
		local extra = if not withButtons then 0 elseif canPin then 104 else 54
		local frame, height = ItemInfo.Card(info, extra, { ZIndex = 20, Parent = content })
		card = frame
		-- next to the tile, inside of the window
		local x, y = WIDTH - ItemInfo.CardWidth - 12, GRID_Y
		local tile = tiles[info.Id]
		local pixel = content.AbsoluteSize.X / WIDTH
		if tile and pixel > 0 then
			local at = (tile.AbsolutePosition - content.AbsolutePosition) / pixel
			x = if at.X + CELL + 10 + ItemInfo.CardWidth < WIDTH then at.X + CELL + 10 else at.X - ItemInfo.CardWidth - 10
			y = at.Y - 20
		end
		frame.Position = UDim2.fromOffset(math.max(8, x), math.max(8, math.min(y, HEIGHT - height - 8)))
		if not withButtons then
			return
		end
		UIKit.Button({
			Name = "Use", Text = ItemInfo.ActionText(info), TextSize = 16, Color = Theme.Colors.Success, AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 10, 1, if canPin then -60 else -10), Size = UDim2.new(1, if info.Kind == "Pet" then -70 else -20, 0, 42), Parent = frame,
			OnClick = function()
				closeCard()
				ItemInfo.Use(info)
			end,
		})
		if info.Kind == "Pet" then
			UIKit.Button({
				Name = "Details", Text = "ⓘ", TextSize = 20, Color = Theme.Colors.Secondary, AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -10, 1, -60), Size = UDim2.fromOffset(44, 42), Parent = frame, OnClick = function()
					MenuController.Open("PetDetails", { Uid = info.Id })
				end,
			})
		end
		if canPin then
			local at = HotbarRules.Find(ClientData.Get(), info.Kind, info.Id)
			for i = 1, HotbarRules.Slots do
				UIKit.Button({
					Name = "Pin" .. i, Text = tostring(i), TextSize = 16, Color = if at == i then Theme.Colors.Warning else Theme.Colors.SurfaceAlt,
					TextColor3 = Theme.Colors.Text, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10 + (i - 1) * 44, 1, -10),
					Size = UDim2.fromOffset(40, 40), Parent = frame, OnClick = function()
						put(info, i)
						closeCard()
					end,
				})
			end
		end
	end

	-- grid
	local empty = UIKit.Text({
		Name = "Empty", Text = "Es wurde nichts gefunden.", TextColor3 = Theme.Colors.TextSoft, TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false, Position = UDim2.fromOffset(GRID_X + 120, GRID_Y + 40), Size = UDim2.fromOffset(WIDTH - GRID_X - 140, 60), Parent = content,
	})
	grid = VirtualGrid.new(maid, {
		Parent = content,
		Position = UDim2.fromOffset(GRID_X, GRID_Y),
		Size = Vector2.new(WIDTH - GRID_X - 8, HEIGHT - GRID_Y - 10),
		Cell = Vector2.new(CELL, CELL),
		Gap = 10,
		Key = function(info: any)
			return if info == ADD then ADD else info.Id
		end,
		Signature = function(info: any)
			return if info == ADD then category.Id else ItemInfo.Signature(info)
		end,
		Build = function(info: any, props)
			if info == ADD then
				local all: { [string]: any } = {
					Name = "More", Text = "+", FontFace = Theme.Fonts.Title, TextSize = 46, TextColor3 = Theme.Colors.TextSoft, AutoButtonColor = false,
					BackgroundColor3 = Theme.Colors.SurfaceAlt,
				}
				for k, v in props do
					all[k] = v
				end
				local more = UIKit.New("TextButton", all, { UIKit.Corner(14) }) :: TextButton
				UIKit.Interactive(more)
				more.Activated:Connect(function()
					MenuController.Open(category.Shop)
				end)
				return more
			end
			local tile = ItemInfo.Tile(info, props, true, function()
				if forSlot then
					put(info, forSlot)
					MenuController.Close()
				elseif selected and selected.Id == info.Id then
					closeCard()
				else
					showCard(info, true)
				end
			end)
			tiles[info.Id] = tile
			tile.MouseEnter:Connect(function()
				if not selected and not UIKit.IsTouch() and Settings.Read(ClientData.Get().Settings, "ItemTips") then
					showCard(info, false)
				end
			end)
			tile.MouseLeave:Connect(function()
				if not selected then
					closeCard()
				end
			end)
			return tile
		end,
	})

	-- categories
	local buttons: { [string]: TextButton } = {}
	local function paint()
		for id, button in buttons do
			button.BackgroundColor3 = if id == category.Id then Theme.Colors.Primary else Theme.Colors.SurfaceAlt
		end
	end
	for i, entry in CATEGORIES do
		local button = UIKit.New("TextButton", {
			Name = entry.Id, Text = entry.Icon, TextSize = 24, FontFace = Theme.Fonts.Body, AutoButtonColor = false,
			Position = UDim2.fromOffset(16 + (i - 1) % 2 * 54, GRID_Y + 6 + (i - 1) // 2 * 56), Size = UDim2.fromOffset(48, 48), Parent = content,
		}, { UIKit.Corner(14) }) :: TextButton
		UIKit.Interactive(button)
		button.Activated:Connect(function()
			category = entry
			lastCategory = entry.Id
			paint()
			grid.ScrollToTop()
			render()
		end)
		buttons[entry.Id] = button
	end
	local name = UIKit.Text({
		Name = "CategoryName", Text = "", FontFace = Theme.Fonts.Bold, TextSize = 15, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, GRID_Y + 6 + 4 * 56 + 6), Size = UDim2.fromOffset(118, 20), Parent = content,
	})
	local counter = UIKit.Text({
		Name = "Counter", Style = "Small", Text = "", TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, GRID_Y + 6 + 4 * 56 + 26), Size = UDim2.fromOffset(118, 20), Parent = content,
	})

	render = function()
		local list = Backpack.List(ClientData.Get(), category.Id, search, Rarities.Order[rarityIndex], SORTS[sortIndex])
		if forSlot then
			for i = #list, 1, -1 do
				if list[i].Kind == "Item" and not HotbarRules.IsHotbarItem(list[i].Id) then
					table.remove(list, i)
				end
			end
		end
		local known: { [string]: Info } = {}
		for _, info in list do
			known[info.Id] = info
		end
		if card then -- the thing changed or is gone
			local current = selected
			closeCard()
			if current and known[current.Id] then
				showCard(known[current.Id], true)
			end
		end
		local rows: { any } = { ADD }
		table.move(list, 1, #list, 2, rows)
		grid.SetItems(rows)
		empty.Visible = #list == 0
		name.Text = category.Name
		counter.Text = tostring(#list)
	end
	paint()
	render()
	maid:Add(input:GetPropertyChangedSignal("Text"):Connect(function()
		search = input.Text
		render()
	end) :: any)
	local request = Live.Watch(maid, { "Pets", "EquippedPets", "Inventory", "Vehicles", "Settings", "Hotbar" }, function()
		render()
	end)
	maid:Add(Players.LocalPlayer:GetAttributeChangedSignal("SpawnedVehicle"):Connect(request) :: any)
end

function Backpack.Init()
	MenuController.Register({
		Name = "Backpack", Title = "Rucksack", Icon = "🎒", Size = Vector2.new(WIDTH, HEIGHT), Bare = true, Bottom = Hotbar.Space, Open = open,
	})
end

return Backpack
