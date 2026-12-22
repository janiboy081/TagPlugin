--!strict
-- Small bar while the player is inside a house: decorate, guests, leave. Also hides the teleport with a fade.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Maid = require(ReplicatedStorage.Shared.Util.Maid)

local Client = script.Parent.Parent
local DecorateController = require(script.Parent.DecorateController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

local BOTTOM = 110 -- space for the HUD dock
local GUEST_REFRESH = 1
local MAX_ROWS = 15
local FADE = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local player = Players.LocalPlayer

local HouseController = {}

local maid: Maid.Maid? = nil

local function fade()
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
	player:GetAttributeChangedSignal("InHouseLot"):Connect(function()
		fade()
		update()
	end)
	update()
end

return HouseController
