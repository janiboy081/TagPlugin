--!strict
-- The big shop, full screen: start page with today's window and personal picks, goods for Cash and Gems, Gem packs
-- and passes for Robux, the Gems -> Cash exchange and promo codes.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Products = require(ReplicatedStorage.Shared.Config.Products)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local Live = require(Client.UI.Pet.Live)
local MenuController = require(Client.MenuController)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Showcase = require(Client.UI.Showcase)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

local SOFT = Theme.Colors.TextOnColor:Lerp(Theme.Colors.Shade, 0.25) -- small text on the dark background
local TURN = 7 -- seconds per picture in the shop window
local SOON = "Bald verfügbar"

type Offer = { Key: string, Def: any }

local function sorted(source: any): { Offer }
	local out: { Offer } = {}
	for key, def in source do
		table.insert(out, { Key = key, Def = def })
	end
	table.sort(out, function(a: Offer, b: Offer): boolean
		return a.Def.Order < b.Def.Order
	end)
	return out
end

-- Robux button: the price comes from Roblox, unconfigured offers stay disabled.
local function robuxButton(props: any, key: string, assetId: number, infoType: Enum.InfoType): TextButton
	props.Text = if assetId == 0 then SOON else "Kaufen"
	props.Color = Theme.Colors.Success
	props.OnClick = function()
		Toast.Call("Premium_Prompt", key)
	end
	local button = UIKit.Button(props)
	if assetId == 0 then
		UIKit.SetEnabled(button, false)
	else
		task.spawn(function()
			local ok, info: any = pcall(function(): any
				return MarketplaceService:GetProductInfoAsync(assetId, infoType)
			end)
			if ok and info.PriceInRobux and button.Parent and not button:GetAttribute("Disabled") then
				button.Text = `R$ {Format.Number(info.PriceInRobux)}`
			end
		end)
	end
	return button
end

local function cardRow(body: Frame, y: number): Frame
	return UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, 300),
		Parent = body,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 14),
		}),
	})
end

local function offerCard(row: Frame, order: number, icon: string, title: string, line: string, color: Color3): Frame
	local card = UIKit.Panel({ Size = UDim2.fromOffset(212, 290), LayoutOrder = order, Stroke = color, Parent = row })
	local art = UIKit.Panel({
		BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.75),
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(1, -20, 0, 120),
		Radius = 12,
		Parent = card,
	})
	UIKit.Text({
		Text = icon,
		TextSize = 64,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = art,
	})
	UIKit.Text({
		Style = "Heading",
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 140),
		Size = UDim2.new(1, -16, 0, 26),
		Parent = card,
	})
	UIKit.Text({
		Text = line,
		FontFace = Theme.Fonts.Bold,
		TextSize = 19,
		TextColor3 = color:Lerp(Theme.Colors.Text, 0.2),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 172),
		Size = UDim2.new(1, -16, 0, 44),
		Parent = card,
	})
	return card
end

local function heading(body: Frame, title: string, text: string)
	UIKit.Text({
		Style = "Heading",
		Text = title,
		TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 8),
		Parent = body,
	})
	UIKit.Text({
		Text = text,
		TextColor3 = SOFT,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 0, 24),
		Parent = body,
	})
end

local BOTTOM = {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.new(1, -24, 0, 46),
}

local function bottomButton(card: Frame): any
	local props: any = table.clone(BOTTOM)
	props.Parent = card
	return props
end

local builders: { [string]: (body: Frame, maid: Maid.Maid) -> () } = {}

function builders.gems(body)
	heading(body, "Gem-Pakete", "Gems gibt es auch kostenlos: täglich einloggen, spielen und Geschenke öffnen!")
	local row = cardRow(body, 84)
	for order, offer in sorted(Products.Products) do
		local def = offer.Def :: Products.Product
		local card = offerCard(
			row,
			order,
			def.Icon,
			def.Name,
			table.concat(Economy.Describe(def.Reward), "\n"),
			Theme.Colors.Gems
		)
		if def.Badge then
			local badge = UIKit.Text({
				Text = def.Badge,
				FontFace = Theme.Fonts.Title,
				TextSize = 14,
				TextColor3 = Theme.Colors.TextOnColor,
				TextXAlignment = Enum.TextXAlignment.Center,
				BackgroundTransparency = 0,
				BackgroundColor3 = Theme.Colors.Primary,
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.fromOffset(66, 24),
				ZIndex = 3,
				Parent = card,
			})
			UIKit.Corner(Theme.Corner.Pill).Parent = badge
		end
		robuxButton(bottomButton(card), offer.Key, def.ProductId, Enum.InfoType.Product)
	end
end

function builders.exchange(body, maid)
	heading(body, "Gems gegen Cash tauschen", "Achtung: Zurücktauschen geht nicht.")
	local row = cardRow(body, 84)
	local buttons: { [number]: TextButton } = {}
	for order, package in Economy.Exchange do
		local card = offerCard(
			row,
			order,
			"💵",
			`{Format.Number(package.Cash)} Cash`,
			`für 💎 {package.Gems} Gems`,
			Theme.Colors.Cash
		)
		local props = bottomButton(card)
		props.Text = "Tauschen"
		props.OnClick = function()
			local question = `Möchtest du {package.Gems} Gems gegen {Format.Number(package.Cash)} Cash tauschen?`
			if UIKit.Confirm("Wirklich tauschen?", question, "Tauschen") then
				local ok, result = Toast.Call("Gems_Exchange", package.Id)
				if ok then
					Toast.Show(`+{Format.Number(result.Cash)} Cash`, "reward")
				end
			end
		end
		buttons[order] = UIKit.Button(props)
	end
	local function refresh()
		for order, button in buttons do
			local enough = ClientData.Get().Gems >= Economy.Exchange[order].Gems
			button.Text = if enough then "Tauschen" else "Zu wenig Gems"
			UIKit.SetEnabled(button, enough, Theme.Colors.Success)
		end
	end
	refresh()
	maid:Add(ClientData.OnChanged("Gems", refresh))
end

function builders.passes(body, maid)
	heading(body, "Extras für immer", "Einmal kaufen, dauerhaft behalten.")
	local list = UIKit.Scroll({
		Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 1, -80),
		Parent = body,
	})
	UIKit.List({ Padding = UDim.new(0, 12) }).Parent = list
	for order, offer in sorted(Products.Passes) do
		local def = offer.Def :: Products.Pass
		local row = UIKit.Panel({ Size = UDim2.new(1, 0, 0, 104), LayoutOrder = order, Parent = list })
		UIKit.Text({
			Text = def.Icon,
			TextSize = 50,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(0, 110, 1, 0),
			Parent = row,
		})
		UIKit.Text({
			Style = "Heading",
			Text = def.Name,
			Position = UDim2.fromOffset(114, 20),
			Size = UDim2.new(1, -330, 0, 26),
			Parent = row,
		})
		UIKit.Text({
			Text = def.Description,
			Position = UDim2.fromOffset(114, 48),
			Size = UDim2.new(1, -330, 0, 44),
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = row,
		})
		local button = robuxButton({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Size = UDim2.fromOffset(180, 48),
			Parent = row,
		}, offer.Key, def.GamePassId, Enum.InfoType.GamePass)
		local attribute = "Pass_" .. offer.Key
		local player = Players.LocalPlayer
		local function update()
			if player:GetAttribute(attribute) then
				button.Text = "✔ Aktiv"
				UIKit.SetEnabled(button, false)
			end
		end
		update()
		maid:Add(player:GetAttributeChangedSignal(attribute):Connect(update))
	end
end

function builders.codes(body)
	heading(body, "Code einlösen", "Jeder Code funktioniert genau einmal pro Spieler.")
	local panel = UIKit.Panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 96),
		Size = UDim2.fromOffset(520, 190),
		Parent = body,
	}, { UIKit.Padding(24) })
	local input = UIKit.TextInput({
		Name = "CodeInput",
		PlaceholderText = "Code hier eingeben",
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 56),
		Parent = panel,
	})
	local busy = false
	local function redeem()
		if busy then
			return
		end
		if input.Text:gsub("%s", "") == "" then
			Toast.Show("Gib zuerst einen Code ein.", "info")
			return
		end
		busy = true
		local ok, result = Toast.Call("Code_Redeem", input.Text:sub(1, 40))
		busy = false
		if ok then
			input.Text = ""
			EconomyController.ShowRewards("🎟️ Code eingelöst!", result.Rewards)
		end
	end
	input.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			redeem()
		end
	end)
	UIKit.Button({
		Text = "Einlösen",
		Color = Theme.Colors.Success,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(240, 54),
		Parent = panel,
		OnClick = redeem,
	})
end

-- Big picture that turns through today's window.
local function buildWindow(body: Frame, maid: Maid.Maid, day: number): (any) -> ()
	local goods = Showcase.Window(day)
	local panel = UIKit.Panel({ Name = "Window", Size = UDim2.fromOffset(780, 286), Radius = Theme.Corner.Window, Parent = body })
	local page: Frame? = nil
	local price: TextButton? = nil
	local index = 0
	local dots: { Frame } = {}
	local lastTurn = os.clock()
	local function show(wanted: number)
		index = (wanted - 1) % #goods + 1
		lastTurn = os.clock()
		if page then
			page:Destroy()
		end
		local entry = goods[index]
		local color = (Rarities.Info[entry.Rarity] or Rarities.Info.Common).Color
		panel.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.62)
		local new = UIKit.New("Frame", { Name = "Page", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = panel }) :: Frame
		page = new
		local art = UIKit.New("Frame", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(400, 10), Size = UDim2.fromOffset(320, 266), Parent = new,
		})
		Showcase.Picture(art, entry, true, 150)
		UIKit.Text({
			Text = "Heute im Schaufenster", FontFace = Theme.Fonts.Bold, TextColor3 = color:Lerp(Theme.Colors.Text, 0.5), Position = UDim2.fromOffset(64, 26),
			Size = UDim2.fromOffset(330, 24), Parent = new,
		})
		UIKit.Text({
			Name = "Name", Text = entry.Name, FontFace = Theme.Fonts.Title, TextSize = 34, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(64, 52), Size = UDim2.fromOffset(340, 42), Parent = new,
		})
		UIKit.Text({
			Text = entry.Description, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(64, 100), Size = UDim2.fromOffset(330, 70), Parent = new,
		})
		local button = UIKit.Button({
			Name = "Price", Text = "", TextSize = 22, Position = UDim2.fromOffset(64, 184), Size = UDim2.fromOffset(230, 56), Parent = new,
			OnClick = function()
				Showcase.Buy(entry)
			end,
		})
		price = button
		Showcase.PaintPrice(button, ClientData.Get(), entry)
		for i, dot in dots do
			dot.BackgroundTransparency = if i == index then 0 else 0.6
		end
	end
	for i = 1, #goods do
		dots[i] = UIKit.New("Frame", {
			Name = "Dot" .. i, BackgroundColor3 = Theme.Colors.Text, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, (i - (#goods + 1) / 2) * 20, 1, -16), Size = UDim2.fromOffset(11, 11), ZIndex = 3, Parent = panel,
		}, { UIKit.Corner(Theme.Corner.Pill) })
	end
	for _, arrow in { { Name = "Back", Text = "‹", X = 0, Step = -1 }, { Name = "Next", Text = "›", X = 1, Step = 1 } } do
		UIKit.Button({
			Name = arrow.Name, Text = arrow.Text, TextSize = 30, Color = Theme.Colors.Surface, TextColor3 = Theme.Colors.Text, AnchorPoint = Vector2.new(arrow.X, 0.5),
			Position = UDim2.new(arrow.X, if arrow.X == 0 then 10 else -10, 0.5, 0), Size = UDim2.fromOffset(42, 64), ZIndex = 4, Parent = panel,
			OnClick = function()
				show(index + arrow.Step)
			end,
		})
	end
	show(1)
	maid:Add(task.spawn(function()
		while true do
			task.wait(1)
			if os.clock() - lastTurn >= TURN then
				show(index + 1)
			end
		end
	end))
	return function(data)
		if price then
			Showcase.PaintPrice(price, data, goods[index])
		end
	end
end

local function sideCard(body: Frame, y: number, icon: string, title: string, text: string, button: string, color: Color3, onClick: () -> ())
	local card = UIKit.Panel({ Position = UDim2.fromOffset(796, y), Size = UDim2.fromOffset(324, 137), Radius = Theme.Corner.Window, Parent = body })
	UIKit.Text({ Text = icon, TextSize = 46, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(8, 12), Size = UDim2.fromOffset(70, 66), Parent = card })
	UIKit.Text({ Style = "Heading", TextSize = 19, Text = title, Position = UDim2.fromOffset(82, 12), Size = UDim2.new(1, -92, 0, 26), Parent = card })
	UIKit.Text({
		Text = text, TextSize = 15, TextColor3 = Theme.Colors.TextSoft, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(82, 40),
		Size = UDim2.new(1, -92, 0, 40), Parent = card,
	})
	UIKit.Button({
		Text = button, Color = color, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -10), Size = UDim2.new(1, -28, 0, 40), Parent = card, OnClick = onClick,
	})
end

local function watchPrices(maid: Maid.Maid, updates: { (any) -> () })
	local function refresh()
		for _, update in updates do
			update(ClientData.Get())
		end
	end
	refresh()
	Live.Watch(maid, { "Cash", "Gems", "Houses", "Vehicles" }, refresh)
end

local selectTab: (string) -> () = function() end

function builders.start(body, maid)
	local day = Economy.DayOf(EconomyController.Now())
	local updates = { buildWindow(body, maid, day) }
	sideCard(body, 0, "🎁", "Tägliches Geschenk", "Jeden Tag kostenlos, ohne etwas zu kaufen.", "Abholen", Theme.Colors.Success, function()
		MenuController.Open("Daily")
	end)
	sideCard(body, 149, "🎟️", "Code einlösen", "Du hast einen Code? Hier gibt es das Geschenk.", "Zu den Codes", Theme.Colors.Secondary, function()
		selectTab("codes")
	end)
	UIKit.Text({
		Style = "Heading", Text = "Für dich ausgesucht", TextColor3 = Theme.Colors.TextOnColor, Position = UDim2.fromOffset(4, 298), Size = UDim2.fromOffset(400, 26), Parent = body,
	})
	UIKit.Text({
		Text = "Morgen gibt es neue Vorschläge.", TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -404, 0, 299), Size = UDim2.fromOffset(400, 24), Parent = body,
	})
	for i, entry in Showcase.Picks(ClientData.Get(), day, Players.LocalPlayer.UserId, 6) do
		local _, update = Showcase.Card(entry, false, { Position = UDim2.fromOffset((i - 1) * 188, 330), Size = UDim2.fromOffset(180, 206), Parent = body })
		table.insert(updates, update)
	end
	watchPrices(maid, updates)
end

local function goodsPage(categories: { string }, more: { Text: string, Menu: string }?): (Frame, Maid.Maid) -> ()
	return function(body, maid)
		local link = more
		local list = UIKit.Scroll({ Name = "Goods", Size = UDim2.new(1, 0, 1, if link then -54 else 0), Parent = body })
		UIKit.Grid(UDim2.fromOffset(174, 206), 10).Parent = list
		local updates = {}
		local order = 0
		for _, category in categories do
			for _, entry in Showcase.Goods(category) do
				order += 1
				local _, update = Showcase.Card(entry, false, { LayoutOrder = order, Parent = list })
				table.insert(updates, update)
			end
		end
		if link then
			UIKit.Button({
				Name = "More", Text = link.Text, Color = Theme.Colors.Secondary, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.fromOffset(360, 46), Parent = body, OnClick = function()
					MenuController.Open(link.Menu)
				end,
			})
		end
		watchPrices(maid, updates)
	end
end
builders.animals = goodsPage({ "Egg", "Pet" }, { Text = "🥚 Ei-Shop mit allen Chancen", Menu = "EggShop" })
builders.vehicles = goodsPage({ "Vehicle" }, { Text = "🚗 Zum Fahrzeughändler", Menu = "VehicleShop" })
builders.homes = goodsPage({ "House" }, { Text = "🛋️ Zum Möbelhaus", Menu = "FurnitureShop" })

local TABS = {
	{ Id = "start", Text = "🏠 Start" },
	{ Id = "animals", Text = "🐾 Eier & Tiere" },
	{ Id = "vehicles", Text = "🚗 Fahrzeuge" },
	{ Id = "homes", Text = "🏡 Häuser" },
	{ Id = "gems", Text = "💎 Gems" },
	{ Id = "exchange", Text = "💵 Tauschen" },
	{ Id = "passes", Text = "✨ Extras" },
	{ Id = "codes", Text = "🎟️ Codes" },
}

-- args.Tab: id of the tab to start with
local function open(content: Frame, maid: any, args: any?)
	EconomyController.HeaderBalance(content, maid)
	local body = UIKit.New("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 1, -52),
		Parent = content,
	}) :: Frame
	local tabMaid = maid:Add(Maid.new())
	local wanted = if type(args) == "table" then args.Tab else nil
	local first = true -- UIKit.Tabs always starts with the first tab; do not build it for nothing
	local _, select = UIKit.Tabs({ Name = "Tabs", Parent = content }, TABS, function(id)
		if first and type(wanted) == "string" and builders[wanted] then
			return
		end
		tabMaid:Clean()
		body:ClearAllChildren()
		builders[id](body, tabMaid)
	end)
	first = false
	selectTab = select
	if type(wanted) == "string" and builders[wanted] then
		select(wanted)
	end
end

local Menu = {}

function Menu.Init()
	MenuController.Register({
		Name = "Premium",
		Title = "Shop",
		Icon = "🛍️",
		Size = Vector2.new(1160, 650),
		Backdrop = Theme.Colors.Shade:Lerp(Theme.Colors.Gems, 0.12),
		Open = open,
	})
end

return Menu
