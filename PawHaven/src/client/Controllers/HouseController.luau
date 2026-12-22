--!strict
-- Small bar while the player is inside a house: decorate, guests, leave.
-- Teleports hide behind a black loading screen: the server sets the attribute HouseTravel while it moves the player.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local ModelPreview = require(ReplicatedStorage.Shared.Builders.ModelPreview)

local Client = script.Parent.Parent
local DecorateController = require(script.Parent.DecorateController)
local PetRun = require(Client.Hud.PetRun)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)
local Widgets = require(Client.Hud.Widgets)

local BOTTOM = 110 -- space for the HUD dock
local GUEST_REFRESH = 1
local MAX_ROWS = 15
local CURTAIN_IN = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CURTAIN_MIN = 1.2 -- shorter would only flicker
local CURTAIN_MAX = 15 -- never lock anybody behind it
local FADE = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local player = Players.LocalPlayer

local HouseController = {}

local maid: Maid.Maid? = nil

local curtain: { Gui: ScreenGui, Shade: Frame, Content: CanvasGroup, Run: PetRun.PetRun, Since: number }? = nil

local function openCurtain()
	local current = curtain
	if not current then
		return
	end
	curtain = nil
	UIKit.Tween(current.Content, CURTAIN_IN, { GroupTransparency = 1 })
	UIKit.Tween(current.Shade, FADE, { BackgroundTransparency = 1 })
	task.delay(FADE.Time + 0.05, function()
		current.Run.Destroy()
		current.Gui:Destroy()
	end)
end

-- Black screen: the house you are going to on a glowing disc, a line of text and your pet running over paw prints.
local function closeCurtain(text: string)
	if curtain then
		return
	end
	local gui, root = UIKit.Screen("HouseLoading", Theme.Layer.Overlay)
	local shade = UIKit.New("Frame", {
		Name = "Shade",
		Active = true, -- no clicks on what is behind
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(-0.5, -0.5),
		Size = UDim2.fromScale(2, 2),
		Parent = root,
	})
	local content = UIKit.New("CanvasGroup", {
		Name = "Content",
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(700, 560),
		ZIndex = 2,
		Parent = root,
	})
	local houseId = player:GetAttribute("HouseTravelTo")
	local model = if type(houseId) == "string" then ModelPreview.For(houseId) else nil
	local disc = Widgets.Disc(if model then "" else "🏘️", if model then Theme.Colors.Secondary else Theme.Colors.Primary, 236, {
		Name = "Picture", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Parent = content,
	})
	if model then
		UIKit.ModelView({ Size = UDim2.fromScale(0.96, 0.96), Position = UDim2.fromScale(0.02, 0), ZIndex = 3, Parent = disc }, model)
	end
	UIKit.Text({
		Name = "Title",
		Text = text,
		FontFace = Theme.Fonts.Title,
		TextSize = 36,
		TextColor3 = Theme.Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(20, 272),
		Size = UDim2.new(1, -40, 0, 48),
		Parent = content,
	})
	local run = PetRun.Build(480, true, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 346), Parent = content })
	UIKit.Tween(shade, CURTAIN_IN, { BackgroundTransparency = 0 })
	UIKit.Tween(content, CURTAIN_IN, { GroupTransparency = 0 })
	local mine = { Gui = gui, Shade = shade, Content = content, Run = run, Since = os.clock() }
	curtain = mine
	task.delay(CURTAIN_MAX, function()
		if curtain == mine then
			openCurtain()
		end
	end)
end

local function onTravel()
	local text = player:GetAttribute("HouseTravel")
	if type(text) == "string" then
		closeCurtain(text)
		return
	end
	local current = curtain
	if current then
		task.delay(math.max(0.2, CURTAIN_MIN - (os.clock() - current.Since)), function()
			-- another teleport may have started behind the same curtain
			if curtain == current and not player:GetAttribute("HouseTravel") then
				openCurtain()
			end
		end)
	end
end

-- Moved without a loading screen, e.g. because the owner left
local function fade()
	if curtain then
		return
	end
	local gui, root = UIKit.Screen("HouseFade", Theme.Layer.Overlay)
	local shade = UIKit.New("Frame", {
		BackgroundColor3 = Theme.Colors.Shade,
		Position = UDim2.fromScale(-0.5, -0.5),
		Size = UDim2.fromScale(2, 2),
		Parent = root,
	})
	UIKit.Tween(shade, FADE, { BackgroundTransparency = 1 })
	task.delay(FADE.Time + 0.05, function()
		gui:Destroy()
	end)
end

local function occupants(lot: number): { Player }
	local out: { Player } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("InHouseLot") == lot then
			table.insert(out, other)
		end
	end
	return out
end

local function show(lot: number)
	local m = Maid.new()
	maid = m
	local isHome = player:GetAttribute("HomeLot") == lot
	local gui, root = UIKit.Screen("HouseBar", Theme.Layer.Hud + 1)
	m:Add(gui)
	local function updateVisible()
		gui.Enabled = not DecorateController.IsActive()
	end
	updateVisible()
	m:Add(DecorateController.Changed:Connect(updateVisible))

	local bar = UIKit.Panel({
		Name = "Bar",
		BackgroundColor3 = Theme.Colors.Background,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -BOTTOM),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 60),
		Radius = 20,
		Parent = root,
	}, {
		UIKit.Padding(8, 10),
		UIKit.List({ FillDirection = Enum.FillDirection.Horizontal }),
	})
	bar.Active = true
	local function button(order: number, name: string, text: string, color: Color3, onClick: () -> ()): TextButton
		return UIKit.Button({
			Name = name,
			Text = text,
			Color = color,
			LayoutOrder = order,
			Size = UDim2.fromOffset(150, 44),
			Parent = bar,
			OnClick = onClick,
		})
	end
	local decorate = button(1, "Decorate", "🛋️ Einrichten", Theme.Colors.Primary, function()
		DecorateController.Enter()
	end)
	local function updateRight()
		decorate.Visible = player:GetAttribute("CanDecorate") == true
	end
	updateRight()
	m:Add(player:GetAttributeChangedSignal("CanDecorate"):Connect(updateRight))

	local panel = UIKit.Panel({
		Name = "Guests",
		BackgroundColor3 = Theme.Colors.Background,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -BOTTOM - 70),
		Size = UDim2.fromOffset(380, 260),
		Radius = 20,
		Visible = false,
		Parent = root,
	}, { UIKit.Padding(14) })
	panel.Active = true
	UIKit.Text({ Style = "Heading", Text = if isHome then "Deine Gäste" else "Wer ist hier?", Parent = panel })
	local list = UIKit.Scroll({ Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 1, -32), Parent = panel })
	UIKit.List({ Padding = UDim.new(0, 6) }).Parent = list

	local shown = ""
	local function renderGuests(guests: { Player })
		local names = {}
		for _, guest in guests do
			table.insert(names, tostring(guest.UserId))
		end
		local signature = table.concat(names, ",") .. "."
		if signature == shown then
			return
		end
		shown = signature
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if #guests == 0 then
			UIKit.Text({
				Text = if isHome then "Noch niemand da. Lade Freunde ein, dich zu besuchen!" else "Außer dir ist niemand hier.",
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, 0, 0, 80),
				Parent = list,
			})
			return
		end
		for i = 1, math.min(#guests, MAX_ROWS) do
			local guest = guests[i]
			local row = UIKit.Panel({ Size = UDim2.new(1, 0, 0, 48), LayoutOrder = i, Radius = 12, Parent = list })
			UIKit.Text({
				Text = guest.DisplayName,
				FontFace = Theme.Fonts.Bold,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextWrapped = false,
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -150, 1, 0),
				Parent = row,
			})
			if isHome then
				UIKit.Button({
					Text = "Rauswerfen",
					TextSize = 15,
					Color = Theme.Colors.Danger,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -4, 0.5, 0),
					Size = UDim2.fromOffset(120, 40),
					Parent = row,
					OnClick = function()
						Toast.Call("Housing_Kick", guest.UserId)
					end,
				})
			end
		end
	end
	local guestsButton = button(2, "GuestsButton", "👥 Gäste", Theme.Colors.Secondary, function()
		panel.Visible = not panel.Visible
	end)
	button(3, "Leave", "🚪 Verlassen", Theme.Colors.Danger, function()
		Toast.Call("Housing_Leave")
	end)
	m:Add(task.spawn(function()
		while true do
			local guests = occupants(lot)
			guestsButton.Text = if #guests > 0 then `👥 Gäste ({#guests})` else "👥 Gäste"
			if panel.Visible or shown == "" then
				renderGuests(guests)
			end
			task.wait(GUEST_REFRESH)
		end
	end))
end

local function update()
	if maid then
		maid:Clean()
		maid = nil
	end
	local lot = player:GetAttribute("InHouseLot") :: number?
	if lot then
		show(lot)
	end
end

function HouseController.Start()
	player:GetAttributeChangedSignal("HouseTravel"):Connect(onTravel)
	player:GetAttributeChangedSignal("InHouseLot"):Connect(function()
		fade()
		update()
	end)
	update()
end

return HouseController
