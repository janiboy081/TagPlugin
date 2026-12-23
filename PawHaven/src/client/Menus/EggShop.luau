--!strict
-- Egg shop: every egg with preview, price, tasks and the exact drop chances from the config.
-- args: { Egg: eggId }?
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local Eggs = require(Shared.Config.Eggs)
local Format = require(Shared.Util.Format)
local Live = require(Client.UI.Pet.Live)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local PetCard = require(Client.UI.Pet.PetCard)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetRules = require(Shared.PetRules)
local Rarities = require(Shared.Config.Rarities)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

local WIDTH, HEIGHT = 1060, 576
local SIDE = 446
local COLUMNS = 4 -- two rows, so up to eight eggs are visible without scrolling
local CARD = Vector2.new(144, 283)
local BUNDLE = 5
local WHITE = Color3.new(1, 1, 1)

local function priceText(egg: Eggs.Egg, count: number): string
	return (if egg.Currency == "Gems" then "💎 " else "💵 ") .. Format.Number((egg.Price or 0) * count)
end

local function balance(egg: Eggs.Egg): number
	local data = ClientData.Get()
	return if egg.Currency == "Gems" then data.Gems else data.Cash
end

local function sortedEggs(): { string }
	local ids: { string } = {}
	for id in Eggs do
		table.insert(ids, id)
	end
	table.sort(ids, function(a: string, b: string): boolean
		return Eggs[a].Order < Eggs[b].Order
	end)
	return ids
end

local function buildCard(eggId: string, props: { [string]: any }): (TextButton, UIStroke, TextLabel)
	local egg = Eggs[eggId]
	local rarity = Rarities.Info[egg.Rarity]
	local all: { [string]: any } = { Name = "Egg_" .. eggId, Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Colors.Surface }
	for k, v in props do
		all[k] = v
	end
	local stroke = UIKit.Stroke(rarity.Color, 3)
	local card = UIKit.New("TextButton", all, { UIKit.Corner(Theme.Corner.Card), stroke })
	local art = UIKit.Panel({
		BackgroundColor3 = egg.Look.Base:Lerp(WHITE, 0.55),
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(1, -20, 0, 150),
		Radius = 12,
		Parent = card,
	})
	UIKit.New("UIGradient", { Rotation = 60, Color = ColorSequence.new(WHITE, egg.Look.Accent:Lerp(WHITE, 0.4)), Parent = art })
	UIKit.ModelView({ Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -12), Parent = art }, ModelPreview.For(eggId))
	UIKit.Text({
		Text = egg.Name,
		FontFace = Theme.Fonts.Title,
		TextSize = 16,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(6, 166),
		Size = UDim2.new(1, -12, 0, 24),
		Parent = card,
	})
	UIKit.Text({
		Style = "Small",
		Text = `🔥 {egg.HatchTasks} Aufgaben`,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(6, 191),
		Size = UDim2.new(1, -12, 0, 20),
		Parent = card,
	})
	PetCard.Pill({
		Name = "Price",
		Text = if egg.Price then priceText(egg, 1) else "🎁 Startgeschenk",
		TextSize = 14,
		Color = if not egg.Price then Theme.Colors.TextSoft elseif egg.Currency == "Gems" then Theme.Colors.Gems else Theme.Colors.Cash,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 217),
		Size = UDim2.fromOffset(130, 30),
		Parent = card,
	})
	local owned = UIKit.Text({
		Name = "Owned",
		Style = "Small",
		FontFace = Theme.Fonts.Bold,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(6, 253),
		Size = UDim2.new(1, -12, 0, 20),
		Parent = card,
	})
	UIKit.Interactive(card)
	return card, stroke, owned
end

local function buildChances(side: Instance, eggId: string)
	local list, byRarity = PetInfo.EggChances(eggId)
	local inner = SIDE - 28

	-- one bar, split by rarity
	local bar = UIKit.New("Frame", { Name = "RarityBar", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 212), Size = UDim2.fromOffset(inner, 16), Parent = side })
	local present: { string } = {}
	for _, id in Rarities.Order do
		if byRarity[id] then
			table.insert(present, id)
		end
	end
	local x = 0
	local usable = inner - (#present - 1) * 3
	local column = inner / 5
	for i, id in present do
		local info = Rarities.Info[id]
		local width = usable * byRarity[id]
		UIKit.Panel({ BackgroundColor3 = info.Color, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(width, 16), Radius = 5, Parent = bar })
		x += width + 3
		local cellX = 14 + (inner - column * #present) / 2 + (i - 1) * column
		UIKit.Text({
			Text = PetInfo.Percent(byRarity[id]),
			FontFace = Theme.Fonts.Title,
			TextSize = 16,
			TextWrapped = false,
			TextColor3 = info.Color:Lerp(Theme.Colors.Text, 0.25),
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(cellX, 230),
			Size = UDim2.fromOffset(column, 20),
			Parent = side,
		})
		UIKit.Text({
			Style = "Small",
			Text = info.Name,
			TextSize = 12,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(cellX, 251),
			Size = UDim2.fromOffset(column, 16),
			Parent = side,
		})
	end

	local journal = ClientData.Get().Journal
	local scroll = UIKit.Scroll({ Name = "Chances", Position = UDim2.fromOffset(8, 306), Size = UDim2.fromOffset(SIDE - 12, 200), Parent = side })
	UIKit.Grid(UDim2.fromOffset(203, 32), 5).Parent = scroll
	for i, drop in list do
		local info = Rarities.Info[drop.Rarity]
		local row = UIKit.Panel({ Name = "Chance_" .. drop.Id, BackgroundColor3 = info.Color:Lerp(WHITE, 0.82), Radius = 10, LayoutOrder = i, Parent = scroll })
		UIKit.Panel({ BackgroundColor3 = info.Color, Position = UDim2.fromOffset(8, 10), Size = UDim2.fromOffset(12, 12), Radius = 6, Parent = row })
		UIKit.Text({
			Text = drop.Name .. (if journal[drop.Id] then " ✓" else ""),
			FontFace = Theme.Fonts.Bold,
			TextSize = 14,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(26, 6),
			Size = UDim2.fromOffset(115, 20),
			Parent = row,
		})
		UIKit.Text({
			Text = PetInfo.Percent(drop.Chance),
			TextSize = 14,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromOffset(143, 6),
			Size = UDim2.fromOffset(52, 20),
			Parent = row,
		})
	end
end

local function buildSide(side: Frame, eggId: string, count: { Text: string }, onBuy: (number) -> ())
	side:ClearAllChildren()
	UIKit.Corner(Theme.Corner.Card).Parent = side
	local egg = Eggs[eggId]
	local rarity = Rarities.Info[egg.Rarity]
	local art = UIKit.Panel({ BackgroundColor3 = egg.Look.Base:Lerp(WHITE, 0.55), Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(150, 150), Parent = side })
	UIKit.ModelView({ Parent = art }, ModelPreview.For(eggId), true)
	UIKit.Text({ Style = "Title", Text = egg.Name, TextSize = 24, TextWrapped = false, Position = UDim2.fromOffset(178, 14), Size = UDim2.fromOffset(SIDE - 192, 32), Parent = side })
	PetCard.Pill({ Text = rarity.Name, Color = rarity.Color, Position = UDim2.fromOffset(178, 50), Size = UDim2.fromOffset(124, 24), Parent = side })
	UIKit.Text({
		Text = egg.Description,
		TextSize = 16,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(178, 82),
		Size = UDim2.fromOffset(SIDE - 192, 60),
		Parent = side,
	})
	UIKit.Text({ Style = "Small", FontFace = Theme.Fonts.Bold, Text = count.Text, Position = UDim2.fromOffset(178, 144), Size = UDim2.fromOffset(SIDE - 192, 20), Parent = side })
	UIKit.Text({ Text = "Was kann schlüpfen?", FontFace = Theme.Fonts.Title, TextSize = 17, Position = UDim2.fromOffset(14, 180), Size = UDim2.fromOffset(SIDE - 28, 24), Parent = side })
	local pity = PetInfo.PityLeft(ClientData.Get(), eggId)
	UIKit.Text({
		Name = "Pity",
		Style = "Small",
		TextSize = 13,
		Text = if not pity
			then "Alle Tiere haben die gleiche Chance."
			else `🍀 Garantie: Unter {PetRules.Pity[eggId]} Eiern dieser Sorte ist ein legendäres!\n`
				.. (if pity == 1 then "Dein nächstes Ei ist garantiert legendär!" else `Für dich spätestens in {pity} Eiern.`),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(14, 270),
		Size = UDim2.fromOffset(SIDE - 28, 34),
		Parent = side,
	})
	buildChances(side, eggId)

	if not egg.Price then
		UIKit.Text({
			Name = "NotForSale",
			Text = "🎁 Dieses Ei gibt es nur einmal: als Geschenk zum Start.",
			FontFace = Theme.Fonts.Bold,
			TextSize = 16,
			TextColor3 = Theme.Colors.TextSoft,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(14, HEIGHT - 62),
			Size = UDim2.fromOffset(SIDE - 28, 48),
			Parent = side,
		})
		return
	end
	local half = (SIDE - 38) / 2
	for i, amount in { 1, BUNDLE } do
		local affordable = balance(egg) >= (egg.Price :: number) * amount
		UIKit.Button({
			Name = "Buy" .. amount,
			Text = `{amount} kaufen · {priceText(egg, amount)}`,
			TextSize = 16,
			Color = if not affordable then Theme.Colors.Disabled elseif egg.Currency == "Gems" then Theme.Colors.Gems else Theme.Colors.Success,
			Position = UDim2.fromOffset(14 + (i - 1) * (half + 10), HEIGHT - 62),
			Size = UDim2.fromOffset(half, 48),
			Parent = side,
			OnClick = function()
				onBuy(amount)
			end,
		})
	end
end

local Menu = {}

local function open(content: Frame, maid: any, args: any?)
	local ids = sortedEggs()
	local selected = ids[2] or ids[1]
	if type(args) == "table" and Eggs[args.Egg] then
		selected = args.Egg
	end
	EconomyController.HeaderBalance(content, maid)
	local side = UIKit.Panel({ Name = "Side", Position = UDim2.fromOffset(WIDTH - SIDE, 0), Size = UDim2.fromOffset(SIDE, HEIGHT), Parent = content })
	local cards: { [string]: { Card: TextButton, Owned: TextLabel } } = {}

	local function buy(amount: number)
		local egg = Eggs[selected]
		if balance(egg) < (egg.Price or math.huge) * amount then
			Toast.Show(if egg.Currency == "Gems" then "Dafür fehlen dir noch Edelsteine." else "Dafür reicht dein Geld noch nicht.", "info")
			return
		end
		EconomyController.Buy(selected, amount)
	end

	local function render()
		local data = ClientData.Get()
		for id, entry in cards do
			local count = data.Inventory[id] or 0
			entry.Owned.Text = if count > 0 then `Du hast {count}` else ""
			entry.Card.BackgroundColor3 = if id == selected then Theme.Colors.Secondary:Lerp(WHITE, 0.75) else Theme.Colors.Surface
		end
		local warming = data.Incubator ~= nil and data.Incubator.EggId == selected
		buildSide(side, selected, {
			Text = `🔥 {Eggs[selected].HatchTasks} Aufgaben · Du hast {data.Inventory[selected] or 0}` .. (if warming then " (1 brütet)" else ""),
		}, buy)
	end

	for i, id in ids do
		local card, _, owned = buildCard(id, {
			Position = UDim2.fromOffset(((i - 1) % COLUMNS) * (CARD.X + 8), ((i - 1) // COLUMNS) * (CARD.Y + 10)),
			Size = UDim2.fromOffset(CARD.X, CARD.Y),
			Parent = content,
		})
		cards[id] = { Card = card, Owned = owned }
		card.Activated:Connect(function()
			if selected ~= id then
				selected = id
				render()
			end
		end)
	end
	Live.Watch(maid, { "Cash", "Gems", "Inventory", "Flags", "Incubator" }, render)
	render()
end

function Menu.Init()
	MenuController.Register({
		Name = "EggShop",
		Title = "Ei-Shop",
		Icon = "🥚",
		Size = Vector2.new(WIDTH + 40, HEIGHT + 84),
		Open = open,
	})
end

return Menu
