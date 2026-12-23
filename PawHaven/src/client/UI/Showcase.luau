--!strict
--[[
	Goods in the big shop: which things stand in the window today, and cards to buy them. The choice only depends on
	the day and the player, so nothing is ever "only available for another five minutes".
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local Catalog = require(Shared.Config.Catalog)
local EconomyController = require(Client.Controllers.EconomyController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local PetInfo = require(Client.UI.Pet.PetInfo)
local Rarities = require(Shared.Config.Rarities)
local Theme = require(Client.UI.Theme)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)

local WHITE = Color3.new(1, 1, 1)
local WINDOW = { "Egg", "Vehicle", "House", "Pet" } -- one of each category in the big window

local Showcase = {}

-- Small repeatable random numbers (same day and player = same goods on every device).
local function sequence(seed: number): (number) -> number
	local state = (seed * 7919 + 104729) % 2147483647
	return function(limit)
		state = (state * 48271) % 2147483647
		return state % limit + 1
	end
end

-- Everything of a category that can be bought with Cash or Gems.
function Showcase.Goods(category: string): { Catalog.Entry }
	local out = {}
	for _, entry in Catalog.List(category) do
		if entry.Price and entry.Price > 0 then
			table.insert(out, entry)
		end
	end
	return out
end

-- Houses and vehicles are bought once here, everything else as often as you like.
function Showcase.IsOwned(data: Types.PlayerData, entry: Catalog.Entry): boolean
	if entry.Category == "House" then
		return data.Houses[entry.Id] ~= nil
	elseif entry.Category == "Vehicle" then
		for _, vehicle in data.Vehicles do
			if vehicle.Id == entry.Id then
				return true
			end
		end
	end
	return false
end

function Showcase.Window(day: number): { Catalog.Entry }
	local random = sequence(day)
	local out = {}
	for _, category in WINDOW do
		local goods = Showcase.Goods(category)
		if #goods > 0 then
			table.insert(out, goods[random(#goods)])
		end
	end
	return out
end

-- Different things the player does not own yet, affordable ones first.
function Showcase.Picks(data: Types.PlayerData, day: number, userId: number, count: number): { Catalog.Entry }
	local random = sequence(day * 31 + math.abs(userId) % 100003)
	local pool: { Catalog.Entry } = {}
	local shown: { [string]: boolean } = {}
	for _, entry in Showcase.Window(day) do
		shown[entry.Id] = true
	end
	for _, category in { "Egg", "Pet", "Vehicle", "Toy", "Furniture", "House" } do
		for _, entry in Showcase.Goods(category) do
			if not shown[entry.Id] and not Showcase.IsOwned(data, entry) then
				table.insert(pool, entry)
			end
		end
	end
	local out: { Catalog.Entry } = {}
	local categories: { [string]: number } = {}
	local tries = 0
	while #out < count and #pool > 0 and tries < 200 do
		tries += 1
		local index = random(#pool)
		local entry = pool[index]
		if (categories[entry.Category] or 0) < 2 or tries > 100 then
			categories[entry.Category] = (categories[entry.Category] or 0) + 1
			table.remove(pool, index)
			table.insert(out, entry)
		end
	end
	local order: { [Catalog.Entry]: number } = {}
	for i, entry in out do
		order[entry] = if (data :: any)[entry.Currency] >= (entry.Price or 0) then i else i + count
	end
	table.sort(out, function(a, b)
		return order[a] < order[b]
	end)
	return out
end

-- Asks first; eggs, toys and furniture go straight into the backpack. Yields.
function Showcase.Buy(entry: Catalog.Entry)
	local price = EconomyController.PriceText(entry.Price or 0, entry.Currency)
	local question = `Möchtest du „{entry.Name}“ für {price} kaufen?`
	if entry.Category == "Egg" then -- the content is random: always show the chances before the purchase
		local _, chances = PetInfo.EggChances(entry.Id)
		local parts: { string } = {}
		for i = #Rarities.Order, 1, -1 do
			local chance = chances[Rarities.Order[i]]
			if chance then
				table.insert(parts, `{Rarities.Info[Rarities.Order[i]].Name} {PetInfo.Percent(chance)}`)
			end
		end
		question ..= "\nChancen: " .. table.concat(parts, ", ")
	end
	if UIKit.Confirm("Wirklich kaufen?", question, "Kaufen") then
		EconomyController.Buy(entry.Id, 1)
	end
end

function Showcase.Picture(parent: Instance, entry: Catalog.Entry, spin: boolean, size: number)
	local model = ModelPreview.For(entry.Id, { Age = 4 })
	if model then
		UIKit.ModelView({ Name = "Picture", Parent = parent }, model, spin)
	else
		UIKit.Text({
			Name = "Picture", Text = entry.Icon, TextSize = size, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = parent,
		})
	end
end

-- Paints a price button: "Im Besitz", the price, or the price in grey if there is not enough money.
function Showcase.PaintPrice(button: TextButton, data: Types.PlayerData, entry: Catalog.Entry)
	local owned = Showcase.IsOwned(data, entry)
	local enough = (data :: any)[entry.Currency] >= (entry.Price or 0)
	button.Text = if owned then "✔ Im Besitz" else EconomyController.PriceText(entry.Price or 0, entry.Currency)
	UIKit.SetEnabled(button, enough and not owned, EconomyController.CurrencyColor(entry.Currency))
end

-- White card with a round picture, name, one line of text and the price button. Returns (card, update(data)).
function Showcase.Card(entry: Catalog.Entry, isNew: boolean, props: { [string]: any }): (Frame, (Types.PlayerData) -> ())
	local rarity = Rarities.Info[entry.Rarity] or Rarities.Info.Common
	props.Name = "Good_" .. entry.Id
	local card = UIKit.Panel(props)
	local art = UIKit.Panel({
		BackgroundColor3 = rarity.Color:Lerp(WHITE, 0.7), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(100, 100), Radius = Theme.Corner.Pill, Parent = card,
	})
	Showcase.Picture(art, entry, false, 54)
	UIKit.Text({
		Text = entry.Name, FontFace = Theme.Fonts.Title, TextSize = 17, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(8, 114), Size = UDim2.new(1, -16, 0, 22), Parent = card,
	})
	UIKit.Text({
		Text = rarity.Name, FontFace = Theme.Fonts.Bold, TextSize = 14, TextColor3 = rarity.Color:Lerp(Theme.Colors.Text, 0.25), TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(8, 136), Size = UDim2.new(1, -16, 0, 18), Parent = card,
	})
	local button = UIKit.Button({
		Name = "Price", Text = "", TextSize = 17, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -20, 0, 38),
		Parent = card, OnClick = function()
			Showcase.Buy(entry)
		end,
	})
	if isNew then
		local badge = UIKit.Text({
			Name = "New", Text = "Neu", FontFace = Theme.Fonts.Title, TextSize = 13, TextColor3 = Theme.Colors.TextOnColor, TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = Theme.Colors.Primary,
			Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(44, 22), ZIndex = 3, Parent = card,
		})
		UIKit.Corner(Theme.Corner.Pill).Parent = badge
	end
	return card, function(data)
		Showcase.PaintPrice(button, data, entry)
	end
end

return Showcase
