--!strict
-- Housing menu: own houses, wall paints and floors, access rights and helpers, visiting other players.
-- args: { Tab = "Houses" | "Design" | "Access" | "Visit" }
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HouseModelBuilder = require(ReplicatedStorage.Shared.Builders.HouseModelBuilder)
local HouseThemes = require(ReplicatedStorage.Shared.Config.HouseThemes)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

local player = Players.LocalPlayer

local ACCESS = {
	{ Id = "Everyone", Title = "🌍 Alle", Text = "Jeder darf vorbeischauen." },
	{ Id = "Friends", Title = "💛 Freunde", Text = "Nur Freunde und Helfer." },
	{ Id = "Nobody", Title = "🔒 Niemand", Text = "Nur du allein." },
}

type TabBuilder = (body: Frame, maid: Maid.Maid) -> ()

local selectedHouse: string? = nil

local function goHome()
	if Toast.Call("Housing_Visit", player.UserId) then
		MenuController.Close()
	end
end

-- Houses ------------------------------------------------------------------------------------------

local function houseIds(): { string }
	local ids = TableUtil.Keys(Houses)
	table.sort(ids, function(a, b)
		return Houses[a].Order < Houses[b].Order
	end)
	return ids
end

local function moveIn(id: string)
	if Toast.Call("Housing_SetActive", id) then
		Toast.Show(`Willkommen im neuen Zuhause: {Houses[id].Name}!`, "success")
	end
end

local function buildHouses(body: Frame, maid: Maid.Maid)
	local side = UIKit.Scroll({ Size = UDim2.new(0, 350, 1, 0), Parent = body })
	UIKit.List().Parent = side
	local detail = UIKit.Panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1, -362, 1, 0),
		Parent = body,
	}, { UIKit.Padding(16) })
	local stage = UIKit.Panel({ Size = UDim2.new(1, 0, 0, 236), Radius = 14, ClipsDescendants = true, Parent = detail })
	local name = UIKit.Text({ Style = "Title", Text = "", Position = UDim2.fromOffset(0, 242), Parent = detail })
	local description = UIKit.Text({ Text = "", Position = UDim2.fromOffset(0, 276), Size = UDim2.new(1, 0, 0, 42), TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
	local facts = UIKit.Text({ Style = "Small", Text = "", FontFace = Theme.Fonts.Bold, Position = UDim2.fromOffset(0, 322), Parent = detail })
	local pack = UIKit.Button({
		Name = "PackAll",
		Text = "📦 Alles einpacken",
		TextSize = 16,
		Color = Theme.Colors.Warning,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.4, -6, 0, 50),
		Parent = detail,
	})
	local main = UIKit.Button({
		Name = "Main",
		Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.6, -6, 0, 50),
		Parent = detail,
	})

	local rows: { [string]: { Button: TextButton, Status: TextLabel } } = {}
	local view: ViewportFrame? = nil
	local shownModel = ""

	local function refresh()
		local data = ClientData.Get() :: any
		for id, row in rows do
			local house, mine = Houses[id], data.Houses[id]
			row.Button.BackgroundColor3 = if id == selectedHouse then Theme.Colors.SurfaceAlt else Theme.Colors.Surface
			row.Status.Text = if data.ActiveHouse == id
				then "✔ Hier wohnst du"
				elseif mine then "Gehört dir"
				else EconomyController.PriceText(house.Price, house.Currency)
			row.Status.TextColor3 = if mine then Theme.Colors.Success else EconomyController.CurrencyColor(house.Currency)
		end
		local id = selectedHouse :: string
		local house, mine = Houses[id], data.Houses[id]
		local rarity = Rarities.Info[house.Rarity]
		if shownModel ~= id then
			shownModel = id
			if view then
				view:Destroy()
			end
			stage.BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.72)
			view = UIKit.ModelView({ Parent = stage }, HouseModelBuilder.Build(id), true)
		end
		name.Text = house.Name
		description.Text = house.Description
		local count = if mine then TableUtil.Count(mine.Placed) else 0
		facts.Text = `📐 {house.InteriorSize.X} x {house.InteriorSize.Z} Felder    🛋️ `
			.. (if mine then `{count} von {house.FurnitureLimit} Möbeln` else `bis zu {house.FurnitureLimit} Möbel`)
		pack.Visible = count > 0
		if data.ActiveHouse == id then
			main.Text = "🏠 Nach Hause"
			UIKit.SetEnabled(main, true, Theme.Colors.Primary)
		elseif mine then
			main.Text = "Hier einziehen"
			UIKit.SetEnabled(main, true, Theme.Colors.Success)
		else
			local missing = house.Price - data[house.Currency]
			main.Text = if missing > 0
				then `Dir fehlen {EconomyController.PriceText(missing, house.Currency)}`
				else `Kaufen für {EconomyController.PriceText(house.Price, house.Currency)}`
			UIKit.SetEnabled(main, missing <= 0, Theme.Colors.Success)
		end
	end

	-- OnClick guards double clicks only for handlers passed to UIKit.Button, so do the same here
	local working = false
	local function guarded(button: TextButton, fn: () -> ())
		button.Activated:Connect(function()
			if working or button:GetAttribute("Disabled") then
				return
			end
			working = true
			local ok, err = pcall(fn)
			working = false
			if not ok then
				warn("[Housing menu]", err)
			end
		end)
	end
	guarded(main, function()
		local data, id = ClientData.Get(), selectedHouse :: string
		local house = Houses[id]
		if data.ActiveHouse == id then
			goHome()
		elseif data.Houses[id] then
			moveIn(id)
		elseif UIKit.Confirm("Neues Haus?", `Möchtest du „{house.Name}“ für {EconomyController.PriceText(house.Price, house.Currency)} kaufen?`, "Ja, kaufen!") then
			if EconomyController.Buy(id, 1) and UIKit.Confirm("Gleich einziehen?", `„{house.Name}“ gehört jetzt dir! Soll es gleich auf deinem Grundstück stehen? Die Möbel in deinem alten Haus bleiben dort.`, "Ja, einziehen!") then
				moveIn(id)
			end
		end
	end)
	guarded(pack, function()
		local id = selectedHouse :: string
		if UIKit.Confirm("Alles einpacken?", `Alle Möbel aus „{Houses[id].Name}“ kommen zurück in dein Lager.`, "Einpacken") then
			local ok, count = Toast.Call("Housing_PickupAll", id)
			if ok then
				Toast.Show(`{count} Möbel eingepackt.`, "success")
			end
		end
	end)

	for order, id in houseIds() do
		local house = Houses[id]
		local rarity = Rarities.Info[house.Rarity]
		local button = UIKit.New("TextButton", {
			Name = "House_" .. id,
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.new(1, 0, 0, 62),
			LayoutOrder = order,
			Parent = side,
		}, { UIKit.Corner(Theme.Corner.Button), UIKit.Stroke(rarity.Color, 2) })
		UIKit.Interactive(button)
		UIKit.Text({ Text = house.Name, FontFace = Theme.Fonts.Bold, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 22), Parent = button })
		local status = UIKit.Text({ Style = "Small", FontFace = Theme.Fonts.Bold, Text = "", Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 20), Parent = button })
		rows[id] = { Button = button, Status = status }
		button.Activated:Connect(function()
			selectedHouse = id
			refresh()
		end)
	end
	if not selectedHouse then
		selectedHouse = ClientData.Get().ActiveHouse
	end
	refresh()
	for _, key in { "Houses", "ActiveHouse", "Cash", "Gems" } do
		maid:Add(ClientData.OnChanged(key, refresh))
	end
end

-- Design ------------------------------------------------------------------------------------------

local function buildDesign(body: Frame, maid: Maid.Maid)
	UIKit.Text({
		Text = `Für dein aktuelles Zuhause. Einmal gekauft, gehört dir ein Design für alle Häuser.`,
		Parent = body,
	})
	local updates: { () -> () } = {}
	for column, kind in { "Wall", "Floor" } do
		local holder = UIKit.New("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new((column - 1) * 0.5, if column == 1 then 0 else 6, 0, 32),
			Size = UDim2.new(0.5, -6, 1, -32),
			Parent = body,
		})
		UIKit.Text({ Style = "Heading", Text = if kind == "Wall" then "🖌️ Wände" else "🟫 Böden", Parent = holder })
		local scroll = UIKit.Scroll({ Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 1, -30), Parent = holder })
		UIKit.Grid(UDim2.fromOffset(140, 108), 8).Parent = scroll
		for order, id in HouseThemes.List(kind) do
			local theme = HouseThemes.Themes[id]
			local card = UIKit.New("TextButton", {
				Name = "Theme_" .. id,
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = Theme.Colors.Surface,
				LayoutOrder = order,
				Parent = scroll,
			}, { UIKit.Corner(Theme.Corner.Button) })
			local stroke = UIKit.Stroke(Theme.Colors.SurfaceAlt, 3)
			stroke.Parent = card
			UIKit.Interactive(card)
			local swatch = UIKit.Panel({
				BackgroundColor3 = theme.Color,
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.new(1, -16, 0, 48),
				Radius = 10,
				ClipsDescendants = true,
				Parent = card,
			})
			if theme.Accent then
				UIKit.New("Frame", {
					BackgroundColor3 = theme.Accent,
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, 14),
					Parent = swatch,
				})
			end
			UIKit.Text({
				Text = theme.Name,
				TextSize = 14,
				FontFace = Theme.Fonts.Bold,
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 59),
				Size = UDim2.new(1, -8, 0, 20),
				Parent = card,
			})
			local status = UIKit.Text({
				Style = "Small",
				Text = "",
				FontFace = Theme.Fonts.Bold,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 80),
				Size = UDim2.new(1, -8, 0, 20),
				Parent = card,
			})
			local function owns(): boolean
				local data = ClientData.Get()
				local house = Houses[data.ActiveHouse]
				return theme.Price == 0 or data.Flags[HouseThemes.FlagKey(id)] == true or house.DefaultWall == id or house.DefaultFloor == id
			end
			table.insert(updates, function()
				local data = ClientData.Get()
				local house, saved = Houses[data.ActiveHouse], data.Houses[data.ActiveHouse]
				local current = if kind == "Wall"
					then saved.Wall or house.DefaultWall or HouseThemes.Default.Wall
					else saved.Floor or house.DefaultFloor or HouseThemes.Default.Floor
				stroke.Color = if current == id then Theme.Colors.Success else Theme.Colors.SurfaceAlt
				status.Text = if current == id
					then "✔ Aktuell"
					elseif owns() then "Verwenden"
					else EconomyController.PriceText(theme.Price, theme.Currency)
				status.TextColor3 = if owns() then Theme.Colors.Success else EconomyController.CurrencyColor(theme.Currency)
			end)
			local working = false
			card.Activated:Connect(function()
				if working then
					return
				end
				working = true
				local ready = owns()
				if not ready and UIKit.Confirm("Neues Design?", `„{theme.Name}“ für {EconomyController.PriceText(theme.Price, theme.Currency)} kaufen?`, "Kaufen") then
					ready = Toast.Call("Housing_BuyTheme", id)
				end
				if ready then
					Toast.Call("Housing_SetTheme", id)
				end
				working = false
			end)
		end
	end
	local function refresh()
		for _, update in updates do
			update()
		end
	end
	refresh()
	for _, key in { "Houses", "ActiveHouse", "Flags" } do
		maid:Add(ClientData.OnChanged(key, refresh))
	end
end

-- Access ------------------------------------------------------------------------------------------

local function buildAccess(body: Frame, maid: Maid.Maid)
	UIKit.Text({ Style = "Heading", Text = "Wer darf dich besuchen?", Parent = body })
	local choices: { [string]: TextButton } = {}
	for i, option in ACCESS do
		local button = UIKit.New("TextButton", {
			Name = "Access_" .. option.Id,
			Text = "",
			AutoButtonColor = false,
			Position = UDim2.new((i - 1) / 3, if i == 1 then 2 else 6, 0, 34),
			Size = UDim2.new(1 / 3, -8, 0, 76),
			Parent = body,
		}, { UIKit.Corner(Theme.Corner.Card) })
		UIKit.Interactive(button)
		UIKit.Text({ Name = "Title", Style = "Heading", Text = option.Title, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 12), Parent = button })
		UIKit.Text({ Name = "Info", Style = "Small", Text = option.Text, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 42), Parent = button })
		button.Activated:Connect(function()
			if ClientData.Get().HouseAccess ~= option.Id then
				Toast.Call("Housing_SetAccess", option.Id)
			end
		end)
		choices[option.Id] = button
	end
	local function refreshAccess()
		for id, button in choices do
			local active = ClientData.Get().HouseAccess == id
			local color = if active then Theme.Colors.TextOnColor else Theme.Colors.Text
			button.BackgroundColor3 = if active then Theme.Colors.Secondary else Theme.Colors.Surface
			;(button :: any).Title.TextColor3 = color
			;(button :: any).Info.TextColor3 = color
		end
	end
	refreshAccess()
	maid:Add(ClientData.OnChanged("HouseAccess", refreshAccess))

	UIKit.Text({ Style = "Heading", Text = "Deine Einrichtungs-Helfer", Position = UDim2.fromOffset(0, 126), Parent = body })
	UIKit.Text({
		Style = "Small",
		Text = "Helfer dürfen in deinem Haus Möbel aus deinem Lager aufstellen, verschieben und einpacken. Die Möbel bleiben immer deine.",
		Position = UDim2.fromOffset(0, 152),
		Parent = body,
	})
	local list = UIKit.Scroll({ Position = UDim2.fromOffset(0, 178), Size = UDim2.new(1, 0, 1, -178), Parent = body })
	UIKit.List({ Padding = UDim.new(0, 6) }).Parent = list
	local names: { [string]: string } = {}
	local function render()
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local editors = ClientData.Get().HouseEditors
		local ids: { string } = {}
		local online: { [string]: Player } = {}
		for _, other in Players:GetPlayers() do
			if other ~= player then
				online[tostring(other.UserId)] = other
				table.insert(ids, tostring(other.UserId))
			end
		end
		for id in editors do
			if not online[id] then
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			if (editors[a] == true) ~= (editors[b] == true) then
				return editors[a] == true
			end
			return a < b
		end)
		if #ids == 0 then
			UIKit.Text({
				Text = "Gerade ist niemand sonst hier. Sobald andere Spieler da sind, kannst du sie als Helfer eintragen.",
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, 0, 0, 80),
				Parent = list,
			})
		end
		for order, id in ids do
			local other = online[id]
			local row = UIKit.Panel({ Name = "Player_" .. id, Size = UDim2.new(1, 0, 0, 50), LayoutOrder = order, Radius = 12, Parent = list })
			local label = UIKit.Text({
				Text = if other then other.DisplayName else (names[id] or "Spieler " .. id) .. "  (nicht da)",
				FontFace = Theme.Fonts.Bold,
				Position = UDim2.fromOffset(16, 0),
				Size = UDim2.new(1, -230, 1, 0),
				Parent = row,
			})
			if not other and not names[id] then
				task.spawn(function()
					local ok, result = pcall(function()
						return Players:GetNameFromUserIdAsync(tonumber(id) :: number)
					end)
					if ok then
						names[id] = result
						label.Text = result .. "  (nicht da)"
					end
				end)
			end
			local isEditor = editors[id] == true
			UIKit.Button({
				Name = "Toggle",
				Text = if isEditor then "Entfernen" else "Als Helfer",
				TextSize = 16,
				Color = if isEditor then Theme.Colors.Danger else Theme.Colors.Success,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -5, 0.5, 0),
				Size = UDim2.fromOffset(150, 40),
				Parent = row,
				OnClick = function()
					Toast.Call("Housing_SetEditor", tonumber(id) :: number, not isEditor)
				end,
			})
		end
	end
	render()
	maid:Add(ClientData.OnChanged("HouseEditors", render))
	maid:Add(Players.PlayerAdded:Connect(render))
	maid:Add(Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if list.Parent then
				render()
			end
		end)
	end))
end

-- Visit -------------------------------------------------------------------------------------------

local function buildVisit(body: Frame, maid: Maid.Maid)
	UIKit.Text({ Style = "Heading", Text = "Häuser in dieser Stadt", Size = UDim2.new(1, -330, 0, 44), Parent = body })
	local list = UIKit.Scroll({ Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 1, -50), Parent = body })
	UIKit.List().Parent = list
	local alive = true
	maid:Add(function()
		alive = false
	end)
	local function render()
		local ok, houses = Toast.Call("Housing_List")
		if not alive then
			return
		end
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local count = 0
		for order, entry in if ok then houses else {} do
			if entry.OwnerId ~= player.UserId then
				count += 1
				local house = Houses[entry.HouseId]
				local closed = entry.Access == "Nobody"
				local row = UIKit.Panel({ Name = "Visit_" .. entry.OwnerId, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = order, Parent = list })
				UIKit.Text({ Text = entry.OwnerName, FontFace = Theme.Fonts.Bold, TextSize = 19, Position = UDim2.fromOffset(18, 9), Size = UDim2.new(1, -220, 0, 24), Parent = row })
				local access = if closed
					then "🔒 geschlossen"
					elseif entry.IsEditor then "🛋️ du bist Helfer"
					elseif entry.Access == "Friends" then "💛 nur Freunde"
					else "🌍 offen für alle"
				UIKit.Text({
					Style = "Small",
					Text = `{if house then house.Name else "Haus"}   ·   {access}   ·   👥 {entry.Guests}`,
					Position = UDim2.fromOffset(18, 34),
					Size = UDim2.new(1, -220, 0, 20),
					Parent = row,
				})
				local button = UIKit.Button({
					Name = "Go",
					Text = "Besuchen",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -8, 0.5, 0),
					Size = UDim2.fromOffset(150, 46),
					Parent = row,
					OnClick = function()
						if Toast.Call("Housing_Visit", entry.OwnerId) then
							MenuController.Close()
						end
					end,
				})
				UIKit.SetEnabled(button, not closed, Theme.Colors.Secondary)
			end
		end
		if count == 0 then
			UIKit.Text({
				Text = "Noch keine Nachbarn da. Lade Freunde in deine Stadt ein!",
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, 0, 0, 100),
				Parent = list,
			})
		end
	end
	UIKit.Button({
		Text = "🏠 Nach Hause",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(170, 42),
		Parent = body,
		OnClick = goHome,
	})
	UIKit.Button({
		Text = "Neu laden",
		Color = Theme.Colors.Secondary,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -180, 0, 0),
		Size = UDim2.fromOffset(130, 42),
		Parent = body,
		OnClick = render,
	})
	task.spawn(render)
end

-- Menu --------------------------------------------------------------------------------------------

local BUILDERS: { [string]: TabBuilder } = { Houses = buildHouses, Design = buildDesign, Access = buildAccess, Visit = buildVisit }

local function open(content: Frame, maid: any, args: any?)
	EconomyController.HeaderBalance(content, maid)
	selectedHouse = nil
	local body = UIKit.New("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 1, -52),
		Parent = content,
	})
	local tabMaid = maid:Add(Maid.new())
	local first = if type(args) == "table" and BUILDERS[args.Tab] then args.Tab else "Houses"
	local ready = false
	local _, select = UIKit.Tabs({ Parent = content }, {
		{ Id = "Houses", Text = "🏠 Meine Häuser" },
		{ Id = "Design", Text = "🖌️ Wände & Böden" },
		{ Id = "Access", Text = "🔑 Besuch & Helfer" },
		{ Id = "Visit", Text = "🚶 Besuchen" },
	}, function(id)
		if not ready then
			return -- Tabs selects the first tab on creation; the wanted one follows below
		end
		tabMaid:Clean()
		body:ClearAllChildren()
		BUILDERS[id](body, tabMaid)
	end)
	ready = true
	select(first)
end

local Menu = {}

function Menu.Init()
	MenuController.Register({ Name = "Housing", Title = "Mein Zuhause", Icon = "🏠", Size = Vector2.new(1000, 640), Open = open })
end

return Menu
