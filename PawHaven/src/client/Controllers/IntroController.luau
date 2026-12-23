--!strict
--[[
	Loading screen -> title screen -> (first visit) role choice -> game.
	LocalPlayer attribute "TitleScreen" is true from Init until the player enters the game; other HUD parts hide then.
	Any error on the way removes the title, so a broken intro can never lock a player out.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Roles = require(ReplicatedStorage.Shared.Config.Roles)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local DetailController = require(Client.Controllers.DetailController)
local MenuController = require(Client.MenuController)
local PetRun = require(Client.Hud.PetRun)
local Theme = require(Client.UI.Theme)
local Title = require(Client.Hud.Title)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(Client.Hud.Widgets)

local MIN_LOADING = 1.6
local MAX_LOADING = 8
local MAX_SAVE_WAIT = 4 -- entering the game does not wait longer for the role to be stored
local TIP_INTERVAL = 6
local STEPS = { "Die Stadt wacht auf …", "Die Laternen gehen an …", "Futternäpfe werden gefüllt …", "Dein Tier läuft dir entgegen …" }
local TIPS = {
	"Jedes erfüllte Bedürfnis bringt Geld und lässt dein Tier wachsen.",
	"Vier gleiche ausgewachsene Tiere ergeben ein leuchtendes Neon-Tier.",
	"Drück G für Emotes und Emojis - oder tipp auf das 😀.",
	"Auf der Karte kannst du dir den Weg zeigen lassen.",
	"Schau jeden Tag vorbei: Dein Geschenk wird immer besser.",
	"Beim Handeln gilt: Prüfe beide Seiten in Ruhe, bevor du bestätigst.",
	"Im Flüsterwald und in der Kristallhöhle gibt es Geheimnisse zu entdecken.",
}

local IntroController = {}
local title: Title.Title? = nil
local localPlayer = Players.LocalPlayer

-- Ends the intro at once. Safe to call at any time.
function IntroController.Finish()
	local current = title
	title = nil
	if localPlayer:GetAttribute("TitleScreen") then
		localPlayer:SetAttribute("TitleScreen", false)
	end
	if not current then
		return
	end
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(current.Gui) then
		GuiService.SelectedObject = nil :: any
	end
	UIKit.Tween(current.Root, TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Position = UDim2.fromScale(0, -1.1) })
	task.delay(0.6, current.Destroy)
end

function IntroController.IsOpen(): boolean
	return title ~= nil
end

local function guarded(step: () -> ())
	local ok, err = xpcall(function(): any
		step()
		return nil
	end, debug.traceback)
	if not ok then
		warn("[Intro]", err)
		IntroController.Finish()
	end
end

local function loading(current: Title.Title)
	local run = PetRun.Build(440, false, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 296), Parent = current.Center })
	local label = UIKit.Text({
		Name = "LoadingText", Text = "", FontFace = Theme.Fonts.Title, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 482), Size = UDim2.new(1, 0, 0, 32), Parent = current.Center,
	})
	local started = os.clock()
	while true do
		local elapsed = os.clock() - started
		local character = localPlayer.Character
		local ready = character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil
		if elapsed >= MAX_LOADING or (ready and elapsed >= MIN_LOADING) then
			break
		end
		local progress = math.min(0.95, elapsed / (if ready then MIN_LOADING else MAX_LOADING))
		run.Set(progress)
		label.Text = STEPS[math.min(#STEPS, math.floor(progress * #STEPS) + 1)]
		task.wait(0.05)
	end
	run.Set(1)
	label.Text = "Los geht's!"
	task.wait(0.35)
	run.Destroy()
	label:Destroy()
end

local function chooseRole(current: Title.Title)
	current.Logo.Visible = false
	local panel = UIKit.Panel({
		Name = "RoleChoice", BackgroundColor3 = Theme.Colors.Background, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(620, 420), Radius = Theme.Corner.Window, Parent = current.Center,
	})
	UIKit.Text({
		Style = "Title", Text = "Wer möchtest du sein?", TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(20, 22), Size = UDim2.new(1, -40, 0, 34), Parent = panel,
	})
	UIKit.Text({
		Text = "Du kannst das jederzeit in den Einstellungen ändern.", TextColor3 = Theme.Colors.TextSoft, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(20, 58), Size = UDim2.new(1, -40, 0, 24), Parent = panel,
	})
	local chosen = false
	for i, id in Roles.Order do
		local role = Roles.Info[id]
		local card = UIKit.New("TextButton", {
			Name = id, Text = "", AutoButtonColor = false, BackgroundColor3 = Widgets.Tint(role.Color, 0.78),
			Position = UDim2.fromOffset(24 + (i - 1) * 292, 100), Size = UDim2.fromOffset(280, 292), Parent = panel,
		}, { UIKit.Corner(20), UIKit.Stroke(role.Color, 3) }) :: TextButton
		Widgets.Disc(role.Icon, Theme.Colors.Surface, 116, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Parent = card })
		UIKit.Text({ Style = "Title", Text = role.Name, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(12, 146), Size = UDim2.new(1, -24, 0, 34), Parent = card })
		UIKit.Text({ Text = role.Description, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(18, 186), Size = UDim2.new(1, -36, 0, 80), Parent = card })
		UIKit.Interactive(card)
		card.Activated:Connect(function()
			if chosen then
				return
			end
			chosen = true
			local done = false
			task.spawn(function()
				Toast.Call("Settings_Set", "Role", id)
				done = true
			end)
			local deadline = os.clock() + MAX_SAVE_WAIT
			while not done and os.clock() < deadline do
				task.wait(0.05)
			end
			IntroController.Finish()
		end)
	end
end

local function titleScreen(current: Title.Title)
	local buttons = UIKit.New("Frame", { Name = "Buttons", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 330), Size = UDim2.new(1, 0, 0, 160), Parent = current.Center })
	local entered = false
	local function play()
		if entered then
			return
		end
		entered = true
		guarded(function()
			MenuController.Close()
			if Settings.Read(ClientData.Get().Settings, "Role") == nil then
				buttons.Visible = false
				chooseRole(current)
			else
				IntroController.Finish()
			end
		end)
	end
	local playButton = UIKit.Button({
		Name = "Play", Text = "Spielen", TextSize = 32, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(260, 76), Parent = buttons, OnClick = play,
	})
	UIKit.Button({
		Name = "TitleSettings", Text = "Einstellungen", Color = Theme.Colors.Surface, TextColor3 = Theme.Colors.Text,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(260, 50), Parent = buttons,
		OnClick = function()
			MenuController.Open("Settings")
		end,
	})
	local scale = UIKit.New("UIScale", { Scale = 0.6, Parent = buttons })
	UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = playButton
	end
	local connection: RBXScriptConnection
	connection = UserInputService.InputBegan:Connect(function(input, processed)
		if title ~= current or entered then
			connection:Disconnect()
			return
		end
		if not processed and input.KeyCode == Enum.KeyCode.Return and MenuController.Current() == nil then
			play()
		end
	end)
end

local function tips(current: Title.Title)
	local label = UIKit.Text({
		Name = "Tip", FontFace = Theme.Fonts.Bold, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0.1,
		BackgroundColor3 = Theme.Colors.Background, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(600, 40), Parent = current.Center,
	})
	UIKit.Corner(Theme.Corner.Pill).Parent = label
	task.spawn(function()
		local i = math.random(#TIPS)
		while title == current do
			label.Text = "💡 " .. TIPS[i]
			i = i % #TIPS + 1
			task.wait(TIP_INTERVAL)
		end
	end)
end

function IntroController.Init()
	localPlayer:SetAttribute("TitleScreen", true)
	guarded(function()
		title = Title.Build(not DetailController.IsLow())
	end)
end

function IntroController.Start()
	local current = title
	if not current then
		return
	end
	task.spawn(guarded, function()
		tips(current)
		loading(current)
		if title == current then
			titleScreen(current)
		end
	end)
end

return IntroController
