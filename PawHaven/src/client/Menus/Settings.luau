--!strict
-- Settings. Sliders are heard at once and saved shortly after the last movement.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local MenuController = require(Client.MenuController)
local SoundController = require(Client.Controllers.SoundController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(Client.Hud.Widgets)

local ORDER = {
	"Music", "Sfx", "Role", "ItemTips", "NeedRewards", "JournalNews", "TradeRequests", "TradeSuggestions", "ShowOtherPets", "NameTags", "LowDetail", "AutoDetail",
}
local TOP = 54
local ROW, GAP = 68, 8
local SAVE_DELAY = 0.4

local Menu = {}

local function open(content: Frame, maid: any)
	local pending: { [string]: number } = {}
	local version = 0
	local setters: { [string]: (any) -> () } = {}

	local function flush()
		local values = pending
		pending = {}
		for key, value in values do
			task.spawn(Toast.Call, "Settings_Set", key, value)
		end
	end
	maid:Add(flush) -- closing the window right after a change must not lose it
	local function saveLater(key: string, value: number)
		pending[key] = value
		version += 1
		local mine = version
		task.delay(SAVE_DELAY, function()
			if mine == version then
				flush()
			end
		end)
	end
	local function saveNow(key: string, value: any)
		if not Toast.Call("Settings_Set", key, value) and content.Parent then
			setters[key](Settings.Read(ClientData.Get().Settings, key)) -- back to the stored value
		end
	end

	local rows: { [string]: Frame } = {}
	local used: { [string]: number } = {}
	for _, key in ORDER do
		local def = Settings.Defs[key]
		local index = used[def.Category] or 0
		used[def.Category] = index + 1
		local row = UIKit.Panel({
			Name = key, Position = UDim2.fromOffset(0, TOP + index * (ROW + GAP)), Size = UDim2.new(1, 0, 0, ROW), Parent = content,
		})
		Widgets.Disc(def.Icon, Theme.Colors.SurfaceAlt, 48, { Position = UDim2.fromOffset(14, 10), Parent = row })
		UIKit.Text({ Style = "Heading", TextSize = 19, Text = def.Name, Position = UDim2.fromOffset(76, 10), Size = UDim2.new(1, -470, 0, 24), Parent = row })
		UIKit.Text({ Style = "Small", Text = def.Hint, Position = UDim2.fromOffset(76, 36), Size = UDim2.new(1, -470, 0, 20), Parent = row })
		local value = Settings.Read(ClientData.Get().Settings, key)
		local place = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Parent = row } :: { [string]: any }
		local _, set: any
		if def.Kind == "Number" then
			place.Size = UDim2.fromOffset(370, 44)
			_, set = Widgets.Slider(place, maid, value, function(new)
				SoundController.Preview(key, new)
				saveLater(key, new)
			end)
		elseif def.Kind == "Boolean" then
			place.Size = UDim2.fromOffset(70, 40)
			_, set = UIKit.Toggle(place, value, function(new)
				task.spawn(saveNow, key, new)
			end)
		else
			place.Size = UDim2.fromOffset(370, 48)
			_, set = Widgets.Choice(place, def.Options :: any, value, function(new)
				task.spawn(saveNow, key, new)
			end)
		end
		setters[key] = set
		rows[key] = row
	end

	local stuck = UIKit.Button({
		Text = "🧭 Ich stecke fest", Color = Theme.Colors.Secondary, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, TOP + used.General * (ROW + GAP) + 6), Size = UDim2.fromOffset(240, 44), Parent = content,
		OnClick = function()
			if Toast.Call("World_Unstuck") then
				MenuController.Close()
			end
		end,
	})

	local function show(category: string)
		for key, row in rows do
			row.Visible = Settings.Defs[key].Category == category
		end
		stuck.Visible = category == "General"
	end
	Widgets.Choice({ Name = "Categories", Size = UDim2.new(1, 0, 0, 46), Parent = content }, Settings.Categories, "General", show)
	show("General")

	maid:Add(ClientData.OnChanged("Settings", function(saved, key: string?)
		if key and setters[key] and pending[key] == nil then
			setters[key](Settings.Read(saved, key))
		end
	end))
end

function Menu.Init()
	MenuController.Register({ Name = "Settings", Title = "Einstellungen", Icon = "⚙️", Size = Vector2.new(820, 440), Open = open })
end

return Menu
