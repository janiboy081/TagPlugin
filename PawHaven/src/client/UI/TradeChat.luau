--!strict
-- Conversation of a trade: what was added and removed, fixed sentences and wishes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local Catalog = require(Shared.Config.Catalog)
local ClientData = require(Client.ClientData)
local PetInfo = require(Client.UI.Pet.PetInfo)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local TradeRules = require(Shared.Config.TradeRules)
local UIKit = require(Client.UI.UIKit)

local LINE = 30

local TradeChat = {}

function TradeChat.Text(line: TradeRules.LogLine, partner: string): (string, Color3)
	local entry = if line.Id then Catalog.Get(line.Id) else nil
	local name = if entry then `{entry.Icon} {entry.Name}` else "etwas"
	local count = if line.Count and line.Count > 1 then `{line.Count}x ` else ""
	if line.Kind == "Add" then
		return `{if line.Mine then "Du hast" else partner .. " hat"} {count}{name} dazugelegt.`, Theme.Colors.Success
	elseif line.Kind == "Remove" then
		return `{if line.Mine then "Du hast" else partner .. " hat"} {count}{name} entfernt.`, Theme.Colors.Danger
	elseif line.Kind == "Accept" then
		return if line.Mine then "Du hast angenommen." else `{partner} hat angenommen.`, Theme.Colors.Success
	elseif line.Kind == "Wish" then
		return if line.Mine then `Du wünschst dir {name}.` else `{partner} wünscht sich {name}.`, Theme.Colors.Gems
	end
	return `{if line.Mine then "Du" else partner}: {TradeRules.Phrase(line.Id or "") or "..."}`, Theme.Colors.Text
end

-- Own pet or item that fulfils a wish and is not offered yet: (petUid?, itemId?)
function TradeChat.Match(id: string, offer: { TradeRules.TradeItem }): (string?, string?)
	local offered: { [string]: boolean } = {}
	for _, item in offer do
		offered[item.Uid or item.Id] = true
	end
	local data = ClientData.Get()
	local entry = Catalog.Get(id)
	if entry and entry.Category == "Pet" then
		local best = nil
		for _, pet in data.Pets do -- the least valuable one: nobody should give away a Mega by accident
			if pet.Id == id and not pet.Favorite and not offered[pet.Uid] then
				if not best or (PetInfo.KindRank(pet.Kind) < PetInfo.KindRank(best.Kind)) or (pet.Kind == best.Kind and pet.Xp < best.Xp) then
					best = pet
				end
			end
		end
		return if best then best.Uid else nil, nil
	end
	return nil, if (data.Inventory[id] or 0) > 0 and not offered[id] then id else nil
end

-- Returns update(log, partnerName, ownOffer).
function TradeChat.Build(parent: Instance, props: { [string]: any }, onWish: () -> ()): ({ TradeRules.LogLine }, string, { TradeRules.TradeItem }) -> ()
	props.Name = "Chat"
	props.Parent = parent
	local panel = UIKit.Panel(props)
	-- phone: two rows of tall buttons instead of three low ones
	local columns, step = 2, 33
	if UIKit.IsPhone() then
		columns, step = 3, 50
	end
	local width = columns * 154 - 6
	local list = UIKit.Scroll({ Name = "Log", Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -width - 22, 1, -4), Parent = panel })
	UIKit.List({ Padding = UDim.new(0, 2) }).Parent = list
	local empty = UIKit.Text({
		Name = "Empty", Text = "Hier siehst du alles, was im Handel passiert.", TextColor3 = Theme.Colors.TextSoft, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(20, 40), Size = UDim2.new(1, -width - 62, 0, 50), Parent = panel,
	})
	for i, phrase in TradeRules.Phrases do
		UIKit.Button({
			Name = "Say_" .. phrase.Id, Text = phrase.Text, TextSize = 13, TextWrapped = true, Color = Theme.Colors.SurfaceAlt, TextColor3 = Theme.Colors.Text,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8 - (columns - 1 - (i - 1) % columns) * 154, 0, 7 + (i - 1) // columns * step), Size = UDim2.fromOffset(148, step - 4),
			Parent = panel, OnClick = function()
				Toast.Call("Trade_Say", phrase.Id)
			end,
		})
	end
	UIKit.Button({
		Name = "Wish", Text = "💭 Das hätte ich gern ...", TextSize = 15, Color = Theme.Colors.Gems, AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -7), Size = UDim2.fromOffset(width, 34), Parent = panel, OnClick = onWish,
	})

	local seen = 0
	local lines: { Frame } = {}
	return function(log, partner, offer)
		local added = false
		for _, line in log do
			if line.Number > seen then
				seen = line.Number
				added = true
				local text, color = TradeChat.Text(line, partner)
				local pet, item = nil, nil
				if line.Kind == "Wish" and not line.Mine and line.Id then
					pet, item = TradeChat.Match(line.Id, offer)
				end
				local row = UIKit.New("Frame", {
					Name = "Line" .. line.Number, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, LINE), LayoutOrder = line.Number, Parent = list,
				}) :: Frame
				table.insert(lines, row)
				UIKit.Text({
					Text = text, TextSize = 15, FontFace = Theme.Fonts.Bold, TextColor3 = color:Lerp(Theme.Colors.Text, 0.35), TextWrapped = false,
					TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, if pet or item then -122 else -8, 1, 0), Parent = row,
				})
				if pet or item then
					local button: TextButton
					button = UIKit.Button({
						Name = "Fulfil", Text = "Dazulegen", TextSize = 13, Color = Theme.Colors.Success, AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -2, 0, 1), Size = UDim2.fromOffset(108, 28), Parent = row, OnClick = function()
							local ok = if pet then Toast.Call("Trade_SetPet", pet, true) else Toast.Call("Trade_SetItem", item, 1)
							if ok and button.Parent then
								button.Visible = false
							end
						end,
					})
				end
			end
		end
		while #lines > TradeRules.LogLimit do
			(table.remove(lines, 1) :: Frame):Destroy()
		end
		empty.Visible = #lines == 0
		if added then
			task.defer(function()
				list.CanvasPosition = Vector2.new(0, math.max(0, list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y))
			end)
		end
	end
end

return TradeChat
