--!strict
-- Garage: own vehicles, spawning, upgrades, paint shop, favourite and who may ride along.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local VehicleMath = require(ReplicatedStorage.Shared.VehicleMath)
local VehicleModelBuilder = require(ReplicatedStorage.Shared.Builders.VehicleModelBuilder)
local VehicleUpgrades = require(ReplicatedStorage.Shared.Config.VehicleUpgrades)
local VehicleTable = require(ReplicatedStorage.Shared.Config.Vehicles)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local MenuController = require(Client.MenuController)
local StatRows = require(Client.Vehicle.StatRows)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)
local VehicleController = require(Client.Controllers.VehicleController)

local ACCESS_ORDER = { "Friends", "Everyone", "Nobody" }
local ACCESS_TEXT = { Friends = "Freunde", Everyone = "Alle", Nobody = "Niemand" } :: { [string]: string }

local paintOrder: { string } = {}
for id in VehicleUpgrades.Paints do
	table.insert(paintOrder, id)
end
table.sort(paintOrder, function(a, b)
	return VehicleUpgrades.Paints[a].Order < VehicleUpgrades.Paints[b].Order
end)

-- Owned vehicles: best first.
local function ownedUids(): { string }
	local data = ClientData.Get()
	local out: { string } = {}
	for uid, vehicle in data.Vehicles do
		if VehicleTable[vehicle.Id] then
			table.insert(out, uid)
		end
	end
	table.sort(out, function(a, b)
		local da, db = VehicleTable[data.Vehicles[a].Id], VehicleTable[data.Vehicles[b].Id]
		local ra, rb = Rarities.Info[da.Rarity].Rank, Rarities.Info[db.Rarity].Rank
		if ra ~= rb then
			return ra > rb
		elseif da.Name ~= db.Name then
			return da.Name < db.Name
		end
		return a < b
	end)
	return out
end

local function emptyState(content: Frame)
	UIKit.Text({
		Text = "🚲", TextSize = 90, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 0, 0.5, -170), Size = UDim2.new(1, 0, 0, 110), Parent = content,
	})
	UIKit.Text({
		Style = "Heading", Text = "Deine Garage ist noch leer", TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 0, 0.5, -50), Parent = content,
	})
	UIKit.Text({
		Text = "Beim Fahrzeughändler gibt es Roller schon für kleines Geld.", TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 0, 0.5, -18), Parent = content,
	})
	UIKit.Button({
		Text = "Zum Fahrzeughändler", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 22),
		Size = UDim2.fromOffset(260, 52), Parent = content,
		OnClick = function()
			MenuController.Open("VehicleShop")
		end,
	})
end

local function open(content: Frame, maid: any, args: any?)
	EconomyController.HeaderBalance(content, maid)
	local uids = ownedUids()
	if #uids == 0 then
		emptyState(content)
		maid:Add(ClientData.OnChanged("Vehicles", function()
			MenuController.Open("Vehicles")
		end))
		return
	end

	local selected = uids[1]
	local spawnedUid = VehicleController.SpawnedUid()
	local preferred = spawnedUid or VehicleController.FavoriteUid()
	for _, uid in uids do
		local id = ClientData.Get().Vehicles[uid].Id
		if type(args) == "table" and args.VehicleId == id then
			selected = uid
			break
		elseif uid == preferred then
			selected = uid
		end
	end

	-- left: list and garage-wide settings
	local scroll = UIKit.Scroll({ Size = UDim2.new(0, 330, 1, -116), Parent = content })
	UIKit.Grid(UDim2.fromOffset(146, 172)).Parent = scroll
	local access = UIKit.Button({
		Name = "Access", Text = "", TextSize = 16, Color = Theme.Colors.SurfaceAlt, TextColor3 = Theme.Colors.Text,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -54), Size = UDim2.fromOffset(312, 46), Parent = content,
		OnClick = function()
			local now = table.find(ACCESS_ORDER, ClientData.Get().Settings.VehicleAccess or "Friends") or 1
			Toast.Call("Vehicle_Access", ACCESS_ORDER[now % #ACCESS_ORDER + 1])
		end,
	})
	UIKit.Button({
		Text = "🛒 Mehr Fahrzeuge", TextSize = 16, Color = Theme.Colors.Secondary, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 1, 0), Size = UDim2.fromOffset(312, 46), Parent = content,
		OnClick = function()
			MenuController.Open("VehicleShop")
		end,
	})

	-- right: the selected vehicle
	local main = UIKit.Panel({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(1, -346, 1, 0), Parent = content,
	}, { UIKit.Padding(16) })
	local stage = UIKit.Panel({
		BackgroundColor3 = Theme.Colors.SurfaceAlt, Size = UDim2.fromOffset(330, 200), Radius = 14, ClipsDescendants = true, Parent = main,
	})
	local side = UIKit.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(346, 0), Size = UDim2.new(1, -346, 0, 200), Parent = main,
	})
	local name = UIKit.Text({ Style = "Heading", Text = "", Size = UDim2.new(1, 0, 0, 28), Parent = side })
	local subtitle = UIKit.Text({ Style = "Small", FontFace = Theme.Fonts.Bold, Text = "", Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 40), Parent = side })
	local spawnButton: TextButton
	spawnButton = UIKit.Button({
		Name = "Spawn", Text = "", Position = UDim2.new(0, 0, 1, -108), Size = UDim2.new(1, 0, 0, 52), Parent = side,
		OnClick = function()
			if VehicleController.SpawnedUid() == selected then
				VehicleController.Despawn()
			else
				VehicleController.Spawn(selected) -- the controller closes the menu when the drive starts
			end
		end,
	})
	local favorite = UIKit.Button({
		Name = "Favorite", Text = "", TextSize = 15, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 46), Parent = side,
		OnClick = function()
			Toast.Call("Vehicle_Favorite", selected)
		end,
	})

	local rows = StatRows.Create(main, 210, 54, 190, true)
	local upgradeButtons: { [string]: TextButton } = {}
	for stat, row in rows do
		upgradeButtons[stat] = UIKit.Button({
			Name = "Upgrade" .. stat, Text = "", TextSize = 16, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(176, 44), Parent = row.Frame,
			OnClick = function()
				local vehicle = ClientData.Get().Vehicles[selected]
				if vehicle then
					Toast.Call("Vehicle_Upgrade", selected, stat, VehicleMath.Level(vehicle.Upgrades, stat) + 1)
				end
			end,
		})
	end

	-- paint shop: a click shows the colour on the preview, the button pays for it
	local paintLabel = UIKit.Text({ FontFace = Theme.Fonts.Bold, Text = "", Position = UDim2.fromOffset(0, 380), Size = UDim2.new(1, -230, 0, 24), Parent = main })
	local palette = UIKit.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 408), Size = UDim2.new(1, -230, 0, 104), Parent = main,
	})
	UIKit.Grid(UDim2.fromOffset(46, 46), 8).Parent = palette
	local tried: string? = nil
	local swatches: { [string]: UIStroke } = {}
	local render: () -> ()
	local function swatch(id: string, color: Color3, order: number, text: string)
		local button = UIKit.New("TextButton", {
			Name = "Paint_" .. id, Text = text, TextSize = 20, AutoButtonColor = false, BackgroundColor3 = color, LayoutOrder = order, Parent = palette,
		}, { UIKit.Corner(Theme.Corner.Pill) }) :: TextButton
		local ring = UIKit.Stroke(Theme.Colors.Text, 3, 0.85)
		ring.Parent = button
		swatches[id] = ring
		UIKit.Interactive(button)
		button.Activated:Connect(function()
			tried = id
			render()
		end)
	end
	swatch(VehicleMath.FACTORY, Theme.Colors.SurfaceAlt, 0, "🏭")
	for i, id in paintOrder do
		swatch(id, VehicleUpgrades.Paints[id].Color, i, "")
	end
	local paintButton = UIKit.Button({
		Name = "Paint", Text = "", TextSize = 17, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(214, 52), Parent = main,
		OnClick = function()
			if tried and Toast.Call("Vehicle_Paint", selected, tried) then
				Toast.Show("Frisch lackiert!", "success")
			end
		end,
	})

	local view: ViewportFrame? = nil
	local viewModel: Model? = nil
	local viewUid = ""
	render = function()
		local data = ClientData.Get()
		local vehicle = data.Vehicles[selected]
		if not vehicle then
			return
		end
		local def = VehicleTable[vehicle.Id]
		local current = vehicle.Color or VehicleMath.FACTORY
		local shown = tried or current
		local color = VehicleMath.PaintColor(shown) or def.Color
		if viewUid ~= selected then
			viewUid = selected
			if view then
				view:Destroy()
			end
			local model = VehicleModelBuilder.Build(vehicle.Id, color)
			viewModel = model
			view = UIKit.ModelView({ Parent = stage }, model, true)
		elseif viewModel then
			VehicleModelBuilder.Paint(viewModel, color)
		end

		name.Text = def.Name
		subtitle.Text = `{Rarities.Info[def.Rarity].Name}  ·  {if def.Seats == 1 then "1 Sitzplatz" else def.Seats .. " Sitzplätze"}`
		local out = VehicleController.SpawnedUid() == selected
		spawnButton.Text = if out then "In die Garage stellen" else "🔑 Losfahren"
		spawnButton.BackgroundColor3 = if out then Theme.Colors.Warning else Theme.Colors.Success
		local isFavorite = VehicleController.FavoriteUid() == selected
		favorite.Text = if isFavorite then "⭐ Schnellstart (Taste V)" else "☆ Als Schnellstart wählen"
		UIKit.SetEnabled(favorite, not isFavorite, Theme.Colors.Secondary)
		if isFavorite then
			favorite.BackgroundColor3 = Theme.Colors.Gems
		end
		access.Text = `👥 Mitfahren dürfen: {ACCESS_TEXT[data.Settings.VehicleAccess or "Friends"] or "Freunde"}`

		for stat, row in rows do
			local level = VehicleMath.Level(vehicle.Upgrades, stat)
			row.Set(vehicle.Id, level)
			local price = VehicleMath.UpgradePrice(vehicle.Id, level + 1)
			local button = upgradeButtons[stat]
			button.Text = if price then `⬆ {EconomyController.PriceText(price, "Cash")}` else "Maximum ✔"
			UIKit.SetEnabled(button, price ~= nil and data.Cash >= price, Theme.Colors.Success)
		end

		local paint = VehicleUpgrades.Paints[shown]
		paintLabel.Text = `🎨 Lackiererei: {if paint then paint.Name else "Werksfarbe"}`
		for id, ring in swatches do
			ring.Transparency = if id == shown then 0 else 0.85
			ring.Color = if id == shown then Theme.Colors.Primary else Theme.Colors.Text
		end
		if shown == current then
			paintButton.Text = "Aktuelle Farbe"
			UIKit.SetEnabled(paintButton, false)
		elseif paint then
			paintButton.Text = `Lackieren {EconomyController.PriceText(paint.Price, paint.Currency)}`
			UIKit.SetEnabled(paintButton, (data :: any)[paint.Currency] >= paint.Price, Theme.Colors.Primary)
		else
			paintButton.Text = "Farbe entfernen"
			UIKit.SetEnabled(paintButton, true, Theme.Colors.Primary)
		end
	end

	local function list()
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		uids = ownedUids()
		local data = ClientData.Get()
		local out, fast = VehicleController.SpawnedUid(), VehicleController.FavoriteUid()
		for i, uid in uids do
			local id = data.Vehicles[uid].Id
			UIKit.ItemCard({
				Id = id,
				Title = (if uid == fast then "⭐ " else "") .. VehicleTable[id].Name,
				Subtitle = if uid == out then "🔑 Unterwegs" else nil,
				Props = { Name = uid, LayoutOrder = i, Parent = scroll },
				OnClick = function()
					selected = uid
					tried = nil
					render()
				end,
			})
		end
	end

	list()
	render()
	maid:Add(ClientData.OnChanged("Vehicles", function(_, uid)
		local vehicles = ClientData.Get().Vehicles
		if not vehicles[selected] then
			MenuController.Open("Vehicles") -- the shown vehicle is gone (traded away)
			return
		end
		if not uid or not table.find(uids, uid) or not vehicles[uid] then
			list()
		end
		if tried == (vehicles[selected].Color or VehicleMath.FACTORY) then
			tried = nil
		end
		render()
	end))
	maid:Add(ClientData.OnChanged("Settings", function(_, key)
		if key == "FavoriteVehicle" then
			list()
		end
		render()
	end))
	maid:Add(ClientData.OnChanged("Cash", render))
	maid:Add(ClientData.OnChanged("Gems", render))
	maid:Add(Players.LocalPlayer:GetAttributeChangedSignal("SpawnedVehicle"):Connect(function()
		list()
		render()
	end))
end

local VehicleMenu = {}

function VehicleMenu.Init()
	MenuController.Register({ Name = "Vehicles", Title = "Meine Garage", Icon = "🚗", Size = Vector2.new(1120, 650), Open = open })
end

return VehicleMenu
