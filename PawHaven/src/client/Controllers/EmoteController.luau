--!strict
--[[
	Emote wheel (key G or the button in the HUD). Emotes are the animations of Roblox' default Animate script; they
	replicate by themselves because the player owns the character. Emoji bubbles go through the server.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Emotes = require(ReplicatedStorage.Shared.Config.Emotes)
local Net = require(ReplicatedStorage.Shared.Net)
local MenuController = require(script.Parent.Parent.MenuController)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.Toast)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local SoundController = require(script.Parent.SoundController)

local WHEEL = 430
local BUTTON = 90
local EMOJI = 48

local EmoteController = {}
local open: ScreenGui? = nil
local bubbles: { [number]: BillboardGui } = {}
local localPlayer = Players.LocalPlayer

function EmoteController.IsOpen(): boolean
	return open ~= nil
end

function EmoteController.Close()
	if open then
		open:Destroy()
		open = nil
	end
end

-- True if the animation started.
function EmoteController.PlayEmote(id: string): boolean
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return false
	end
	-- The Animate script knows the built-in names; the Humanoid only those of the avatar's emote list.
	local animate = character:FindFirstChild("Animate")
	local bindable = animate and animate:FindFirstChild("PlayEmote")
	local ok, played = pcall(function(): any
		if bindable and bindable:IsA("BindableFunction") then
			return bindable:Invoke(id)
		end
		return humanoid:PlayEmoteAsync(id)
	end)
	return ok and played == true
end

local function chooseEmote(emote: Emotes.Emote)
	EmoteController.Close()
	if not EmoteController.PlayEmote(emote.Id) then
		Toast.Show("Bleib kurz stehen, dann klappt es.", "info")
	end
end

function EmoteController.Open()
	if open or localPlayer:GetAttribute("TitleScreen") then
		return
	end
	MenuController.Close()
	local gui, root = UIKit.Screen("EmoteWheel", Theme.Layer.Menu)
	open = gui
	UIKit.New("TextButton", {
		Name = "Backdrop", Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Colors.Shade, BackgroundTransparency = 0.65,
		Position = UDim2.fromScale(-0.5, -0.5), Size = UDim2.fromScale(2, 2), Parent = root,
	}).Activated:Connect(EmoteController.Close)

	local holder = UIKit.New("Frame", {
		Name = "Holder", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WHEEL + 60, WHEEL + 14 + 64), Parent = root,
	})
	local wheel = UIKit.Panel({
		Name = "Wheel", BackgroundColor3 = Theme.Colors.Background, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(WHEEL, WHEEL), Radius = Theme.Corner.Pill, Parent = holder,
	})
	UIKit.Stroke(Theme.Colors.Shade, 3, 0.86).Parent = wheel
	local count = #Emotes.Animations
	for i, emote in Emotes.Animations do
		local angle = (i - 1) / count * math.pi * 2 - math.pi / 2
		local radius = WHEEL / 2 - BUTTON / 2 - 14
		local button = UIKit.New("TextButton", {
			Name = emote.Id, Text = "", AutoButtonColor = false,
			BackgroundColor3 = Color3.fromHSV((i - 1) / count, 0.22, 1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(angle) * radius, 0.5, math.sin(angle) * radius),
			Size = UDim2.fromOffset(BUTTON, BUTTON), Parent = wheel,
		}, { UIKit.Corner(Theme.Corner.Pill) }) :: TextButton
		UIKit.Text({ Text = emote.Icon, TextSize = 36, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 42), Parent = button })
		UIKit.Text({
			Text = emote.Name, FontFace = Theme.Fonts.Bold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 18), Parent = button,
		})
		UIKit.Interactive(button)
		button.Activated:Connect(function()
			chooseEmote(emote)
		end)
	end
	UIKit.Button({
		Name = "CloseWheel", Text = "✕", TextSize = 24, Color = Theme.Colors.Danger, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(64, 64), Parent = wheel, OnClick = EmoteController.Close,
	})

	local row = UIKit.Panel({
		Name = "Emojis", BackgroundColor3 = Theme.Colors.Background, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(#Emotes.Emojis * (EMOJI + 6) + 22, 64), Radius = 32, Parent = holder,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6),
		}),
	})
	for i, emoji in Emotes.Emojis do
		local button = UIKit.New("TextButton", {
			Name = emoji.Id, Text = emoji.Icon, TextSize = 30, FontFace = Theme.Fonts.Body, TextColor3 = Theme.Colors.Text,
			AutoButtonColor = false, BackgroundColor3 = Theme.Colors.SurfaceAlt, Size = UDim2.fromOffset(EMOJI, EMOJI), LayoutOrder = i, Parent = row,
		}, { UIKit.Corner(Theme.Corner.Pill) }) :: TextButton
		UIKit.Interactive(button)
		button.Activated:Connect(function()
			EmoteController.Close()
			Net.Send("Emote_Emoji", emoji.Id)
		end)
	end
	local scale = UIKit.New("UIScale", { Scale = 0.7, Parent = holder })
	UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
end

function EmoteController.Toggle()
	if open then
		EmoteController.Close()
	else
		EmoteController.Open()
	end
end

local function showBubble(userId: number, emojiId: string)
	local player = Players:GetPlayerByUserId(userId)
	local emoji = Emotes.Find(Emotes.Emojis, emojiId)
	local head = player and player.Character and player.Character:FindFirstChild("Head")
	if not emoji or not head or not head:IsA("BasePart") then
		return
	end
	if bubbles[userId] then
		bubbles[userId]:Destroy()
	end
	local gui = UIKit.New("BillboardGui", {
		Name = "EmojiBubble", Adornee = head, Size = UDim2.fromOffset(72, 72), StudsOffset = Vector3.new(0, 4.6, 0),
		LightInfluence = 0, MaxDistance = Emotes.BubbleRange, ResetOnSpawn = false, Parent = localPlayer:WaitForChild("PlayerGui"),
	}) :: BillboardGui
	bubbles[userId] = gui
	local panel = UIKit.Panel({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(62, 62),
		Radius = Theme.Corner.Pill, Stroke = Theme.Colors.Secondary, Parent = gui,
	})
	UIKit.Text({ Text = emoji.Icon, TextSize = 36, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = panel })
	local scale = UIKit.New("UIScale", { Scale = 0.3, Parent = panel })
	UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
	if userId == localPlayer.UserId then
		SoundController.Play("Pop")
	end
	task.delay(Emotes.BubbleSeconds, function()
		gui:Destroy()
		if bubbles[userId] == gui then
			bubbles[userId] = nil
		end
	end)
end

function EmoteController.Start()
	Net.Listen("Emote_Bubble", showBubble)
	MenuController.Changed:Connect(function(name: string?)
		if name then
			EmoteController.Close()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.G and not localPlayer:GetAttribute("Decorating") then
			EmoteController.Toggle()
		end
	end)
end

return EmoteController
