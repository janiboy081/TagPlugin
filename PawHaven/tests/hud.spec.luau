-- HUD, title screen, main menu, profile, settings, map, emotes, name tags, leaderboards, fast travel.
local roblox = require("@lune/roblox")
local Vector2, Vector3 = roblox.Vector2, roblox.Vector3
local STORE = "PlayerData_v1"
local MINE = { "Main", "Profile", "Settings", "Map", "Backpack" }

-- Layout engine: enough of Roblox' rules to find overlaps ------------------------------------------
local TOPBAR = 58

local function pads(node)
	for _, c in node:GetChildren() do
		if c:IsA("UIPadding") then
			return c.PaddingLeft.Offset, c.PaddingTop.Offset, c.PaddingRight.Offset, c.PaddingBottom.Offset
		end
	end
	return 0, 0, 0, 0
end

local function scaleOf(node)
	local s = 1
	for _, c in node:GetChildren() do
		if c:IsA("UIScale") and c.Name ~= "PressScale" then
			s *= c.Scale
		end
	end
	return s
end

local function textWidth(label)
	local n = utf8.len(label.Text) or #label.Text
	return n * label.TextSize * 0.56
end

-- rects: node -> { X, Y, W, H, Scale } in real pixels
local function solve(node, parent, rects, at)
	local s = parent.Scale * scaleOf(node)
	local size, pos, anchor = node.Size, node.Position, node.AnchorPoint
	local own = s / parent.Scale
	local w = (parent.W * size.X.Scale + size.X.Offset * parent.Scale) * own
	local h = (parent.H * size.Y.Scale + size.Y.Offset * parent.Scale) * own
	if node.AutomaticSize == roblox.Enum.AutomaticSize.X and node:IsA("TextLabel") then
		w = math.max(w, (textWidth(node) + 24) * s)
	end
	local x, y
	if at then
		x, y = at.X, at.Y
	else
		x = parent.X + parent.W * pos.X.Scale + pos.X.Offset * parent.Scale - w * anchor.X
		y = parent.Y + parent.H * pos.Y.Scale + pos.Y.Offset * parent.Scale - h * anchor.Y
	end
	rects[node] = { X = x, Y = y, W = w, H = h, Scale = s }
	local l, t, r, b = pads(node)
	local inner = { X = x + l * s, Y = y + t * s, W = w - (l + r) * s, H = h - (t + b) * s, Scale = s }
	local list
	for _, c in node:GetChildren() do
		if c:IsA("UIListLayout") then
			list = c
		end
	end
	local children = {}
	for _, c in node:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			table.insert(children, c)
		end
	end
	if list then
		table.sort(children, function(a, c)
			return a.LayoutOrder < c.LayoutOrder
		end)
		local horizontal = list.FillDirection == roblox.Enum.FillDirection.Horizontal
		local cx, cy = inner.X, inner.Y
		for _, c in children do
			solve(c, inner, rects, { X = cx, Y = cy })
			local step = list.Padding.Offset * s
			if horizontal then
				cx += rects[c].W + step
				if list.Wraps and cx > inner.X + inner.W then
					cx, cy = inner.X, cy + rects[c].H + step
					solve(c, inner, rects, { X = cx, Y = cy })
					cx += rects[c].W + step
				end
			else
				cy += rects[c].H + step
			end
		end
	else
		for _, c in children do
			solve(c, inner, rects)
		end
	end
end

local function layout(gui, viewport)
	local rects = {}
	local top = if gui.IgnoreGuiInset then 0 else TOPBAR
	local screen = { X = 0, Y = top, W = viewport.X, H = viewport.Y - top, Scale = 1 }
	for _, c in gui:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			solve(c, screen, rects)
		end
	end
	return rects, screen
end

local function intersects(a, b, slack)
	slack = slack or 1
	return a.X + slack < b.X + b.W and b.X + slack < a.X + a.W and a.Y + slack < b.Y + b.H and b.Y + slack < a.Y + a.H
end

local function describe(node)
	return `{node:GetFullName():match("PlayerGui%.(.+)$")} "{if node:IsA("TextLabel") or node:IsA("TextButton") then node.Text else ""}"`
end

local function interesting(node)
	return node:IsA("TextButton") or (node:IsA("TextLabel") and node.Text ~= "")
end

-- Shapes of a symbol (UI/Icons) and the row that replaces an emoji text.
local function drawing(node)
	while node do
		if node.Name:sub(1, 5) == "Icon_" or node.Name == "IconRow" or node.Name == "Header" then
			return true
		end
		node = node.Parent
	end
	return false
end

-- Siblings with text or buttons must not cover each other, children stay inside of their parent, text fits.
local function assertLayout(gui, viewport, root)
	local rects, screen = layout(gui, viewport)
	local problems = {}
	for node, r in rects do
		if node:IsDescendantOf(root) and not drawing(node) then
			local p = rects[node.Parent]
			local scrolls = node.Parent:IsA("ScrollingFrame") or node:FindFirstAncestorWhichIsA("ScrollingFrame") ~= nil
			if p and node.Name ~= "Badge" and node.Name ~= "Knob" and not scrolls and (r.X < p.X - 2 or r.Y < p.Y - 2 or r.X + r.W > p.X + p.W + 2 or r.Y + r.H > p.Y + p.H + 2) then
				table.insert(problems, `outside of its parent: {describe(node)}`)
			end
			if interesting(node) and node.Text ~= "" then
				local width, lineHeight = textWidth(node) * r.Scale, node.TextSize * r.Scale
				local lines = if node.TextWrapped then math.ceil(width / r.W) else 1
				local truncated = node.TextTruncate ~= roblox.Enum.TextTruncate.None
				if (lines * lineHeight > r.H + 3 or (lines == 1 and width > r.W * 1.12)) and not truncated and utf8.len(node.Text) > 3 then
					table.insert(problems, `text does not fit: {describe(node)} needs {math.floor(width)}x{math.floor(lines * lineHeight)}, has {math.floor(r.W)}x{math.floor(r.H)}`)
				end
			end
			for _, other in node.Parent:GetChildren() do
				local o = rects[other]
				if o and other ~= node and interesting(node) and interesting(other) and node.Name ~= "Badge" and other.Name ~= "Badge" and node.ZIndex == other.ZIndex and intersects(r, o) then
					table.insert(problems, `overlap: {describe(node)} / {describe(other)}`)
				end
			end
			if node:IsA("TextButton") and node.Name ~= "Backdrop" and (r.W < 20 or r.H < 20) then
				table.insert(problems, `tiny button: {describe(node)}`)
			end
		end
	end
	if root:IsA("GuiObject") then
		local r = rects[root]
		if r.X < -1 or r.Y < screen.Y - 1 or r.X + r.W > viewport.X + 1 or r.Y + r.H > viewport.Y + 1 then
			table.insert(problems, `{root.Name} leaves the screen: {r.X} {r.Y} {r.W} {r.H}`)
		end
	end
	if #problems > 0 then
		error("\n" .. table.concat(problems, "\n", 1, math.min(12, #problems)), 2)
	end
	return rects
end

-- Helpers -------------------------------------------------------------------------------------------
local FOREIGN = {}
local ROBLOX_BUTTONS = 164 -- width of menu, chat and voice on a phone

local function boot(Sim, setup, phone)
	local sim = Sim.new()
	sim:StartServer()
	local player = sim:AddPlayer("Anna", 7)
	if setup then
		setup(sim, player)
	end
	if phone then
		local camera = sim._create("Camera")
		camera.Parent = sim.workspace
		rawget(camera, "_raw").overrides = { ViewportSize = phone }
		sim.workspace.CurrentCamera = camera
		rawget(sim._services.UserInputService, "_raw").overrides.TouchEnabled = true
		rawget(sim._services.GuiService, "_raw").overrides.TopbarInset = roblox.Rect.new(ROBLOX_BUTTONS, 0, phone.X, TOPBAR)
	end
	local client = sim:StartClient(player)
	return sim, player, client
end

-- The simulator's Humanoid has no Health.
local function health(player, value)
	rawget(player.Character:FindFirstChildOfClass("Humanoid"), "_raw").props.Health = value
end

local function resize(sim, viewport)
	local camera = sim.workspace.CurrentCamera
	rawget(camera, "_raw").overrides.ViewportSize = viewport
	local signal = rawget(camera, "_raw").propSignals.ViewportSize
	if signal then
		signal:Fire()
	end
	sim:Advance(0.1)
end

local function enterGame(sim, player, role)
	sim:Advance(3)
	sim:Click(player, "Spielen", player.PlayerGui.TitleScreen)
	if role then
		sim:Click(player, role, player.PlayerGui.TitleScreen)
	end
	sim:Advance(2)
end

local function find(root, name)
	return assert(root:FindFirstChild(name, true), "missing " .. name)
end

local function press(sim, key)
	sim._services.UserInputService.InputBegan:Fire({ KeyCode = roblox.Enum.KeyCode[key], UserInputType = roblox.Enum.UserInputType.Keyboard }, false)
	sim:Advance(0.5)
end

return {
	["settings are validated, stored and survive a rejoin"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local player = sim:AddPlayer("Anna", 7)
		local data = function(p)
			return sim:Require("Services.DataService").Get(p)
		end
		local bad = {
			{ "Cash", 5 }, { "Music", "loud" }, { "Music", 0 / 0 }, { "ShowOtherPets", 1 }, { "TradeRequests", "Enemies" }, { "Role", "Admin" },
			{ "Role", true }, { "__index", true }, { "Music" },
		}
		for _, case in bad do
			local before = data(player).Settings.Music
			assert(not sim:Call(player, "Settings_Set", table.unpack(case)), "accepted " .. tostring(case[1]))
			assert(data(player).Settings.Music == before and data(player).Settings.Role == nil)
			sim:Advance(0.5)
		end
		local ok, value = sim:Call(player, "Settings_Set", "Music", 7)
		assert(ok and value == 1, "not clamped")
		assert(sim:Call(player, "Settings_Set", "Role", "Parent"))
		assert(sim:Call(player, "Settings_Set", "TradeRequests", "Friends"))
		assert(player:GetAttribute("Role") == "Parent")
		sim:RemovePlayer(player)
		sim:Advance(3)
		assert(sim.StoreData[STORE].player_7.Data.Settings.Role == "Parent")
		local again = sim:AddPlayer("Anna", 7)
		sim:Advance(1)
		assert(data(again).Settings.TradeRequests == "Friends" and again:GetAttribute("Role") == "Parent")
		sim:AssertClean(FOREIGN)
	end,

	["role scales the body relative to the own avatar"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local player = sim:AddPlayer("Anna")
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		local height = sim._create("NumberValue")
		height.Name, height.Value, height.Parent = "BodyHeightScale", 1.05, humanoid
		assert(sim:Call(player, "Settings_Set", "Role", "Child"))
		assert(math.abs(height.Value - 1.05 * 0.72) < 1e-6)
		assert(sim:Call(player, "Settings_Set", "Role", "Parent"))
		assert(math.abs(height.Value - 1.05) < 1e-6, "scales accumulate")
		assert(sim:Call(player, "Settings_Set", "Role", "Child"))
		height.Value = 0.9 -- the avatar finished loading with its real proportions
		player.CharacterAppearanceLoaded:Fire(player.Character)
		sim:Advance(0.1)
		assert(math.abs(height.Value - 0.9 * 0.72) < 1e-6)
	end,

	["profiles contain public fields only"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local anna, ben = sim:AddPlayer("Anna", 7), sim:AddPlayer("Ben", 8)
		local PetService = sim:Require("Services.PetService")
		local pet = PetService.Create(ben, "puppy", { Origin = "test" })
		pet.Favorite = true
		local ok, profile = sim:Call(anna, "Profile_Get", 8)
		assert(ok, profile)
		assert(profile.DisplayName == "Ben" and profile.PetCount == 1 and profile.Discovered == 1 and #profile.Favorites == 1)
		assert(profile.Favorites[1].Id == "puppy" and profile.Favorites[1].Uid == nil)
		for _, key in { "Cash", "Gems", "Settings", "Receipts", "TradeHistory", "HouseEditors", "Inventory", "Flags" } do
			assert(profile[key] == nil, key .. " leaked")
		end
		assert(not sim:Call(anna, "Profile_Get", 999))
		assert(not sim:Call(anna, "Profile_Get", "8"))
		assert(not sim:Call(anna, "Profile_Get", { 8 }))
	end,

	["fast travel costs money, has a cooldown and needs a living character"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local player = sim:AddPlayer("Anna")
		local Economy = sim:Require("Services.EconomyService")
		local Layout, Settings = sim:Require("Shared.Config.WorldLayout"), sim:Require("Shared.Config.Settings")
		local root = player.Character.HumanoidRootPart
		health(player, 100)
		local cash = Economy.Balance(player, "Cash")
		assert(not sim:Call(player, "Map_Travel", "moon"))
		sim:Advance(2)
		assert(not sim:Call(player, "Map_Travel", { X = 1 }))
		assert(Economy.Balance(player, "Cash") == cash)
		sim:Advance(2)
		local went, why = sim:Call(player, "Map_Travel", "school")
		assert(went, tostring(why) .. table.concat(sim.Warnings, "\n"))
		assert(Economy.Balance(player, "Cash") == cash - Settings.Travel.Cost)
		local school = Layout.Areas.school
		assert((root.Position - school.Center).Magnitude < 110, "not at the school")
		sim:Advance(2)
		local ok, message = sim:Call(player, "Map_Travel", "beach")
		assert(not ok and message:find("Sekunden"), message)
		assert(Economy.Balance(player, "Cash") == cash - Settings.Travel.Cost)
		sim:Advance(Settings.Travel.Cooldown)
		health(player, 0)
		assert(not sim:Call(player, "Map_Travel", "beach"))
		health(player, 100)
		assert(Economy.TrySpend(player, "Cash", Economy.Balance(player, "Cash"), "test"))
		sim:Advance(1)
		ok, message = sim:Call(player, "Map_Travel", "beach")
		assert(not ok and message:find("Geld"), message)
	end,

	["fast travel leaves the vehicle first"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local player = sim:AddPlayer("Anna")
		health(player, 100)
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		local cash = sim:Require("Services.EconomyService").Balance(player, "Cash")
		local seat = sim._create("Seat")
		local Vehicles = sim:Require("Services.VehicleService")
		local exits = 0
		Vehicles.Exit = function()
			exits += 1
		end
		rawget(humanoid, "_raw").props.SeatPart = seat
		assert(not sim:Call(player, "Map_Travel", "school"), "teleported together with the seat")
		assert(exits == 1 and sim:Require("Services.EconomyService").Balance(player, "Cash") == cash)
		Vehicles.Exit = function()
			rawget(humanoid, "_raw").props.SeatPart = nil
		end
		sim:Advance(2)
		assert(sim:Call(player, "Map_Travel", "school"))
		assert(sim:Require("Services.EconomyService").Balance(player, "Cash") == cash - 25)
	end,

	["arrival points are outside of every other building"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local Social, Layout = sim:Require("Services.SocialService"), sim:Require("Shared.Config.WorldLayout")
		for id in Layout.Areas do
			local p = Social.ArrivalPoint(id).Position
			for _, other in { "eggshop", "petshop", "furnitureshop", "market", "school", "hospital", "dealership", "cave" } do
				local a = Layout.Areas[other]
				assert(math.abs(p.X - a.Center.X) > a.Size.X / 2 or math.abs(p.Z - a.Center.Z) > a.Size.Y / 2, `{id} arrives inside of {other}`)
			end
			for i, lot in Layout.Lots do
				assert(math.abs(p.X - lot.Position.X) >= 32 or math.abs(p.Z - lot.Position.Z) > 32, `{id} arrives on lot {i}`)
			end
		end
	end,

	["leaderboards stand free on the plaza"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local parent = sim._create("Folder")
		sim:Require("World.Plaza").Build(sim:Require("World.Kit").new(parent, roblox.CFrame.new()))
		local function box(part)
			local cf, h = part.CFrame, part.Size / 2
			local x, y, z = cf.RightVector, cf.UpVector, cf.LookVector
			local e = Vector3.new(
				math.abs(x.X) * h.X + math.abs(y.X) * h.Y + math.abs(z.X) * h.Z,
				math.abs(x.Y) * h.X + math.abs(y.Y) * h.Y + math.abs(z.Y) * h.Z,
				math.abs(x.Z) * h.X + math.abs(y.Z) * h.Y + math.abs(z.Z) * h.Z
			)
			return cf.Position - e, cf.Position + e
		end
		local hits = {}
		for _, board in sim.workspace.Leaderboards:GetDescendants() do
			if board:IsA("BasePart") and (board.Name == "Rim" or board.Name:find("Post")) then
				local a, b = box(board)
				for _, part in parent:GetDescendants() do
					if part:IsA("BasePart") then
						local c, d = box(part)
						if d.Y > 1.2 and a.X < d.X and c.X < b.X and a.Y < d.Y and c.Y < b.Y and a.Z < d.Z and c.Z < b.Z then
							hits[`{board.Parent.Name} / {part.Parent.Name}.{part.Name} at {part.Position}`] = true
						end
					end
				end
			end
		end
		local list = {}
		for hit in hits do
			table.insert(list, hit)
		end
		assert(#list == 0, table.concat(list, "\n"))
	end,

	["emojis reach nearby players only and are rate limited"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local anna, ben, far = sim:AddPlayer("Anna"), sim:AddPlayer("Ben"), sim:AddPlayer("Far")
		sim:MoveTo(far, Vector3.new(900, 5, 0))
		local logBen, logFar = sim:Record(ben), sim:Record(far)
		local function bubbles(log)
			local n = 0
			for _, entry in log do
				n += if entry.Name == "Emote_Bubble" then 1 else 0
			end
			return n
		end
		sim:Send(anna, "Emote_Emoji", "hacked")
		assert(bubbles(logBen) == 0)
		sim:Advance(3)
		for _ = 1, 20 do
			sim:Send(anna, "Emote_Emoji", "love")
		end
		assert(bubbles(logBen) == 2, "got " .. bubbles(logBen))
		assert(bubbles(logFar) == 0)
	end,

	["leaderboards rank globally and fall back quietly during an outage"] = function(Sim)
		local sim = Sim.new()
		sim.StoreData.ordered_Ranking_v1_cash = { ["55"] = 1e6 }
		sim:StartServer()
		local player = sim:AddPlayer("Anna", 7)
		sim:Advance(20)
		local boards = sim.workspace.Leaderboards
		local rows = find(boards.cash, "Ranking")
		assert(rows.Row1.Value.Text:find("1,0 Mio"), rows.Row1.Value.Text)
		assert(rows.Row2.PlayerName.Text == "Anna", rows.Row2.PlayerName.Text)
		assert(sim.StoreData.ordered_Ranking_v1_cash["7"] >= 100)
		assert(player.leaderstats.Cash.Value >= 100 and player.leaderstats.Haustiere.Value == 0)
		-- value of a player who leaves right after a change is still written
		sim:Require("Services.EconomyService").Add(player, "Cash", 5e6, "test")
		sim:RemovePlayer(player)
		sim:Advance(200)
		assert(sim.StoreData.ordered_Ranking_v1_cash["7"] > 5e6)
		assert(rows.Row1.Value.Text:find("5,0 Mio"), rows.Row1.Value.Text)
		sim:AssertClean(FOREIGN)

		local offline = Sim.new()
		offline:StartServer()
		offline:AddPlayer("Ben", 8)
		offline.StoreFail = true
		offline:Advance(20)
		assert(find(offline.workspace.Leaderboards.cash, "Ranking").Row1.PlayerName.Text == "Ben")
		for _, warning in offline.Warnings do
			assert(not warning:find("Leaderboard"), warning)
		end
	end,

	["title screen: play, role choice, then the HUD appears"] = function(Sim)
		local sim, player = boot(Sim)
		assert(player:GetAttribute("TitleScreen") == true and not player.PlayerGui.Hud.Enabled)
		sim:Advance(3)
		local title = player.PlayerGui.TitleScreen
		assertLayout(title, Vector2.new(1280, 720), title.Root.Center)
		sim:Click(player, "Einstellungen", title)
		assert(player.PlayerGui:FindFirstChild("Menu_Settings"))
		sim:Click(player, "Spielen", title)
		assert(player.PlayerGui:FindFirstChild("Menu_Settings") == nil)
		assertLayout(title, Vector2.new(1280, 720), title.Root.Center)
		sim:Click(player, "Elternteil", title)
		sim:Advance(2)
		assert(player:GetAttribute("TitleScreen") == false and player.PlayerGui.Hud.Enabled)
		assert(player.PlayerGui:FindFirstChild("TitleScreen") == nil, "title not removed")
		assert(sim:Require("Services.DataService").Get(player).Settings.Role == "Parent")
		sim:AssertClean(FOREIGN)
	end,

	["loading: a pet runs over the paw prints and makes room for the buttons"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local player = sim:AddPlayer("Anna", 7)
		local seen = {}
		for i = 1, 20 do
			sim.task.delay(i * 0.1, function() -- StartClient runs for two seconds
				local gui = player.PlayerGui:FindFirstChild("TitleScreen")
				local run = gui and gui:FindFirstChild("PetRun", true)
				if run then
					assert(find(run, "Pet"):FindFirstChildOfClass("Model"))
					table.insert(seen, { X = find(run, "Pet").Position.X.Offset, Text = find(gui, "LoadingText").Text })
				end
			end)
		end
		sim:StartClient(player)
		local first, last = seen[1], seen[#seen]
		assert(first and last.X > first.X + 100 and last.Text ~= first.Text, "the pet does not run")
		sim:Advance(1)
		assert(not player.PlayerGui.TitleScreen:FindFirstChild("PetRun", true) and find(player.PlayerGui.TitleScreen, "Play"))
		sim:AssertClean(FOREIGN)
	end,

	["title screen never locks a player out"] = function(Sim)
		-- no character: loading ends by timeout
		local sim, player = boot(Sim, function(_, p)
			p.Character:Destroy()
			rawget(p, "_raw").props.Character = nil
		end)
		sim:Advance(9)
		sim:Click(player, "Spielen", player.PlayerGui.TitleScreen)
		-- the server does not answer: the role is not stored, but the game starts
		local remote = sim.Shared.NetRemotes.Settings_Set
		remote.OnServerInvoke = function()
			sim.task.wait(1e6)
		end
		sim:Click(player, "Kind", player.PlayerGui.TitleScreen)
		sim:Advance(6)
		assert(player:GetAttribute("TitleScreen") == false)
	end,

	["returning players skip the role choice"] = function(Sim)
		local sim, player = boot(Sim, function(s, p)
			assert(s:Call(p, "Settings_Set", "Role", "Child"))
		end)
		enterGame(sim, player)
		assert(player:GetAttribute("TitleScreen") == false)
	end,

	["currency counts up and shows a popup"] = function(Sim)
		local sim, player = boot(Sim)
		enterGame(sim, player, "Kind")
		local pill = find(player.PlayerGui.Hud, "Cash")
		local before = sim:Require("Services.DataService").Get(player).Cash
		sim:Require("Services.EconomyService").Add(player, "Cash", 1234, "test")
		sim:Advance(0.3)
		assert(find(player.PlayerGui.Hud.Root.Currency, "Popup").Text == "+1.234")
		sim:Advance(2)
		assert(pill.Amount.Text == sim:Require("Shared.Util.Format").Short(before + 1234), pill.Amount.Text)
		assert(player.PlayerGui.Hud.Root.Currency:FindFirstChild("Popup") == nil)
	end,

	["buttons open menus, show badges and hide while driving"] = function(Sim)
		local sim, player, client = boot(Sim)
		enterGame(sim, player, "Kind")
		local Menus = client.Require("MenuController")
		local hud = player.PlayerGui.Hud.Root
		Menus.Close()
		for _, case in { { "B", "Backpack" }, { "M", "Map" } } do
			press(sim, case[1])
			assert(Menus.Current() == case[2])
			press(sim, case[1])
			assert(Menus.Current() == nil)
		end
		for _, button in hud.SideBar:GetChildren() do
			if button:IsA("TextButton") and button.Name ~= "Emotes" then
				sim.task.spawn(function()
					button.Activated:Fire()
				end)
				sim:Advance(0.5)
				assert(Menus.Current() == button.Name, button.Name .. " opens nothing")
				Menus.Close()
			end
		end
		for _, attribute in { "Driving", "Decorating" } do
			player:SetAttribute(attribute, true)
			press(sim, "B")
			assert(not hud.Hotbar.Visible and not hud.SideBar.Visible and Menus.Current() == nil)
			player:SetAttribute(attribute, false)
			assert(hud.Hotbar.Visible and hud.SideBar.Visible)
		end
		-- a finished guide step is claimable
		sim:Require("Services.DataService").AddStat(player, "NeedsCompleted", 1)
		sim:Advance(1)
		assert(find(hud.SideBar.Tasks, "Badge").Visible, "no quest badge")
		assert(find(hud.SideBar.Daily, "Badge").Visible, "no daily badge")
		assert(sim:Call(player, "Daily_Claim"))
		sim:Advance(1)
		assert(not find(hud.SideBar.Daily, "Badge").Visible)
		sim:AssertClean(FOREIGN)
	end,

	["hotbar: the server only stores what the player owns"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local player, other = sim:AddPlayer("Anna", 7), sim:AddPlayer("Ben", 8)
		local PetService = sim:Require("Services.PetService")
		local mine, foreign = PetService.Create(player, "puppy", { Origin = "test" }), PetService.Create(other, "puppy", { Origin = "test" })
		local data = sim:Require("Services.DataService").Get(player)
		data.Inventory.food_steak = 1
		local furniture = sim:Require("Shared.Config.Catalog").List("Furniture")[1].Id
		data.Inventory[furniture] = 1
		for _, case in {
			{ 3, "Pet", foreign.Uid }, { 3, "Item", "food_pizza" }, { 3, "Item", "nothing" }, { 3, "Item", furniture }, { 3, "House", "house_starter" },
			{ 0, "Pet", mine.Uid }, { 6, "Pet", mine.Uid }, { 1.5, "Pet", mine.Uid }, { "3", "Pet", mine.Uid }, { 3, "Pet" }, { 3, "Vehicle", "x" },
		} do
			assert(not sim:Call(player, "Hotbar_Set", table.unpack(case)), `accepted {case[1]} {case[2]} {case[3]}`)
			sim:Advance(0.5)
		end
		assert(data.Hotbar["3"] == nil and data.Hotbar["6"] == nil)
		assert(sim:Call(player, "Hotbar_Set", 3, "Pet", mine.Uid))
		assert(sim:Call(player, "Hotbar_Set", 5, "Pet", mine.Uid))
		assert(data.Hotbar["3"] == nil and data.Hotbar["5"].Id == mine.Uid, "not moved")
		assert(sim:Call(player, "Hotbar_Set", 1, "Item", "food_steak") and data.Hotbar["1"].Id == "food_steak")
		assert(sim:Call(player, "Hotbar_Clear", 1) and data.Hotbar["1"] == nil)
		sim:Advance(1)
		assert(sim:Call(player, "Pet_Release", mine.Uid))
		sim:RemovePlayer(player)
		sim:Advance(3)
		local again = sim:AddPlayer("Anna", 7)
		sim:Advance(1)
		local loaded = sim:Require("Services.DataService").Get(again).Hotbar
		assert(loaded["5"] == nil and loaded["2"].Id == "food_water", "released pet still on the bar")
		sim:AssertClean(FOREIGN)
	end,

	["hotbar: keys use the slots, the edit mode empties and fills them"] = function(Sim)
		local sim, player, client = boot(Sim, function(s, p)
			s:Require("Services.PetService").Create(p, "puppy", { Origin = "test" })
		end)
		enterGame(sim, player, "Kind")
		local Menus, data = client.Require("MenuController"), sim:Require("Services.DataService").Get(player)
		Menus.Close()
		local uid = next(data.Pets)
		local bar = player.PlayerGui.Hud.Root.Hotbar
		press(sim, "Three") -- empty: choose something for it
		assert(Menus.Current() == "Backpack")
		sim:Click(player, "Welpe", player.PlayerGui.Menu_Backpack.Root.Window.Content:FindFirstChild("Grid"))
		sim:Advance(1)
		assert(Menus.Current() == nil and data.Hotbar["3"].Id == uid, "slot not filled")
		local with = data.EquippedPets[uid] == true
		press(sim, "Three")
		sim:Advance(1)
		assert((data.EquippedPets[uid] == true) ~= with, "pet not toggled")
		-- food goes to whoever needs it
		if not data.EquippedPets[uid] then
			press(sim, "Three")
			sim:Advance(1)
		end
		local apples = data.Inventory.food_apple
		press(sim, "One")
		sim:Advance(1)
		assert(data.Inventory.food_apple == apples - 1, "apple not used")
		assert(find(bar.Slots.Slot1, "Count").Text == "x" .. apples - 1)
		-- edit mode
		assert(not player.PlayerGui.Hud.Root.EditDone.Visible)
		bar.Edit.Activated:Fire()
		sim:Advance(0.2)
		assert(player.PlayerGui.Hud.Root.EditDone.Visible)
		find(bar.Slots.Slot1, "Remove").Activated:Fire()
		sim:Advance(0.5)
		assert(data.Hotbar["1"] == nil and bar.Slots.Slot1.Tile.Text == "+")
		sim:Click(player, "Bearbeitung beenden", player.PlayerGui.Hud)
		assert(bar.Slots.Slot2:FindFirstChild("Remove") == nil)
		bar.Fold.Activated:Fire()
		assert(not bar.Slots.Visible)
		sim:AssertClean(FOREIGN)
	end,

	["backpack: categories, search, card and pinning"] = function(Sim)
		local sim, player, client = boot(Sim, function(s, p)
			local PetService = s:Require("Services.PetService")
			PetService.Create(p, "puppy", { Origin = "test" }).Favorite = true
			PetService.Create(p, "kitten", { Origin = "test" })
			s:Require("Services.DataService").Get(p).Inventory.toy_ball = 120
		end)
		enterGame(sim, player, "Kind")
		local Menus, Backpack = client.Require("MenuController"), client.Require("Menus.Backpack")
		local data = sim:Require("Services.DataService").Get(player)
		assert(#Backpack.List(data, "Pets", "", nil, "Rarity") == 2 and #Backpack.List(data, "Favorites", "", nil, "Rarity") == 1)
		assert(#Backpack.List(data, "Pets", " WELP ", nil, "Name") == 1 and #Backpack.List(data, "Food", "", "Legendary", "Name") == 0)
		Menus.Open("Backpack", { Category = "Food" })
		sim:Advance(0.5)
		local content = player.PlayerGui.Menu_Backpack.Root.Window.Content
		assertLayout(player.PlayerGui.Menu_Backpack, Vector2.new(1280, 720), player.PlayerGui.Menu_Backpack.Root.Window)
		sim:Click(player, "Apfel", content.Grid)
		assertLayout(player.PlayerGui.Menu_Backpack, Vector2.new(1280, 720), content.InfoCard)
		content.InfoCard.Pin4.Activated:Fire()
		sim:Advance(0.5)
		assert(data.Hotbar["4"].Id == "food_apple" and data.Hotbar["1"] == nil)
		for _, category in { "Favorites", "Pets", "Eggs", "Vehicles", "Toys", "Gifts", "Furniture" } do
			content[category].Activated:Fire()
			sim:Advance(0.3)
			assert(content.Counter.Text == tostring(#Backpack.List(data, category, "", nil, "Rarity")), category)
		end
		content.Search.Text = "gibtesnicht"
		sim:Advance(0.3)
		assert(content.Empty.Visible)
		sim:AssertClean(FOREIGN)
	end,

	["symbols replace emojis and follow the text"] = function(Sim)
		local sim, player, client = boot(Sim)
		local Icons, UIKit = client.Require("UI.Icons"), client.Require("UI.UIKit")
		local _, root = UIKit.Screen("Test", 1)
		for _, name in Icons.Names() do
			assert(#Icons.Create(name, { Parent = root }):GetChildren() > 0, name)
		end
		local function parts(text)
			local out = {}
			for _, part in Icons.Split(text) or {} do
				table.insert(out, part.Icon or part.Text)
			end
			return table.concat(out, "|")
		end
		assert(parts("💵 1.200") == "coin|1.200" and parts("für 💎 10 Gems") == "für|gem|10 Gems" and parts("🛍️  Shop") == "bag|Shop")
		assert(parts("Äpfel") == "" and parts("🦊 Fuchs") == "" and parts("\255\254") == "" and parts("❤️‍🔥 heiß") == "")
		local button = UIKit.Button({ Text = "💵 5", Parent = root })
		assert(button.TextTransparency == 1 and button.IconRow:FindFirstChild("Icon_coin") and button.Text == "💵 5")
		button.TextColor3 = roblox.Color3.new(1, 0, 0)
		assert(button.IconRow:FindFirstChildOfClass("TextLabel").TextColor3 == button.TextColor3)
		button.Text = "Kaufen"
		assert(button.TextTransparency == 0 and not button:FindFirstChild("IconRow"))
		button.Text = "✔ Im Besitz"
		assert(button.TextTransparency == 1 and button.IconRow:FindFirstChild("Icon_check"))
		sim:AssertClean(FOREIGN)
	end,

	["new species are announced once nothing else is open"] = function(Sim)
		local sim, player, client = boot(Sim)
		enterGame(sim, player, "Kind")
		local Menus, PetService = client.Require("MenuController"), sim:Require("Services.PetService")
		Menus.Open("Map")
		for _, id in { "puppy", "kitten", "puppy" } do
			PetService.Create(player, id, { Origin = "test" })
		end
		sim:Advance(3)
		assert(not player.PlayerGui:FindFirstChild("JournalNews"), "covers a window")
		Menus.Close()
		sim:Advance(2)
		local page = player.PlayerGui.JournalNews.Root.Page
		assert(page:FindFirstChild("New_puppy") and page:FindFirstChild("New_kitten"))
		assertLayout(player.PlayerGui.JournalNews, Vector2.new(1280, 720), page)
		sim:Click(player, "Fertig", page)
		assert(not player.PlayerGui:FindFirstChild("JournalNews"))
		PetService.Create(player, "kitten", { Origin = "test" })
		sim:Advance(3)
		assert(not player.PlayerGui:FindFirstChild("JournalNews"), "announced twice")
		assert(sim:Call(player, "Settings_Set", "JournalNews", false))
		PetService.Create(player, "bunny", { Origin = "test" })
		sim:Advance(3)
		assert(not player.PlayerGui:FindFirstChild("JournalNews"), "setting ignored")
		sim:AssertClean(FOREIGN)
	end,

	["badges survive broken data"] = function(Sim)
		local sim, _, client = boot(Sim)
		local Badges = client.Require("Hud.Badges")
		for _, data in { {}, { Quests = 5, Daily = "x", Achievements = {}, Stats = {} }, { Quests = { Daily = { a = {} } } } } do
			assert(type(Badges.Tasks(data)) == "number" and type(Badges.Daily(data, 0)) == "number")
		end
		sim:Advance(0)
	end,

	["hotbar and buttons keep clear of thumbstick and jump button on every screen"] = function(Sim)
		local sim, _, client = boot(Sim)
		local Hotbar, SideBar = client.Require("Hud.Hotbar"), client.Require("Hud.SideBar")
		for _, v in { { 667, 375 }, { 740, 360 }, { 844, 390 }, { 932, 430 }, { 1024, 768 }, { 1180, 820 }, { 1366, 1024 } } do
			local viewport = Vector2.new(v[1], v[2])
			local result = Hotbar.Layout(viewport, true)
			local screenScale = math.clamp(math.min(v[1] / 1280, v[2] / 720), 0.5, 1.6)
			local left = v[1] - result.Right - Hotbar.Width * result.Scale * screenScale
			assert(left >= v[1] * 0.4 - 1, `{v[1]}x{v[2]}: starts at {left}`)
			assert(60 * result.Scale * screenScale >= 36, `{v[1]}x{v[2]}: slots too small`)
			local side = SideBar.Layout(viewport, true)
			local jump = if math.min(v[1], v[2]) <= 500 then 95 else 170
			local bottom = TOPBAR + (SideBar.Top + side.Size.Y * side.Scale) * screenScale
			assert(bottom <= v[2] - jump + 1, `{v[1]}x{v[2]}: buttons end at {bottom}`)
			local x = v[1] - (14 + side.Size.X * side.Scale) * screenScale
			assert(x >= v[1] / 2 + 260 * screenScale, `{v[1]}x{v[2]}: buttons cover the needs`)
		end
		sim:Advance(0)
	end,

	["layout has no overlaps on PC, tablet and phone"] = function(Sim)
		local sim, player, client = boot(Sim, function(s, p)
			local PetService = s:Require("Services.PetService")
			for _, id in { "puppy", "kitten", "bunny" } do
				PetService.Create(p, id, { Origin = "test" }).Favorite = true
			end
			s:Require("Services.DataService").Get(p).Achievements = { caretaker = 3, hatcher = 1, collector = 2 }
		end)
		enterGame(sim, player, "Kind")
		local Menus = client.Require("MenuController")
		for _, v in { Vector2.new(1280, 720), Vector2.new(1920, 1080), Vector2.new(1024, 768), Vector2.new(844, 390) } do
			resize(sim, v)
			Menus.Close()
			local hud = player.PlayerGui.Hud
			local rects, screen = layout(hud, v)
			local s = hud.Root:FindFirstChildOfClass("UIScale").Scale
			local parts = { hud.Root.Hotbar, hud.Root.Currency, hud.Root.SideBar }
			for i, a in parts do
				local r = rects[a]
				assert(r.X >= 0 and r.X + r.W <= v.X and r.Y >= screen.Y and r.Y + r.H <= v.Y, a.Name .. " leaves the screen")
				for j = i + 1, #parts do
					assert(not intersects(r, rects[parts[j]]), `{a.Name} covers {parts[j].Name} at {v}`)
				end
				local needs = { X = v.X / 2 - 260 * s, Y = screen.Y, W = 520 * s, H = 130 * s }
				assert(not intersects(r, needs), `{a.Name} covers the needs HUD at {v}`)
				assertLayout(hud, v, a)
			end
			for _, name in MINE do
				sim.task.spawn(Menus.Open, name) -- may yield
				sim:Advance(1)
				local gui = player.PlayerGui["Menu_" .. name]
				local ok, err = pcall(assertLayout, gui, v, gui.Root.Window)
				assert(ok, `{name} at {v}: {err}`)
			end
			Menus.Close()
			client.Require("Controllers.EmoteController").Open()
			sim:Advance(1)
			local wheel = player.PlayerGui.EmoteWheel
			assertLayout(wheel, v, wheel.Root.Holder)
			client.Require("Controllers.EmoteController").Close()
		end
		sim:AssertClean(FOREIGN)
	end,

	["phone: windows use the whole height, the HUD makes room and close is easy to hit"] = function(Sim)
		for _, v in { Vector2.new(667, 375), Vector2.new(844, 390), Vector2.new(932, 430) } do
			local sim, player, client = boot(Sim, function(s, p)
				local pets = s:Require("Services.PetService")
				pets.Equip(p, pets.Create(p, "puppy", { Origin = "test" }).Uid)
			end, v)
			enterGame(sim, player, "Kind")
			local Menus, gui = client.Require("MenuController"), player.PlayerGui
			local hud = gui.Hud.Root
			local function visible()
				return hud.SideBar.Visible, hud.Currency.Visible, hud.Hotbar.Visible, gui.PetHud.Root.Column.Visible, gui.Needs.Root.Visible
			end
			local function expect(...)
				local want, got = { ... }, { visible() }
				for i, value in want do
					assert(got[i] == value, `{Menus.Current()} at {v}: control {i} visible = {got[i]}`)
				end
			end
			Menus.Close() -- the daily gift opens by itself
			expect(true, true, true, true, true)
			for _, name in { "Main", "Profile", "Settings", "Map", "EggShop", "Housing", "Premium", "Tasks", "Trade", "Backpack" } do
				sim.task.spawn(Menus.Open, name)
				sim:Advance(1)
				local menu = gui["Menu_" .. name]
				local rects = layout(menu, v)
				local r = rects[menu.Root.Window]
				assert(r.X >= 0 and r.X + r.W <= v.X and r.Y >= 0 and r.Y + r.H <= v.Y, `{name} leaves the screen at {v}`)
				assert(not intersects(r, { X = 0, Y = 0, W = ROBLOX_BUTTONS, H = TOPBAR }), `{name} covers the Roblox buttons at {v}`)
				if v.X > 700 and name ~= "Backpack" then
					assert(r.H >= (v.Y - TOPBAR) * 0.85, `{name} is only {r.H} high at {v}`)
				end
				expect(false, false, name == "Backpack", false, false)
				local area = find(menu, "Close").TouchArea
				assert(math.min(rects[area].W, rects[area].H) >= 36, `{name}: close button {rects[area].W}x{rects[area].H} at {v}`)
				area.Activated:Fire()
				sim:Advance(0.2)
				assert(Menus.Current() == nil, "touch area does not close")
				expect(true, true, true, true, true)
			end
			local rects = layout(gui.PetHud, v)
			for _, name in { "Stroke", "Trick" } do
				local r = rects[find(gui.PetHud.Root.Column.PetCard, name)]
				assert(r.W >= 36 and r.H >= 25, `{name}: {r.W}x{r.H}`)
			end
			local needs = layout(gui.Needs, v)
			for _, bubble in gui.Needs.Root.Row:GetDescendants() do
				if bubble.Name == "TouchArea" then
					assert(needs[bubble].H >= 36, "need too small")
				end
			end
			sim:AssertClean(FOREIGN)
		end
	end,

	["simple graphics switch on when the game stutters, and only then"] = function(Sim)
		local sim, player, client = boot(Sim)
		local Detail = client.Require("Controllers.DetailController")
		local lighting = sim._services.Lighting
		sim:Advance(40, 1 / 12) -- title screen: still loading
		assert(not Detail.IsLow(), "measured on the title screen")
		enterGame(sim, player, "Kind")
		sim:Advance(60)
		assert(not Detail.IsLow() and lighting.GlobalShadows)
		for _ = 1, 4 do -- short stutters and long pauses are normal
			sim:Advance(6, 1 / 12)
			sim:Advance(8, 2)
			sim:Advance(10)
		end
		assert(not Detail.IsLow(), "too nervous")
		sim:Advance(30, 1 / 12)
		assert(Detail.IsLow() and not lighting.GlobalShadows)
		assert(client.Require("Controllers.AmbienceController").State().LowDetail)
		local saved = sim:Require("Services.DataService").Get(player).Settings
		assert(saved.LowDetail == false, "the automatic choice must not be saved")
		assert(sim:Call(player, "Settings_Set", "AutoDetail", false))
		sim:Advance(0.5)
		assert(not Detail.IsLow() and lighting.GlobalShadows, "cannot be switched off")
		assert(sim:Call(player, "Settings_Set", "LowDetail", true))
		sim:Advance(0.5)
		assert(Detail.IsLow())
		sim:AssertClean(FOREIGN)
	end,

	["settings menu saves toggles, choices and debounced sliders"] = function(Sim)
		local sim, player, client = boot(Sim)
		enterGame(sim, player, "Kind")
		local Menus = client.Require("MenuController")
		local calls = 0
		local remote = sim.Shared.NetRemotes.Settings_Set
		local handler = remote.OnServerInvoke
		remote.OnServerInvoke = function(...)
			calls += 1
			return handler(...)
		end
		local function saved()
			return sim:Require("Services.DataService").Get(player).Settings
		end
		Menus.Open("Settings")
		local content = player.PlayerGui.Menu_Settings.Root.Window.Content
		local music = content.Music
		for _ = 1, 3 do
			for _, d in music:GetDescendants() do
				if d:IsA("TextButton") and d.Text == "+" then
					d.Activated:Fire()
				end
			end
		end
		sim:Advance(0.1)
		assert(calls == 0, "not debounced")
		assert(math.abs(sim._services.SoundService.PawHavenMusic.Volume - 0.8) < 1e-6, "no preview")
		sim:Advance(1)
		assert(calls == 1 and math.abs(saved().Music - 0.8) < 1e-6)
		-- drag, then close at once: the value is not lost
		local track = find(content.Sfx, "Track")
		track.InputBegan:Fire({ UserInputType = roblox.Enum.UserInputType.MouseButton1, Position = Vector3.new(100, 0, 0) })
		Menus.Close()
		sim:Advance(0.5)
		assert(math.abs(saved().Sfx - 0.25) < 1e-6, "sfx " .. saved().Sfx)
		Menus.Open("Settings")
		content = player.PlayerGui.Menu_Settings.Root.Window.Content
		sim:Click(player, "Niemand", content)
		sim:Click(player, "Elternteil", content)
		assert(saved().TradeRequests == "Nobody" and saved().Role == "Parent")
		assert(player:GetAttribute("Role") == "Parent")
		for _, d in content.ShowOtherPets:GetDescendants() do
			if d:IsA("TextButton") then
				d.Activated:Fire()
			end
		end
		sim:Advance(0.5)
		assert(saved().ShowOtherPets == false)
		sim:AssertClean(FOREIGN)
	end,

	["main menu tiles open their menus"] = function(Sim)
		local sim, player, client = boot(Sim)
		enterGame(sim, player, "Kind")
		local Menus = client.Require("MenuController")
		for text, menu in { Profil = "Profile", Karte = "Map", Optionen = "Settings" } do
			Menus.Open("Main")
			sim:Click(player, text, player.PlayerGui.Menu_Main.Root.Window.Content.Tiles)
			assert(Menus.Current() == menu, text)
		end
		Menus.Open("Main")
		sim:Click(player, "Emotes", player.PlayerGui.Menu_Main)
		assert(Menus.Current() == nil and player.PlayerGui:FindFirstChild("EmoteWheel"))
		sim:Click(player, "Froh" and "😊", player.PlayerGui.EmoteWheel)
		assert(player.PlayerGui:FindFirstChild("EmoteWheel") == nil)
		sim:Advance(0.5)
		assert(player.PlayerGui:FindFirstChild("EmojiBubble"), "no bubble")
		sim:Advance(5)
		assert(player.PlayerGui:FindFirstChild("EmojiBubble") == nil)
		sim:AssertClean(FOREIGN)
	end,

	["emotes use the Animate script"] = function(Sim)
		local sim, player, client = boot(Sim)
		enterGame(sim, player, "Kind")
		health(player, 100)
		local animate = sim._create("LocalScript")
		animate.Name = "Animate"
		local bindable = sim._create("BindableFunction")
		bindable.Name, bindable.Parent = "PlayEmote", animate
		animate.Parent = player.Character
		local played
		rawget(bindable, "_raw").overrides = { Invoke = function(_, id)
			played = id
			return true
		end }
		press(sim, "G")
		sim:Click(player, "Winken", player.PlayerGui.EmoteWheel)
		assert(played == "wave")
		assert(not client.Require("Controllers.EmoteController").IsOpen())
	end,

	["profile shows other players and links to trade and visit"] = function(Sim)
		local sim, player, client = boot(Sim)
		enterGame(sim, player, "Kind")
		local ben = sim:AddPlayer("Ben", 8)
		local Menus = client.Require("MenuController")
		local opened = {}
		local original = Menus.Open
		sim.task.spawn(Menus.Open, "Profile")
		sim:Advance(1)
		Menus.Open = function(name, args)
			table.insert(opened, { name, args })
			original("Profile", { UserId = 8 })
		end
		sim:Click(player, "Ben", player.PlayerGui.Menu_Profile.Root.Window.Content.Players)
		sim:Advance(1)
		sim:Click(player, "Handeln", player.PlayerGui.Menu_Profile)
		sim:Advance(1)
		sim:Click(player, "Besuchen", player.PlayerGui.Menu_Profile)
		assert(opened[1][1] == "Trade" and opened[1][2].UserId == 8)
		assert(opened[2][1] == "Housing" and opened[2][2].VisitUserId == 8)
		sim:Advance(1)
		sim:RemovePlayer(ben)
		sim:Advance(1)
		assert(player.PlayerGui.Menu_Profile.Root.Window.Content.Players:FindFirstChild("Player_8", true) == nil)
		sim.task.spawn(original, "Profile", { UserId = 8 })
		sim:Advance(1)
		sim:Click(player, "Nochmal versuchen", player.PlayerGui.Menu_Profile)
		sim:AssertClean(FOREIGN)
	end,

	["map: own marker, pins, waypoint and fast travel"] = function(Sim)
		local sim, player, client = boot(Sim)
		enterGame(sim, player, "Kind")
		health(player, 100)
		local Menus, Map = client.Require("MenuController"), client.Require("Menus.Map")
		local Layout = sim:Require("Shared.Config.WorldLayout")
		Menus.Open("Map")
		sim:Advance(0.5)
		local view = player.PlayerGui.Menu_Map.Root.Window.Content.MapView
		local at = Map.ToMap(player.Character.HumanoidRootPart.Position.X, player.Character.HumanoidRootPart.Position.Z)
		assert(math.abs(view.Me.Position.X.Offset - at.X) < 1 and math.abs(view.Me.Position.Y.Offset - at.Y) < 1)
		sim:MoveTo(player, Vector3.new(150, 5, 50))
		sim:Advance(0.3)
		assert(view.Me.Position.X.Offset > at.X + 20, "marker does not move")
		local pins = Map.PinPositions()
		for id in Layout.Areas do
			local p = pins[id]
			assert(p.X > 20 and p.X < 600 and p.Y > 20 and p.Y < 504, id .. " off the map")
			for other, q in pins do
				assert(id == other or (p - q).Magnitude >= 40, `{id} and {other} pins overlap`)
			end
		end
		find(view, "Pin_school").Activated:Fire()
		sim:Advance(0.1)
		local card = player.PlayerGui.Menu_Map.Root.Window.Content.Side.Place
		assert(card.PlaceName.Text == "Schule")
		local cash = sim:Require("Services.DataService").Get(player).Cash
		sim:Click(player, "Schnellreise", card)
		sim:Advance(1)
		assert(Menus.Current() == nil and sim:Require("Services.DataService").Get(player).Cash == cash - 25)
		Menus.Open("Map")
		sim:Advance(0.3)
		card = player.PlayerGui.Menu_Map.Root.Window.Content.Side.Place
		assert(card.Travel:GetAttribute("Disabled") and card.Travel.Text:find("Schnellreise in"))
		sim:Click(player, "Weg zeigen", card)
		assert(Menus.Current() == nil and client.Require("Controllers.WaypointController").IsActive())
		sim:AssertClean(FOREIGN)
	end,

	["name tags follow role, level and respawn"] = function(Sim)
		local sim, player = boot(Sim)
		local ben = sim:AddPlayer("Ben", 8)
		sim:Advance(1)
		local tag = player.PlayerGui.Nametag_8
		assert(tag.Enabled and tag.Adornee == ben.Character.Head)
		assert(sim:Call(ben, "Settings_Set", "Role", "Parent"))
		sim:Require("Services.DataService").AddStat(ben, "NeedsCompleted", 30)
		sim:Advance(3)
		assert(find(tag, "Role").Text:find("Elternteil") and tonumber(tag.Level.Text) > 1)
		sim:SpawnCharacter(ben)
		sim:Advance(1)
		assert(tag.Adornee == ben.Character.Head)
		sim:RemovePlayer(ben)
		sim:Advance(0.1)
		assert(player.PlayerGui:FindFirstChild("Nametag_8") == nil)
	end,

	["sounds follow clicks, messages and the volume"] = function(Sim)
		local sim, player, client = boot(Sim)
		enterGame(sim, player, "Kind")
		local service = sim._services.SoundService
		client.Require("Toast").Show("Test", "error")
		assert(service:FindFirstChild("Error1"), "no error sound")
		player:SetAttribute("UIClick", 99)
		sim:Advance(0.1)
		assert(service:FindFirstChild("Click1"))
		client.Require("Controllers.SoundController").Play("doesNotExist")
		assert(sim:Call(player, "Settings_Set", "Sfx", 0))
		sim:Advance(0.2)
		assert(service.PawHavenSfx.Volume == 0)
		sim:AssertClean(FOREIGN)
	end,
}
