--!strict
-- The last trades: list on the left, both sides of the selected trade on the right.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientData = require(script.Parent.Parent.ClientData)
local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local MenuController = require(script.Parent.Parent.MenuController)
local Theme = require(script.Parent.Parent.UI.Theme)
local Trade = require(script.Parent.Trade)
local TradeRules = require(ReplicatedStorage.Shared.Config.TradeRules)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local TradeHistory = {}

local function dateText(time: number): string
	return tostring(os.date("%d.%m.%Y, %H:%M", time)) .. " Uhr"
end

local function countText(items: { TradeRules.TradeItem }): string
	local n = 0
	for _, item in items do
		n += item.Count
	end
	return tostring(n)
end

local function open(content: Frame, maid: Maid.Maid)
	local empty = UIKit.Text({
		Name = "Empty",
		Text = "Du hast noch nichts getauscht.\nFrag doch jemanden in deiner Nähe!",
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 1, -80),
		Parent = content,
	})
	local toTrade = UIKit.Button({
		Text = "🤝  Jetzt handeln",
		Color = Theme.Colors.Success,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -60),
		Size = UDim2.fromOffset(240, 50),
		Parent = content,
		OnClick = function()
			MenuController.Open("Trade")
		end,
	})
	local list = UIKit.Scroll({ Name = "Trades", Size = UDim2.new(0, 340, 1, 0), Parent = content })
	UIKit.List().Parent = list
	local detail = UIKit.New("Frame", {
		Name = "Detail",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(356, 0),
		Size = UDim2.new(1, -356, 1, 0),
		Parent = content,
	})

	local selected: string? = nil
	local rows: { [string]: TextButton } = {}

	local function keyOf(entry: any): string
		return `{entry.Time}_{entry.PartnerId}`
	end

	local function select(entry: any)
		selected = keyOf(entry)
		for key, row in rows do
			row.BackgroundColor3 = if key == selected
				then Theme.Colors.Gems:Lerp(Color3.new(1, 1, 1), 0.75)
				else Theme.Colors.Surface
		end
		detail:ClearAllChildren()
		UIKit.Text({
			Style = "Heading",
			Text = `{entry.PartnerName} · {dateText(entry.Time)}`,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, 0, 0, 30),
			Parent = detail,
		})
		for i, side in
			{
				{ Title = "Du hast gegeben", Items = entry.Given, Color = Theme.Colors.Primary, Name = "Given" },
				{ Title = "Du hast bekommen", Items = entry.Received, Color = Theme.Colors.Success, Name = "Received" },
			}
		do
			local panel = UIKit.Panel({
				Name = side.Name,
				Stroke = side.Color,
				Position = UDim2.new(0, 2, 0, 38 + (i - 1) * 250),
				Size = UDim2.new(1, -4, 0, 240),
				Parent = detail,
			})
			UIKit.Text({
				Text = side.Title,
				FontFace = Theme.Fonts.Bold,
				Position = UDim2.fromOffset(14, 6),
				Size = UDim2.new(1, -28, 0, 24),
				Parent = panel,
			})
			Trade.Grid(panel, {
				Position = UDim2.fromOffset(6, 32),
				Size = UDim2.new(1, -12, 1, -38),
			}, 88, "Nichts", function(item)
				Trade.Details(content, item)
			end)(side.Items)
		end
	end

	local function render()
		local history = ClientData.Get().TradeHistory
		for _, row in rows do
			row:Destroy()
		end
		table.clear(rows)
		empty.Visible = #history == 0
		toTrade.Visible = #history == 0
		list.Visible = #history > 0
		detail.Visible = #history > 0
		local current: any = nil
		for i = #history, 1, -1 do
			local entry = history[i]
			local key = keyOf(entry)
			local row = UIKit.New("TextButton", {
				Name = "Trade",
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = Theme.Colors.Surface,
				LayoutOrder = #history - i,
				Size = UDim2.new(1, 0, 0, 64),
				Parent = list,
			}, { UIKit.Corner(Theme.Corner.Card) }) :: TextButton
			UIKit.Text({
				Text = entry.PartnerName,
				FontFace = Theme.Fonts.Bold,
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(14, 8),
				Size = UDim2.new(1, -130, 0, 24),
				Parent = row,
			})
			UIKit.Text({ Style = "Small", Text = dateText(entry.Time), Position = UDim2.fromOffset(14, 34), Parent = row })
			UIKit.Text({
				Text = `↑{countText(entry.Given)}  ↓{countText(entry.Received)}`,
				FontFace = Theme.Fonts.Bold,
				TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -114, 0, 8),
				Size = UDim2.fromOffset(100, 24),
				Parent = row,
			})
			UIKit.Interactive(row)
			row.Activated:Connect(function()
				select(entry)
			end)
			rows[key] = row
			if key == selected or not current then
				current = entry
			end
		end
		if current then
			select(current)
		end
	end
	render()
	maid:Add(ClientData.OnChanged("TradeHistory", render) :: any)
end

function TradeHistory.Init()
	MenuController.Register({
		Name = "TradeHistory",
		Title = "Handelsverlauf",
		Icon = "📜",
		Size = Vector2.new(1040, 640),
		Open = open,
	})
end

return TradeHistory
