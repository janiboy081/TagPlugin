--!strict
--[[
	City map drawn from WorldLayout: areas, roads and house lots, with live positions of all
	players that are streamed in. Choosing a place offers a waypoint or fast travel.
	World -> map: X to the right, Z downwards (north = -Z is up).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(Client.Hud.Widgets)

local MAP = Vector2.new(620, 524)
local MARGIN = 45 -- studs around the outermost area
local PIN = 42
local TICK = 0.1
local INTERIOR_HEIGHT = 500 -- interiors float far above the map
local GRASS, SAND, WATER, ASPHALT = Color3.fromRGB(176, 222, 150), Color3.fromRGB(250, 226, 164), Color3.fromRGB(122, 204, 232), Color3.fromRGB(168, 168, 182)

local STYLE: { [string]: { Color: Color3, Text: string } } = {
	plaza = { Color = Color3.fromRGB(246, 226, 192), Text = "Treffpunkt mit Brunnen, Bestenlisten und den Läden ringsum." },
	eggshop = { Color = Color3.fromRGB(255, 196, 150), Text = "Neue Eier zum Ausbrüten." },
	petshop = { Color = Color3.fromRGB(255, 176, 176), Text = "Tiere, die sofort mitkommen." },
	furnitureshop = { Color = Color3.fromRGB(214, 190, 250), Text = "Alles für dein Zuhause." },
	market = { Color = Color3.fromRGB(170, 222, 246), Text = "Futter, Getränke und Spielzeug." },
	school = { Color = Color3.fromRGB(252, 214, 130), Text = "Lernen macht schlau - auch Tiere." },
	hospital = { Color = Color3.fromRGB(255, 255, 255), Text = "Hilfe für alle, die krank sind." },
	playground = { Color = Color3.fromRGB(255, 188, 220), Text = "Rutschen, schaukeln, toben." },
	park = { Color = Color3.fromRGB(134, 204, 124), Text = "Viel Platz für lange Spaziergänge." },
	dealership = { Color = Color3.fromRGB(196, 206, 228), Text = "Autos, Fahrräder und Roller." },
	camping = { Color = Color3.fromRGB(202, 206, 128), Text = "Zelte und Lagerfeuer unter Sternen." },
	forest = { Color = Color3.fromRGB(98, 172, 110), Text = "Man sagt, die Bäume flüstern hier." },
	beach = { Color = SAND, Text = "Sonne, Sand und Meer." },
	cave = { Color = Color3.fromRGB(176, 158, 224), Text = "Es glitzert im Dunkeln ..." },
	lab = { Color = Color3.fromRGB(196, 240, 250), Text = "Aus vier Tieren wird ein leuchtendes." },
	sports = { Color = Color3.fromRGB(180, 228, 190), Text = "Fußball, Laufen und Training." },
	farm = { Color = Color3.fromRGB(240, 220, 130), Text = "Felder, Tiere und frische Luft." },
	residential = { Color = Color3.fromRGB(202, 234, 170), Text = "Die Häuser der Spieler. Hin kommst du durch das Portal." },
}
local FALLBACK = { Color = Color3.fromRGB(220, 220, 220), Text = "" }

local Menu = {}

-- The residential island is drawn into the empty meadow between the town and the beach.
local HOME_Z = 250
local function flatZ(z: number): number
	return if z > 1700 then z - WorldLayout.HomeCenter.Z + HOME_Z else z
end

-- Visible part of the world: all areas plus a margin, in the proportions of the map frame.
local function bounds(): (Vector2, Vector2)
	local low, high = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, area in WorldLayout.Areas do
		local center = Vector2.new(area.Center.X, flatZ(area.Center.Z))
		low = low:Min(center - area.Size / 2)
		high = high:Max(center + area.Size / 2)
	end
	return low, high
end
local LOW, HIGH = bounds()
local SCALE = math.min(MAP.X / (HIGH.X - LOW.X + 2 * MARGIN), MAP.Y / (HIGH.Y - LOW.Y + 2 * MARGIN)) -- pixels per stud
local MIDDLE = (LOW + HIGH) / 2

local lastTravel = -math.huge

-- Pixel position on the map.
function Menu.ToMap(x: number, z: number): Vector2
	return Vector2.new(MAP.X / 2 + (x - MIDDLE.X) * SCALE, MAP.Y / 2 + (flatZ(z) - MIDDLE.Y) * SCALE)
end

-- Pins sit on the centre of their area, but neighbours push each other apart until every pin can be tapped.
function Menu.PinPositions(): { [string]: Vector2 }
	local ids: { string } = {}
	local at: { [string]: Vector2 } = {}
	for id, area in WorldLayout.Areas do
		table.insert(ids, id)
		at[id] = Menu.ToMap(area.Center.X, area.Center.Z)
	end
	table.sort(ids)
	local gap = PIN + 1
	for _ = 1, 200 do
		local moved = false
		for i, a in ids do
			for j = i + 1, #ids do
				local b = ids[j]
				local delta = at[b] - at[a]
				if delta.Magnitude < gap then
					local dir = if delta.Magnitude > 0.01 then delta.Unit else Vector2.new(1, 0)
					local push = dir * ((gap - delta.Magnitude) / 2 + 0.05)
					at[a] -= push
					at[b] += push
					moved = true
				end
			end
		end
		if not moved then
			break
		end
	end
	return at
end

local function rect(parent: Instance, x: number, z: number, sizeX: number, sizeZ: number, color: Color3, radius: number, zIndex: number): Frame
	local at = Menu.ToMap(x, z)
	return UIKit.New("Frame", {
		BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(sizeX * SCALE, sizeZ * SCALE), ZIndex = zIndex, Parent = parent,
	}, { UIKit.Corner(radius) }) :: Frame
end

local function drawTerrain(map: Frame)
	local sea = Menu.ToMap(0, WorldLayout.ShoreZ + 15).Y
	UIKit.New("Frame", { Name = "Sea", BackgroundColor3 = WATER, ZIndex = 5, Position = UDim2.fromOffset(0, sea), Size = UDim2.new(1, 0, 1, -sea), Parent = map }, { UIKit.Corner(18) })
	for _, road in WorldLayout.Roads do
		local middle, length = (road.From + road.To) / 2, road.To - road.From
		local layer = if math.max(road.At, road.To) > 1700 then 5 else 3 -- streets of the residential island
		if road.Axis == "X" then
			rect(map, middle, road.At, length, road.Width, ASPHALT, 3, layer)
		else
			rect(map, road.At, middle, road.Width, length, ASPHALT, 3, layer)
		end
	end
	for id, area in WorldLayout.Areas do
		local frame = rect(map, area.Center.X, area.Center.Z, area.Size.X, area.Size.Y, (STYLE[id] or FALLBACK).Color, 8, 4)
		frame.Name = "Area_" .. id
		if id == "residential" then
			frame.ZIndex = 4 -- hides the roads of the town below it
			UIKit.Stroke(Theme.Colors.Gems, 3).Parent = frame
		end
	end
	for _, lot in WorldLayout.Lots do
		rect(map, lot.Position.X, lot.Position.Z, WorldLayout.LotSize.X * 0.6, WorldLayout.LotSize.Y * 0.6, Color3.fromRGB(255, 250, 238), 4, 5)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Moves the markers of all players until the window closes.
local function trackPlayers(map: Frame, maid: any, onMove: () -> ())
	local markers: { [Player]: Frame } = {}
	local localPlayer = Players.LocalPlayer
	local function update()
		for player, marker in markers do
			if not player.Parent then
				marker:Destroy()
				markers[player] = nil
			end
		end
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			local own = player == localPlayer
			local visible = root ~= nil and root.Position.Y < INTERIOR_HEIGHT
			local marker: Frame? = markers[player]
			if visible and not marker then
				local new = Widgets.Disc(if own then "▲" else "", if own then Theme.Colors.Danger else Theme.Colors.Secondary, if own then 26 else 12, {
					Name = if own then "Me" else "Player_" .. player.UserId, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = if own then 9 else 8, Parent = map,
				})
				UIKit.Stroke(Theme.Colors.Surface, if own then 3 else 2).Parent = new
				local arrow = new:FindFirstChildOfClass("TextLabel")
				if arrow then
					arrow.TextColor3 = Theme.Colors.TextOnColor
				end
				markers[player] = new
				marker = new
			end
			if marker then
				marker.Visible = visible
				if root and visible then
					local at = Menu.ToMap(root.Position.X, root.Position.Z)
					marker.Position = UDim2.fromOffset(math.clamp(at.X, 13, MAP.X - 13), math.clamp(at.Y, 13, MAP.Y - 13))
					local look = root.CFrame.LookVector
					marker.Rotation = if own then math.deg(math.atan2(look.X, -look.Z)) else 0
				end
			end
		end
		onMove()
	end
	update()
	maid:Add(task.spawn(function()
		while true do
			task.wait(TICK)
			update()
		end
	end))
end

local function showWaypoint(position: Vector3, name: string)
	local module = Client.Controllers:FindFirstChild("WaypointController")
	if module then
		(require :: any)(module).Show(position, name)
		MenuController.Close()
	else
		Toast.Show("Der Wegweiser ist gerade nicht verfügbar.", "error")
	end
end

local function open(content: Frame, maid: any)
	local map = UIKit.Panel({ Name = "MapView", BackgroundColor3 = GRASS, Size = UDim2.fromOffset(MAP.X, MAP.Y), Radius = 18, ClipsDescendants = true, Parent = content })
	drawTerrain(map)

	local ids: { string } = {}
	for id in WorldLayout.Areas do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return WorldLayout.Areas[a].Name < WorldLayout.Areas[b].Name
	end)

	-- details of the chosen place
	local side = UIKit.New("Frame", { Name = "Side", BackgroundTransparency = 1, Position = UDim2.fromOffset(MAP.X + 14, 0), Size = UDim2.new(1, -MAP.X - 14, 1, 0), Parent = content })
	local card = UIKit.Panel({ Name = "Place", Size = UDim2.new(1, 0, 0, 218), Parent = side })
	local icon = UIKit.Text({ Name = "Icon", TextSize = 38, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(52, 52), Parent = card })
	local name = UIKit.Text({ Name = "PlaceName", Style = "Heading", Position = UDim2.fromOffset(74, 12), Size = UDim2.new(1, -86, 0, 28), Parent = card })
	local distance = UIKit.Text({ Name = "Distance", Style = "Small", Position = UDim2.fromOffset(74, 40), Size = UDim2.new(1, -86, 0, 20), Parent = card })
	local text = UIKit.Text({ Name = "Text", TextSize = 16, Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 0, 44), TextYAlignment = Enum.TextYAlignment.Top, Parent = card })

	local selected = "plaza"
	local pins: { [string]: TextButton } = {}
	local rows: { [string]: TextButton } = {}

	UIKit.Button({
		Name = "Waypoint", Text = "Weg zeigen", Color = Theme.Colors.Secondary, Position = UDim2.fromOffset(16, 122), Size = UDim2.new(1, -32, 0, 40), Parent = card,
		OnClick = function()
			local area = WorldLayout.Areas[selected]
			showWaypoint(area.Center, area.Name)
		end,
	})
	local travelButton = UIKit.Button({
		Name = "Travel", Text = "", Color = Theme.Colors.Primary, Position = UDim2.fromOffset(16, 168), Size = UDim2.new(1, -32, 0, 40), Parent = card,
		OnClick = function()
			local target = WorldLayout.Areas[selected].Name
			local ok, cooldown = Toast.Call("Map_Travel", selected)
			if ok then
				lastTravel = os.clock() - Settings.Travel.Cooldown + cooldown
				Toast.Show(`Willkommen: {target}`, "success")
				MenuController.Close()
			end
		end,
	})
	local function updateTravel()
		local wait = Settings.Travel.Cooldown - (os.clock() - lastTravel)
		local caption = if wait > 0 then `Schnellreise in {math.ceil(wait)} s` else `Schnellreise · 💵 {Settings.Travel.Cost}`
		if travelButton.Text ~= caption then
			travelButton.Text = caption
		end
		local enabled = wait <= 0 and ClientData.Get().Cash >= Settings.Travel.Cost
		if travelButton:GetAttribute("Disabled") ~= not enabled then
			UIKit.SetEnabled(travelButton, enabled)
		end
	end
	local function updateDistance()
		local root = rootOf(Players.LocalPlayer)
		local area = WorldLayout.Areas[selected]
		local caption = "Von drinnen schwer zu sagen"
		if root and root.Position.Y < INTERIOR_HEIGHT then
			local dx, dz = math.abs(root.Position.X - area.Center.X), math.abs(root.Position.Z - area.Center.Z)
			if dx <= area.Size.X / 2 and dz <= area.Size.Y / 2 then
				caption = "Du bist hier"
			elseif WorldLayout.PortalBetween(root.Position, area.Center) then
				caption = "Durch das Portal"
			else
				caption = `{math.floor(math.sqrt(dx * dx + dz * dz) / 3 + 0.5)} m entfernt` -- 3 studs per metre, as on the waypoint
			end
		end
		if distance.Text ~= caption then
			distance.Text = caption
		end
		updateTravel()
	end
	local function choose(id: string)
		selected = id
		local area = WorldLayout.Areas[id]
		icon.Text, name.Text, text.Text = area.Icon, area.Name, (STYLE[id] or FALLBACK).Text
		for other, pin in pins do
			local stroke = pin:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if other == id then Theme.Colors.Primary else Theme.Colors.Shade
				stroke.Transparency = if other == id then 0 else 0.8
			end
			pin.ZIndex = if other == id then 7 else 6
			rows[other].BackgroundColor3 = if other == id then Widgets.Tint(Theme.Colors.Primary, 0.7) else Theme.Colors.Surface
		end
		updateDistance()
	end

	local scroll = UIKit.Scroll({ Name = "Places", Position = UDim2.fromOffset(0, 226), Size = UDim2.new(1, 0, 1, -226), Parent = side })
	UIKit.List({ Padding = UDim.new(0, 6) }).Parent = scroll
	local positions = Menu.PinPositions()
	for i, id in ids do
		local area = WorldLayout.Areas[id]
		local at = positions[id]
		pins[id] = UIKit.New("TextButton", {
			Name = "Pin_" .. id, Text = area.Icon, TextSize = 24, FontFace = Theme.Fonts.Body, TextColor3 = Theme.Colors.Text, AutoButtonColor = false,
			BackgroundColor3 = Theme.Colors.Surface, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(PIN, PIN), ZIndex = 6, Parent = map,
		}, { UIKit.Corner(Theme.Corner.Pill), UIKit.Stroke(Theme.Colors.Shade, 3, 0.8) }) :: TextButton
		UIKit.Interactive(pins[id])
		pins[id].Activated:Connect(function()
			choose(id)
		end)
		rows[id] = UIKit.New("TextButton", {
			Name = "Row_" .. id, Text = `{area.Icon}  {area.Name}`, FontFace = Theme.Fonts.Bold, TextSize = 16, TextColor3 = Theme.Colors.Text, AutoButtonColor = false,
			TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 42), LayoutOrder = i, Parent = scroll,
		}, { UIKit.Corner(12), UIKit.Padding(0, 14) }) :: TextButton
		rows[id].Activated:Connect(function()
			choose(id)
		end)
	end
	choose(selected)
	maid:Add(ClientData.OnChanged("Cash", updateTravel))
	trackPlayers(map, maid, updateDistance)
end

function Menu.Init()
	MenuController.Register({ Name = "Map", Title = "Stadtplan", Icon = "🗺️", Size = Vector2.new(1010, 608), Open = open })
end

return Menu
