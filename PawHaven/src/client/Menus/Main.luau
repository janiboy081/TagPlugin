--!strict
-- Main menu: player card with level and quick settings, and tiles that lead to every other menu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Roles = require(ReplicatedStorage.Shared.Config.Roles)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Client = script.Parent.Parent
local Badges = require(Client.Hud.Badges)
local ClientData = require(Client.ClientData)
local EmoteController = require(Client.Controllers.EmoteController)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(Client.Hud.Widgets)

local PETS, HOME, SHOPS, MORE = Color3.fromRGB(255, 122, 89), Color3.fromRGB(78, 190, 112), Color3.fromRGB(250, 183, 62), Color3.fromRGB(66, 150, 245)
local TILES: { { Menu: string, Text: string, Icon: string, Color: Color3 } } = {
	{ Menu = "Inventory", Text = "Haustiere", Icon = "🐾", Color = PETS },
	{ Menu = "Journal", Text = "Sammelbuch", Icon = "📖", Color = PETS },
	{ Menu = "Fusion", Text = "Neon-Fusion", Icon = "✨", Color = PETS },
	{ Menu = "Tasks", Text = "Aufgaben", Icon = "📋", Color = PETS },
	{ Menu = "Daily", Text = "Geschenk", Icon = "🎁", Color = PETS },
	{ Menu = "Housing", Text = "Haus", Icon = "🏠", Color = HOME },
	{ Menu = "Vehicles", Text = "Fahrzeuge", Icon = "🚗", Color = HOME },
	{ Menu = "Trade", Text = "Handeln", Icon = "🤝", Color = HOME },
	{ Menu = "TradeHistory", Text = "Verlauf", Icon = "📜", Color = HOME },
	{ Menu = "Map", Text = "Karte", Icon = "🗺️", Color = HOME },
	{ Menu = "EggShop", Text = "Eierladen", Icon = "🥚", Color = SHOPS },
	{ Menu = "PetShop", Text = "Tierhandlung", Icon = "🐶", Color = SHOPS },
	{ Menu = "Shop", Text = "Supermarkt", Icon = "🛒", Color = SHOPS },
	{ Menu = "FurnitureShop", Text = "Möbelhaus", Icon = "🛋️", Color = SHOPS },
	{ Menu = "VehicleShop", Text = "Autohaus", Icon = "🔑", Color = SHOPS },
	{ Menu = "Premium", Text = "Premium", Icon = "💎", Color = MORE },
	{ Menu = "Profile", Text = "Profil", Icon = "👤", Color = MORE },
	{ Menu = "Settings", Text = "Optionen", Icon = "⚙️", Color = MORE },
	{ Menu = "@Emotes", Text = "Emotes", Icon = "😀", Color = MORE },
}
local QUICK = { { Key = "Music", Text = "🎵 Musik" }, { Key = "Sfx", Text = "🔔 Geräusche" }, { Key = "ShowOtherPets", Text = "🐾 Andere Tiere" } }
local COLUMNS, TILE, GAP = 5, Vector2.new(128, 119), 10

local Menu = {}

local function playerCard(content: Frame, maid: any)
	local player = Players.LocalPlayer
	local card = UIKit.Panel({ Name = "PlayerCard", Size = UDim2.new(0, 270, 1, 0), Parent = content })
	Widgets.Avatar(player.UserId, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(104, 104), Parent = card })
	UIKit.Text({
		Style = "Heading", Text = player.DisplayName, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(12, 126), Size = UDim2.new(1, -24, 0, 28), Parent = card,
	})
	local levelBar: Frame? = nil
	local function renderLevel()
		if levelBar then
			levelBar:Destroy()
		end
		local data = ClientData.Get()
		local level, progress = Roles.Level(data)
		levelBar = Widgets.LevelBar(
			{ Position = UDim2.fromOffset(16, 162), Size = UDim2.new(1, -32, 0, 40), Parent = card },
			Settings.Read(data.Settings, "Role"), level, progress
		)
	end
	renderLevel()

	local setters: { [string]: (boolean) -> () } = {}
	for i, quick in QUICK do
		local y = 222 + (i - 1) * 50
		UIKit.Text({ Text = quick.Text, FontFace = Theme.Fonts.Bold, Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -100, 0, 40), Parent = card })
		local def = Settings.Defs[quick.Key]
		local function isOn(): boolean
			local value = Settings.Read(ClientData.Get().Settings, quick.Key)
			return if def.Kind == "Number" then value > 0 else value
		end
		local _, set = UIKit.Toggle({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, y), Size = UDim2.fromOffset(66, 40), Parent = card }, isOn(), function(on)
			local value: any = if def.Kind == "Number" then (if on then def.Default else 0) else on
			task.spawn(function()
				if not Toast.Call("Settings_Set", quick.Key, value) and card.Parent then
					setters[quick.Key](isOn())
				end
			end)
		end)
		setters[quick.Key] = set
		maid:Add(ClientData.OnChanged("Settings", function(_, key)
			if key == quick.Key then
				set(isOn())
			end
		end))
	end
	UIKit.Button({
		Text = "Mein Profil", Color = Theme.Colors.Secondary, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -68),
		Size = UDim2.new(1, -32, 0, 44), Parent = card, OnClick = function()
			MenuController.Open("Profile")
		end,
	})
	UIKit.Button({
		Text = "Alle Einstellungen", Color = Theme.Colors.SurfaceAlt, TextColor3 = Theme.Colors.Text, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16), Size = UDim2.new(1, -32, 0, 44), Parent = card, OnClick = function()
			MenuController.Open("Settings")
		end,
	})
	return renderLevel
end

local function open(content: Frame, maid: any)
	local renderLevel = playerCard(content, maid)
	local grid = UIKit.New("Frame", {
		Name = "Tiles", BackgroundTransparency = 1, Position = UDim2.fromOffset(286, 0), Size = UDim2.new(1, -286, 1, 0), Parent = content,
	})
	local badges: { [string]: (number) -> () } = {}
	for i, tile in TILES do
		local column, row = (i - 1) % COLUMNS, (i - 1) // COLUMNS
		local button = UIKit.New("TextButton", {
			Name = tile.Menu, Text = "", AutoButtonColor = false, BackgroundColor3 = Widgets.Tint(tile.Color, 0.8),
			Position = UDim2.fromOffset(column * (TILE.X + GAP), row * (TILE.Y + GAP)), Size = UDim2.fromOffset(TILE.X, TILE.Y), Parent = grid,
		}, { UIKit.Corner(Theme.Corner.Card) }) :: TextButton
		Widgets.Disc(tile.Icon, tile.Color, 60, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Parent = button })
		UIKit.Text({
			Text = tile.Text, FontFace = Theme.Fonts.Bold, TextSize = 16, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(4, 84), Size = UDim2.new(1, -8, 0, 22), Parent = button,
		})
		UIKit.Interactive(button)
		button.Activated:Connect(function()
			if tile.Menu == "@Emotes" then
				EmoteController.Open()
			else
				MenuController.Open(tile.Menu)
			end
		end)
		badges[tile.Menu] = Widgets.Badge(button, UDim2.new(1, -16, 0, 16))
	end

	local scheduled = false
	local function refresh()
		scheduled = false
		if not content.Parent then
			return
		end
		local data = ClientData.Get()
		badges.Tasks(Badges.Tasks(data))
		badges.Daily(Badges.Daily(data, workspace:GetServerTimeNow()))
		renderLevel()
	end
	refresh()
	for _, key in { "Quests", "Achievements", "Daily", "Stats", "Journal", "Settings" } do
		maid:Add(ClientData.OnChanged(key, function()
			if not scheduled then
				scheduled = true
				task.delay(0.1, refresh)
			end
		end))
	end
end

function Menu.Init()
	MenuController.Register({ Name = "Main", Title = "Menü", Icon = "🐾", Size = Vector2.new(1010, 600), Open = open })
end

return Menu
