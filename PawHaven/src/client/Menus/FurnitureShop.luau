--!strict
-- Furniture shop: groups on the left, pieces in the middle, large preview with quantity on the right.
-- args: { Group = "Bad"? }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local FurnitureModelBuilder = require(ReplicatedStorage.Shared.Builders.FurnitureModelBuilder)
local HouseThemes = require(ReplicatedStorage.Shared.Config.HouseThemes)
local Needs = require(ReplicatedStorage.Shared.Config.Needs)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)

local MAX_QUANTITY = 20
local SIDE, DETAIL = 176, 306

local function open(content: Frame, maid: any, args: any?)
	EconomyController.HeaderBalance(content, maid)
	local byGroup: { [string]: { Catalog.Entry } } = {}
	for _, entry in Catalog.List("Furniture") do
		if entry.Price then
			local list = byGroup[entry.Def.Group] or {}
			byGroup[entry.Def.Group] = list
			table.insert(list, entry)
		end
	end

	local side = UIKit.Scroll({ Size = UDim2.new(0, SIDE, 1, 0), ScrollBarThickness = 4, Parent = content })
	UIKit.List({ Padding = UDim.new(0, 5) }).Parent = side
	local scroll = UIKit.Scroll({
		Position = UDim2.fromOffset(SIDE + 8, 0),
		Size = UDim2.new(1, -SIDE - DETAIL - 16, 1, 0),
		Parent = content,
	})
	UIKit.Grid(UDim2.fromOffset(132, 164)).Parent = scroll

	local detail = UIKit.Panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, DETAIL, 1, 0),
		Parent = content,
	}, { UIKit.Padding(14) })
	local stage = UIKit.Panel({ Size = UDim2.new(1, 0, 0, 200), Radius = 14, ClipsDescendants = true, Parent = detail })
	local name = UIKit.Text({ Style = "Heading", Text = "", Position = UDim2.fromOffset(0, 208), Parent = detail })
	local facts = UIKit.Text({ Style = "Small", Text = "", Position = UDim2.fromOffset(0, 236), Size = UDim2.new(1, 0, 0, 36), TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
	local description = UIKit.Text({ Text = "", Position = UDim2.fromOffset(0, 276), Size = UDim2.new(1, 0, 0, 44), TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
	local owned = UIKit.Text({ Style = "Small", Text = "", Position = UDim2.fromOffset(0, 326), Parent = detail })

	local selected: Catalog.Entry
	local quantity = 1
	local view: ViewportFrame? = nil

	local function refresh()
		local data = ClientData.Get() :: any
		local placed = 0
		for _, house in data.Houses do
			for _, piece in house.Placed do
				placed += if piece.Id == selected.Id then 1 else 0
			end
		end
		owned.Text = `Im Lager: {data.Inventory[selected.Id] or 0}   ·   Aufgestellt: {placed}`
	end

	local amount = UIKit.Text({
		Style = "Heading",
		Name = "Amount",
		Text = "1",
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -62),
		Size = UDim2.fromOffset(80, 44),
		Parent = detail,
	})
	local buy: TextButton
	local function refreshBuy()
		local total = (selected.Price or 0) * quantity
		local affordable = (ClientData.Get() :: any)[selected.Currency] >= total
		amount.Text = tostring(quantity)
		buy.Text = `Kaufen  {EconomyController.PriceText(total, selected.Currency)}`
		UIKit.SetEnabled(buy, affordable, Theme.Colors.Success)
	end
	for i, step in { -1, 1 } do
		UIKit.Button({
			Name = if step > 0 then "More" else "Less",
			Text = if step > 0 then "+" else "−",
			TextSize = 24,
			Color = Theme.Colors.Secondary,
			AnchorPoint = Vector2.new(i - 1, 1),
			Position = UDim2.new(i - 1, 0, 1, -62),
			Size = UDim2.fromOffset(72, 44),
			Parent = detail,
			OnClick = function()
				quantity = math.clamp(quantity + step, 1, MAX_QUANTITY)
				refreshBuy()
			end,
		})
	end
	buy = UIKit.Button({
		Name = "Buy",
		Text = "",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 52),
		Parent = detail,
		OnClick = function()
			EconomyController.Buy(selected.Id, quantity)
		end,
	})

	local function select(entry: Catalog.Entry)
		selected = entry
		quantity = 1
		local rarity = Rarities.Info[entry.Rarity]
		stage.BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.72)
		if view then
			view:Destroy()
		end
		view = UIKit.ModelView({ Parent = stage }, FurnitureModelBuilder.Build(entry.Id), true)
		name.Text = entry.Name
		description.Text = entry.Description
		local def = entry.Def
		local need = def.Need and Needs[def.Need]
		local footprint = string.gsub(`{def.Size.X} x {def.Size.Z}`, "%.", ",")
		facts.Text = `{rarity.Name}   ·   {footprint} Felder`
			.. (if need then `\n{need.Icon} Hilft gegen: {need.Name}` elseif def.Surface == "Wall" then "\n🖼️ Wird an die Wand gehängt" else "")
		refresh()
		refreshBuy()
	end

	local buttons: { [string]: TextButton } = {}
	local function selectGroup(groupName: string)
		for id, button in buttons do
			local active = id == groupName
			button.BackgroundColor3 = if active then Theme.Colors.Secondary else Theme.Colors.SurfaceAlt
			button.TextColor3 = if active then Theme.Colors.TextOnColor else Theme.Colors.Text
		end
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		scroll.CanvasPosition = Vector2.zero
		local list = byGroup[groupName] or {}
		for order, entry in list do
			UIKit.ItemCard({
				Id = entry.Id,
				Price = entry.Price,
				Currency = entry.Currency,
				Props = { Name = "Card_" .. entry.Id, LayoutOrder = order, Parent = scroll },
				OnClick = function()
					select(entry)
				end,
			})
		end
		if list[1] then
			select(list[1])
		end
	end
	for order, groupName in HouseThemes.FurnitureGroups do
		buttons[groupName] = UIKit.Button({
			Name = "Group_" .. groupName,
			Text = `{HouseThemes.GroupIcons[groupName]} {groupName}`,
			TextSize = 16,
			Size = UDim2.new(1, 0, 0, 42),
			LayoutOrder = order,
			Parent = side,
			OnClick = function()
				selectGroup(groupName)
			end,
		})
	end
	local wanted = type(args) == "table" and args.Group
	selectGroup(if type(wanted) == "string" and byGroup[wanted] then wanted else HouseThemes.FurnitureGroups[1])

	maid:Add(ClientData.OnChanged("Inventory", refresh))
	maid:Add(ClientData.OnChanged("Houses", refresh))
	maid:Add(ClientData.OnChanged("Cash", refreshBuy))
	maid:Add(ClientData.OnChanged("Gems", refreshBuy))
end

local Menu = {}

function Menu.Init()
	MenuController.Register({ Name = "FurnitureShop", Title = "Möbelhaus", Icon = "🛋️", Size = Vector2.new(1100, 620), Open = open })
end

return Menu
