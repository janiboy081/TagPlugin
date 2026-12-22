--!strict
--[[
	Trade menu. One window, five views: player list, negotiation, final confirmation (also while the server
	finishes the trade) and the report. The view follows TradeController.State; views only render and send wishes.
	Trade.Tile, Trade.Grid and Trade.Details are also used by the TradeHistory menu.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Catalog = require(Shared.Config.Catalog)
local ClientData = require(Client.ClientData)
local Maid = require(Shared.Util.Maid)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local Net = require(Shared.Net)
local PetCard = require(Client.UI.Pet.PetCard)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetMath = require(Shared.PetMath)
local PetRules = require(Shared.PetRules)
local PickPopup = require(Client.UI.PickPopup)
local Rarities = require(Shared.Config.Rarities)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local TradeChat = require(Client.UI.TradeChat)
local TradeController = require(Client.Controllers.TradeController)
local TradeRules = require(Shared.Config.TradeRules)
local UIKit = require(Client.UI.UIKit)
local VirtualGrid = require(Client.UI.Pet.VirtualGrid)

type TradeItem = TradeRules.TradeItem
type Props = { [string]: any }
type View = { Update: (state: any) -> (), Tick: () -> () }
type Quantity = { Have: number, Current: number, Set: (number) -> () }

local GRID_GAP = 6
local LIST_REFRESH = 8

local Trade = {}

-- Building blocks ---------------------------------------------------------------------------------

local function itemName(item: TradeItem): string
	if item.Type == "Pet" and item.Name then
		return item.Name
	end
	local entry = Catalog.Get(item.Id)
	return if entry then entry.Name else item.Id
end

local function signature(item: TradeItem): string
	return `{item.Uid or item.Id}|{item.Count}|{item.Kind}|{item.Level}|{item.Name}`
end

-- Compact card for one slot.
function Trade.Tile(item: TradeItem, props: Props, onClick: () -> ()): TextButton
	local rarity = Rarities.Info[item.Rarity] or Rarities.Info.Common
	local all: Props = {
		Name = "Tile_" .. (item.Uid or item.Id),
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.75),
		Size = UDim2.fromOffset(80, 80),
	}
	for k, v in props do
		all[k] = v
	end
	local tile = UIKit.New("TextButton", all, { UIKit.Corner(12), UIKit.Stroke(rarity.Color, 2) }) :: TextButton
	local art = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -26),
		Parent = tile,
	})
	local model = ModelPreview.For(item.Id, { Kind = item.Kind, Age = item.Age })
	local entry = Catalog.Get(item.Id)
	if model then
		UIKit.ModelView({ Parent = art }, model)
	else
		UIKit.Text({
			Text = if entry then entry.Icon else "❔",
			TextSize = 34,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = art,
		})
	end
	UIKit.Text({
		Text = itemName(item),
		FontFace = Theme.Fonts.Bold,
		TextSize = 13,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 3, 1, -21),
		Size = UDim2.new(1, -6, 0, 18),
		Parent = tile,
	})
	if item.Count > 1 then
		PetCard.Pill({
			Name = "Count",
			Text = "x" .. item.Count,
			Color = Theme.Colors.Text,
			AutomaticSize = Enum.AutomaticSize.X,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 4),
			Size = UDim2.fromOffset(30, 18),
			ZIndex = 3,
			Parent = tile,
		})
	end
	if item.Kind == "Neon" or item.Kind == "Mega" then
		PetCard.Pill({
			Name = "Kind",
			Text = if item.Kind == "Neon" then "NEON" else "MEGA",
			TextSize = 11,
			Color = PetInfo.KindColors[item.Kind],
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.fromOffset(42, 16),
			ZIndex = 3,
			Parent = tile,
		})
	end
	UIKit.Interactive(tile)
	tile.Activated:Connect(function()
		onClick()
	end)
	return tile
end

-- Scrolling grid of tiles that only rebuilds what changed. Returns set(items).
function Trade.Grid(parent: Instance, props: Props, tileSize: number, empty: string, onClick: (TradeItem) -> ()): ({ TradeItem }) -> ()
	local scroll = UIKit.Scroll(props)
	scroll.Parent = parent
	UIKit.Grid(UDim2.fromOffset(tileSize, tileSize), GRID_GAP).Parent = scroll
	local hintProps: Props = {
		Name = "Empty",
		Text = empty,
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = parent,
	}
	hintProps.Position = props.Position
	hintProps.Size = props.Size
	local hint = UIKit.Text(hintProps)
	local tiles: { [string]: TextButton } = {}
	return function(items: { TradeItem })
		local keep: { [string]: boolean } = {}
		for i, item in items do
			-- history entries have no uid, so equal ones need the index
			local key = if item.Uid or item.Type == "Item" then signature(item) else `{i}|{signature(item)}`
			keep[key] = true
			local tile = tiles[key]
			if not tile then
				tile = Trade.Tile(item, { Parent = scroll }, function()
					onClick(item)
				end)
				tiles[key] = tile
			end
			tile.LayoutOrder = i
		end
		for key, tile in tiles do
			if not keep[key] then
				tiles[key] = nil
				tile:Destroy()
			end
		end
		hint.Visible = #items == 0
	end
end

-- Large card with everything worth knowing. Returns a close function.
-- quantity: stepper for own items; remove: button for own offered pets.
function Trade.Details(parent: Instance, item: TradeItem, quantity: Quantity?, remove: (() -> ())?): () -> ()
	local entry = Catalog.Get(item.Id)
	local rarity = Rarities.Info[item.Rarity] or Rarities.Info.Common
	local backdrop = UIKit.New("TextButton", {
		Name = "Details",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = 0.2,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Parent = parent,
	}) :: TextButton
	local function close()
		backdrop:Destroy()
	end
	backdrop.Activated:Connect(close)

	local panel = UIKit.Panel({
		Name = "Panel",
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(620, if quantity then 390 else 330),
		Radius = 20,
		Stroke = rarity.Color,
		Parent = backdrop,
	}, { UIKit.Padding(18) })
	local art = UIKit.Panel({
		BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.72),
		Size = UDim2.fromOffset(230, 230),
		Parent = panel,
	})
	local model = ModelPreview.For(item.Id, { Kind = item.Kind, Age = item.Age })
	if model then
		UIKit.ModelView({ Parent = art }, model, true)
	else
		UIKit.Text({
			Text = if entry then entry.Icon else "❔",
			TextSize = 96,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = art,
		})
	end
	UIKit.Button({
		Name = "CloseDetails",
		Text = "✕",
		Color = Theme.Colors.SurfaceAlt,
		TextColor3 = Theme.Colors.Text,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(44, 40),
		Parent = panel,
		OnClick = close,
	})
	UIKit.Text({
		Style = "Title",
		Text = itemName(item),
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(248, 0),
		Size = UDim2.new(1, -300, 0, 36),
		Parent = panel,
	})
	local lines = { rarity.Name }
	if item.Type == "Pet" then
		-- The species is always shown: a custom name must not pass a common pet off as something else.
		table.insert(lines, 1, `Art: {PetRules.SpeciesName(item.Id, item.Kind)}`)
		local age = PetMath.Ages[item.Age or 1]
		table.insert(lines, `Level {item.Level or 1} von {PetMath.MAX_LEVEL} · {age.Name}`)
	elseif item.Type ~= "Species" then
		table.insert(lines, `Menge: {item.Count}`)
	end
	UIKit.Text({
		Name = "Facts",
		Text = table.concat(lines, "\n"),
		FontFace = Theme.Fonts.Bold,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.25,
		Position = UDim2.fromOffset(248, 48),
		Size = UDim2.new(1, -248, 0, 76),
		Parent = panel,
	})
	UIKit.Text({
		Text = if entry then entry.Description else "",
		TextColor3 = Theme.Colors.TextSoft,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(248, 130),
		Size = UDim2.new(1, -248, 0, 100),
		Parent = panel,
	})

	if quantity then
		local count = if quantity.Current > 0 then quantity.Current else 1
		local row = UIKit.New("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 246),
			Size = UDim2.new(1, 0, 0, 46),
			Parent = panel,
		}, {
			UIKit.List({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
		})
		local label: TextLabel
		local function set(value: number)
			count = math.clamp(value, 1, quantity.Have)
			label.Text = `{count} / {quantity.Have}`
		end
		local function step(order: number, text: string, delta: number)
			UIKit.Button({
				Text = text,
				Color = Theme.Colors.Secondary,
				Size = UDim2.fromOffset(64, 44),
				LayoutOrder = order,
				Parent = row,
				OnClick = function()
					set(count + delta)
				end,
			})
		end
		step(1, "-10", -10)
		step(2, "-1", -1)
		label = UIKit.Text({
			Name = "Amount",
			Style = "Heading",
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromOffset(130, 44),
			LayoutOrder = 3,
			Parent = row,
		})
		step(4, "+1", 1)
		step(5, "+10", 10)
		step(6, "Alle", quantity.Have)
		set(count)
		UIKit.Button({
			Text = if quantity.Current > 0 then "Menge ändern" else "Anbieten",
			Color = Theme.Colors.Success,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.new(0.5, -6, 0, 46),
			Parent = panel,
			OnClick = function()
				quantity.Set(count)
				close()
			end,
		})
	end
	if remove then
		UIKit.Button({
			Text = "Herausnehmen",
			Color = Theme.Colors.Danger,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(0.5, -6, 0, 46),
			Parent = panel,
			OnClick = function()
				remove()
				close()
			end,
		})
	end
	return close
end

-- White box with name, status pill and tiles. Returns update(items, statusText, statusColor).
local function offerPanel(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	width: number,
	height: number,
	title: string,
	accent: Color3,
	empty: string,
	onClick: (TradeItem) -> ()
): ({ TradeItem }, string, Color3) -> ()
	local panel = UIKit.Panel({
		Name = name,
		Stroke = accent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, height),
		Parent = parent,
	})
	UIKit.Text({
		Style = "Heading",
		Text = title,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -186, 0, 28),
		Parent = panel,
	})
	local pill = PetCard.Pill({
		Name = "Status",
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 9),
		Size = UDim2.fromOffset(150, 26),
		Parent = panel,
	})
	local set = Trade.Grid(panel, {
		Position = UDim2.fromOffset(6, 42),
		Size = UDim2.new(1, -12, 1, -48),
	}, 80, empty, onClick)
	return function(items, status, color)
		set(items)
		pill.Text = status
		pill.BackgroundColor3 = color
		pill.Visible = status ~= ""
	end
end

-- Full-width line at the top. Returns set(text, color).
local function banner(parent: Instance): (string, Color3) -> ()
	local label = UIKit.Text({
		Name = "Banner",
		Text = "",
		FontFace = Theme.Fonts.Bold,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0,
		Size = UDim2.new(1, 0, 0, 38),
		Parent = parent,
	})
	UIKit.Corner(12).Parent = label
	return function(text, color)
		label.Text = text
		label.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.75)
	end
end

local function unevenText(state: any): (string?, number)
	local level = TradeRules.UnevenLevel(state.You.Value, state.Partner.Value)
	if level == 0 then
		return nil, 0
	elseif #state.Partner.Offer == 0 then
		return "⚠️ Du bekommst nichts dafür. Willst du das wirklich verschenken?", 2
	elseif level == 2 then
		return "🚨 Achtung: Du gibst nach unserer Schätzung viel mehr, als du bekommst!", 2
	end
	return "⚠️ Du gibst nach unserer Schätzung mehr, als du bekommst.", 1
end

local function secondsLeft(untilTime: number): number
	return math.max(0, math.ceil(untilTime - os.clock()))
end

-- View: player list -------------------------------------------------------------------------------

local STATUS_TEXT: { [string]: string } = {
	Busy = "Handelt gerade",
	Closed = "Möchte keine Anfragen",
	New = "Noch zu neu zum Handeln",
	Loading = "Lädt noch",
}

local function playersView(root: Frame, maid: Maid.Maid): View
	UIKit.Text({
		Style = "Heading",
		Text = "Mit wem möchtest du handeln?",
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.fromOffset(440, 34),
		Parent = root,
	})
	local list = UIKit.Scroll({
		Name = "PlayerList",
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(0, 730, 1, -50),
		Parent = root,
	})
	UIKit.List().Parent = list
	local message = UIKit.Text({
		Name = "Empty",
		Text = "Spieler werden gesucht ...",
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(60, 50),
		Size = UDim2.new(0, 610, 1, -50),
		Parent = root,
	})

	local buttons: { [number]: TextButton } = {}
	local function updateButtons()
		for userId, button in buttons do
			local left = secondsLeft(TradeController.Sent[userId] or 0)
			UIKit.SetEnabled(button, left == 0, Theme.Colors.Success)
			button.Text = if left > 0 then `Gefragt ({left})` else "Anfragen"
		end
	end

	local function heading(text: string, order: number)
		UIKit.Text({
			Name = "Section",
			Style = "Small",
			FontFace = Theme.Fonts.Bold,
			Text = text,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 0, 22),
			Parent = list,
		})
	end

	local function row(info: any, order: number)
		local card = UIKit.Panel({ Name = "Player_" .. info.UserId, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 68), Parent = list })
		UIKit.New("ImageLabel", {
			Image = `rbxthumb://type=AvatarHeadShot&id={info.UserId}&w=100&h=100`,
			BackgroundColor3 = Theme.Colors.SurfaceAlt,
			Position = UDim2.fromOffset(10, 8),
			Size = UDim2.fromOffset(52, 52),
			Parent = card,
		}, { UIKit.Corner(Theme.Corner.Pill) })
		UIKit.Text({
			Text = info.DisplayName,
			FontFace = Theme.Fonts.Bold,
			TextSize = 19,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(76, 10),
			Size = UDim2.new(1, -350, 0, 24),
			Parent = card,
		})
		UIKit.Text({
			Style = "Small",
			Text = `@{info.Name}` .. (if info.Distance then ` · {info.Distance} Schritte entfernt` else ""),
			Position = UDim2.fromOffset(76, 36),
			Size = UDim2.new(1, -350, 0, 20),
			Parent = card,
		})
		if info.Status == "Ok" then
			buttons[info.UserId] = UIKit.Button({
				Text = "Anfragen",
				Color = Theme.Colors.Success,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(160, 46),
				Parent = card,
				OnClick = function()
					TradeController.Request(info.UserId)
					if card.Parent then
						updateButtons()
					end
				end,
			})
		else
			UIKit.Text({
				Style = "Small",
				Text = STATUS_TEXT[info.Status] or "",
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -16, 0.5, 0),
				Size = UDim2.fromOffset(190, 22),
				Parent = card,
			})
		end
		UIKit.Button({
			Name = "Album", Text = "📒", TextSize = 22, Color = Theme.Colors.SurfaceAlt, TextColor3 = Theme.Colors.Text, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -212, 0.5, 0), Size = UDim2.fromOffset(52, 46), Parent = card,
			OnClick = function()
				MenuController.Open("Album", { UserId = info.UserId })
			end,
		})
	end

	local alive = true
	maid:Add(function()
		alive = false
	end :: any)
	local nextRefresh = 0
	local function refresh()
		nextRefresh = os.clock() + LIST_REFRESH
		local ok, result = Net.Call("Trade_Players")
		if not alive then
			return
		elseif not ok then
			nextRefresh = os.clock() + 2 -- asked too fast
			return
		end
		table.clear(buttons)
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local near: { any }, far: { any } = {}, {}
		for _, info in result do
			table.insert(if info.Distance and info.Distance <= TradeRules.NearbyDistance then near else far, info)
		end
		table.sort(near, function(a: any, b: any): boolean
			return a.Distance < b.Distance
		end)
		table.sort(far, function(a: any, b: any): boolean
			return a.DisplayName:lower() < b.DisplayName:lower()
		end)
		local order = 0
		for _, group in { { Title = "In deiner Nähe", List = near }, { Title = "Auf diesem Server", List = far } } do
			if #group.List > 0 then
				order += 1
				heading(group.Title, order)
				for _, info in group.List do
					order += 1
					row(info, order)
				end
			end
		end
		message.Text = "Hier ist gerade niemand außer dir.\nLade Freunde ein oder schau später nochmal vorbei!"
		message.Visible = order == 0
		updateButtons()
	end
	local function soon()
		nextRefresh = math.min(nextRefresh, os.clock() + 1)
	end
	maid:Add(Players.PlayerAdded:Connect(soon))
	maid:Add(Players.PlayerRemoving:Connect(soon))

	UIKit.Button({
		Text = "🔄  Neu laden",
		Color = Theme.Colors.Secondary,
		Position = UDim2.fromOffset(566, 0),
		Size = UDim2.fromOffset(150, 42),
		Parent = root,
		OnClick = refresh,
	})
	local tips = UIKit.Panel({
		Name = "Tips",
		Position = UDim2.fromOffset(752, 0),
		Size = UDim2.new(1, -752, 1, 0),
		Parent = root,
	}, { UIKit.Padding(18) })
	UIKit.Text({ Style = "Heading", Text = "🛡️  Sicher handeln", Parent = tips })
	UIKit.Text({
		Text = "• Prüfe das Angebot genau: Tippe auf ein Tier, um Art, Level und Seltenheit zu sehen.\n\n"
			.. "• Nach jeder Änderung müsst ihr beide neu annehmen.\n\n"
			.. "• Gib nie etwas mit dem Versprechen her, später mehr zu bekommen. Nur was im Handel liegt, zählt.\n\n"
			.. "• Lieblingstiere markierst du mit ⭐. Dann können sie nicht getauscht werden.",
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -196),
		Parent = tips,
	})
	local setting = UIKit.Text({
		Name = "Setting",
		Style = "Small",
		Text = "",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -108),
		Size = UDim2.new(1, 0, 0, 40),
		Parent = tips,
	})
	local function showSetting()
		local value = ClientData.Get().Settings.TradeRequests
		setting.Text = if value == "Nobody"
			then "Du bekommst gerade keine Anfragen (siehe Einstellungen)."
			elseif value == "Friends" then "Nur Freunde können dir Anfragen schicken."
			else "Alle können dir Anfragen schicken."
	end
	showSetting()
	maid:Add(ClientData.OnChanged("Settings", showSetting) :: any)
	UIKit.Button({
		Text = "📒  Mein Tauschalbum",
		Color = Theme.Colors.Secondary,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -54),
		Size = UDim2.new(1, 0, 0, 46),
		Parent = tips,
		OnClick = function()
			MenuController.Open("Album")
		end,
	})
	UIKit.Button({
		Text = "📜  Verlauf",
		Color = Theme.Colors.Gems,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 46),
		Parent = tips,
		OnClick = function()
			MenuController.Open("TradeHistory")
		end,
	})

	local loading = false
	return {
		Update = function() end,
		Tick = function()
			updateButtons()
			if not loading and os.clock() >= nextRefresh then
				loading = true
				task.spawn(function()
					refresh()
					loading = false
				end)
			end
		end,
	}
end

-- View: negotiation -------------------------------------------------------------------------------

type Pick = { Item: TradeItem, Have: number }

local TAB_CATEGORIES: { [string]: { [string]: boolean } } = {
	Eggs = { Egg = true },
	Items = { Food = true, Toy = true, Gift = true },
	Furniture = { Furniture = true },
}
local EMPTY_TEXT: { [string]: string } = {
	Pets = "Keine passenden Tiere. Favoriten ⭐ sind geschützt und werden hier nicht angezeigt.",
	Eggs = "Keine passenden Eier. Neue gibt es in der Eierstation!",
	Items = "Nichts Passendes dabei. Im Supermarkt findest du Nachschub!",
	Furniture = "Keine passenden Möbel. Aufgestellte Möbel musst du erst einpacken.",
}

local function setItem(id: string, count: number)
	Toast.Call("Trade_SetItem", id, count)
end

local function negotiationView(root: Frame, maid: Maid.Maid, first: any): View
	local state = first
	local setBanner = banner(root)
	local details: (() -> ())? = nil
	local function showDetails(item: TradeItem, quantity: Quantity?, remove: (() -> ())?)
		if details then
			details()
		end
		details = Trade.Details(root, item, quantity, remove)
	end

	local function itemQuantity(id: string, current: number): Quantity
		return {
			Have = math.max(1, ClientData.Get().Inventory[id] or 0),
			Current = current,
			Set = function(count: number)
				setItem(id, count)
			end,
		}
	end

	-- offers
	local setMine = offerPanel(
		root, "MyOffer", 360, 46, 374, 300, "Dein Angebot", Theme.Colors.Secondary,
		"Tippe links auf Tiere und Sachen, um sie anzubieten.",
		function(item)
			if item.Type == "Pet" then
				showDetails(item, nil, function()
					Toast.Call("Trade_SetPet", item.Uid, false)
				end)
			else
				showDetails(item, itemQuantity(item.Id, item.Count), function()
					setItem(item.Id, 0)
				end)
			end
		end
	)
	local setTheirs = offerPanel(
		root, "PartnerOffer", 746, 46, 374, 300, state.Partner.DisplayName, Theme.Colors.Primary,
		`{state.Partner.DisplayName} hat noch nichts angeboten.`,
		function(item)
			showDetails(item)
		end
	)

	-- conversation; wishes start with the album of the partner
	local function wish()
		local ok, album = Net.Call("Album_Get", state.Partner.UserId)
		if not root.Parent then
			return
		end
		local first: { [string]: number } = {}
		for rank, page in { "Offer", "Maybe" } do
			for _, item in if ok then album[page] else {} do
				first[item.Id] = math.min(first[item.Id] or rank, rank)
			end
		end
		local items: { TradeItem } = {}
		for _, category in { "Pet", "Egg", "Toy", "Food", "Gift", "Furniture" } do
			for _, entry in Catalog.List(category) do
				if TradeRules.CanWish(entry.Id) then
					table.insert(items, { Type = "Species", Id = entry.Id, Rarity = entry.Rarity, Count = 1 })
				end
			end
		end
		local index: { [TradeItem]: number } = {}
		for i, item in items do
			index[item] = i
		end
		table.sort(items, function(a: TradeItem, b: TradeItem): boolean
			local fa, fb = first[a.Id] or 9, first[b.Id] or 9
			return if fa == fb then index[a] < index[b] else fa < fb
		end)
		local entries: { PickPopup.Entry } = {}
		for _, item in items do
			table.insert(entries, { Key = item.Id, Name = itemName(item), Value = item })
		end
		PickPopup.Open(root, {
			Title = "Was hättest du gern?",
			Empty = "Nichts gefunden.",
			Entries = entries,
			Build = Trade.Tile,
			OnPick = function(item: TradeItem)
				Toast.Call("Trade_Wish", item.Id)
			end,
		})
	end
	local setChat = TradeChat.Build(root, { Position = UDim2.fromOffset(360, 356), Size = UDim2.fromOffset(760, 152) }, wish)

	-- picker
	local picker = UIKit.Panel({ Name = "Picker", Position = UDim2.fromOffset(0, 46), Size = UDim2.fromOffset(348, 462), Parent = root })
	local tab, search, rarityIndex = "Pets", "", 0
	local empty = UIKit.Text({
		Name = "Empty",
		Text = "",
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(24, 150),
		Size = UDim2.new(1, -48, 0, 160),
		Parent = picker,
	})
	local grid = VirtualGrid.new(maid, {
		Parent = picker,
		Position = UDim2.fromOffset(4, 106),
		Size = Vector2.new(340, 350),
		Cell = Vector2.new(98, 98),
		Gap = 8,
		Key = function(pick: Pick)
			return pick.Item.Uid or pick.Item.Id
		end,
		Signature = function(pick: Pick)
			return signature(pick.Item)
		end,
		Build = function(pick: Pick, props)
			local item = pick.Item
			return Trade.Tile(item, props, function()
				if item.Type == "Pet" then
					Toast.Call("Trade_SetPet", item.Uid, true)
				elseif pick.Have == 1 then
					setItem(item.Id, 1)
				else
					showDetails(item, itemQuantity(item.Id, 0))
				end
			end)
		end,
	})

	local function rebuildPicker()
		local data = ClientData.Get()
		local offered: { [string]: boolean } = {}
		for _, item in state.You.Offer do
			offered[item.Uid or item.Id] = true
		end
		local rarity = Rarities.Order[rarityIndex]
		local picks: { Pick } = {}
		if tab == "Pets" then
			for _, pet in PetInfo.List(data, { Search = search, Rarity = rarity }) do
				if not pet.Favorite and not offered[pet.Uid] then
					table.insert(picks, {
						Have = 1,
						Item = {
							Type = "Pet",
							Uid = pet.Uid,
							Id = pet.Id,
							Kind = pet.Kind,
							Level = PetMath.Level(pet.Xp),
							Age = PetMath.Age(pet.Xp),
							Name = pet.Name,
							Rarity = (Catalog.Get(pet.Id) :: Catalog.Entry).Rarity,
							Count = 1,
						},
					})
				end
			end
		else
			local wanted = PetInfo.Lower(search)
			for id, count in data.Inventory do
				local entry = Catalog.Get(id)
				if
					entry
					and count > 0
					and TAB_CATEGORIES[tab][entry.Category]
					and TradeRules.IsTradeableItem(id)
					and not offered[id]
					and (not rarity or entry.Rarity == rarity)
					and (wanted == "" or PetInfo.Lower(entry.Name):find(wanted, 1, true))
				then
					table.insert(picks, { Have = count, Item = { Type = "Item", Id = id, Rarity = entry.Rarity, Count = count } })
				end
			end
			table.sort(picks, function(a: Pick, b: Pick): boolean
				local ra, rb = Rarities.Info[a.Item.Rarity].Rank, Rarities.Info[b.Item.Rarity].Rank
				if ra ~= rb then
					return ra > rb
				end
				return a.Item.Id < b.Item.Id
			end)
		end
		grid.SetItems(picks)
		empty.Text = EMPTY_TEXT[tab]
		empty.Visible = #picks == 0
	end

	local input = UIKit.TextInput({
		Name = "Search",
		PlaceholderText = "Suchen ...",
		Position = UDim2.fromOffset(8, 60),
		Size = UDim2.fromOffset(194, 42),
		Parent = picker,
	})
	input:GetPropertyChangedSignal("Text"):Connect(function()
		search = input.Text
		rebuildPicker()
	end)
	local rarityButton: TextButton
	rarityButton = UIKit.Button({
		Name = "Rarity",
		Text = "Alle",
		TextSize = 15,
		Color = Theme.Colors.TextSoft,
		Position = UDim2.fromOffset(210, 60),
		Size = UDim2.fromOffset(130, 42),
		Parent = picker,
		OnClick = function()
			rarityIndex = (rarityIndex + 1) % (#Rarities.Order + 1)
			local info = Rarities.Info[Rarities.Order[rarityIndex]]
			rarityButton.Text = if info then info.Name else "Alle"
			rarityButton.BackgroundColor3 = if info then info.Color else Theme.Colors.TextSoft
			rebuildPicker()
		end,
	})
	UIKit.Tabs({ Position = UDim2.fromOffset(8, 10), Size = UDim2.new(1, -16, 0, 42) }, {
		{ Id = "Pets", Text = "🐾 Tiere" },
		{ Id = "Eggs", Text = "🥚" },
		{ Id = "Items", Text = "🧸" },
		{ Id = "Furniture", Text = "🛋️" },
	}, function(id)
		tab = id
		grid.ScrollToTop()
		rebuildPicker()
	end).Parent = picker
	maid:Add(ClientData.OnChanged("Pets", rebuildPicker) :: any)
	maid:Add(ClientData.OnChanged("Inventory", rebuildPicker) :: any)

	-- bottom bar
	UIKit.Button({
		Text = "Handel abbrechen",
		Color = Theme.Colors.Danger,
		Position = UDim2.fromOffset(0, 522),
		Size = UDim2.fromOffset(210, 50),
		Parent = root,
		OnClick = function()
			Toast.Call("Trade_Cancel")
		end,
	})
	local warning = UIKit.Text({
		Name = "Uneven",
		Text = "",
		FontFace = Theme.Fonts.Bold,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(226, 518),
		Size = UDim2.fromOffset(620, 58),
		Parent = root,
	})
	local accept = UIKit.Button({
		Name = "Accept",
		Text = "Annehmen",
		Position = UDim2.fromOffset(860, 522),
		Size = UDim2.fromOffset(260, 50),
		Parent = root,
		OnClick = function()
			Toast.Call("Trade_Accept", state.Revision, not state.You.Accepted)
		end,
	})

	local function tick()
		local lock = secondsLeft(state.LockUntil)
		local timeout = secondsLeft(state.TimeoutAt)
		local partner = state.Partner.DisplayName
		if state.Notice then
			setBanner("⚠️ " .. state.Notice, Theme.Colors.Warning)
		elseif timeout <= 30 then
			setBanner(`Seid ihr noch da? Der Handel endet in {timeout} s.`, Theme.Colors.Danger)
		elseif state.You.Accepted then
			setBanner(`Du hast angenommen. Warte auf {partner} ...`, Theme.Colors.Success)
		elseif state.Partner.Accepted then
			setBanner(`{partner} hat angenommen. Passt es für dich auch?`, Theme.Colors.Success)
		else
			setBanner("Legt eure Angebote hinein und nehmt dann beide an.", Theme.Colors.Secondary)
		end
		if state.You.Accepted then
			UIKit.SetEnabled(accept, true, Theme.Colors.Warning)
			accept.Text = "Doch nicht annehmen"
		elseif #state.You.Offer + #state.Partner.Offer == 0 then
			UIKit.SetEnabled(accept, false)
			accept.Text = "Annehmen"
		else
			UIKit.SetEnabled(accept, lock == 0, Theme.Colors.Success)
			accept.Text = if lock > 0 then `🔒 Genau prüfen ... {lock}` else "Annehmen"
		end
	end

	local lastOffer = ""
	local function update(new: any)
		state = new
		local function status(side: any): (string, Color3)
			if side.Accepted then
				return "✔ Angenommen", Theme.Colors.Success
			end
			return `{#side.Offer} / {TradeRules.MaxSlots} Plätze`, Theme.Colors.TextSoft
		end
		setMine(state.You.Offer, status(state.You))
		setTheirs(state.Partner.Offer, status(state.Partner))
		setChat(state.Log, state.Partner.DisplayName, state.You.Offer)
		local text, level = unevenText(state)
		warning.Text = text or ""
		warning.TextColor3 = if level == 2 then Theme.Colors.Danger else Theme.Colors.Primary
		local offerKey = ""
		for _, item in state.You.Offer do
			offerKey ..= (item.Uid or item.Id) .. ";"
		end
		if offerKey ~= lastOffer then
			lastOffer = offerKey
			rebuildPicker()
		end
		tick()
	end
	update(first)
	return { Update = update, Tick = tick }
end

-- View: final confirmation ------------------------------------------------------------------------

local function confirmView(root: Frame, _maid: Maid.Maid, first: any): View
	local state = first
	local setBanner = banner(root)
	local function show(item: TradeItem)
		Trade.Details(root, item)
	end
	local setGive = offerPanel(root, "Give", 0, 46, 552, 408, "Du gibst", Theme.Colors.Primary, "Nichts", show)
	local setGet = offerPanel(root, "Get", 568, 46, 552, 408, "Du bekommst", Theme.Colors.Success, "Nichts", show)
	local warning = UIKit.Text({
		Name = "Uneven",
		Text = "",
		FontFace = Theme.Fonts.Bold,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 462),
		Size = UDim2.new(1, 0, 0, 48),
		Parent = root,
	})
	local back = UIKit.Button({
		Text = "Zurück",
		Color = Theme.Colors.SurfaceAlt,
		TextColor3 = Theme.Colors.Text,
		Position = UDim2.fromOffset(0, 522),
		Size = UDim2.fromOffset(200, 50),
		Parent = root,
		OnClick = function()
			Toast.Call("Trade_Accept", state.Revision, false)
		end,
	})
	local cancel = UIKit.Button({
		Text = "Handel abbrechen",
		Color = Theme.Colors.Danger,
		Position = UDim2.fromOffset(214, 522),
		Size = UDim2.fromOffset(210, 50),
		Parent = root,
		OnClick = function()
			Toast.Call("Trade_Cancel")
		end,
	})
	local confirm = UIKit.Button({
		Name = "Confirm",
		Text = "Endgültig tauschen",
		Position = UDim2.fromOffset(780, 522),
		Size = UDim2.fromOffset(340, 50),
		Parent = root,
		OnClick = function()
			Toast.Call("Trade_Confirm", state.Revision)
		end,
	})

	local function tick()
		local left = secondsLeft(state.ConfirmFrom)
		if state.Stage == "Committing" then
			setBanner("⏳ " .. (state.Notice or "Der Tausch wird sicher abgeschlossen ..."), Theme.Colors.Secondary)
		elseif state.You.Confirmed then
			setBanner(`Du hast bestätigt. Warte auf {state.Partner.DisplayName} ...`, Theme.Colors.Success)
		else
			setBanner("Ist dieser Tausch fair? Schau genau hin, danach lässt er sich nicht rückgängig machen.", Theme.Colors.Warning)
		end
		UIKit.SetEnabled(confirm, left == 0 and not state.You.Confirmed, Theme.Colors.Success)
		confirm.Text = if state.You.Confirmed
			then "✔ Bestätigt"
			elseif left > 0 then `Bitte prüfen ... {left}`
			else "Endgültig tauschen"
	end
	local function update(new: any)
		state = new
		local open = state.Stage == "Confirming"
		back.Visible = open
		cancel.Visible = open
		confirm.Visible = open
		local function status(side: any): (string, Color3)
			if side.Confirmed then
				return "✔ Bestätigt", Theme.Colors.Success
			end
			return "Prüft noch ...", Theme.Colors.TextSoft
		end
		setGive(state.You.Offer, status(state.You))
		setGet(state.Partner.Offer, status(state.Partner))
		local text, level = unevenText(state)
		warning.Text = if open then text or "" else ""
		warning.TextColor3 = if level == 2 then Theme.Colors.Danger else Theme.Colors.Primary
		tick()
	end
	update(first)
	return { Update = update, Tick = tick }
end

-- View: report ------------------------------------------------------------------------------------

local function reportView(root: Frame, maid: Maid.Maid, report: any): View
	maid:Add(function()
		if TradeController.Report == report then
			TradeController.Report = nil
		end
	end :: any)
	UIKit.Text({
		Style = "Title",
		Text = "🎉  Handel abgeschlossen!",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 10),
		Size = UDim2.new(1, 0, 0, 40),
		Parent = root,
	})
	UIKit.Text({
		Text = `Das hast du von {report.PartnerName} bekommen:`,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 26),
		Parent = root,
	})
	local panel = UIKit.Panel({
		Name = "Received",
		Stroke = Theme.Colors.Success,
		Position = UDim2.fromOffset(210, 94),
		Size = UDim2.fromOffset(700, 400),
		Parent = root,
	})
	Trade.Grid(panel, {
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -16),
	}, 126, "Nichts - dafür hast du jemandem eine Freude gemacht! 💛", function(item)
		Trade.Details(root, item)
	end)(report.Received or {})
	UIKit.Button({
		Text = "Super!",
		Color = Theme.Colors.Success,
		Position = UDim2.fromOffset(570, 522),
		Size = UDim2.fromOffset(240, 50),
		Parent = root,
		OnClick = MenuController.Close,
	})
	UIKit.Button({
		Text = "📜  Verlauf",
		Color = Theme.Colors.Gems,
		Position = UDim2.fromOffset(310, 522),
		Size = UDim2.fromOffset(240, 50),
		Parent = root,
		OnClick = function()
			MenuController.Open("TradeHistory")
		end,
	})
	return { Update = function() end, Tick = function() end }
end

-- Menu --------------------------------------------------------------------------------------------

local function currentMode(): string
	local state = TradeController.State
	if state then
		return state.Id .. (if state.Stage == "Negotiating" then "_Negotiating" else "_Confirming")
	end
	return if TradeController.Report then "Report" else "Players"
end

local function open(content: Frame, maid: Maid.Maid)
	local mode: string? = nil
	local view: View? = nil
	local viewMaid = maid:Add(Maid.new())

	local function render()
		local state = TradeController.State
		local new = currentMode()
		if new == mode and view then
			if state then
				view.Update(state)
			end
			return
		end
		mode = new
		view = nil
		viewMaid:Clean()
		local root = viewMaid:Add(UIKit.New("Frame", {
			Name = "View",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Parent = content,
		})) :: Frame
		if state then
			view = if state.Stage == "Negotiating"
				then negotiationView(root, viewMaid, state)
				else confirmView(root, viewMaid, state)
		elseif TradeController.Report then
			view = reportView(root, viewMaid, TradeController.Report)
		else
			view = playersView(root, viewMaid)
		end
	end
	render()
	maid:Add(TradeController.Changed:Connect(render) :: any)
	maid:Add(task.spawn(function()
		while true do
			local current = view
			if current then
				current.Tick()
			end
			task.wait(0.2)
		end
	end))
end

function Trade.Init()
	MenuController.Register({
		Name = "Trade",
		Title = "Handeln",
		Icon = "🤝",
		Size = Vector2.new(1160, 660),
		Open = open,
	})
end

return Trade
