--!strict
-- Vehicle dealer: all vehicles by type, turning preview, stats, purchase.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local VehicleModelBuilder = require(ReplicatedStorage.Shared.Builders.VehicleModelBuilder)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local MenuController = require(Client.MenuController)
local StatRows = require(Client.Vehicle.StatRows)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

local TABS = {
	{ Id = "Scooter", Text = "🛴 Roller" },
	{ Id = "Bike", Text = "🚲 Räder" },
	{ Id = "Car", Text = "🚗 Autos" },
	{ Id = "Special", Text = "✨ Besondere" },
}

local function owns(vehicleId: string): boolean
	for _, vehicle in ClientData.Get().Vehicles do
		if vehicle.Id == vehicleId then
			return true
		end
	end
	return false
end

local function open(content: Frame, maid: any, args: any?)
	EconomyController.HeaderBalance(content, maid)

	local scroll = UIKit.Scroll({ Position = UDim2.fromOffset(0, 50), Size = UDim2.new(0, 470, 1, -50), Parent = content })
	UIKit.Grid(UDim2.fromOffset(138, 172)).Parent = scroll

	local main = UIKit.Panel({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(1, -486, 1, 0), Parent = content,
	}, { UIKit.Padding(16) })
	local stage = UIKit.Panel({
		BackgroundColor3 = Theme.Colors.SurfaceAlt, Size = UDim2.new(1, 0, 0, 230), Radius = 14, ClipsDescendants = true, Parent = main,
	})
	local name = UIKit.Text({ Style = "Title", Text = "", Position = UDim2.fromOffset(0, 236), Parent = main })
	local subtitle = UIKit.Text({ Style = "Small", FontFace = Theme.Fonts.Bold, Text = "", Position = UDim2.fromOffset(0, 270), Parent = main })
	local description = UIKit.Text({ Text = "", Position = UDim2.fromOffset(0, 292), Size = UDim2.new(1, 0, 0, 44), Parent = main })
	local rows = StatRows.Create(main, 338, 32, 0, false)

	local selected: Catalog.Entry? = nil
	local tab = ""
	local view: ViewportFrame? = nil
	local buy: TextButton
	buy = UIKit.Button({
		Name = "Buy", Text = "", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 52), Parent = main,
		OnClick = function()
			local entry = selected
			if not entry then
				return
			end
			if owns(entry.Id) then
				MenuController.Open("Vehicles", { VehicleId = entry.Id })
				return
			end
			local price = EconomyController.PriceText(entry.Price or 0, entry.Currency)
			if UIKit.Confirm("Neues Fahrzeug?", `Möchtest du „{entry.Name}“ für {price} kaufen?`, "Kaufen") then
				if Toast.Call("Shop_Buy", entry.Id, 1) then
					Toast.Show(`{entry.Name} steht jetzt in deiner Garage!`, "success")
				end
			end
		end,
	})

	local function refresh()
		local entry = selected
		if not entry then
			return
		end
		local balance, price = (ClientData.Get() :: any)[entry.Currency], entry.Price or 0
		if owns(entry.Id) then
			buy.Text = "✔ Gehört dir – zur Garage"
			UIKit.SetEnabled(buy, true, Theme.Colors.Secondary)
		elseif balance >= price then
			buy.Text = `Kaufen für {EconomyController.PriceText(price, entry.Currency)}`
			UIKit.SetEnabled(buy, true, Theme.Colors.Success)
		else
			buy.Text = `Dir fehlen {EconomyController.PriceText(price - balance, entry.Currency)}`
			UIKit.SetEnabled(buy, false)
		end
	end

	local function show(entry: Catalog.Entry)
		if selected == entry then
			return
		end
		selected = entry
		if view then
			view:Destroy()
		end
		view = UIKit.ModelView({ Parent = stage }, VehicleModelBuilder.Build(entry.Id), true)
		local def = entry.Def
		name.Text = `{entry.Icon} {entry.Name}`
		subtitle.Text = `{Rarities.Info[entry.Rarity].Name}  ·  {if def.Seats == 1 then "1 Sitzplatz" else def.Seats .. " Sitzplätze"}`
			.. (if def.Hover then "  ·  schwebt auch über Wasser" else "")
		description.Text = entry.Description
		for _, row in rows do
			row.Set(entry.Id, 0)
		end
		refresh()
	end

	local function list()
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		local order = 0
		for _, entry in Catalog.List("Vehicle") do
			if entry.Price and entry.Def.Type == tab then
				order += 1
				local mine = owns(entry.Id)
				UIKit.ItemCard({
					Id = entry.Id,
					Price = if mine then nil else entry.Price,
					Currency = entry.Currency,
					Subtitle = if mine then "✔ Gehört dir" else nil,
					Props = { Name = entry.Id, LayoutOrder = order, Parent = scroll },
					OnClick = function()
						show(entry)
					end,
				})
			end
		end
	end

	local wanted = if type(args) == "table" then Catalog.Get(args.VehicleId or "") else nil
	local _, select = UIKit.Tabs({ Size = UDim2.fromOffset(470, 42), Parent = content }, TABS, function(id)
		if id == tab then
			return
		end
		tab = id
		list()
		for _, entry in Catalog.List("Vehicle") do
			if entry.Price and entry.Def.Type == id then
				show(entry)
				break
			end
		end
	end)
	if wanted and wanted.Category == "Vehicle" then
		select(wanted.Def.Type)
		show(wanted)
	end

	maid:Add(ClientData.OnChanged("Vehicles", function()
		list()
		refresh()
	end))
	maid:Add(ClientData.OnChanged("Cash", refresh))
	maid:Add(ClientData.OnChanged("Gems", refresh))
end

local VehicleShop = {}

function VehicleShop.Init()
	MenuController.Register({ Name = "VehicleShop", Title = "Fahrzeughändler", Icon = "🚗", Size = Vector2.new(1080, 640), Open = open })
end

return VehicleShop
