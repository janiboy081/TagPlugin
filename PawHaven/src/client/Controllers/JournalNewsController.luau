--!strict
-- Full-screen message "collection book updated" for new species. Waits until nothing else is on the screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local ClientData = require(Client.ClientData)
local HatchController = require(script.Parent.HatchController)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local PetInfo = require(Client.UI.Pet.PetInfo)
local Pets = require(Shared.Config.Pets)
local Settings = require(Shared.Config.Settings)
local TableUtil = require(Shared.Util.TableUtil)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)

local MAX_CARDS = 5
local CARD = Vector2.new(190, 230)

local JournalNewsController = {}

local player = Players.LocalPlayer
local known: { [string]: boolean } = {}
local queue: { string } = {}
local waiting = false
local shown: ScreenGui? = nil

local function close()
	if shown then
		shown:Destroy()
		shown = nil
	end
end

local function show(ids: { string })
	local gui, root = UIKit.Screen("JournalNews", Theme.Layer.Dialog)
	shown = gui
	local shade = UIKit.New("Frame", {
		Name = "Shade", Active = true, BackgroundColor3 = Theme.Colors.Shade, BackgroundTransparency = 1, Position = UDim2.fromScale(-0.5, -0.5),
		Size = UDim2.fromScale(2, 2), Parent = root,
	})
	UIKit.Tween(shade, Theme.Tween.Normal, { BackgroundTransparency = 0.25 })
	local page = UIKit.New("Frame", {
		Name = "Page", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1100, 480), Parent = root,
	})
	UIKit.Text({
		Name = "Headline", Text = "📖  Sammelbuch aktualisiert!", FontFace = Theme.Fonts.Title, TextSize = 38, TextColor3 = Theme.Colors.TextOnColor,
		TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 50), Parent = page,
	})
	local total = TableUtil.Count(Pets)
	UIKit.Text({
		Name = "Progress", Text = `Du kennst jetzt {TableUtil.Count(ClientData.Get().Journal)} von {total} Tierarten.`, TextSize = 19,
		TextColor3 = Theme.Colors.TextOnColor, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 28),
		Parent = page,
	})
	local cards = math.min(#ids, MAX_CARDS)
	local left = 550 - (cards * (CARD.X + 14) - 14) / 2
	for i = 1, cards do
		local rarity = PetInfo.Rarity(ids[i])
		local card = UIKit.Panel({
			Name = "New_" .. ids[i], Stroke = rarity.Color, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(left + (i - 1) * (CARD.X + 14) + CARD.X / 2, 106 + CARD.Y / 2), Size = UDim2.fromOffset(CARD.X, CARD.Y), Parent = page,
		})
		local art = UIKit.Panel({
			BackgroundColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.72), Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 148),
			Radius = 12, Parent = card,
		})
		UIKit.ModelView({ Parent = art }, ModelPreview.For(ids[i], { Age = 4 }), true)
		UIKit.Text({
			Text = Pets[ids[i]].Name, FontFace = Theme.Fonts.Title, TextSize = 19, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(8, 166), Size = UDim2.new(1, -16, 0, 26), Parent = card,
		})
		UIKit.Text({
			Text = rarity.Name, FontFace = Theme.Fonts.Bold, TextSize = 15, TextColor3 = rarity.Color:Lerp(Theme.Colors.Text, 0.25),
			TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(8, 194), Size = UDim2.new(1, -16, 0, 22), Parent = card,
		})
		local scale = UIKit.New("UIScale", { Scale = 0, Parent = card })
		task.delay(0.15 * i, function()
			if card.Parent then
				UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
			end
		end)
	end
	if #ids > cards then
		UIKit.Text({
			Name = "More", Text = `und {#ids - cards} weitere`, FontFace = Theme.Fonts.Bold, TextColor3 = Theme.Colors.TextOnColor,
			TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 346), Size = UDim2.new(1, 0, 0, 26), Parent = page,
		})
	end
	UIKit.Button({
		Name = "Look", Text = "Ansehen", Color = Theme.Colors.Secondary, Position = UDim2.fromOffset(350, 388), Size = UDim2.fromOffset(190, 54), Parent = page,
		OnClick = function()
			close()
			MenuController.Open("Journal")
		end,
	})
	UIKit.Button({
		Name = "Done", Text = "Fertig", Color = Theme.Colors.Success, Position = UDim2.fromOffset(560, 388), Size = UDim2.fromOffset(190, 54), Parent = page,
		OnClick = close,
	})
end

local function free(): boolean
	return shown == nil and MenuController.Current() == nil and not HatchController.IsPlaying() and not player:GetAttribute("TitleScreen")
		and not player:GetAttribute("Driving") and not player:GetAttribute("Decorating")
end

local function waitAndShow()
	if waiting then
		return
	end
	waiting = true
	task.spawn(function()
		repeat
			task.wait(1)
		until free()
		waiting = false
		local ids = queue
		queue = {}
		if #ids > 0 and Settings.Read(ClientData.Get().Settings, "JournalNews") then
			show(ids)
		end
	end)
end

function JournalNewsController.Start()
	for petId in ClientData.Get().Journal do
		known[petId] = true
	end
	ClientData.OnChanged("Journal", function(journal)
		for petId in journal do
			if not known[petId] and Pets[petId] then
				known[petId] = true
				table.insert(queue, petId)
				waitAndShow()
			end
		end
	end)
	-- never on top of a window that somebody else opens (a trade, for example)
	MenuController.Changed:Connect(function(open)
		if open then
			close()
		end
	end)
end

return JournalNewsController
