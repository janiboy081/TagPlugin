--!strict
--[[
	LeaderboardService
	* leaderstats (Cash, Haustiere) for every player.
	* Global rankings in OrderedDataStores, shown on boards at the southern corners of the plaza.
	Values are collected in `pending` and written once per cycle, so the request budget is only touched
	every few minutes no matter how often a value changes. Without DataStore access (Studio) or during an
	outage the boards rank the players of this server.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local DataService = require(script.Parent.DataService)

type Entry = { UserId: number, Value: number }
type Board = {
	Id: string,
	Title: string,
	Unit: string,
	Color: Color3,
	Offset: Vector3, -- from the centre of the plaza
	Value: (data: DataService.PlayerData) -> number,
	Rows: { { Name: TextLabel, Value: TextLabel } },
	Written: { [number]: number },
	Pending: { [number]: number },
}

local FIRST_REFRESH = 10
local REFRESH_INTERVAL = 180
local STATS_INTERVAL = 2
local LOG_INTERVAL = 1800
local ROWS = 10
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local WOOD = Color3.fromRGB(150, 104, 72)

local LeaderboardService = {}

local function board(id: string, title: string, unit: string, color: Color3, offset: Vector3, value: (DataService.PlayerData) -> number): Board
	return { Id = id, Title = title, Unit = unit, Color = color, Offset = offset, Value = value, Rows = {}, Written = {}, Pending = {} }
end

local boards: { Board } = {
	board("cash", "Reichste Spieler", "💵", Color3.fromRGB(78, 190, 112), Vector3.new(-72, 0, 54), function(data)
		return data.Cash
	end),
	board("pets", "Meiste Haustiere", "🐾", Color3.fromRGB(255, 122, 89), Vector3.new(-54, 0, 72), function(data)
		return TableUtil.Count(data.Pets)
	end),
	board("needs", "Beste Tierpfleger", "💛", Color3.fromRGB(64, 178, 191), Vector3.new(54, 0, 72), function(data)
		return data.Stats.NeedsCompleted or 0
	end),
	board("trades", "Fleißigste Händler", "🤝", Color3.fromRGB(150, 104, 240), Vector3.new(72, 0, 54), function(data)
		return data.Stats.TradesCompleted or 0
	end),
}

-- Physical boards ----------------------------------------------------------------------------------

local function make(className: string, props: { [string]: any }): any
	local instance = Instance.new(className :: any) :: any
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	instance.Parent = props.Parent
	return instance
end

local function label(props: { [string]: any }): TextLabel
	local all: { [string]: any } = {
		BackgroundTransparency = 1,
		FontFace = FONT,
		TextColor3 = Color3.fromRGB(62, 48, 74),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for key, value in props do
		all[key] = value
	end
	return make("TextLabel", all)
end

local function buildBoard(b: Board, parent: Instance)
	local model = make("Model", { Name = b.Id })
	local base = WorldLayout.Areas.plaza.Center + b.Offset
	-- the front (-Z of the frame) looks to the centre of the plaza
	local frame = CFrame.lookAt(base, Vector3.new(WorldLayout.Areas.plaza.Center.X, base.Y, WorldLayout.Areas.plaza.Center.Z))
	local function part(name: string, size: Vector3, offset: CFrame, color: Color3, collide: boolean): Part
		return make("Part", {
			Name = name, Size = size, CFrame = frame * offset, Color = color, Material = Enum.Material.SmoothPlastic,
			Anchored = true, CanCollide = collide, CanTouch = false, TopSurface = Enum.SurfaceType.Smooth,
			BottomSurface = Enum.SurfaceType.Smooth, Parent = model,
		})
	end
	part("PostLeft", Vector3.new(1, 15, 1), CFrame.new(-6, 7.5, 0.6), WOOD, true)
	part("PostRight", Vector3.new(1, 15, 1), CFrame.new(6, 7.5, 0.6), WOOD, true)
	part("Rim", Vector3.new(14, 12.4, 0.6), CFrame.new(0, 8.4, 0.1), b.Color, true)
	local screen = part("Screen", Vector3.new(13, 11.4, 0.3), CFrame.new(0, 8.4, -0.3), Color3.fromRGB(255, 251, 243), false)
	-- small pitched roof
	part("RoofLeft", Vector3.new(8.4, 0.6, 2.4), CFrame.new(-3.8, 16, 0.3) * CFrame.Angles(0, 0, math.rad(18)), b.Color, false)
	part("RoofRight", Vector3.new(8.4, 0.6, 2.4), CFrame.new(3.8, 16, 0.3) * CFrame.Angles(0, 0, math.rad(-18)), b.Color, false)

	local gui = make("SurfaceGui", {
		Name = "Ranking", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40, LightInfluence = 0, MaxDistance = 150, Parent = screen,
	})
	local head = make("Frame", { BackgroundColor3 = b.Color, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 66), Parent = gui })
	label({
		Text = b.Title, TextSize = 40, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1), Parent = head,
	})
	for i = 1, ROWS do
		local row = make("Frame", {
			Name = "Row" .. i, BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(243, 236, 224),
			BackgroundTransparency = if i % 2 == 1 then 0 else 1,
			Position = UDim2.fromOffset(12, 74 + (i - 1) * 37), Size = UDim2.new(1, -24, 0, 35), Parent = gui,
		})
		make("UICorner", { CornerRadius = UDim.new(0, 10), Parent = row })
		label({
			Text = if i == 1 then "🥇" elseif i == 2 then "🥈" elseif i == 3 then "🥉" else tostring(i),
			TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(0, 46, 1, 0), Parent = row,
		})
		b.Rows[i] = {
			Name = label({ Name = "PlayerName", Text = "", TextSize = 25, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -232, 1, 0), Parent = row }),
			Value = label({
				Name = "Value", Text = "", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -178, 0, 0), Size = UDim2.new(0, 168, 1, 0), Parent = row,
			}),
		}
	end
	model.Parent = parent
end

-- Rankings -----------------------------------------------------------------------------------------

local lastLog = -math.huge
local names: { [number]: string } = {}

-- Yields for unknown ids.
local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.DisplayName
	elseif not names[userId] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if not ok then
			return "Spieler" -- not cached: try again next time
		end
		names[userId] = name
	end
	return names[userId]
end

local function show(b: Board, entries: { Entry })
	for i, row in b.Rows do
		local entry = entries[i]
		row.Name.Text = if entry then nameOf(entry.UserId) elseif i == 1 then "Noch niemand - sei der Erste!" else ""
		row.Value.Text = if entry then `{Format.Short(entry.Value)} {b.Unit}` else ""
	end
end

local function localRanking(b: Board): { Entry }
	local entries: { Entry } = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.Get(player)
		local value = if data then b.Value(data) else 0
		if value > 0 then
			table.insert(entries, { UserId = player.UserId, Value = value })
		end
	end
	table.sort(entries, function(a: Entry, c: Entry)
		return a.Value > c.Value
	end)
	return entries
end

local function collect(player: Player)
	local data = DataService.Get(player)
	if not data or player.UserId <= 0 then -- test players of Studio have negative ids
		return
	end
	for _, b in boards do
		local value = math.floor(b.Value(data))
		if value ~= b.Written[player.UserId] then
			b.Pending[player.UserId] = value
		end
	end
end

local function hasBudget(kind: Enum.DataStoreRequestType): boolean
	return DataStoreService:GetRequestBudgetForRequestType(kind) > 5
end

local function refreshBoard(b: Board)
	local ok, result = pcall(function(): { Entry }
		local store = DataStoreService:GetOrderedDataStore("Ranking_v1_" .. b.Id)
		for userId, value in table.clone(b.Pending) do
			if not hasBudget(Enum.DataStoreRequestType.SetIncrementSortedAsync) then
				break -- the rest stays pending for the next cycle
			end
			store:SetAsync(tostring(userId), value)
			b.Written[userId] = value
			if b.Pending[userId] == value then
				b.Pending[userId] = nil
			end
		end
		if not hasBudget(Enum.DataStoreRequestType.GetSortedAsync) then
			error("no request budget", 0)
		end
		local entries: { Entry } = {}
		for _, item in store:GetSortedAsync(false, ROWS):GetCurrentPage() :: any do
			local userId = tonumber(item.key)
			if userId and item.value > 0 then
				table.insert(entries, { UserId = userId, Value = item.value })
			end
		end
		return entries
	end)
	if ok then
		show(b, result)
	else
		-- expected without API access in Studio and during outages: one line per half hour is enough
		if os.clock() - lastLog > LOG_INTERVAL then
			lastLog = os.clock()
			print("[Leaderboard] global ranking unavailable, showing this server:", result)
		end
		show(b, localRanking(b))
	end
end

-- Yields.
function LeaderboardService.Refresh()
	for _, player in Players:GetPlayers() do
		collect(player)
	end
	for _, b in boards do
		refreshBoard(b)
	end
	-- forget players who left and are completely written
	for _, b in boards do
		for userId in table.clone(b.Written) do
			if b.Pending[userId] == nil and not Players:GetPlayerByUserId(userId) then
				b.Written[userId] = nil
			end
		end
	end
end

-- leaderstats --------------------------------------------------------------------------------------

local function updateStats(player: Player)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		folder = make("Folder", { Name = "leaderstats" })
		make("IntValue", { Name = "Cash", Parent = folder })
		make("IntValue", { Name = "Haustiere", Parent = folder })
		folder.Parent = player
	end
	local stats = folder :: any
	stats.Cash.Value = math.floor(data.Cash)
	stats.Haustiere.Value = TableUtil.Count(data.Pets)
end

function LeaderboardService.Init()
	local old = workspace:FindFirstChild("Leaderboards")
	if old then
		old:Destroy()
	end
	local folder = make("Folder", { Name = "Leaderboards", Parent = workspace })
	for _, b in boards do
		buildBoard(b, folder)
		show(b, {})
	end
	DataService.PlayerLoaded:Connect(updateStats)
	DataService.PlayerReleasing:Connect(collect)
end

function LeaderboardService.Start()
	task.spawn(function()
		while true do
			task.wait(STATS_INTERVAL)
			for _, player in Players:GetPlayers() do
				updateStats(player)
			end
		end
	end)
	task.spawn(function()
		task.wait(FIRST_REFRESH)
		while true do
			LeaderboardService.Refresh()
			task.wait(REFRESH_INTERVAL)
		end
	end)
end

return LeaderboardService
