--!strict
-- Gem packs and passes for Robux, the Gems -> Cash exchange and promo codes.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Products = require(ReplicatedStorage.Shared.Config.Products)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

local SOON = "Bald verfügbar"

type Offer = { Key: string, Def: any }

local function sorted(source: any): { Offer }
	local out: { Offer } = {}
	for key, def in source do
		table.insert(out, { Key = key, Def = def })
	end
	table.sort(out, function(a: Offer, b: Offer): boolean
		return a.Def.Order < b.Def.Order
	end)
	return out
end

-- Robux button: the price comes from Roblox, unconfigured offers stay disabled.
local function robuxButton(props: any, key: string, assetId: number, infoType: Enum.InfoType): TextButton
	props.Text = if assetId == 0 then SOON else "Kaufen"
	props.Color = Theme.Colors.Success
	props.OnClick = function()
		Toast.Call("Premium_Prompt", key)
	end
	local button = UIKit.Button(props)
	if assetId == 0 then
		UIKit.SetEnabled(button, false)
	else
		task.spawn(function()
			local ok, info: any = pcall(function(): any
				return MarketplaceService:GetProductInfoAsync(assetId, infoType)
			end)
			if ok and info.PriceInRobux and button.Parent and not button:GetAttribute("Disabled") then
				button.Text = `R$ {Format.Number(info.PriceInRobux)}`
			end
		end)
	end
	return button
end

local function cardRow(body: Frame, y: number): Frame
	return UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, 300),
		Parent = body,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 14),
		}),
	})
end

local function offerCard(row: Frame, order: number, icon: string, title: string, line: string, color: Color3): Frame
	local card = UIKit.Panel({ Size = UDim2.fromOffset(212, 290), LayoutOrder = order, Stroke = color, Parent = row })
	local art = UIKit.Panel({
		BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.75),
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.new(1, -20, 0, 120),
		Radius = 12,
		Parent = card,
	})
	UIKit.Text({
		Text = icon,
		TextSize = 64,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = art,
	})
	UIKit.Text({
		Style = "Heading",
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 140),
		Size = UDim2.new(1, -16, 0, 26),
		Parent = card,
	})
	UIKit.Text({
		Text = line,
		FontFace = Theme.Fonts.Bold,
		TextSize = 19,
		TextColor3 = color:Lerp(Theme.Colors.Text, 0.2),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 172),
		Size = UDim2.new(1, -16, 0, 44),
		Parent = card,
	})
	return card
end

local function heading(body: Frame, title: string, text: string)
	UIKit.Text({
		Style = "Heading",
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 8),
		Parent = body,
	})
	UIKit.Text({
		Text = text,
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 0, 24),
		Parent = body,
	})
end

local BOTTOM = {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.new(1, -24, 0, 46),
}

local function bottomButton(card: Frame): any
	local props: any = table.clone(BOTTOM)
	props.Parent = card
	return props
end

local builders: { [string]: (body: Frame, maid: Maid.Maid) -> () } = {}

function builders.gems(body)
	heading(body, "Gem-Pakete", "Gems gibt es auch kostenlos: täglich einloggen, spielen und Geschenke öffnen!")
	local row = cardRow(body, 84)
	for order, offer in sorted(Products.Products) do
		local def = offer.Def :: Products.Product
		local card = offerCard(
			row,
			order,
			def.Icon,
			def.Name,
			table.concat(Economy.Describe(def.Reward), "\n"),
			Theme.Colors.Gems
		)
		if def.Badge then
			local badge = UIKit.Text({
				Text = def.Badge,
				FontFace = Theme.Fonts.Title,
				TextSize = 14,
				TextColor3 = Theme.Colors.TextOnColor,
				TextXAlignment = Enum.TextXAlignment.Center,
				BackgroundTransparency = 0,
				BackgroundColor3 = Theme.Colors.Primary,
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.fromOffset(66, 24),
				ZIndex = 3,
				Parent = card,
			})
			UIKit.Corner(Theme.Corner.Pill).Parent = badge
		end
		robuxButton(bottomButton(card), offer.Key, def.ProductId, Enum.InfoType.Product)
	end
end

function builders.exchange(body, maid)
	heading(body, "Gems gegen Cash tauschen", "Achtung: Zurücktauschen geht nicht.")
	local row = cardRow(body, 84)
	local buttons: { [number]: TextButton } = {}
	for order, package in Economy.Exchange do
		local card = offerCard(
			row,
			order,
			"💵",
			`{Format.Number(package.Cash)} Cash`,
			`für 💎 {package.Gems} Gems`,
			Theme.Colors.Cash
		)
		local props = bottomButton(card)
		props.Text = "Tauschen"
		props.OnClick = function()
			local question = `Möchtest du {package.Gems} Gems gegen {Format.Number(package.Cash)} Cash tauschen?`
			if UIKit.Confirm("Wirklich tauschen?", question, "Tauschen") then
				local ok, result = Toast.Call("Gems_Exchange", package.Id)
				if ok then
					Toast.Show(`+{Format.Number(result.Cash)} Cash`, "reward")
				end
			end
		end
		buttons[order] = UIKit.Button(props)
	end
	local function refresh()
		for order, button in buttons do
			local enough = ClientData.Get().Gems >= Economy.Exchange[order].Gems
			button.Text = if enough then "Tauschen" else "Zu wenig Gems"
			UIKit.SetEnabled(button, enough, Theme.Colors.Success)
		end
	end
	refresh()
	maid:Add(ClientData.OnChanged("Gems", refresh))
end

function builders.passes(body, maid)
	heading(body, "Extras für immer", "Einmal kaufen, dauerhaft behalten.")
	local list = UIKit.Scroll({
		Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 1, -80),
		Parent = body,
	})
	UIKit.List({ Padding = UDim.new(0, 12) }).Parent = list
	for order, offer in sorted(Products.Passes) do
		local def = offer.Def :: Products.Pass
		local row = UIKit.Panel({ Size = UDim2.new(1, 0, 0, 104), LayoutOrder = order, Parent = list })
		UIKit.Text({
			Text = def.Icon,
			TextSize = 50,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.new(0, 110, 1, 0),
			Parent = row,
		})
		UIKit.Text({
			Style = "Heading",
			Text = def.Name,
			Position = UDim2.fromOffset(114, 20),
			Size = UDim2.new(1, -330, 0, 26),
			Parent = row,
		})
		UIKit.Text({
			Text = def.Description,
			Position = UDim2.fromOffset(114, 48),
			Size = UDim2.new(1, -330, 0, 44),
			TextYAlignment = Enum.TextYAlignment.Top,
			Parent = row,
		})
		local button = robuxButton({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Size = UDim2.fromOffset(180, 48),
			Parent = row,
		}, offer.Key, def.GamePassId, Enum.InfoType.GamePass)
		local attribute = "Pass_" .. offer.Key
		local player = Players.LocalPlayer
		local function update()
			if player:GetAttribute(attribute) then
				button.Text = "✔ Aktiv"
				UIKit.SetEnabled(button, false)
			end
		end
		update()
		maid:Add(player:GetAttributeChangedSignal(attribute):Connect(update))
	end
end

function builders.codes(body)
	heading(body, "Code einlösen", "Jeder Code funktioniert genau einmal pro Spieler.")
	local panel = UIKit.Panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 96),
		Size = UDim2.fromOffset(520, 190),
		Parent = body,
	}, { UIKit.Padding(24) })
	local input = UIKit.TextInput({
		Name = "CodeInput",
		PlaceholderText = "Code hier eingeben",
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 56),
		Parent = panel,
	})
	local busy = false
	local function redeem()
		if busy then
			return
		end
		if input.Text:gsub("%s", "") == "" then
			Toast.Show("Gib zuerst einen Code ein.", "info")
			return
		end
		busy = true
		local ok, result = Toast.Call("Code_Redeem", input.Text:sub(1, 40))
		busy = false
		if ok then
			input.Text = ""
			EconomyController.ShowRewards("🎟️ Code eingelöst!", result.Rewards)
		end
	end
	input.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			redeem()
		end
	end)
	UIKit.Button({
		Text = "Einlösen",
		Color = Theme.Colors.Success,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(240, 54),
		Parent = panel,
		OnClick = redeem,
	})
end

local TABS = {
	{ Id = "gems", Text = "💎 Gems" },
	{ Id = "exchange", Text = "💵 Tauschen" },
	{ Id = "passes", Text = "✨ Extras" },
	{ Id = "codes", Text = "🎟️ Codes" },
}

-- args.Tab: id of the tab to start with
local function open(content: Frame, maid: any, args: any?)
	EconomyController.HeaderBalance(content, maid)
	local body = UIKit.New("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.new(1, 0, 1, -48),
		Parent = content,
	}) :: Frame
	local tabMaid = maid:Add(Maid.new())
	local _, select = UIKit.Tabs({ Parent = content }, TABS, function(id)
		tabMaid:Clean()
		body:ClearAllChildren()
		builders[id](body, tabMaid)
	end)
	local wanted = if type(args) == "table" then args.Tab else nil
	if type(wanted) == "string" and builders[wanted] then
		select(wanted)
	end
end

local Menu = {}

function Menu.Init()
	MenuController.Register({
		Name = "Premium",
		Title = "Gem-Shop",
		Icon = "💎",
		Size = Vector2.new(980, 580),
		Open = open,
	})
end

return Menu
