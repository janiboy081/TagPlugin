--!strict
-- Supermarket: food, drinks, toys, medicine and gifts with quantity selection.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)

local TABS: { any } = {
	{ Id = "food", Text = "🍎 Essen", Category = "Food", Restores = "hungry" },
	{ Id = "drink", Text = "🧃 Trinken", Category = "Food", Restores = "thirsty" },
	{ Id = "toy", Text = "⚽ Spielzeug", Category = "Toy" },
	{ Id = "medicine", Text = "🩹 Erste Hilfe", Category = "Food", Restores = "sick" },
	{ Id = "gift", Text = "🎁 Geschenke", Category = "Gift" },
}
local EFFECT: { [string]: string } = {
	hungry = "Stillt den Hunger",
	thirsty = "Löscht den Durst",
	play = "Vertreibt die Langeweile",
	sick = "Heilt Krankheiten",
}
local MAX_FANS = 4

local function itemsOf(tab: any): { Catalog.Entry }
	local out = {}
	for _, entry in Catalog.List(tab.Category) do
		if entry.Price and (not tab.Restores or entry.Def.Restores == tab.Restores) then
			table.insert(out, entry)
		end
	end
	return out
end

-- Text block below the description.
local function describe(entry: Catalog.Entry): string
	local loot = Economy.Gifts[entry.Id]
	if loot then
		local total = 0
		for _, item in loot do
			total += item.Weight
		end
		local lines = { "Mögliche Inhalte:" }
		for _, item in loot do
			local percent = math.floor(item.Weight / total * 100 + 0.5)
			table.insert(lines, `{percent} %  {table.concat(Economy.Describe(item.Reward), ", ")}`)
		end
		return table.concat(lines, "\n")
	end
	local lines = {}
	if EFFECT[entry.Def.Restores] then
		table.insert(lines, `✔ {EFFECT[entry.Def.Restores]}`)
	end
	table.insert(lines, `⭐ +{entry.Def.PetXp} Erfahrung für dein Tier`)
	local fans = {}
	for _, pet in Pets do
		if pet.FavoriteFood == entry.Id then
			table.insert(fans, pet.Name)
		end
	end
	table.sort(fans)
	if #fans > MAX_FANS then
		fans[MAX_FANS + 1] = "..."
	end
	if #fans > 0 then
		table.insert(lines, `❤ Lieblingsessen von {table.concat(fans, ", ", 1, math.min(#fans, MAX_FANS + 1))}`)
	end
	return table.concat(lines, "\n")
end

local function open(content: Frame, maid: any, args: any?)
	EconomyController.HeaderBalance(content, maid)

	local selected: Catalog.Entry? = nil
	local count = 1

	-- Details on the right
	local details = UIKit.Panel({
		Name = "Details",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 330, 1, 0),
		Parent = content,
	}, { UIKit.Padding(16) })
	local art = UIKit.Panel({ Size = UDim2.new(1, 0, 0, 100), Radius = 12, Parent = details })
	local icon = UIKit.Text({
		Text = "",
		TextSize = 62,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = art,
	})
	local name = UIKit.Text({ Style = "Heading", Text = "", Position = UDim2.fromOffset(0, 108), Parent = details })
	local owned = UIKit.Text({
		Name = "Owned",
		Style = "Small",
		Text = "",
		Position = UDim2.fromOffset(0, 136),
		Parent = details,
	})
	local info = UIKit.Scroll({
		Position = UDim2.fromOffset(-6, 156),
		Size = UDim2.new(1, 12, 1, -330),
		Parent = details,
	})
	local infoText = UIKit.Text({
		Text = "",
		TextSize = 15,
		TextYAlignment = Enum.TextYAlignment.Top,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = info,
	})
	local refresh: () -> ()

	local quantity = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -114),
		Size = UDim2.new(1, 0, 0, 44),
		Parent = details,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	})
	local function stepButton(text: string, step: number, order: number)
		UIKit.Button({
			Text = text,
			Color = Theme.Colors.SurfaceAlt,
			TextColor3 = Theme.Colors.Text,
			Size = UDim2.fromOffset(52, 44),
			LayoutOrder = order,
			Parent = quantity,
			OnClick = function()
				count = math.clamp(if count == 1 and step == 10 then 10 else count + step, 1, Economy.MAX_BUY)
				refresh()
			end,
		})
	end
	stepButton("-10", -10, 1)
	stepButton("-1", -1, 2)
	local countLabel = UIKit.Text({
		Name = "Count",
		Style = "Heading",
		Text = "1",
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(56, 44),
		LayoutOrder = 3,
		Parent = quantity,
	})
	stepButton("+1", 1, 4)
	stepButton("+10", 10, 5)

	local buy = UIKit.Button({
		Name = "Buy",
		Text = "",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -54),
		Size = UDim2.new(1, 0, 0, 50),
		Parent = details,
		OnClick = function()
			if selected and EconomyController.Buy(selected.Id, count) then
				count = 1
				refresh()
			end
		end,
	})
	local openGift = UIKit.Button({
		Name = "OpenGift",
		Text = "Geschenk öffnen",
		Color = Theme.Colors.Warning,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 46),
		Visible = false,
		Parent = details,
		OnClick = function()
			if selected then
				EconomyController.OpenGift(selected.Id)
			end
		end,
	})
	local tip = UIKit.Text({
		Style = "Small",
		Text = "Gib deinem Tier Sachen aus dem Inventar.",
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -10),
		Parent = details,
	})

	function refresh()
		local entry = selected
		if not entry then
			return
		end
		local data = ClientData.Get() :: any
		local have = data.Inventory[entry.Id] or 0
		local total = (entry.Price or 0) * count
		local affordable = data[entry.Currency] >= total
		countLabel.Text = tostring(count)
		owned.Text = if have > 0 then `Im Rucksack: {have}` else "Noch keins im Rucksack"
		buy.Text = if affordable
			then `Kaufen für {EconomyController.PriceText(total, entry.Currency)}`
			else `Dir fehlen {EconomyController.PriceText(total - data[entry.Currency], entry.Currency)}`
		UIKit.SetEnabled(buy, affordable, Theme.Colors.Success)
		openGift.Visible = entry.Category == "Gift" and have > 0
		tip.Visible = entry.Category ~= "Gift"
	end

	-- Item grid on the left
	local left = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -346, 1, 0),
		Parent = content,
	})
	local scroll = UIKit.Scroll({
		Name = "Items",
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.new(1, 0, 1, -48),
		Parent = left,
	})
	UIKit.Grid(UDim2.fromOffset(138, 156)).Parent = scroll
	local cards: { [string]: TextButton } = {}

	local function selectItem(entry: Catalog.Entry)
		selected = entry
		count = 1
		for id, card in cards do
			card.BackgroundColor3 = if id == entry.Id then Theme.Colors.SurfaceAlt else Theme.Colors.Surface
		end
		local rarity = Rarities.Info[entry.Rarity]
		art.BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.72)
		icon.Text = entry.Icon
		name.Text = entry.Name
		infoText.Text = entry.Description .. "\n\n" .. describe(entry)
		info.CanvasPosition = Vector2.zero
		refresh()
	end

	local wanted = if type(args) == "table" then args.Id else nil
	local _, selectTab = UIKit.Tabs({ Parent = left }, TABS, function(tabId)
		for _, card in cards do
			card:Destroy()
		end
		table.clear(cards)
		for _, tab in TABS do
			if tab.Id == tabId then
				local entries = itemsOf(tab)
				for order, entry in entries do
					cards[entry.Id] = UIKit.ItemCard({
						Id = entry.Id,
						Price = entry.Price,
						Currency = entry.Currency,
						Props = { LayoutOrder = order, Parent = scroll },
						OnClick = function()
							selectItem(entry)
						end,
					})
				end
				scroll.CanvasPosition = Vector2.zero
				selectItem(entries[1])
			end
		end
	end)
	-- args.Id: open with this item preselected
	for _, tab in TABS do
		for _, entry in itemsOf(tab) do
			if entry.Id == wanted then
				selectTab(tab.Id)
				selectItem(entry)
			end
		end
	end

	for _, key in { "Cash", "Gems", "Inventory" } do
		maid:Add(ClientData.OnChanged(key, refresh))
	end
end

local Menu = {}

function Menu.Init()
	MenuController.Register({
		Name = "Shop",
		Title = "Supermarkt",
		Icon = "🛒",
		Size = Vector2.new(1000, 630),
		Open = open,
	})
end

return Menu
