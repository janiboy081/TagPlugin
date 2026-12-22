--!strict
-- Player profile. args { UserId: number? }: own profile or that of any player on this server. The data is always
-- the public snapshot of the server (Profile_Get), so everybody sees exactly the same.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Roles = require(ReplicatedStorage.Shared.Config.Roles)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(Client.Hud.Widgets)

local LIST_WIDTH = 210
local CARD = Vector2.new(116, 158)
local MAX_CARDS = 6

local Menu = {}

-- Name, icon and number of tiers of an achievement; nil if the config does not know it.
local function achievementInfo(id: string): (string?, string?)
	local module = ReplicatedStorage.Shared.Config:FindFirstChild("Achievements")
	local ok, info = pcall(function()
		return (require :: any)(module).List[id]
	end)
	if ok and info then
		return info.Name, info.Icon
	end
	return nil, nil
end

local function chips(parent: Instance, title: string, entries: { string }, empty: string, x: number, width: number, y: number)
	local panel = UIKit.Panel({ Name = title, Position = UDim2.fromOffset(x, y), Size = UDim2.new(0, width, 1, -y), Parent = parent })
	UIKit.Text({ Style = "Heading", TextSize = 17, Text = title, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 22), Parent = panel })
	if #entries == 0 then
		UIKit.Text({ Text = empty, TextSize = 15, TextColor3 = Theme.Colors.TextSoft, Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 1, -42), Parent = panel })
		return
	end
	local scroll = UIKit.Scroll({ Position = UDim2.fromOffset(8, 32), Size = UDim2.new(1, -12, 1, -36), Parent = panel })
	UIKit.New("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll,
	})
	for i, text in entries do
		local chip = UIKit.Text({
			Text = text, FontFace = Theme.Fonts.Bold, TextSize = 14, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundTransparency = 0, BackgroundColor3 = Theme.Colors.SurfaceAlt, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 28), LayoutOrder = i, Parent = scroll,
		})
		UIKit.Corner(Theme.Corner.Pill).Parent = chip
		UIKit.Padding(0, 12).Parent = chip
	end
end

local function header(body: Frame, profile: any, isOwn: boolean)
	local info = Roles.Get(profile.Role)
	local card = UIKit.Panel({ Name = "Header", BackgroundColor3 = Widgets.Tint(info.Color, 0.8), Size = UDim2.new(1, 0, 0, 104), Parent = body })
	Widgets.Avatar(profile.UserId, { Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(84, 84), Parent = card })
	UIKit.Text({
		Style = "Title", TextSize = 25, Text = profile.DisplayName, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(112, 14), Size = UDim2.new(1, -420, 0, 32), Parent = card,
	})
	Widgets.LevelBar({ Position = UDim2.fromOffset(112, 52), Size = UDim2.new(1, -420, 0, 40), Parent = card }, profile.Role, profile.Level, profile.LevelProgress)
	local actions: { { Text: string, Color: Color3, Menu: string, Args: any } } = if isOwn
		then { { Text = "Rolle ändern", Color = Theme.Colors.Secondary, Menu = "Settings", Args = nil }, { Text = "Sammelbuch", Color = Theme.Colors.Primary, Menu = "Journal", Args = nil } }
		else {
			{ Text = "Handeln", Color = Theme.Colors.Gems, Menu = "Trade", Args = { UserId = profile.UserId } },
			{ Text = "Besuchen", Color = Theme.Colors.Success, Menu = "Housing", Args = { VisitUserId = profile.UserId } },
		}
	for i, action in actions do
		UIKit.Button({
			Text = action.Text, Color = action.Color, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16 - (i - 1) * 142, 0.5, 0),
			Size = UDim2.fromOffset(134, 48), Parent = card, OnClick = function()
				MenuController.Open(action.Menu, action.Args)
			end,
		})
	end
end

local function petRow(body: Frame, profile: any, isOwn: boolean)
	local panel = UIKit.Panel({ Name = "Pets", Position = UDim2.fromOffset(0, 192), Size = UDim2.new(1, 0, 0, 206), Parent = body })
	UIKit.Text({ Style = "Heading", TextSize = 17, Text = "Unterwegs mit und Lieblinge", Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 22), Parent = panel })
	local shown: { any } = {}
	for _, pet in profile.Equipped do
		table.insert(shown, { Pet = pet, Tag = "🐾 dabei" })
	end
	for _, pet in profile.Favorites do
		if #shown < MAX_CARDS then
			table.insert(shown, { Pet = pet, Tag = "⭐ Liebling" })
		end
	end
	if #shown == 0 then
		UIKit.Text({
			Text = if isOwn
				then "Noch leer. Markiere Tiere im Inventar als Favorit oder nimm eins mit - dann sieht man sie hier."
				else "Hier ist noch kein Tier zu sehen.",
			TextColor3 = Theme.Colors.TextSoft, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(60, 70), Size = UDim2.new(1, -120, 0, 60), Parent = panel,
		})
		return
	end
	for i, entry in shown do
		local pet = entry.Pet
		if Catalog.Get(pet.Id) then
			UIKit.ItemCard({
				Id = pet.Id, Kind = pet.Kind, Age = pet.Age, Title = pet.Name, Subtitle = `{entry.Tag} · Lv. {pet.Level}`,
				Props = { Name = "Card" .. i, Position = UDim2.fromOffset(14 + (i - 1) * (CARD.X + 10), 36), Size = UDim2.fromOffset(CARD.X, CARD.Y), Parent = panel },
			})
		end
	end
end

local function render(body: Frame, profile: any)
	body:ClearAllChildren()
	local isOwn = profile.UserId == Players.LocalPlayer.UserId
	header(body, profile, isOwn)

	local tiers = 0
	local achievements: { string } = {}
	for id, tier in profile.Achievements do
		tiers += tier
		local name, icon = achievementInfo(id)
		if name then
			table.insert(achievements, `{icon} {name}{if tier > 1 then " " .. string.rep("I", math.min(tier, 5)) else ""}`)
		end
	end
	table.sort(achievements)
	local houses: { string } = {}
	for _, id in profile.Houses do
		local entry = Catalog.Get(id)
		if entry then
			table.insert(houses, (if id == profile.ActiveHouse then "🔑 " else "🏠 ") .. entry.Name)
		end
	end

	local species = TableUtil.Count(Pets)
	local stats = {
		{ "🐾", Format.Short(profile.PetCount), "Haustiere" },
		{ "📖", `{profile.Discovered}/{species}`, "Entdeckt" },
		{ "💛", Format.Short(profile.Needs), "Umsorgt" },
		{ "🤝", Format.Short(profile.Trades), "Handel" },
		{ "🏆", tostring(tiers), "Erfolge" },
	}
	for i, stat in stats do
		local tile = UIKit.Panel({
			Name = stat[3], Position = UDim2.new((i - 1) / #stats, if i == 1 then 0 else 5, 0, 114), Size = UDim2.new(1 / #stats, if i == 1 or i == #stats then -5 else -10, 0, 68), Parent = body,
		})
		UIKit.Text({ Text = stat[1], TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, 38, 1, 0), Parent = tile })
		UIKit.Text({ Style = "Heading", TextSize = 20, Text = stat[2], TextWrapped = false, Position = UDim2.fromOffset(52, 12), Size = UDim2.new(1, -56, 0, 24), Parent = tile })
		UIKit.Text({ Style = "Small", Text = stat[3], TextWrapped = false, Position = UDim2.fromOffset(52, 36), Size = UDim2.new(1, -56, 0, 18), Parent = tile })
	end
	petRow(body, profile, isOwn)
	chips(body, "Erfolge", achievements, if isOwn then "Noch keine. Im Menü Aufgaben siehst du, was es zu holen gibt." else "Noch keine Erfolge.", 0, 500, 408)
	chips(body, "Häuser", houses, "Noch kein Haus.", 510, 290, 408)
end

local function open(content: Frame, maid: any, args: any?)
	local userId: number = if type(args) == "table" and type(args.UserId) == "number" then args.UserId else Players.LocalPlayer.UserId
	local body = UIKit.New("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(LIST_WIDTH + 12, 0), Size = UDim2.new(1, -LIST_WIDTH - 12, 1, 0), Parent = content }) :: Frame
	local listPanel = UIKit.Panel({ Name = "Players", Size = UDim2.new(0, LIST_WIDTH, 1, 0), Parent = content })
	local listTitle = UIKit.Text({ Style = "Heading", TextSize = 17, Text = "", Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 22), Parent = listPanel })
	local list = UIKit.Scroll({ Position = UDim2.fromOffset(4, 36), Size = UDim2.new(1, -8, 1, -42), Parent = listPanel })
	UIKit.List({ Padding = UDim.new(0, 6) }).Parent = list

	local request = 0
	local function load(quiet: boolean)
		request += 1
		local mine = request
		if not quiet then
			body:ClearAllChildren()
			UIKit.Text({ Text = "Einen Moment ...", TextColor3 = Theme.Colors.TextSoft, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromScale(0, 0.45), Parent = body })
		end
		local ok, result = Net.Call("Profile_Get", userId)
		if mine ~= request or not content.Parent then
			return -- another profile was chosen meanwhile
		end
		if ok then
			render(body, result)
		elseif not quiet then
			body:ClearAllChildren()
			UIKit.Text({ Text = tostring(result), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromScale(0, 0.4), Parent = body })
			UIKit.Button({
				Text = "Nochmal versuchen", Color = Theme.Colors.Secondary, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.4, 40),
				Size = UDim2.fromOffset(220, 46), Parent = body, OnClick = function()
					task.spawn(load, false)
				end,
			})
		end
	end

	local function renderList()
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local players = Players:GetPlayers()
		table.sort(players, function(a: Player, b: Player)
			if (a == Players.LocalPlayer) ~= (b == Players.LocalPlayer) then
				return a == Players.LocalPlayer
			end
			return string.lower(a.DisplayName) < string.lower(b.DisplayName)
		end)
		listTitle.Text = `Auf dem Server ({#players})`
		for i, player in players do
			local active = player.UserId == userId
			local row = UIKit.New("TextButton", {
				Name = "Player_" .. player.UserId, Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 52),
				BackgroundColor3 = if active then Widgets.Tint(Theme.Colors.Secondary, 0.7) else Theme.Colors.Background, Parent = list,
			}, { UIKit.Corner(14) }) :: TextButton
			Widgets.Avatar(player.UserId, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(40, 40), Parent = row })
			UIKit.Text({
				Text = player.DisplayName, FontFace = Theme.Fonts.Bold, TextSize = 15, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(54, 7), Size = UDim2.new(1, -60, 0, 20), Parent = row,
			})
			local stats = player:FindFirstChild("leaderstats")
			local petCount = stats and stats:FindFirstChild("Haustiere")
			UIKit.Text({
				Style = "Small", TextSize = 13, Text = `Lv. {player:GetAttribute("Level") or 1} · {if petCount and petCount:IsA("IntValue") then petCount.Value else 0} 🐾`,
				TextWrapped = false, Position = UDim2.fromOffset(54, 27), Size = UDim2.new(1, -60, 0, 18), Parent = row,
			})
			UIKit.Interactive(row)
			row.Activated:Connect(function()
				if userId ~= player.UserId then
					userId = player.UserId
					renderList()
					load(false)
				end
			end)
		end
	end
	renderList()
	maid:Add(Players.PlayerAdded:Connect(renderList))
	maid:Add(Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if content.Parent then
				renderList()
			end
		end)
	end))

	-- live refresh of the own profile, at most once per second
	local scheduled = false
	for _, key in { "Pets", "EquippedPets", "Achievements", "Houses", "ActiveHouse", "Settings", "Journal" } do
		maid:Add(ClientData.OnChanged(key, function()
			if not scheduled and userId == Players.LocalPlayer.UserId then
				scheduled = true
				task.delay(1, function()
					scheduled = false
					if content.Parent and userId == Players.LocalPlayer.UserId then
						load(true)
					end
				end)
			end
		end))
	end
	load(false)
end

function Menu.Init()
	MenuController.Register({ Name = "Profile", Title = "Profil", Icon = "👤", Size = Vector2.new(1062, 620), Open = open })
end

return Menu
