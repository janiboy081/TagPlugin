--!strict
--[[
	Permanent interface: currency (upper right), buttons below it, backpack and hotbar at the bottom.
	Hidden while the LocalPlayer attribute "TitleScreen" is true; buttons and hotbar also while "Driving" or
	"Decorating" is true, because those modes show their own controls there.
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
local Hotbar = require(Client.Hud.Hotbar)
local MenuController = require(Client.MenuController)
local SideBar = require(Client.Hud.SideBar)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)

local BADGE_KEYS = { "Quests", "Achievements", "Daily", "Stats", "Journal", "Pets", "EquippedPets", "Houses", "Vehicles", "Inventory", "Incubator" }
local BADGE_INTERVAL = 15 -- playtime rewards become ready without a data change
local NUMBER_KEYS = { "One", "Two", "Three", "Four", "Five" }

local HudController = {}
local localPlayer = Players.LocalPlayer

local shortcuts: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.B] = "Backpack",
	[Enum.KeyCode.M] = "Map",
	[Enum.KeyCode.Tab] = "Profile",
	[Enum.KeyCode.DPadUp] = "Main",
}
local slotKeys: { [Enum.KeyCode]: number } = {}
for i, name in NUMBER_KEYS do
	slotKeys[(Enum.KeyCode :: any)[name]] = i
end

local function busy(): boolean
	return localPlayer:GetAttribute("Driving") == true or localPlayer:GetAttribute("Decorating") == true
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
	local hotbar = Hotbar.Build(root)
	local side, setBadge = SideBar.Build(root)

	local function updateVisibility()
		gui.Enabled = localPlayer:GetAttribute("TitleScreen") ~= true
		hotbar.Visible = not busy()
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
		setBadge("Tasks", Badges.Tasks(data))
		setBadge("Daily", Badges.Daily(data, workspace:GetServerTimeNow()))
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
		if processed or busy() or not gui.Enabled then
			return
		end
		local menu, slot = shortcuts[input.KeyCode], slotKeys[input.KeyCode]
		if menu then
			MenuController.Toggle(menu)
		elseif slot then
			Hotbar.Use(slot)
		end
	end)

	local function applyDetail()
		Lighting.GlobalShadows = not Settings.Read(ClientData.Get().Settings, "LowDetail")
	end
	applyDetail()
	ClientData.OnChanged("Settings", applyDetail)
end

return HudController
