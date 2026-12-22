--!strict
--[[
	Permanent interface: currency (upper right), shortcuts below it, menu bar at the bottom.
	Hidden while the LocalPlayer attribute "TitleScreen" is true; the menu bar and the shortcuts also while
	"Driving" or "Decorating" is true, because those modes show their own controls there.
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Client = script.Parent.Parent
local Badges = require(Client.Hud.Badges)
local ClientData = require(Client.ClientData)
local Currency = require(Client.Hud.Currency)
local Dock = require(Client.Hud.Dock)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(Client.Hud.Widgets)
local EmoteController = require(script.Parent.EmoteController)

local BADGE_KEYS = { "Quests", "Achievements", "Daily", "Stats", "Journal", "Pets", "EquippedPets", "Houses", "Vehicles", "Inventory", "Incubator" }
local BADGE_INTERVAL = 15 -- playtime rewards become ready without a data change
local NUMBER_KEYS = { "One", "Two", "Three", "Four", "Five", "Six", "Seven" }

local HudController = {}
local localPlayer = Players.LocalPlayer

local shortcuts: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.M] = "Map",
	[Enum.KeyCode.Tab] = "Profile",
	[Enum.KeyCode.DPadUp] = "Main",
}
for i, item in Dock.Items do
	shortcuts[(Enum.KeyCode :: any)[NUMBER_KEYS[i]]] = item.Menu
end

local function busy(): boolean
	return localPlayer:GetAttribute("Driving") == true or localPlayer:GetAttribute("Decorating") == true
end

local function shortcutButton(parent: Frame, name: string, icon: string, color: Color3, order: number, onClick: () -> ()): (number) -> ()
	local button = UIKit.New("TextButton", {
		Name = name, Text = icon, TextSize = 28, FontFace = Theme.Fonts.Body, TextColor3 = Theme.Colors.Text, AutoButtonColor = false,
		BackgroundColor3 = color, Position = UDim2.fromOffset((order - 1) * 64, 0), Size = UDim2.fromOffset(54, 54), Parent = parent,
	}, { UIKit.Corner(Theme.Corner.Pill), UIKit.Stroke(Theme.Colors.Surface, 3) }) :: TextButton
	UIKit.Interactive(button)
	button.Activated:Connect(function()
		onClick()
	end)
	return Widgets.Badge(button, UDim2.new(1, -6, 0, 6))
end

function HudController.Start()
	-- The Roblox player list would cover the currency; the profile menu (Tab) lists the players instead.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	pcall(function()
		(localPlayer:WaitForChild("PlayerGui") :: any).ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end)

	local gui, root = UIKit.Screen("Hud", Theme.Layer.Hud)
	Currency.Build(root)
	local dock, setBadge = Dock.Build(root)
	local side = UIKit.New("Frame", {
		Name = "Shortcuts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 10 + Currency.Height + 12), Size = UDim2.fromOffset(118, 54), Parent = root,
	}) :: Frame
	local setDaily = shortcutButton(side, "Daily", "🎁", Widgets.Tint(Theme.Colors.Warning, 0.35), 1, function()
		MenuController.Toggle("Daily")
	end)
	shortcutButton(side, "Emotes", "😀", Widgets.Tint(Theme.Colors.Secondary, 0.35), 2, EmoteController.Toggle)

	local function updateVisibility()
		gui.Enabled = localPlayer:GetAttribute("TitleScreen") ~= true
		dock.Visible = not busy()
		side.Visible = not busy()
	end
	for _, name in { "TitleScreen", "Driving", "Decorating" } do
		localPlayer:GetAttributeChangedSignal(name):Connect(updateVisibility)
	end
	updateVisibility()

	-- Badges: many keys can change in one frame, so they are recounted once afterwards.
	local scheduled = false
	local function countBadges()
		scheduled = false
		local data = ClientData.Get()
		local tasks, daily = Badges.Tasks(data), Badges.Daily(data, workspace:GetServerTimeNow())
		setBadge("Tasks", tasks)
		setDaily(daily)
	end
	for _, key in BADGE_KEYS do
		ClientData.OnChanged(key, function()
			if not scheduled then
				scheduled = true
				task.delay(0.1, countBadges)
			end
		end)
	end
	countBadges()
	task.spawn(function()
		while true do
			task.wait(BADGE_INTERVAL)
			countBadges()
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		local menu = shortcuts[input.KeyCode]
		if menu and not processed and not busy() and gui.Enabled then
			MenuController.Toggle(menu)
		end
	end)

	local function applyDetail()
		Lighting.GlobalShadows = not Settings.Read(ClientData.Get().Settings, "LowDetail")
	end
	applyDetail()
	ClientData.OnChanged("Settings", applyDetail)
end

return HudController
