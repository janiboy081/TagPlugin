--!strict
--[[
	NeedsController - need bubbles at the top centre of the screen: one pill per owner (player, equipped pets).
	Tapping a bubble opens a hint card (with usable items) and starts the guidance to the best place.
	Below the row sits the beginner guide pill until the guide is finished.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Achievements = require(Shared.Config.Achievements)
local Items = require(Shared.Config.Items)
local ModelPreview = require(Shared.Builders.ModelPreview)
local Needs = require(Shared.Config.Needs)
local Net = require(Shared.Net)
local PetMath = require(Shared.PetMath)
local Pets = require(Shared.Config.Pets)
local Quests = require(Shared.Config.Quests)
local Settings = require(Shared.Config.Settings)
local WorldLayout = require(Shared.Config.WorldLayout)
local ClientData = require(script.Parent.Parent.ClientData)
local MenuController = require(script.Parent.Parent.MenuController)
local Theme = require(script.Parent.Parent.UI.Theme)
local Toast = require(script.Parent.Parent.Toast)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local WaypointController = require(script.Parent.WaypointController)

type Bubble = { Button: TextButton, Icon: TextLabel, Fill: UIGradient, Celebrating: boolean, Progress: number }
type Group = { Frame: Frame, Bubbles: { [string]: Bubble }, Look: string }

local PLAYER = "player"
local BUBBLE = 42
local PHONE_SCALE = 1.2
local POPUP_SECONDS = 12
local MAX_ITEM_BUTTONS = 3
-- Where to go when no station is known on this client (streaming only loads the surroundings).
local FALLBACK_AREA: { [string]: string } = {
	hungry = "market", thirsty = "market", play = "market", sleep = "camping", shower = "beach",
}

local NeedsController = {}
local row: Frame
local rootFrame: Frame
local guidePill: TextButton
local groups: { [string]: Group } = {}
local popup: { Owner: string, Need: string, Frame: Frame, Id: number }? = nil
local popupCount = 0
local guided: { Owner: string, Need: string, Token: number }? = nil
local syncScheduled = false

local function equippedList(data: any): { string }
	local uids: { string } = {}
	for uid, on in data.EquippedPets do
		if on and data.Pets[uid] then
			table.insert(uids, uid)
		end
	end
	table.sort(uids)
	return uids
end

local function ownerName(ownerKey: string): string
	local pet = ClientData.Get().Pets[ownerKey]
	if not pet then
		return "Du"
	end
	return pet.Name or (if Pets[pet.Id] then Pets[pet.Id].Name else "Dein Tier")
end

-- Finding the way ---------------------------------------------------------------------------------

local function playerPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

-- Best place for a need: nearest matching area, else nearest loaded station, else a typical area.
function NeedsController._target(needId: string): (Vector3?, string?, number?)
	local need = Needs[needId]
	local from = playerPosition()
	if not need or not from then
		return nil, nil, nil
	end
	local bestArea: WorldLayout.Area? = nil
	local best = math.huge
	for _, zoneId in need.Zones do
		local area = WorldLayout.Areas[zoneId]
		if area and (area.Center - from).Magnitude < best then
			best = (area.Center - from).Magnitude
			bestArea = area
		end
	end
	if not bestArea then
		local bestPart: BasePart? = nil
		for _, part in CollectionService:GetTagged("Interact") do
			if
				part:IsA("BasePart")
				and part:IsDescendantOf(workspace)
				and part:GetAttribute("InteractType") == "Need"
				and part:GetAttribute("InteractId") == needId
				and math.abs(part.Position.Y - from.Y) < 200 -- not in an interior while outside and vice versa
			then
				local distance = (part.Position - from).Magnitude
				if distance < best then
					best = distance
					bestPart = part
				end
			end
		end
		if bestPart then
			local name = bestPart:GetAttribute("ObjectText")
			return bestPart.Position, if type(name) == "string" and name ~= "" then name else need.Name, 7
		end
		bestArea = WorldLayout.Areas[FALLBACK_AREA[needId] or ""]
	end
	if not bestArea then
		return nil, nil, nil
	end
	return bestArea.Center, bestArea.Name, math.min(bestArea.Size.X, bestArea.Size.Y) * 0.35
end

local function startGuidance(ownerKey: string, needId: string)
	local position, label, radius = NeedsController._target(needId)
	if position and label then
		guided = { Owner = ownerKey, Need = needId, Token = WaypointController.Show(position, label, radius) }
	end
end

-- Hint card ---------------------------------------------------------------------------------------

local function closePopup()
	if popup then
		popup.Frame:Destroy()
		popup = nil
	end
end

local function usableItems(needId: string): { { Id: string, Count: number } }
	local out: { { Id: string, Count: number } } = {}
	if not Needs[needId].Item then
		return out
	end
	for id, count in ClientData.Get().Inventory do
		local item = Items[id]
		if item and item.Restores == needId and count > 0 then
			table.insert(out, { Id = id, Count = count })
		end
	end
	table.sort(out, function(a, b)
		local pa, pb = Items[a.Id].Price or math.huge, Items[b.Id].Price or math.huge
		return if pa == pb then a.Id < b.Id else pa < pb
	end)
	return out
end

local function openPopup(ownerKey: string, needId: string)
	closePopup()
	local need = Needs[needId]
	local items = usableItems(needId)
	local height = if #items > 0 then 134 else 84
	local card = UIKit.Panel({
		Name = "NeedHint",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if UIKit.IsPhone() then 124 else 112),
		Size = UDim2.fromOffset(440, height),
		Stroke = need.Color,
		Parent = rootFrame,
	})
	UIKit.Text({
		Style = "Heading",
		Text = `{need.Icon} {ownerName(ownerKey)}: {need.Name}`,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -76, 0, 26),
		Parent = card,
	})
	UIKit.Text({
		Text = (if ownerKey == "player" then need.PlayerHint else nil) or need.Hint,
		TextSize = 16,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(16, 38),
		Size = UDim2.new(1, -76, 0, 40),
		Parent = card,
	})
	UIKit.CloseButton({
		Name = "CloseHint",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(42, 40),
		Parent = card,
		OnClick = closePopup,
	})
	if #items > 0 then
		local bar = UIKit.New("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(16, 82),
			Size = UDim2.new(1, -32, 0, 42),
			Parent = card,
		}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal }) })
		for i = 1, math.min(MAX_ITEM_BUTTONS, #items) do
			local entry = items[i]
			UIKit.Button({
				Text = `{Items[entry.Id].Icon} {Items[entry.Id].Name} x{entry.Count}`,
				TextSize = 14,
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Color = Theme.Colors.Success,
				Size = UDim2.fromOffset(130, 42),
				LayoutOrder = i,
				Parent = bar,
				OnClick = function()
					if ownerKey == PLAYER then
						Toast.Call("Need_UseItem", entry.Id)
					else
						Toast.Call("Pet_UseItem", ownerKey, entry.Id)
					end
				end,
			})
		end
	end
	popupCount += 1
	local id = popupCount
	popup = { Owner = ownerKey, Need = needId, Frame = card, Id = id }
	task.delay(POPUP_SECONDS, function()
		if popup and popup.Id == id then
			closePopup()
		end
	end)
end

local function onBubble(ownerKey: string, needId: string)
	if popup and popup.Owner == ownerKey and popup.Need == needId then
		closePopup()
		return
	end
	openPopup(ownerKey, needId)
	startGuidance(ownerKey, needId)
end

-- Bubbles -----------------------------------------------------------------------------------------

-- The gradient has a hard edge in its middle; moving it by (0.5 - progress) fills the bubble from below.
local function fillOffset(progress: number): Vector2
	return Vector2.new(0, 0.5 - math.clamp(progress, 0, 1))
end

local function createBubble(group: Group, ownerKey: string, needId: string, progress: number, order: number): Bubble
	local need = Needs[needId]
	local pale = need.Color:Lerp(Color3.new(1, 1, 1), 0.72)
	local button = UIKit.New("TextButton", {
		Name = needId,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(BUBBLE, BUBBLE),
		LayoutOrder = order,
		Parent = group.Frame,
	}, { UIKit.Corner(Theme.Corner.Pill), UIKit.Stroke(need.Color, 2) }) :: TextButton
	local fill = UIKit.New("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, pale),
			ColorSequenceKeypoint.new(0.495, pale),
			ColorSequenceKeypoint.new(0.505, need.Color),
			ColorSequenceKeypoint.new(1, need.Color),
		}),
		Offset = fillOffset(progress),
		Parent = button,
	}) :: UIGradient
	local icon = UIKit.Text({
		Name = "Icon",
		Text = need.Icon,
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = button,
	})
	local reward = UIKit.Text({
		Name = "Reward", Text = `+{need.Cash}`, FontFace = Theme.Fonts.Title, TextSize = 13, TextColor3 = Theme.Colors.TextOnColor, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = Theme.Colors.Cash,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.fromOffset(36, 17), ZIndex = 4,
		Visible = Settings.Read(ClientData.Get().Settings, "NeedRewards"), Parent = button,
	})
	UIKit.Corner(Theme.Corner.Pill).Parent = reward
	local area = if UIKit.IsTouch() then UIKit.TouchArea(button, 2, 10, 2, 12) else nil
	UIKit.Interactive(button, area)
	local scale = button:FindFirstChild("PressScale") :: UIScale
	scale.Scale = 0.2
	UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
	local bubble: Bubble = { Button = button, Icon = icon, Fill = fill, Celebrating = false, Progress = progress }
	local function click()
		if not bubble.Celebrating then
			onBubble(ownerKey, needId)
		end
	end
	button.Activated:Connect(click)
	if area then
		area.Activated:Connect(click)
	end
	return bubble
end

local function createGroup(ownerKey: string, order: number, look: string): Group
	local frame = UIKit.Panel({
		Name = "Owner_" .. ownerKey,
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0.15,
		Size = UDim2.fromOffset(0, 50),
		Radius = Theme.Corner.Pill,
		LayoutOrder = order,
		Parent = row,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
		}),
		UIKit.New("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) }),
	})
	local data = ClientData.Get()
	local pet = data.Pets[ownerKey]
	local model = if pet then ModelPreview.For(pet.Id, { Kind = pet.Kind, Age = PetMath.Age(pet.Xp) }) else nil
	if model then
		UIKit.ModelView({ Name = "Face", Size = UDim2.fromOffset(28, 34), LayoutOrder = 0, Parent = frame }, model)
	else
		UIKit.Text({
			Name = "Face",
			Text = if ownerKey == PLAYER then "🙂" else "🐾",
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromOffset(28, 34),
			LayoutOrder = 0,
			Parent = frame,
		})
	end
	return { Frame = frame, Bubbles = {}, Look = look }
end

local function celebrate(ownerKey: string, needId: string, cash: number)
	local group = groups[ownerKey]
	local bubble = group and group.Bubbles[needId]
	if not bubble or bubble.Celebrating then
		return
	end
	bubble.Celebrating = true
	bubble.Icon.Text = "✓"
	local label = bubble.Button:FindFirstChild("Reward") :: TextLabel?
	if label then
		label.Visible = false
	end
	bubble.Icon.FontFace = Theme.Fonts.Title
	bubble.Icon.TextColor3 = Theme.Colors.TextOnColor
	bubble.Fill.Color = ColorSequence.new(Theme.Colors.Success)
	local scale = bubble.Button:FindFirstChild("PressScale") :: UIScale
	scale.Scale = 1.45
	UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
	local reward = UIKit.Text({
		Text = `+{cash} 💵`,
		FontFace = Theme.Fonts.Title,
		TextColor3 = Theme.Colors.Cash,
		TextStrokeColor3 = Theme.Colors.Surface,
		TextStrokeTransparency = 0,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.8),
		Size = UDim2.fromOffset(90, 24),
		ZIndex = 5,
		Parent = bubble.Button,
	})
	UIKit.Tween(reward, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5, 1.5),
	})
	task.delay(1.1, function()
		if group.Bubbles[needId] == bubble then
			group.Bubbles[needId] = nil
		end
		bubble.Button:Destroy()
		NeedsController._scheduleSync()
	end)
end

local function updateGuide(data: any)
	local step = Quests.Guide[data.Quests.Guide or 0]
	guidePill.Visible = step ~= nil and not WaypointController.IsActive()
	if step then
		local ready = Achievements.Value(data, step.Metric) >= step.Goal
		guidePill.Text = if ready
			then "🎁 Geschafft! Belohnung abholen"
			else `{step.Icon} {data.Quests.Guide}/{#Quests.Guide}: {step.Title}`
		guidePill.BackgroundColor3 = if ready then Theme.Colors.Success else Theme.Colors.Surface
		guidePill.TextColor3 = if ready then Theme.Colors.TextOnColor else Theme.Colors.Text
	end
end

function NeedsController._sync()
	syncScheduled = false
	local data = ClientData.Get() :: any
	local owners = equippedList(data)
	table.insert(owners, 1, PLAYER)

	local wanted: { [string]: boolean } = {}
	for order, ownerKey in owners do
		local needs = data.Needs[ownerKey] or {}
		local group = groups[ownerKey]
		-- rebuild the portrait when the pet grew up
		local pet = data.Pets[ownerKey]
		local look = if pet then `{pet.Id}{pet.Kind}{PetMath.Age(pet.Xp)}` else ""
		if group and group.Look ~= look then
			group.Frame:Destroy()
			groups[ownerKey] = nil
			group = nil :: any
		end
		if not group and next(needs) ~= nil then
			group = createGroup(ownerKey, order, look)
			groups[ownerKey] = group
		end
		if group then
			group.Frame.LayoutOrder = order
			for needId, state in needs do
				if Needs[needId] then
					local bubble = group.Bubbles[needId]
					if not bubble then
						group.Bubbles[needId] = createBubble(group, ownerKey, needId, state.Progress, state.StartedAt % 1000000 + 1)
					elseif not bubble.Celebrating and bubble.Progress ~= state.Progress then
						bubble.Progress = state.Progress
						-- linear and as long as a server tick: looks continuous
						UIKit.Tween(bubble.Fill, TweenInfo.new(1, Enum.EasingStyle.Linear), { Offset = fillOffset(state.Progress) })
					end
				end
			end
			for needId, bubble in group.Bubbles do
				if not needs[needId] and not bubble.Celebrating then
					bubble.Button:Destroy();
					(group.Bubbles :: any)[needId] = nil
				end
			end
			wanted[ownerKey] = next(group.Bubbles) ~= nil
		end
	end
	for ownerKey, group in groups do
		if not wanted[ownerKey] then
			group.Frame:Destroy()
			groups[ownerKey] = nil
		end
	end

	local function active(ownerKey: string, needId: string): boolean
		local needs = data.Needs[ownerKey]
		return table.find(owners, ownerKey) ~= nil and needs ~= nil and needs[needId] ~= nil
	end
	if popup and not active(popup.Owner, popup.Need) then
		closePopup()
	end
	if guided and not active(guided.Owner, guided.Need) then
		WaypointController.Hide(guided.Token)
		guided = nil
	end
	updateGuide(data)
end

function NeedsController._scheduleSync()
	if not syncScheduled then
		syncScheduled = true
		task.defer(NeedsController._sync)
	end
end

function NeedsController.Start()
	local _, root = UIKit.Screen("Needs", Theme.Layer.Hud)
	rootFrame = root
	local phone = UIKit.IsPhone()
	row = UIKit.New("Frame", {
		Name = "Row",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(520, 50),
		Parent = root,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		UIKit.New("UIScale", { Scale = if phone then PHONE_SCALE else 1 }),
	})
	guidePill = UIKit.Button({
		Name = "Guide",
		Text = "",
		TextSize = 16,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if phone then 84 else 72),
		Size = UDim2.fromOffset(330, 40),
		Visible = false,
		Parent = root,
		OnClick = function()
			MenuController.Open("Tasks", { Tab = "Guide" })
		end,
	})

	Net.Listen("Need_Done", celebrate)
	for _, key in { "Needs", "EquippedPets", "Pets", "Quests", "Stats", "Incubator", "Houses" } do
		ClientData.OnChanged(key, NeedsController._scheduleSync)
	end
	ClientData.OnChanged("Inventory", function()
		if popup then
			openPopup(popup.Owner, popup.Need) -- new counts
		end
		NeedsController._scheduleSync()
	end)
	WaypointController.Changed:Connect(NeedsController._scheduleSync)
	MenuController.Changed:Connect(function()
		root.Visible = not MenuController.HidesHud()
	end)
	NeedsController._sync()
end

return NeedsController
