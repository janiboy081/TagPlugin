--!strict
--[[
	TradeController - client state of trading, independent of which menu is open:
	  * mirrors the running trade (State) and the result of the last one (Report) for the Trade menu
	  * request popup above all menus, "trade is running" button while the window is closed
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuController = require(script.Parent.Parent.MenuController)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.Toast)
local TradeRules = require(ReplicatedStorage.Shared.Config.TradeRules)
local UIKit = require(script.Parent.Parent.UI.UIKit)

type Incoming = { UserId: number, Name: string, DisplayName: string, Expires: number }

local TradeController = {}
TradeController.Changed = Signal.new() -- () State or Report changed
TradeController.State = nil :: any -- see Remotes/Trade; plus LockUntil, ConfirmFrom, TimeoutAt (os.clock)
TradeController.Report = nil :: any -- Trade_Ended payload of a finished trade until the player has seen it
TradeController.Sent = {} :: { [number]: number } -- target user id -> os.clock when the request runs out

local incoming: { Incoming } = {}
local shownRequest: Incoming? = nil
local popupGui: ScreenGui? = nil
local setPopupTime: ((number, string?) -> ())? = nil
local resumeButton: TextButton? = nil

-- Request popup -----------------------------------------------------------------------------------

local showNext: () -> ()

local function closePopup()
	if popupGui then
		popupGui:Destroy()
	end
	popupGui = nil
	shownRequest = nil
	setPopupTime = nil
end

local function removeIncoming(userId: number)
	for i = #incoming, 1, -1 do
		if incoming[i].UserId == userId then
			table.remove(incoming, i)
		end
	end
	if shownRequest and shownRequest.UserId == userId then
		closePopup()
	end
	showNext()
end

local function answer(request: Incoming, accept: boolean)
	if accept then
		Toast.Call("Trade_Respond", request.UserId, true)
	else
		Net.Call("Trade_Respond", request.UserId, false) -- already expired is fine here
	end
	removeIncoming(request.UserId)
end

showNext = function()
	local request = incoming[1]
	if shownRequest or not request then
		return
	end
	shownRequest = request
	local gui, root = UIKit.Screen("TradeRequest", Theme.Layer.Overlay)
	popupGui = gui
	local panel = UIKit.Panel({
		Name = "Request",
		Active = true,
		BackgroundColor3 = Theme.Colors.Background,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 84),
		Size = UDim2.fromOffset(440, 158),
		Radius = Theme.Corner.Window,
		Stroke = Theme.Colors.Gems,
		Parent = root,
	}, { UIKit.Padding(16, 18) })
	UIKit.Text({
		Style = "Heading",
		Text = `🤝  {request.DisplayName} möchte handeln`,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})
	UIKit.Text({ Style = "Small", Text = "@" .. request.Name, Position = UDim2.fromOffset(0, 28), Parent = panel })
	local _, set = UIKit.ProgressBar({
		Color = Theme.Colors.Gems,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 10),
		Parent = panel,
	})
	setPopupTime = set
	UIKit.Button({
		Text = "Ablehnen",
		Color = Theme.Colors.SurfaceAlt,
		TextColor3 = Theme.Colors.Text,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.5, -6, 0, 48),
		Parent = panel,
		OnClick = function()
			answer(request, false)
		end,
	})
	UIKit.Button({
		Text = "Annehmen",
		Color = Theme.Colors.Success,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.5, -6, 0, 48),
		Parent = panel,
		OnClick = function()
			answer(request, true)
		end,
	})
end

-- Running trade -----------------------------------------------------------------------------------

local function updateResumeButton()
	if resumeButton then
		resumeButton.Visible = TradeController.State ~= nil and MenuController.Current() ~= "Trade"
	end
end

local function onState(state: any)
	local now = os.clock()
	local previous = TradeController.State
	state.LockUntil = now + state.LockLeft
	state.ConfirmFrom = now + state.ConfirmLeft
	state.TimeoutAt = now + state.TimeoutLeft
	TradeController.State = state
	if not previous or previous.Id ~= state.Id then
		TradeController.Report = nil
		table.clear(TradeController.Sent)
		MenuController.Open("Trade")
	elseif previous.Stage == "Negotiating" and state.Stage == "Confirming" and MenuController.Current() ~= "Trade" then
		Toast.Show("Ihr habt beide angenommen. Jetzt noch bestätigen!", "info")
	end
	TradeController.Changed:Fire()
	updateResumeButton()
end

local function onEnded(report: any)
	TradeController.State = nil
	if report.Result == "Done" then
		TradeController.Report = report
		if MenuController.Current() ~= "Trade" then
			MenuController.Open("Trade")
		end
	elseif report.Message ~= "" then
		Toast.Show(report.Message, if report.Result == "Failed" then "error" else "info")
	end
	TradeController.Changed:Fire()
	updateResumeButton()
end

-- Asks another player for a trade. Yields.
function TradeController.Request(userId: number): boolean
	local ok, result = Toast.Call("Trade_Request", userId)
	if ok and result == "sent" then
		table.clear(TradeController.Sent) -- the server only keeps the newest request
		TradeController.Sent[userId] = os.clock() + TradeRules.RequestLifetime
		Toast.Show("Anfrage verschickt!", "success")
	end
	return ok
end

function TradeController.Init()
	Net.Listen("Trade_Incoming", function(info)
		removeIncoming(info.UserId)
		table.insert(incoming, {
			UserId = info.UserId,
			Name = info.Name,
			DisplayName = info.DisplayName,
			Expires = os.clock() + info.Lifetime,
		})
		showNext()
	end)
	Net.Listen("Trade_RequestGone", removeIncoming)
	Net.Listen("Trade_State", onState)
	Net.Listen("Trade_Ended", onEnded)
end

function TradeController.Start()
	local _, root = UIKit.Screen("TradeResume", Theme.Layer.Overlay)
	resumeButton = UIKit.Button({
		Name = "Resume",
		Text = "🤝  Handel läuft - zurück",
		Color = Theme.Colors.Gems,
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -136),
		Size = UDim2.fromOffset(270, 50),
		Parent = root,
		OnClick = function()
			MenuController.Open("Trade")
		end,
	})
	MenuController.Changed:Connect(updateResumeButton)
	updateResumeButton()

	task.spawn(function()
		while true do
			task.wait(0.25)
			local request, setTime = shownRequest, setPopupTime
			if request then
				local left = request.Expires - os.clock()
				if left <= -1 then -- normally the server withdraws it first
					removeIncoming(request.UserId)
				elseif setTime then
					setTime(left / TradeRules.RequestLifetime)
				end
			end
		end
	end)
end

return TradeController
