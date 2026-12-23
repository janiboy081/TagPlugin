--!strict
-- Name, role and level above every character. BillboardGui.MaxDistance does the distance culling, everything
-- else is event driven, so there is no loop here. Role and Level are player attributes set by SocialService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Roles = require(ReplicatedStorage.Shared.Config.Roles)
local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ClientData = require(script.Parent.Parent.ClientData)
local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local MAX_DISTANCE = 65

local NametagController = {}
local maids: { [Player]: Maid.Maid } = {}

local function build(player: Player): (BillboardGui, () -> ())
	local gui = UIKit.New("BillboardGui", {
		Name = "Nametag_" .. player.UserId,
		Size = UDim2.fromOffset(220, 46),
		StudsOffset = Vector3.new(0, 2.1, 0),
		LightInfluence = 0,
		MaxDistance = MAX_DISTANCE,
		ResetOnSpawn = false,
		Enabled = false,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	}) :: BillboardGui
	local level = UIKit.Text({
		Name = "Level",
		FontFace = Theme.Fonts.Title,
		TextSize = 16,
		TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		BackgroundTransparency = 0,
		Size = UDim2.fromOffset(32, 32),
		LayoutOrder = 1,
		Parent = gui,
	})
	UIKit.Corner(Theme.Corner.Pill).Parent = level
	UIKit.Stroke(Theme.Colors.Surface, 2).Parent = level
	local text = UIKit.New("Frame", {
		BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 42), LayoutOrder = 2, Parent = gui,
	})
	local function line(name: string, y: number, height: number, size: number, font: Font): TextLabel
		local label = UIKit.Text({
			Name = name, FontFace = font, TextSize = size, TextColor3 = Theme.Colors.TextOnColor, TextWrapped = false,
			AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(0, height), Parent = text,
		})
		UIKit.New("UIStroke", { Color = Theme.Colors.Shade, Thickness = 2, Transparency = 0.25, Parent = label })
		return label
	end
	line("PlayerName", 2, 22, 19, Theme.Fonts.Title).Text = player.DisplayName
	local role = line("Role", 23, 18, 14, Theme.Fonts.Bold)
	return gui, function()
		local info = Roles.Get(player:GetAttribute("Role"))
		level.Text = tostring(player:GetAttribute("Level") or 1)
		level.BackgroundColor3 = info.Color
		role.Text = `{info.Icon} {info.Name}`
	end
end

local function attach(gui: BillboardGui, player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- replaces the default name
	end
	gui.Adornee = if head and head:IsA("BasePart") then head else nil :: any
	gui.Enabled = gui.Adornee ~= nil and Settings.Read(ClientData.Get().Settings, "NameTags")
end

local function add(player: Player)
	if maids[player] then
		return
	end
	local maid = Maid.new()
	maids[player] = maid
	local gui, render = build(player)
	maid:Add(gui)
	render()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	maid:Add(player:GetAttributeChangedSignal("Role"):Connect(render))
	maid:Add(player:GetAttributeChangedSignal("Level"):Connect(render))

	local perCharacter = Maid.new()
	maid:Add(perCharacter)
	local function onCharacter(character: Model)
		perCharacter:Clean()
		-- parts may arrive later or come back after streaming out
		perCharacter:Add(character.ChildAdded:Connect(function(child)
			if child.Name == "Head" or child:IsA("Humanoid") then
				attach(gui, player)
			end
		end))
		attach(gui, player)
	end
	maid:Add(player.CharacterAdded:Connect(onCharacter))
	if player.Character then
		onCharacter(player.Character)
	end
	maid:Add(ClientData.OnChanged("Settings", function()
		attach(gui, player)
	end) :: any)
end

function NametagController.Start()
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(function(player)
		if maids[player] then
			maids[player]:Clean()
			maids[player] = nil
		end
	end)
	for _, player in Players:GetPlayers() do
		add(player)
	end
end

return NametagController
