--!strict
-- Client side of the economy: helpers shared by the shop menus, the reward popup, the daily menu on join and
-- a hint when a playtime reward becomes available.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Maid = require(ReplicatedStorage.Shared.Util.Maid)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

local AUTO_OPEN_DELAY = 3
local HINT_INTERVAL = 5

local EconomyController = {}

-- Server clock, needed to compare with the times in data.Daily.
function EconomyController.Now(): number
	return workspace:GetServerTimeNow()
end

function EconomyController.PriceText(price: number, currency: string): string
	return (if currency == "Gems" then "💎 " else "💵 ") .. Format.Number(price)
end

function EconomyController.CurrencyColor(currency: string): Color3
	return if currency == "Gems" then Theme.Colors.Gems else Theme.Colors.Cash
end

-- Live Cash and Gems display in the header row of a menu (left of the close button).
function EconomyController.HeaderBalance(content: Frame, maid: Maid.Maid)
	local row = UIKit.New("Frame", {
		Name = "Balance",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -52, 0, -48),
		Size = UDim2.fromOffset(360, 36),
		Parent = content,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
		}),
	})
	for order, currency in { "Cash", "Gems" } do
		local pill = UIKit.Text({
			Name = currency,
			Text = "",
			FontFace = Theme.Fonts.Title,
			TextColor3 = Theme.Colors.TextOnColor,
			TextWrapped = false,
			BackgroundTransparency = 0,
			BackgroundColor3 = EconomyController.CurrencyColor(currency),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 36),
			LayoutOrder = order,
			Parent = row,
		})
		UIKit.Corner(Theme.Corner.Pill).Parent = pill
		UIKit.Padding(0, 14).Parent = pill
		local function update()
			pill.Text = EconomyController.PriceText((ClientData.Get() :: any)[currency], currency)
		end
		update()
		maid:Add(ClientData.OnChanged(currency, update))
	end
end

-- Popup with a list of received things. Closes by button or by clicking anywhere.
function EconomyController.ShowRewards(title: string, rewards: { string }, note: string?)
	local gui, root = UIKit.Screen("Rewards", Theme.Layer.Dialog)
	local function close()
		gui:Destroy()
	end
	local shade = UIKit.New("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Colors.Shade,
		BackgroundTransparency = 0.5,
		Position = UDim2.fromScale(-0.5, -0.5),
		Size = UDim2.fromScale(2, 2),
		Parent = root,
	})
	shade.Activated:Connect(close)
	local rows = math.max(1, #rewards)
	local panel = UIKit.Panel({
		BackgroundColor3 = Theme.Colors.Background,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 178 + rows * 50),
		Radius = Theme.Corner.Window,
		Stroke = Theme.Colors.Warning,
		Parent = root,
	}, { UIKit.Padding(20) })
	UIKit.Text({ Style = "Title", Text = title, TextXAlignment = Enum.TextXAlignment.Center, Parent = panel })
	UIKit.Text({
		Style = "Small",
		Text = note or "Das hast du bekommen:",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 38),
		Parent = panel,
	})
	local list = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 68),
		Size = UDim2.new(1, 0, 0, rows * 50),
		Parent = panel,
	}, { UIKit.List() })
	for i, text in rewards do
		local row = UIKit.Panel({
			Size = UDim2.new(1, 0, 0, 42),
			LayoutOrder = i,
			Parent = list,
		})
		UIKit.Text({
			Style = "Heading",
			Text = text,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = row,
		})
		local scale = UIKit.New("UIScale", { Scale = 0, Parent = row })
		task.delay(0.12 * i, function()
			if row.Parent then
				UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
			end
		end)
	end
	UIKit.Button({
		Text = "Super!",
		Color = Theme.Colors.Success,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(180, 46),
		Parent = panel,
		OnClick = close,
	})
end

-- Buys something through the only purchase path. Yields; failures are shown as toast.
function EconomyController.Buy(id: string, count: number): boolean
	local ok = Toast.Call("Shop_Buy", id, count)
	if ok then
		local entry = Catalog.Get(id) :: Catalog.Entry
		Toast.Show(if count > 1 then `{count}x {entry.Name} gekauft!` else `{entry.Name} gekauft!`, "success")
	end
	return ok
end

-- Opens one gift and shows the content. Yields.
function EconomyController.OpenGift(id: string)
	local ok, result = Toast.Call("Gift_Open", id)
	if ok then
		local lucky = result.Chance <= 0.05
		EconomyController.ShowRewards(
			if lucky then "🌟 Was für ein Glück!" else "🎁 Ausgepackt!",
			result.Rewards,
			`Chance auf diesen Inhalt: {math.floor(result.Chance * 100 + 0.5)} %`
		)
	end
end

-- Number of playtime rewards that can be claimed right now.
function EconomyController.ReadyPlaytime(): number
	local daily = ClientData.Get().Daily
	local now = EconomyController.Now()
	local seconds = Economy.PlaySeconds(daily, now)
	local claimed = if daily.PlayDay == Economy.DayOf(now) then daily.PlayClaimed or {} else {}
	local ready = 0
	for i, def in Economy.PlaytimeRewards do
		if seconds >= def.Minutes * 60 and not claimed[tostring(i)] then
			ready += 1
		end
	end
	return ready
end

function EconomyController.HasClaimable(): boolean
	return Economy.DailyStatus(ClientData.Get().Daily, EconomyController.Now()).Claimable
		or EconomyController.ReadyPlaytime() > 0
end

function EconomyController.LateStart()
	task.spawn(function()
		task.wait(AUTO_OPEN_DELAY)
		while MenuController.Current() do
			task.wait(1)
		end
		if EconomyController.HasClaimable() then
			MenuController.Open("Daily")
		end
	end)
	task.spawn(function()
		local before = EconomyController.ReadyPlaytime()
		while true do
			task.wait(HINT_INTERVAL)
			local ready = EconomyController.ReadyPlaytime()
			if ready > before and MenuController.Current() ~= "Daily" then
				Toast.Show("Eine Spielzeit-Belohnung wartet auf dich!", "reward")
			end
			before = ready
		end
	end)
end

return EconomyController
