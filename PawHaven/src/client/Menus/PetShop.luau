--!strict
-- Pet shop: pets for direct sale (Pets with a Price) with a large preview and their traits.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local ModelPreview = require(ReplicatedStorage.Shared.Builders.ModelPreview)
local Needs = require(ReplicatedStorage.Shared.Config.Needs)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)

local BABY, ADULT = 1, 6

local function speedText(speed: number): string
	return if speed >= 1.1 then "Flink" elseif speed <= 0.92 then "Gemütlich" else "Normal"
end

local function learnText(rate: number): string
	return if rate > 1.05 then "Lernt schnell" elseif rate < 0.95 then "Braucht Geduld" else "Lernt normal"
end

local function traits(entry: Catalog.Entry): { { Icon: string, Title: string, Value: string } }
	local def = entry.Def
	local food, need = Catalog.Get(def.FavoriteFood), Needs[def.FavoriteNeed]
	return {
		{ Icon = if food then food.Icon else "🍎", Title = "Lieblingsessen (2x Erfahrung)", Value = if food then food.Name else "-" },
		{ Icon = if need then need.Icon else "🎾", Title = "Mag besonders (+50 % Belohnung)", Value = if need then need.Name else "-" },
		{ Icon = "⭐", Title = "Entwicklung", Value = learnText(def.XpRate) },
		{ Icon = "🐾", Title = "Tempo", Value = speedText(def.Speed) },
	}
end

local function open(content: Frame, maid: any)
	EconomyController.HeaderBalance(content, maid)

	local pets: { Catalog.Entry } = {}
	for _, entry in Catalog.List("Pet") do
		if entry.Price then
			table.insert(pets, entry)
		end
	end

	local side = UIKit.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 336, 1, 0), Parent = content })
	local scroll = UIKit.Scroll({ Size = UDim2.new(1, 0, 1, -64), Parent = side })
	UIKit.Grid(UDim2.fromOffset(148, 190)).Parent = scroll
	UIKit.Button({
		Text = "🥚 Lieber ein Ei ausbrüten?",
		Color = Theme.Colors.Secondary,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, -8, 0, 50),
		Parent = side,
		OnClick = function()
			MenuController.Open("EggShop")
		end,
	})

	local main = UIKit.Panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1, -350, 1, 0),
		Parent = content,
	}, { UIKit.Padding(16) })
	if #pets == 0 then
		UIKit.Text({
			Text = "Heute sind leider keine Tiere da. Schau im Eierladen vorbei!",
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = main,
		})
		return
	end

	local stage = UIKit.Panel({ Size = UDim2.new(1, 0, 0, 226), Radius = 14, ClipsDescendants = true, Parent = main })
	local name = UIKit.Text({ Style = "Title", Text = "", Position = UDim2.fromOffset(0, 234), Parent = main })
	local subtitle = UIKit.Text({
		Style = "Small",
		FontFace = Theme.Fonts.Bold,
		Text = "",
		Position = UDim2.fromOffset(0, 268),
		Parent = main,
	})
	local description = UIKit.Text({ Text = "", Position = UDim2.fromOffset(0, 292), Parent = main })
	local traitGrid = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 324),
		Size = UDim2.new(1, 0, 0, 118),
		Parent = main,
	})
	UIKit.Grid(UDim2.new(0.5, -5, 0, 54)).Parent = traitGrid

	local selected: Catalog.Entry = pets[1]
	local age = ADULT
	local view: ViewportFrame? = nil

	local ageButton: TextButton
	local function render()
		if view then
			view:Destroy()
		end
		view = UIKit.ModelView({ Parent = stage }, ModelPreview.For(selected.Id, { Age = age }), true)
		ageButton.Text = if age == ADULT then "Als Baby ansehen" else "Ausgewachsen ansehen"
	end
	ageButton = UIKit.Button({
		Text = "",
		TextSize = 15,
		Color = Theme.Colors.Secondary,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(190, 40),
		ZIndex = 3,
		Parent = stage,
		OnClick = function()
			age = if age == ADULT then BABY else ADULT
			render()
		end,
	})
	local buy = UIKit.Button({
		Name = "Buy",
		Text = "",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 52),
		Parent = main,
		OnClick = function()
			local entry = selected
			local price = EconomyController.PriceText(entry.Price or 0, entry.Currency)
			if UIKit.Confirm("Neues Haustier?", `Möchtest du {entry.Name} für {price} zu dir nehmen?`, "Ja, gern!") then
				EconomyController.Buy(entry.Id, 1)
			end
		end,
	})

	local function refresh()
		local data = ClientData.Get() :: any
		local price = selected.Price or 0
		local balance = data[selected.Currency]
		local affordable = balance >= price
		buy.Text = if affordable
			then `Aufnehmen für {EconomyController.PriceText(price, selected.Currency)}`
			else `Dir fehlen {EconomyController.PriceText(price - balance, selected.Currency)}`
		UIKit.SetEnabled(buy, affordable, Theme.Colors.Success)
		subtitle.Text = Rarities.Info[selected.Rarity].Name
			.. (if data.Journal[selected.Id] then "  ·  ✔ schon im Sammelbuch" else "  ·  ✨ fehlt im Sammelbuch")
	end

	local cards: { [string]: TextButton } = {}
	local function select(entry: Catalog.Entry)
		selected = entry
		for id, card in cards do
			card.BackgroundColor3 = if id == entry.Id then Theme.Colors.SurfaceAlt else Theme.Colors.Surface
		end
		local rarity = Rarities.Info[entry.Rarity]
		stage.BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.72)
		name.Text = entry.Name
		subtitle.TextColor3 = rarity.Color:Lerp(Theme.Colors.Text, 0.25)
		description.Text = entry.Description
		for _, child in traitGrid:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for i, trait in traits(entry) do
			local chip = UIKit.Panel({
				BackgroundColor3 = Theme.Colors.Background,
				LayoutOrder = i,
				Parent = traitGrid,
			})
			UIKit.Text({
				Text = trait.Icon,
				TextSize = 26,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(0, 48, 1, 0),
				Parent = chip,
			})
			UIKit.Text({
				Style = "Small",
				TextSize = 13,
				Text = trait.Title,
				Position = UDim2.fromOffset(50, 7),
				Size = UDim2.new(1, -54, 0, 18),
				Parent = chip,
			})
			UIKit.Text({
				Text = trait.Value,
				FontFace = Theme.Fonts.Bold,
				Position = UDim2.fromOffset(50, 26),
				Size = UDim2.new(1, -54, 0, 20),
				Parent = chip,
			})
		end
		render()
		refresh()
	end
	for order, entry in pets do
		cards[entry.Id] = UIKit.ItemCard({
			Id = entry.Id,
			Age = ADULT,
			Price = entry.Price,
			Currency = entry.Currency,
			Props = { LayoutOrder = order, Parent = scroll },
			OnClick = function()
				select(entry)
			end,
		})
	end
	select(selected)

	for _, key in { "Cash", "Gems", "Journal" } do
		maid:Add(ClientData.OnChanged(key, refresh))
	end
end

local Menu = {}

function Menu.Init()
	MenuController.Register({
		Name = "PetShop",
		Title = "Tierhandlung",
		Icon = "🐾",
		Size = Vector2.new(1000, 630),
		Open = open,
	})
end

return Menu
