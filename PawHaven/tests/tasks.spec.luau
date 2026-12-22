-- Needs, quests, achievements and their client side.
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

-- Notices of services that belong to other modules.
local ALLOW = { "[Leaderboard]", "[Interaction] no handler" }

local function boot(Sim, userId)
	local sim = Sim.new()
	sim:StartServer()
	local s = {
		sim = sim,
		Data = sim:Require("Services.DataService"),
		Needs = sim:Require("Services.NeedsService"),
		Quests = sim:Require("Services.QuestService"),
		Pets = sim:Require("Services.PetService"),
		Economy = sim:Require("Services.EconomyService"),
		Inventory = sim:Require("Services.InventoryService"),
		Bus = sim:Require("Bus"),
		NeedsConfig = sim:Require("Shared.Config.Needs"),
		QuestConfig = sim:Require("Shared.Config.Quests"),
		player = sim:AddPlayer("Anna", userId or 7),
	}
	s.data = function()
		return s.Data.Get(s.player)
	end
	-- no surprises from the random generator: only needs added by the test exist
	s.quiet = function()
		s.Needs._pick = function()
			return nil
		end
		s.data().Needs = {}
	end
	return s
end

local function addZone(sim, id, position)
	local part = sim._create("Part")
	part.Size = Vector3.new(40, 40, 40)
	part.Position = position
	part:SetAttribute("ZoneId", id)
	part:AddTag("Zone")
	part.Parent = sim.workspace
	return part
end

local function addStation(sim, needId, position)
	local part = sim._create("Part")
	part.Size = Vector3.new(2, 2, 2)
	part.Position = position
	part:SetAttribute("InteractType", "Need")
	part:SetAttribute("InteractId", needId)
	part:SetAttribute("ObjectText", "Teststation")
	part.Parent = sim.workspace
	part:AddTag("Interact")
	return part
end

local function trigger(s, part)
	part:FindFirstChild("InteractPrompt").Triggered:Fire(s.player)
end

local function count(t)
	local n = 0
	for _ in t or {} do
		n += 1
	end
	return n
end

local function equipPet(s, id)
	local pet = s.Pets.Create(s.player, id or "puppy", { Origin = "test" })
	if not s.data().EquippedPets[pet.Uid] then
		assert(s.Pets.Equip(s.player, pet.Uid))
	end
	return pet.Uid
end

local function has(log, text)
	for _, entry in log do
		if entry.Name == "Notify" and tostring(entry.Args[1]):find(text, 1, true) then
			return true
		end
	end
	return false
end

return {
	["configs only reference things that exist"] = function(Sim)
		local sim = Sim.new()
		local Catalog = sim:Require("Shared.Config.Catalog")
		local Layout = sim:Require("Shared.Config.WorldLayout")
		local Needs = sim:Require("Shared.Config.Needs")
		local Q, A = sim:Require("Shared.Config.Quests"), sim:Require("Shared.Config.Achievements")
		local function reward(where, r)
			assert(next(r), where .. ": empty reward")
			for id in r.Items or {} do
				assert(Catalog.IsStackable(id), `{where}: bad item {id}`)
			end
		end
		for name, pool in { Daily = Q.Daily, Weekly = Q.Weekly } do
			for id, t in pool do
				reward(id, t.Reward)
				string.format(t.Text, "1")
				assert(t.Area == nil or Layout.Areas[t.Area], id)
				if t.Match and t.Match.NeedId then
					assert(Needs[t.Match.NeedId], id)
				end
				if t.Match and t.Match.ZoneId then
					assert(Layout.Areas[t.Match.ZoneId], id)
				end
			end
		end
		assert(count(Q.Daily) >= 25, "daily pool too small")
		assert(#Q.Guide >= 8 and #Q.Guide <= 10)
		for _, step in Q.Guide do
			reward(step.Title, step.Reward)
		end
		assert(count(A.List) >= 25)
		for id, a in A.List do
			string.format(a.Description, "1")
			local last = 0
			for _, tier in a.Tiers do
				assert(tier.Goal > last, id)
				last = tier.Goal
				reward(id, tier.Reward)
			end
		end
		for id, need in Needs do
			for _, zone in need.Zones do
				assert(Layout.Areas[zone], id)
			end
			assert(need.Station or need.Item or #need.Zones > 0, id .. " cannot be fulfilled")
		end
	end,

	["new players get easy needs quickly, never more than the limit or twice in a row"] = function(Sim)
		local s = boot(Sim)
		s.sim:Advance(5)
		local needs = s.data().Needs.player
		assert(needs and needs.hungry, "no first need")
		local uid = equipPet(s)
		for _ = 1, 30 do
			s.sim:Advance(20)
			assert(count(s.data().Needs.player) <= 2, "too many player needs")
			assert(count(s.data().Needs[uid]) <= 3, "too many pet needs")
		end
		assert(count(s.data().Needs[uid]) == 3, "pet needs missing")
		s.data().Stats.NeedsCompleted = 50
		for id, need in s.NeedsConfig do
			for _ = 1, 40 do
				local pick = s.Needs._pick(s.data(), "player", id)
				assert(pick ~= id and pick ~= "sick" and not s.data().Needs.player[pick])
				assert(table.find(s.NeedsConfig[pick].For, "Player"), pick)
			end
		end
		s.sim:AssertClean(ALLOW)
	end,

	["zone needs progress for player and pets at once"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		local uid = equipPet(s)
		local log = s.sim:Record(s.player)
		addZone(s.sim, "school", Vector3.new(0, 0, 900))
		assert(s.Needs._add(s.player, "player", "school") and s.Needs._add(s.player, uid, "school"))
		assert(not s.Needs._add(s.player, uid, "school"), "added twice")
		s.sim:Advance(10)
		assert(s.data().Needs.player.school.Progress == 0, "progress outside of the zone")
		local cash = s.Economy.Balance(s.player, "Cash")
		local xp = s.data().Pets[uid].Xp
		s.sim:MoveTo(s.player, Vector3.new(0, 3, 900))
		s.sim:Advance(12)
		local half = s.data().Needs.player.school.Progress
		assert(half > 0.3 and half < 0.6, half)
		s.sim:MoveTo(s.player, Vector3.new(0, 3, 0))
		s.sim:Advance(5)
		assert(s.data().Needs.player.school.Progress <= half + 0.1, "progress continues outside")
		s.sim:MoveTo(s.player, Vector3.new(0, 3, 900))
		s.sim:Advance(18)
		assert(not s.data().Needs.player.school and not s.data().Needs[uid].school, "not done")
		assert(s.Economy.Balance(s.player, "Cash") >= cash + 90)
		assert(s.data().Pets[uid].Xp > xp + 40)
		assert(s.data().Stats.NeedsCompleted == 2 and s.data().Stats.PetNeedsCompleted == 1)
		assert(has(log, "Schule erledigt! +90"), "no combined message")
		s.sim:AssertClean(ALLOW)
	end,

	["stations need an active need and the player staying close"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		local uid = equipPet(s)
		local log = s.sim:Record(s.player)
		local station = addStation(s.sim, "sleep", Vector3.new(0, 3, 900))
		s.sim:MoveTo(s.player, Vector3.new(4, 3, 900))
		local cash = s.Economy.Balance(s.player, "Cash")
		trigger(s, station)
		s.sim:Advance(20)
		assert(has(log, "Das braucht gerade niemand"))
		assert(s.Economy.Balance(s.player, "Cash") == cash, "paid without need")

		s.Needs._add(s.player, uid, "sleep")
		trigger(s, station)
		local state = s.sim.Shared.Parent:FindFirstChild("PetState"):FindFirstChild(uid)
		assert(state:GetAttribute("Action") == "Sleep", "no action")
		s.sim:Advance(5)
		s.sim:MoveTo(s.player, Vector3.new(200, 3, 900))
		s.sim:Advance(3)
		assert(state:GetAttribute("Action") == "", "action not reset")
		local progress = s.data().Needs[uid].sleep.Progress
		s.sim:Advance(20)
		assert(s.data().Needs[uid].sleep.Progress == progress, "progress from far away")
		trigger(s, station)
		s.sim:Advance(20)
		assert(s.data().Needs[uid].sleep, "station used from far away")

		s.sim:MoveTo(s.player, Vector3.new(4, 3, 900))
		for _ = 1, 10 do
			trigger(s, station) -- spamming does not speed anything up
		end
		s.sim:Advance(3)
		assert(s.data().Needs[uid].sleep, "too fast")
		s.sim:Advance(14)
		assert(not s.data().Needs[uid].sleep)
		assert(state:GetAttribute("Action") == "")
		assert(s.data().Stats.NeedsCompleted == 1)
		s.sim:AssertClean(ALLOW)
	end,

	["items: only for active needs, exactly one is used"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		local before = s.Inventory.Count(s.player, "food_apple")
		assert(not s.sim:Call(s.player, "Need_UseItem", "food_apple"), "ate without hunger")
		assert(not s.sim:Call(s.player, "Need_UseItem", "bad_id"))
		assert(not s.sim:Call(s.player, "Need_UseItem", { "x" }))
		assert(s.Inventory.Count(s.player, "food_apple") == before)
		s.Needs._add(s.player, "player", "hungry")
		s.sim:Advance(2)
		assert(not s.sim:Call(s.player, "Need_UseItem", "food_pizza"), "not owned")
		assert(not s.sim:Call(s.player, "Need_UseItem", "toy_ball"))
		assert(s.sim:Call(s.player, "Need_UseItem", "food_apple"))
		s.sim:Advance(1)
		assert(not s.sim:Call(s.player, "Need_UseItem", "food_apple"), "twice")
		assert(s.Inventory.Count(s.player, "food_apple") == before - 1)
		assert(not s.Needs.UseItem(s.player, "sleep", "player"), "sleep has no item")
		assert(not s.Needs.UseItem(s.player, "hungry", "foreign_pet"))

		local uid = equipPet(s) -- puppy: favourite need is play
		s.Needs._add(s.player, uid, "play")
		s.Inventory.Add(s.player, "toy_ball", 1)
		local cash = s.Economy.Balance(s.player, "Cash")
		assert(s.sim:Call(s.player, "Pet_UseItem", uid, "toy_ball"))
		assert(not s.data().Needs[uid].play)
		local expected = math.floor(s.NeedsConfig.play.Cash * 1.5 + 0.5)
		assert(s.Economy.Balance(s.player, "Cash") - cash >= expected, "favourite bonus missing")
		s.sim:AssertClean(ALLOW)
	end,

	["neglect makes sick but never harms; needs of lost pets are removed"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		local uid = equipPet(s)
		for _, id in { "hungry", "play", "sleep" } do
			s.Needs._add(s.player, uid, id)
		end
		s.sim:Advance(880, 0.5)
		assert(not s.data().Needs[uid].sick, "too early")
		s.sim:Advance(60, 0.5)
		assert(s.data().Needs[uid].sick and count(s.data().Needs[uid]) == 3)
		s.sim:Advance(1000, 0.5)
		assert(s.data().Pets[uid] and count(s.data().Needs[uid]) == 3)
		s.Inventory.Add(s.player, "med_bandage", 1)
		assert(s.sim:Call(s.player, "Pet_UseItem", uid, "med_bandage"))
		assert(not s.data().Needs[uid].sick)
		s.Pets.Remove(s.player, uid)
		s.sim:Advance(2)
		assert(s.data().Needs[uid] == nil, "orphaned needs")
		s.sim:AssertClean(ALLOW)
	end,

	["needs, quests and achievements survive rejoining"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		s.Needs._add(s.player, "player", "sleep")
		s.data().Needs.player.sleep.Progress = 0.4
		s.data().Needs.player.removed_need = { StartedAt = 1, Progress = 0 }
		s.data().Achievements.hatcher = 1
		local ids = {}
		for slot, entry in s.data().Quests.Daily do
			ids[slot] = entry.Id
		end
		s.data().Quests.Daily["1"].Progress = 1
		s.sim:RemovePlayer(s.player)
		s.sim:Advance(3)
		s.player = s.sim:AddPlayer("Anna", 7)
		s.sim:Advance(1)
		local data = s.data()
		assert(math.abs(data.Needs.player.sleep.Progress - 0.4) < 0.01)
		assert(not data.Needs.player.removed_need)
		assert(data.Achievements.hatcher == 1 and data.Quests.Daily["1"].Progress == 1)
		for slot, id in ids do
			assert(data.Quests.Daily[slot].Id == id, "rerolled")
		end
		s.sim:AssertClean(ALLOW)
	end,

	["daily and weekly quests: selection, progress, claim, bonus, reset"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		local Q = s.QuestConfig
		local quests = s.data().Quests
		assert(count(quests.Daily) == 5 and count(quests.Weekly) == 3)
		local groups = {}
		for _, entry in quests.Daily do
			local t = Q.Daily[entry.Id]
			assert(not groups[t.Group], "group twice")
			assert(t.Requires ~= "Vehicle", "impossible quest")
			groups[t.Group] = true
		end
		-- fixed set, so that the test does not depend on the date
		quests.Daily = {
			["1"] = { Id = "feed", Progress = 0 },
			["2"] = { Id = "explore", Progress = 0 },
			["3"] = { Id = "spend", Progress = 0 },
			["4"] = { Id = "earn", Progress = 0 },
			["5"] = { Id = "trade", Progress = 0 },
		}
		assert(not s.sim:Call(s.player, "Quest_Claim", "Daily", "1"), "claimed unfinished")
		assert(not s.sim:Call(s.player, "Quest_Claim", "Daily", "99"))
		assert(not s.sim:Call(s.player, "Quest_Claim", "Hack", "1"))
		s.sim:Advance(2)
		assert(not s.sim:Call(s.player, "Quest_Claim", "Bonus", "1"))
		for _ = 1, 5 do
			s.Bus.Fire("NeedCompleted", s.player, { NeedId = "hungry", OwnerKey = "player" })
			s.Bus.Fire("NeedCompleted", s.player, { NeedId = "sleep", OwnerKey = "player" })
			s.Bus.Fire("ZoneEntered", s.player, { ZoneId = "park" })
		end
		assert(quests.Daily["1"].Progress == 3, "goal not capped")
		assert(quests.Daily["2"].Progress <= 2, "same place counted repeatedly")
		s.Economy.Add(s.player, "Cash", 5000, "trade")
		s.Economy.Add(s.player, "Cash", 5000, "refund")
		assert(quests.Daily["4"].Progress == 0, "trade cash counted as earned")
		s.Economy.Add(s.player, "Cash", 600, "need")
		assert(quests.Daily["4"].Progress == 500)
		s.Economy.TrySpend(s.player, "Cash", 200, "shop")
		assert(quests.Daily["3"].Progress == 200)
		s.Economy.TrySpend(s.player, "Cash", 200, "shop")
		s.Bus.Fire("TradeCompleted", s.player, { PartnerId = 12 })
		for i = 1, 6 do
			s.Bus.Fire("ZoneEntered", s.player, { ZoneId = "z" .. i })
		end
		local cash = s.Economy.Balance(s.player, "Cash")
		local ok, texts = s.sim:Call(s.player, "Quest_Claim", "Daily", "1")
		assert(ok and #texts >= 1, texts)
		assert(s.Economy.Balance(s.player, "Cash") == cash + Q.Daily.feed.Reward.Cash)
		assert(not s.sim:Call(s.player, "Quest_Claim", "Daily", "1"), "claimed twice")
		for i = 2, 5 do
			s.sim:Advance(1)
			if i == 4 then
				assert(not s.sim:Call(s.player, "Quest_Claim", "Bonus", "1"), "bonus too early")
				s.sim:Advance(1)
			end
			if i < 5 then -- one quest may stay open
				assert(s.sim:Call(s.player, "Quest_Claim", "Daily", tostring(i)))
			end
		end
		s.sim:Advance(1)
		local gems = s.Economy.Balance(s.player, "Gems")
		assert(s.sim:Call(s.player, "Quest_Claim", "Bonus", "1"))
		assert(s.Economy.Balance(s.player, "Gems") == gems + Q.DailyBonus.Gems)
		assert(not s.sim:Call(s.player, "Quest_Claim", "Bonus", "1"), "bonus twice")

		local now = s.sim.Epoch + s.sim.Time
		assert(Q.Week(4 * 86400) == Q.Week(3 * 86400) + 1, "week must start on Monday")
		assert(Q.Week(now + Q.SecondsToWeeklyReset(now)) == Q.Week(now) + 1)
		assert(Q.Day(now + Q.SecondsToDailyReset(now)) == Q.Day(now) + 1)
		local oldDay, oldWeek = quests.Day, quests.Week
		s.sim.Epoch += Q.SecondsToWeeklyReset(now)
		s.sim:Advance(3)
		quests = s.data().Quests
		assert(quests.Day > oldDay and quests.Week == oldWeek + 1)
		assert(count(quests.Daily) == 5 and quests.BonusDay ~= quests.Day)
		for _, entry in quests.Daily do
			assert(not entry.Claimed)
		end
		s.sim:AssertClean(ALLOW)
	end,

	["parents have no needs of their own, but still get their first pet"] = function(Sim)
		local s = boot(Sim)
		s.sim:Advance(30)
		assert(next(s.data().Needs.player), "children have needs")
		s.data().Quests.Daily["1"] = { Id = "needs_self", Progress = 1 }
		assert(s.sim:Call(s.player, "Settings_Set", "Role", "Parent"))
		s.sim:Advance(2)
		assert(s.data().Needs.player == nil, "needs stay after becoming a parent")
		assert(s.data().Quests.Daily["1"].Id == "needs_any" and s.data().Quests.Daily["1"].Progress == 1)
		assert(not s.Needs._add(s.player, "player", "hungry"))
		assert(not s.sim:Call(s.player, "Need_UseItem", "food_apple"))
		s.sim:Advance(200)
		assert(s.data().Needs.player == nil)
		local ok, hatched = s.sim:Call(s.player, "Egg_Hatch")
		assert(ok, hatched)
		s.sim:Advance(90)
		assert(next(s.data().Needs[hatched.Pet.Uid]), "the pet has needs")
		assert(s.sim:Call(s.player, "Settings_Set", "Role", "Child"))
		s.sim:Advance(30)
		assert(next(s.data().Needs.player), "no needs after becoming a child again")
		s.sim:AssertClean()
	end,

	["guide can be played from the first need to the first furniture"] = function(Sim)
		local s = boot(Sim)
		local steps = #s.QuestConfig.Guide
		local function claim(step)
			s.sim:Advance(1)
			local ok, msg = s.sim:Call(s.player, "Quest_Claim", "Guide", tostring(step))
			assert(ok, `step {step}: {msg}`)
			assert(s.data().Quests.Guide == step + 1)
		end
		assert(not s.sim:Call(s.player, "Quest_Claim", "Guide", "1"))
		assert(not s.sim:Call(s.player, "Quest_Claim", "Guide", tostring(steps)), "skipped steps")
		-- real needs only, no test shortcuts
		addZone(s.sim, "playground", Vector3.new(0, 0, 900))
		s.sim:MoveTo(s.player, Vector3.new(0, 3, 900))
		local function live(seconds)
			for _ = 1, seconds do
				s.sim:Advance(1)
				local needs = s.data().Needs.player or {}
				if needs.hungry then
					s.sim:Call(s.player, "Need_UseItem", "food_apple")
				elseif needs.thirsty then
					s.sim:Call(s.player, "Need_UseItem", "food_water")
				end
			end
		end
		live(100)
		assert(s.data().Stats.NeedsCompleted >= 4, "beginner is stuck: " .. tostring(s.data().Stats.NeedsCompleted))
		claim(1)
		claim(2)
		claim(3)
		s.sim:Advance(1)
		local ok, hatched = s.sim:Call(s.player, "Egg_Hatch")
		assert(ok, hatched)
		claim(4)
		local uid = next(s.data().Pets)
		if not s.data().EquippedPets[uid] then
			assert(s.sim:Call(s.player, "Pet_Equip", uid))
		end
		claim(5)
		s.data().Needs[uid] = nil
		for _, id in { "hungry", "thirsty" } do
			s.Needs._add(s.player, uid, id)
			assert(s.Needs.UseItem(s.player, id, uid))
		end
		claim(6)
		assert(s.sim:Call(s.player, "Shop_Buy", "food_apple", 1))
		claim(7)
		assert(s.sim:Call(s.player, "Shop_Buy", "furn_bowl_food", 1))
		claim(8)
		s.Bus.Fire("FurniturePlaced", s.player, { Id = "furn_bowl_food" })
		claim(9)
		s.sim:Advance(1)
		assert(not s.sim:Call(s.player, "Quest_Claim", "Guide", "9"), "claimed twice")
		s.sim:AssertClean(ALLOW)
	end,

	["achievements: tiers, claims, no farming with one friend"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		assert(not s.sim:Call(s.player, "Achievement_Claim", "caretaker"))
		assert(not s.sim:Call(s.player, "Achievement_Claim", "nonsense"))
		local log = s.sim:Record(s.player)
		s.sim:Advance(3)
		for _ = 1, 120 do
			s.Bus.Fire("NeedCompleted", s.player, { NeedId = "sleep", OwnerKey = "player" })
			s.Bus.Fire("TradeCompleted", s.player, { PartnerId = 5 })
			s.Bus.Fire("HouseVisited", s.player, { OwnerId = 5 })
			s.Bus.Fire("HouseVisited", s.player, { OwnerId = s.player.UserId })
		end
		s.sim:Advance(3)
		assert(has(log, "Erfolg erreicht"))
		assert(s.data().Stats.TradePartners == 1 and s.data().Stats.HousesVisited == 1)
		local cash = s.Economy.Balance(s.player, "Cash")
		assert(s.sim:Call(s.player, "Achievement_Claim", "caretaker"))
		assert(s.sim:Call(s.player, "Achievement_Claim", "caretaker"))
		assert(not s.sim:Call(s.player, "Achievement_Claim", "caretaker"), "third tier not reached")
		assert(s.data().Achievements.caretaker == 2)
		assert(s.Economy.Balance(s.player, "Cash") == cash + 750)
		s.sim:AssertClean(ALLOW)
	end,

	["client: bubbles, hint, item button, guidance"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		local uid = equipPet(s)
		local client = s.sim:StartClient(s.player)
		local gui = s.player.PlayerGui
		local Waypoint = client.Require("Controllers.WaypointController")
		local row = gui.Needs.Root.Row
		assert(not row:FindFirstChild("Owner_player"))
		s.Needs._add(s.player, "player", "hungry")
		s.Needs._add(s.player, uid, "playground")
		s.sim:Advance(0.5)
		assert(row.Owner_player:FindFirstChild("hungry") and row["Owner_" .. uid]:FindFirstChild("playground"))

		row["Owner_" .. uid].playground.Activated:Fire()
		s.sim:Advance(0.3)
		assert(gui.Needs.Root:FindFirstChild("NeedHint") and Waypoint.IsActive())
		assert(gui.Waypoint.Root.Pill.Info.Text:find("Spielplatz", 1, true), gui.Waypoint.Root.Pill.Info.Text)
		assert(not gui.Needs.Root.Guide.Visible, "pills overlap")
		s.sim:MoveTo(s.player, Vector3.new(0, 3, -200))
		s.sim:Advance(0.5)
		assert(not Waypoint.IsActive() and not gui:FindFirstChild("Waypoint"), "no arrival")
		assert(not s.sim.workspace:FindFirstChild("Waypoint"), "leftover parts")
		assert(gui.Needs.Root.Guide.Visible)

		row.Owner_player.hungry.Activated:Fire()
		s.sim:Advance(0.3)
		s.sim:Click(s.player, "Apfel", gui.Needs)
		s.sim:Advance(0.5)
		assert(row.Owner_player.hungry.Icon.Text == "✓", "no celebration")
		assert(not gui.Needs.Root:FindFirstChild("NeedHint"), "hint stays open")
		assert(not Waypoint.IsActive(), "guidance stays active")
		s.sim:Advance(1.5)
		assert(not row:FindFirstChild("Owner_player"), "bubble stays")

		-- nearest loaded station wins; cancel button
		addStation(s.sim, "shower", Vector3.new(40, 3, -200))
		addStation(s.sim, "shower", Vector3.new(0, 1500, -200)) -- interior far above
		s.Needs._add(s.player, "player", "shower")
		s.sim:Advance(0.5)
		row.Owner_player.shower.Activated:Fire()
		s.sim:Advance(0.3)
		assert(gui.Waypoint.Root.Pill.Info.Text:find("Teststation · 13 m", 1, true), gui.Waypoint.Root.Pill.Info.Text)
		gui.Waypoint.Root.Pill:FindFirstChild("Cancel").Activated:Fire()
		s.sim:Advance(0.3)
		assert(not Waypoint.IsActive())
		-- from an interior the marker asks the player to go outside first
		Waypoint.Show(Vector3.new(0, 1500, 0), "Zuhause")
		assert(gui.Waypoint.Root.Pill.Info.Text:find("nach draußen", 1, true))
		Waypoint.Hide()
		s.sim:AssertClean(ALLOW)
	end,

	["client: tasks menu, claims, live refresh, countdown"] = function(Sim)
		local s = boot(Sim)
		s.quiet()
		s.data().Quests.Daily["1"] = { Id = "feed", Progress = 0 }
		local client = s.sim:StartClient(s.player)
		local gui = s.player.PlayerGui
		local Menu = client.Require("MenuController")
		s.sim:Click(s.player, "1/9", gui.Needs) -- the guide pill opens the menu
		assert(Menu.Current() == "Tasks")
		local content = gui.Menu_Tasks.Root.Window.Content
		assert(count(content.List:GetChildren()) >= 9)
		for _ = 1, 3 do
			s.Bus.Fire("NeedCompleted", s.player, { NeedId = "hungry", OwnerKey = "player" })
		end
		s.sim:Advance(0.5)
		s.sim:Click(s.player, "Abholen", content)
		s.sim:Advance(0.5)
		assert(s.data().Quests.Guide == 2, "guide not claimed")
		s.sim:Click(s.player, "Täglich", content)
		assert(content.Info.Text:find("Neue Aufgaben in", 1, true))
		local before = content.Info.Text
		s.sim:Advance(2)
		assert(content.Info.Text ~= before, "countdown stands still")
		s.sim:Click(s.player, "Abholen", content.List)
		s.sim:Advance(0.5)
		assert(s.data().Quests.Daily["1"].Claimed, "daily not claimed")
		s.sim:Click(s.player, "Wöchentlich", content)
		assert(content.List:FindFirstChild("Row3") and not content.List:FindFirstChild("Row4"))
		s.sim:Click(s.player, "Erfolge", content)
		assert(content.List:FindFirstChild("Row29"))
		s.Bus.Fire("SecretFound", s.player, { SecretId = "x" })
		s.sim:Advance(0.5)
		s.sim:Click(s.player, "Abholen", content.List)
		s.sim:Advance(0.5)
		assert(s.data().Achievements.secrets == 1, "achievement not claimed")
		Menu.Close()
		s.Bus.Fire("SecretFound", s.player, { SecretId = "y" })
		s.sim:Advance(2)
		s.sim:AssertClean(ALLOW)
	end,
}
