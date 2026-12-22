--!strict
-- Daily login streak (7 cards) and playtime rewards with live countdowns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

local DAY_ICONS = { "🌱", "🌸", "🎁", "🌞", "💎", "🌈", "👑" }

local function open(content: Frame, maid: any)
	-- Streak banner
	local banner = UIKit.Panel({ Size = UDim2.new(1, 0, 0, 76), Parent = content })
	UIKit.Text({
		Text = "🔥",
		TextSize = 40,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(0, 76, 1, 0),
		Parent = banner,
	})
	local streakLabel = UIKit.Text({
		Name = "Streak",
		Style = "Heading",
		Text = "",
		Position = UDim2.fromOffset(78, 12),
		Size = UDim2.new(1, -340, 0, 26),
		Parent = banner,
	})
	local hintLabel = UIKit.Text({
		Name = "Hint",
		Style = "Small",
		Text = "",
		Position = UDim2.fromOffset(78, 42),
		Size = UDim2.new(1, -340, 0, 20),
		Parent = banner,
	})
	local claim = UIKit.Button({
		Name = "ClaimDaily",
		Text = "",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(230, 50),
		Parent = banner,
		OnClick = function()
			local ok, result = Toast.Call("Daily_Claim")
			if ok then
				EconomyController.ShowRewards(`Tag {result.Day} geschafft!`, result.Rewards, `Serie: {result.Streak}`)
			end
		end,
	})

	-- Seven day cards
	local days = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 88),
		Size = UDim2.new(1, 0, 0, 206),
		Parent = content,
	}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal }) })
	type DayCard = { Frame: Frame, Stroke: UIStroke, Rewards: TextLabel, State: TextLabel }
	local cards: { DayCard } = {}
	for day = 1, #Economy.DailyRewards do
		local frame = UIKit.Panel({
			Name = "Day" .. day,
			Size = UDim2.new(1 / 7, -7, 1, 0),
			LayoutOrder = day,
			Parent = days,
		})
		local stroke = UIKit.Stroke(Theme.Colors.SurfaceAlt, 3)
		stroke.Parent = frame
		UIKit.Text({
			Text = `Tag {day}`,
			FontFace = Theme.Fonts.Title,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 10),
			Parent = frame,
		})
		UIKit.Text({
			Text = DAY_ICONS[day] or "🎁",
			TextSize = 40,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 34),
			Size = UDim2.new(1, 0, 0, 52),
			Parent = frame,
		})
		cards[day] = {
			Frame = frame,
			Stroke = stroke,
			Rewards = UIKit.Text({
				Text = "",
				TextSize = 14,
				FontFace = Theme.Fonts.Bold,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 88),
				Size = UDim2.new(1, -8, 0, 84),
				Parent = frame,
			}),
			State = UIKit.Text({
				Style = "Small",
				Text = "",
				FontFace = Theme.Fonts.Bold,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.new(0, 0, 1, -28),
				Parent = frame,
			}),
		}
	end

	-- Playtime
	UIKit.Text({
		Style = "Heading",
		Text = "⏰ Spielzeit heute",
		Position = UDim2.fromOffset(4, 306),
		Size = UDim2.fromScale(0.5, 0) + UDim2.fromOffset(0, 28),
		Parent = content,
	})
	local playedLabel = UIKit.Text({
		Name = "Played",
		Text = "",
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(0.5, -4, 0, 306),
		Size = UDim2.new(0.5, 0, 0, 28),
		Parent = content,
	})
	local rowFrame = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 342),
		Size = UDim2.new(1, 0, 0, 180),
		Parent = content,
	}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) }) })
	type PlayCard = { SetBar: (number, string?) -> (), Button: TextButton }
	local playCards: { PlayCard } = {}
	local count = #Economy.PlaytimeRewards
	for i, def in Economy.PlaytimeRewards do
		local frame = UIKit.Panel({
			Name = "Play" .. i,
			Size = UDim2.new(1 / count, -(count - 1) * 10 / count, 1, 0),
			LayoutOrder = i,
			Parent = rowFrame,
		}, { UIKit.Padding(12) })
		UIKit.Text({
			Text = `{def.Minutes} Minuten`,
			FontFace = Theme.Fonts.Title,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = frame,
		})
		UIKit.Text({
			Text = table.concat(Economy.Describe(def.Reward), "\n"),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 26),
			Size = UDim2.new(1, 0, 0, 44),
			Parent = frame,
		})
		local _, setBar = UIKit.ProgressBar({ Position = UDim2.fromOffset(0, 78), Parent = frame })
		local button = UIKit.Button({
			Name = "ClaimPlay" .. i,
			Text = "",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 44),
			Parent = frame,
			OnClick = function()
				local ok, result = Toast.Call("Daily_Playtime", i)
				if ok then
					EconomyController.ShowRewards("Danke fürs Spielen!", result.Rewards)
				end
			end,
		})
		playCards[i] = { SetBar = setBar, Button = button }
	end

	-- Runs once per second and on every data change.
	local function refreshPlaytime(now: number)
		local daily = ClientData.Get().Daily
		local seconds = Economy.PlaySeconds(daily, now)
		local claimed = if daily.PlayDay == Economy.DayOf(now) then daily.PlayClaimed or {} else {}
		playedLabel.Text = `Schon gespielt: {Format.Time(seconds)}`
		for i, card in playCards do
			local goal = Economy.PlaytimeRewards[i].Minutes * 60
			local left = math.ceil(goal - seconds)
			local done = claimed[tostring(i)] == true
			card.SetBar(seconds / goal, if left > 0 then Format.Time(left) else "Fertig!")
			card.Button.Text = if done then "✔ Abgeholt" elseif left > 0 then `Noch {Format.Time(left)}` else "Abholen"
			UIKit.SetEnabled(card.Button, not done and left <= 0, Theme.Colors.Success)
		end
	end

	local shownDay: number? = nil
	local function refreshStreak(now: number)
		local status = Economy.DailyStatus(ClientData.Get().Daily, now)
		shownDay = Economy.DayOf(now)
		streakLabel.Text = if status.Claimable and status.Streak == 1
			then "Starte heute deine Serie!"
			else `{if status.Claimable then status.Streak - 1 else status.Streak} {if status.Streak
				- (if status.Claimable then 1 else 0) == 1 then "Tag" else "Tage"} in Folge`
		local bonus = if status.Bonus > 0 then ` Dein Wochenbonus: +{math.floor(status.Bonus * 100 + 0.5)} %.` else ""
		hintLabel.Text = if status.Grace
			then "Puh, gestern verpasst - deine Serie bleibt dieses Mal trotzdem erhalten!"
			elseif status.Lost then "Deine alte Serie ist zu Ende. Auf ein Neues!"
			else `Komm jeden Tag vorbei: Jede volle Woche bringt mehr Cash und Gems.{bonus}`
		UIKit.SetEnabled(claim, status.Claimable, Theme.Colors.Primary)
		for day, card in cards do
			local isToday = day == status.Day
			local claimed = day < status.Day or (isToday and not status.Claimable)
			local reward = Economy.ScaleReward(Economy.DailyRewards[day], 1 + status.Bonus)
			card.Rewards.Text = table.concat(Economy.Describe(reward), "\n")
			card.State.Text = if claimed then "✔ Abgeholt" elseif isToday then "Heute!" else ""
			card.Stroke.Color = if claimed
				then Theme.Colors.Success
				elseif isToday then Theme.Colors.Primary
				else Theme.Colors.SurfaceAlt
			card.Frame.BackgroundColor3 = if claimed then Theme.Colors.SurfaceAlt else Theme.Colors.Surface
		end
	end

	local function tick()
		local now = EconomyController.Now()
		if shownDay ~= Economy.DayOf(now) then
			refreshStreak(now)
		end
		refreshPlaytime(now)
		claim.Text = if claim:GetAttribute("Disabled")
			then `Wieder in {Format.Time(Economy.SecondsToNextDay(now))}`
			else "Belohnung abholen"
	end
	tick()
	maid:Add(ClientData.OnChanged("Daily", function()
		shownDay = nil
		tick()
	end))
	maid:Add(task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end))
end

local Menu = {}

function Menu.Init()
	MenuController.Register({
		Name = "Daily",
		Title = "Tägliche Belohnungen",
		Icon = "📅",
		Size = Vector2.new(1080, 616),
		Open = open,
	})
end

return Menu
