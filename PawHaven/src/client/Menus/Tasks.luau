--!strict
-- "Aufgaben": beginner guide, daily and weekly quests, achievements. args: { Tab = "Guide"|"Daily"|"Weekly"|"Achievements" }?
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Achievements = require(Shared.Config.Achievements)
local Economy = require(Shared.Config.Economy)
local Format = require(Shared.Util.Format)
local Quests = require(Shared.Config.Quests)
local WorldLayout = require(Shared.Config.WorldLayout)
local ClientData = require(script.Parent.Parent.ClientData)
local MenuController = require(script.Parent.Parent.MenuController)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.Toast)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local WaypointController = require(script.Parent.Parent.Controllers.WaypointController)

type State = {
	Title: string,
	Reward: Achievements.Reward?,
	Value: number,
	Goal: number,
	Status: "open" | "ready" | "done" | "locked",
}
type RowSpec = {
	Icon: string,
	Text: string?, -- extra explanation
	Area: string?,
	Menu: string?,
	Remote: { any }, -- name and arguments of the claim call
	Get: () -> State,
}
type Tab = {
	Id: string,
	Name: string,
	Signature: (data: any) -> string, -- the list is rebuilt when this changes
	Rows: (data: any) -> { RowSpec },
	Info: () -> string,
}

local Tasks = {}

local function questRows(scope: string, pool: { [string]: Quests.Template }): (data: any) -> { RowSpec }
	return function(data)
		local rows: { RowSpec } = {}
		local entries = data.Quests[scope] or {}
		for slot = 1, 10 do
			local key = tostring(slot)
			local template = entries[key] and pool[entries[key].Id]
			if template then
				table.insert(rows, {
					Icon = template.Icon,
					Area = template.Area,
					Remote = { "Quest_Claim", scope, key },
					Get = function(): State
						local entry = (ClientData.Get().Quests[scope] or {})[key] or { Progress = 0 }
						return {
							Title = string.format(template.Text, Format.Number(template.Goal)),
							Reward = template.Reward,
							Value = entry.Progress,
							Goal = template.Goal,
							Status = if entry.Claimed
								then "done"
								elseif entry.Progress >= template.Goal then "ready"
								else "open",
						}
					end,
				})
			end
		end
		return rows
	end
end

local function dailyRows(data: any): { RowSpec }
	local rows = questRows("Daily", Quests.Daily)(data)
	if #rows > 0 then
		local total = math.min(#rows, Quests.DailyBonusGoal)
		table.insert(rows, {
			Icon = "🎁",
			Text = `Extra-Belohnung für {total} tägliche Aufgaben`,
			Remote = { "Quest_Claim", "Bonus", "1" },
			Get = function(): State
				local quests = ClientData.Get().Quests
				local claimed = 0
				for _, entry in quests.Daily or {} do
					claimed += if entry.Claimed then 1 else 0
				end
				return {
					Title = "Tagesbonus",
					Reward = Quests.DailyBonus,
					Value = math.min(claimed, total),
					Goal = total,
					Status = if quests.BonusDay == quests.Day then "done" elseif claimed >= total then "ready" else "open",
				}
			end,
		})
	end
	return rows
end

local function guideRows(): { RowSpec }
	local rows: { RowSpec } = {}
	for i, step in Quests.Guide do
		table.insert(rows, {
			Icon = step.Icon,
			Text = step.Text,
			Area = step.Area,
			Menu = step.Menu,
			Remote = { "Quest_Claim", "Guide", tostring(i) },
			Get = function(): State
				local data = ClientData.Get()
				local current = data.Quests.Guide or 1
				local value = Achievements.Value(data, step.Metric)
				return {
					Title = `{i}. {step.Title}`,
					Reward = step.Reward,
					Value = if i > current then 0 else math.min(value, step.Goal),
					Goal = step.Goal,
					Status = if i < current
						then "done"
						elseif i > current then "locked"
						elseif value >= step.Goal then "ready"
						else "open",
				}
			end,
		})
	end
	return rows
end

local function achievementState(id: string): State
	local achievement = Achievements.List[id]
	local data = ClientData.Get()
	local claimed: number = data.Achievements[id] or 0
	local tier = achievement.Tiers[math.min(claimed + 1, #achievement.Tiers)]
	local value = Achievements.Value(data, achievement.Metric)
	local stars = string.rep("★", claimed) .. string.rep("☆", #achievement.Tiers - claimed)
	return {
		Title = `{achievement.Name}  {stars}`,
		Reward = tier.Reward,
		Value = math.min(value, tier.Goal),
		Goal = tier.Goal,
		Status = if claimed >= #achievement.Tiers then "done" elseif value >= tier.Goal then "ready" else "open",
	}
end

local function achievementRows(): { RowSpec }
	local ids: { string } = {}
	local rank: { [string]: number } = {}
	for id, achievement in Achievements.List do
		table.insert(ids, id)
		local status = achievementState(id).Status
		rank[id] = achievement.Order + (if status == "ready" then 0 elseif status == "open" then 1000 else 2000)
	end
	table.sort(ids, function(a, b)
		return rank[a] < rank[b]
	end)
	local rows: { RowSpec } = {}
	for _, id in ids do
		table.insert(rows, {
			Icon = Achievements.List[id].Icon,
			Text = "", -- filled with the goal of the current tier
			Remote = { "Achievement_Claim", id },
			Get = function()
				return achievementState(id)
			end,
		})
	end
	return rows
end

local function serverNow(): number
	return math.floor(workspace:GetServerTimeNow())
end

-- 2 days 5 h -> "2 T. 5 Std.", below one day h:mm:ss
local function countdown(seconds: number): string
	if seconds >= 86400 then
		return `{seconds // 86400} T. {seconds % 86400 // 3600} Std.`
	end
	return Format.Time(seconds)
end

local TABS: { Tab } = {
	{
		Id = "Guide",
		Name = "Einstieg",
		Signature = function(data)
			return tostring(data.Quests.Guide)
		end,
		Rows = guideRows,
		Info = function()
			local done = (ClientData.Get().Quests.Guide or 1) - 1
			return if done >= #Quests.Guide then "Alles geschafft! 🎉" else `{done} von {#Quests.Guide} Schritten`
		end,
	},
	{
		Id = "Daily",
		Name = "Täglich",
		Signature = function(data)
			return tostring(data.Quests.Day)
		end,
		Rows = dailyRows,
		Info = function()
			return "Neue Aufgaben in " .. countdown(Quests.SecondsToDailyReset(serverNow()))
		end,
	},
	{
		Id = "Weekly",
		Name = "Wöchentlich",
		Signature = function(data)
			return tostring(data.Quests.Week)
		end,
		Rows = questRows("Weekly", Quests.Weekly),
		Info = function()
			return "Neue Aufgaben in " .. countdown(Quests.SecondsToWeeklyReset(serverNow()))
		end,
	},
	{
		Id = "Achievements",
		Name = "Erfolge",
		Signature = function()
			return ""
		end,
		Rows = achievementRows,
		Info = function()
			local claimed, total = 0, 0
			local data = ClientData.Get()
			for id, achievement in Achievements.List do
				claimed += data.Achievements[id] or 0
				total += #achievement.Tiers
			end
			return `{claimed} von {total} Sternen`
		end,
	},
}

local function claim(remote: { any })
	local ok, result = Toast.Call(table.unpack(remote))
	if ok then
		local text = if type(result) == "table" then table.concat(result, ", ") else ""
		Toast.Show(if text ~= "" then "Belohnung: " .. text else "Belohnung abgeholt!", "reward")
	end
end

-- Returns a function that updates the row in place.
local function buildRow(list: Instance, order: number, spec: RowSpec): () -> ()
	local card = UIKit.Panel({ Name = "Row" .. order, Size = UDim2.new(1, 0, 0, 92), LayoutOrder = order, Parent = list })
	local stroke = UIKit.Stroke(Theme.Colors.Success, 2, 1)
	stroke.Parent = card
	local badge = UIKit.Panel({
		BackgroundColor3 = Theme.Colors.SurfaceAlt,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(58, 58),
		Parent = card,
	})
	local icon = UIKit.Text({
		Text = spec.Icon,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = badge,
	})
	local hasGuide = spec.Area ~= nil or spec.Menu ~= nil
	local right = if hasGuide then 224 else 172
	local title = UIKit.Text({
		Text = "",
		FontFace = Theme.Fonts.Bold,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(86, 8),
		Size = UDim2.new(1, -86 - right, 0, 22),
		Parent = card,
	})
	local detail = UIKit.Text({
		Style = "Small",
		Text = "",
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(86, 31),
		Size = UDim2.new(1, -86 - right, 0, 32),
		Parent = card,
	})
	local _, setProgress = UIKit.ProgressBar({
		Position = UDim2.fromOffset(86, 66),
		Size = UDim2.new(1, -86 - right, 0, 18),
		Parent = card,
	})
	local guideButton: TextButton? = nil
	if hasGuide then
		guideButton = UIKit.Button({
			Name = "Guide",
			Text = if spec.Area then "📍" else "➜",
			Color = Theme.Colors.Secondary,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -166, 0.5, 0),
			Size = UDim2.fromOffset(46, 44),
			Parent = card,
			OnClick = function()
				if spec.Area then
					local area = WorldLayout.Areas[spec.Area]
					MenuController.Close()
					WaypointController.Show(area.Center, area.Name, math.min(area.Size.X, area.Size.Y) * 0.35)
				elseif spec.Menu then
					MenuController.Open(spec.Menu)
				end
			end,
		})
	end
	local button = UIKit.Button({
		Name = "Claim",
		Text = "",
		TextSize = 17,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(142, 46),
		Parent = card,
		OnClick = function()
			claim(spec.Remote)
		end,
	})

	return function()
		local state = spec.Get()
		title.Text = state.Title
		local reward = if state.Reward then table.concat(Economy.Describe(state.Reward), ", ") else ""
		local text = spec.Text
		if spec.Remote[1] == "Achievement_Claim" then
			text = string.format(Achievements.List[spec.Remote[2]].Description, Format.Number(state.Goal))
		end
		detail.Text = (if text then text .. "\n" else "") .. (if state.Status == "done" then "" else "🎁 " .. reward)
		setProgress(
			if state.Status == "done" then 1 else state.Value / state.Goal,
			if state.Status == "done"
				then "Erledigt"
				else `{Format.Number(math.min(state.Value, state.Goal))} / {Format.Number(state.Goal)}`
		)
		local ready = state.Status == "ready"
		button.Text = if ready
			then "Abholen"
			elseif state.Status == "done" then "✓ Fertig"
			elseif state.Status == "locked" then "🔒"
			else "Offen"
		UIKit.SetEnabled(button, ready, Theme.Colors.Success)
		stroke.Transparency = if ready then 0 else 1
		card.BackgroundTransparency = if state.Status == "done" or state.Status == "locked" then 0.45 else 0
		icon.TextTransparency = if state.Status == "locked" then 0.5 else 0
		if guideButton then
			guideButton.Visible = state.Status == "open"
		end
	end
end

local function open(content: Frame, maid: any, args: any?)
	local list = UIKit.Scroll({
		Name = "List",
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 1, -50),
		Parent = content,
	})
	UIKit.List({ Padding = UDim.new(0, 10) }).Parent = list
	local info = UIKit.Text({
		Name = "Info",
		Text = "",
		FontFace = Theme.Fonts.Bold,
		TextSize = 15,
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.fromOffset(250, 40),
		Parent = content,
	})

	local current = TABS[1]
	local signature = ""
	local refreshers: { () -> () } = {}

	local function build()
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		table.clear(refreshers)
		local data = ClientData.Get()
		signature = current.Signature(data)
		local rows = current.Rows(data)
		for i, spec in rows do
			refreshers[i] = buildRow(list, i, spec)
		end
		if #rows == 0 then
			UIKit.Text({
				Style = "Heading",
				Text = "Deine Aufgaben werden vorbereitet. Schau gleich noch einmal vorbei!",
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.new(1, 0, 0, 120),
				Parent = list,
			})
		end
	end

	local tabFrame: Frame? = nil
	-- "Erfolge (2)": number of rewards that can be collected
	local function updateBadges()
		if not tabFrame then
			return
		end
		local data = ClientData.Get()
		for _, button in tabFrame:GetChildren() do
			local tab = if button:IsA("TextButton") then TABS[button.LayoutOrder] else nil
			if tab then
				local ready = 0
				for _, spec in tab.Rows(data) do
					ready += if spec.Get().Status == "ready" then 1 else 0
				end
				(button :: TextButton).Text = if ready > 0 then `{tab.Name} ({ready})` else tab.Name
			end
		end
	end

	local function refresh()
		if current.Signature(ClientData.Get()) ~= signature then
			build()
		end
		for _, update in refreshers do
			update()
		end
		info.Text = current.Info()
		updateBadges()
	end

	local closed = false
	local tabs: { { Id: string, Text: string } } = {}
	for i, tab in TABS do
		tabs[i] = { Id = tab.Id, Text = tab.Name }
	end
	local selectTab
	tabFrame, selectTab = UIKit.Tabs({ Size = UDim2.new(1, -260, 0, 40), Parent = content }, tabs, function(id)
		for _, tab in TABS do
			if tab.Id == id then
				current = tab
			end
		end
		list.CanvasPosition = Vector2.zero
		build()
		refresh()
	end)

	local wanted = type(args) == "table" and args.Tab or nil
	if not wanted and (ClientData.Get().Quests.Guide or 1) > #Quests.Guide then
		wanted = "Daily" -- the finished guide is no longer interesting
	end
	for _, tab in TABS do
		if tab.Id == wanted and tab ~= current then
			selectTab(tab.Id)
			break
		end
	end
	updateBadges()

	-- Several keys change together (claim: Quests, Cash, Stats, Inventory): refresh once per frame.
	local scheduled = false
	local function schedule()
		if not scheduled then
			scheduled = true
			task.defer(function()
				scheduled = false
				if not closed then
					refresh()
				end
			end)
		end
	end
	maid:Add(function()
		closed = true
	end)
	for _, key in { "Quests", "Achievements", "Stats", "Pets", "EquippedPets", "Journal", "Houses", "Vehicles", "Inventory", "Incubator" } do
		maid:Add(ClientData.OnChanged(key, schedule))
	end
	maid:Add(task.spawn(function()
		while true do
			task.wait(1)
			info.Text = current.Info()
		end
	end))
end

function Tasks.Init()
	MenuController.Register({
		Name = "Tasks",
		Title = "Aufgaben",
		Icon = "📋",
		Size = Vector2.new(900, 620),
		Open = open,
	})
end

return Tasks
