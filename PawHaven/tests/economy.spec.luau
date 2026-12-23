local DAY = 86400
local STORE = "PlayerData_v1"

-- Boots a server with one player. Returns sim, player, data getter, economy service.
local function boot(Sim, userId)
	local sim = Sim.new()
	sim:StartServer()
	local player = sim:AddPlayer("Anna", userId or 7)
	local function data()
		return sim:Require("Services.DataService").Get(player)
	end
	return sim, player, data, sim:Require("Services.EconomyService")
end

local function rejoin(sim, player)
	sim:RemovePlayer(player)
	sim:Advance(3)
	return sim:AddPlayer(player.Name, 7)
end

local function hasText(root, text)
	for _, d in root:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text:find(text, 1, true) then
			return true
		end
	end
	return false
end

local function setClock(sim, unixTime)
	sim.Epoch = unixTime - sim.Time
end

-- noon of day n after the simulator's start day
local function goToDay(sim, base, n)
	setClock(sim, (base + n) * DAY + DAY / 2)
	sim:Advance(0.1)
end

local function startWithGems(Sim, gems)
	local sim, player, data, Economy = boot(Sim)
	Economy.Add(player, "Gems", gems, "test")
	return sim, player, data, Economy
end

return {
	["configs are consistent"] = function(Sim)
		local sim = Sim.new()
		local Economy = sim:Require("Shared.Config.Economy")
		local Catalog = sim:Require("Shared.Config.Catalog")
		local Products = sim:Require("Shared.Config.Products")
		local Needs = sim:Require("Shared.Config.Needs")
		local function check(reward)
			for id, n in reward.Items or {} do
				assert(Catalog.IsStackable(id) and n >= 1, "bad item " .. id)
			end
			assert(#Economy.Describe(reward) > 0)
		end
		for _, r in Economy.DailyRewards do check(r) end
		for _, r in Economy.PlaytimeRewards do check(r.Reward) end
		for _, p in Products.Products do check(p.Reward) end
		for _, code in sim:Require("Services.CodeService")._codes do check(code.Reward) end
		-- best possible rate for Gems, so gifts cannot be turned into profit
		local rate = 0
		for _, e in Economy.Exchange do rate = math.max(rate, e.Cash / e.Gems) end
		for id, loot in Economy.Gifts do
			local total, value = 0, 0
			for _, entry in loot do
				check(entry.Reward)
				total += entry.Weight
				value += entry.Weight * ((entry.Reward.Cash or 0) + (entry.Reward.Gems or 0) * rate)
			end
			assert(total == 100, id .. " weights")
			assert(value / total < Catalog.Get(id).Price * 0.6, id .. " pays too much")
		end
		for id, item in sim:Require("Shared.Config.Items") do
			assert(item.Restores == nil or Needs[item.Restores], id)
		end
	end,

	["buying stackables charges once and delivers"] = function(Sim)
		local sim, player, data = boot(Sim)
		local bought
		data().Cash = 500
		sim:Require("Bus").On("Purchased", function(_, info) bought = info end)
		local before, apples = data().Cash, data().Inventory.food_apple
		local ok, result = sim:Call(player, "Shop_Buy", "food_apple", 10)
		assert(ok, result)
		assert(data().Cash == before - 50 and data().Inventory.food_apple == apples + 10)
		assert(bought.Id == "food_apple" and bought.Count == 10 and bought.Price == 50 and bought.Category == "Food")
		assert(sim:Call(player, "Shop_Buy", "egg_basic", 1))
		assert(data().Inventory.egg_basic == 1)
		sim:Advance(3)
	end,

	["buying refuses abuse"] = function(Sim)
		local sim, player, data = boot(Sim)
		local cash = data().Cash
		for _, args in {
			{ "nope", 1 }, { "egg_starter", 1 }, { "puppy", 1 }, { "egg_royal", 1 }, { "egg_legendary", 1 },
			{ "food_apple", 0 }, { "food_apple", -5 }, { "food_apple", 1.5 }, { "food_apple", 100 },
			{ "food_apple", 0 / 0 }, { "food_apple", math.huge }, { "food_apple", "5" }, { "food_apple" },
			{ "house_starter", 1 }, { "veh_bike", 2 }, { "parrot", 3 }, { { 1 }, 1 },
		} do
			local ok = sim:Call(player, "Shop_Buy", args[1], args[2])
			assert(ok == false, "accepted " .. tostring(args[1]) .. " " .. tostring(args[2]))
			sim:Advance(1)
		end
		assert(data().Cash == cash and data().Inventory.food_apple == 5)
		data().Inventory.food_apple = 9990
		assert(not sim:Call(player, "Shop_Buy", "food_apple", 10), "stack overflow would lose money")
		assert(data().Cash == cash)
		-- spam is rate limited
		local accepted = 0
		for _ = 1, 40 do
			if sim:Call(player, "Shop_Buy", "food_water", 1) then accepted += 1 end
		end
		assert(accepted <= 8, "no rate limit")
	end,

	["failed grants are refunded"] = function(Sim)
		local sim, player, data, Economy = boot(Sim)
		Economy.Add(player, "Cash", 5000, "test")
		local PetService = sim:Require("Services.PetService")
		local create = PetService.Create
		local cash, earned = data().Cash, data().Stats.CashEarned
		PetService.Create = function() return nil end
		assert(not sim:Call(player, "Shop_Buy", "parrot", 1))
		sim:Advance(1)
		PetService.Create = function() error("boom") end
		assert(not sim:Call(player, "Shop_Buy", "parrot", 1))
		PetService.Create = create
		assert(data().Cash == cash and data().Stats.CashEarned == earned)
	end,

	["pets are delivered through PetService"] = function(Sim)
		local sim, player, data, Economy = boot(Sim)
		Economy.Add(player, "Cash", 5000, "test")
		local cash = data().Cash
		assert(sim:Call(player, "Shop_Buy", "parrot", 1))
		local found
		for _, pet in data().Pets do found = found or (pet.Id == "parrot" and pet) end
		assert(found and found.Origin == "shop" and data().Cash == cash - 2500)
	end,

	["vehicles and houses are delivered through their services"] = function(Sim)
		local sim, player, data, Economy = boot(Sim)
		Economy.Add(player, "Cash", 1000000, "test")
		assert(sim:Call(player, "Shop_Buy", "veh_bike", 1))
		assert(next(data().Vehicles))
		for id, house in sim:Require("Shared.Config.Houses") do
			if house.Price > 0 and house.Currency == "Cash" and house.Price < 900000 then
				assert(sim:Call(player, "Shop_Buy", id, 1), id)
				assert(data().Houses[id])
				local cash = data().Cash
				assert(not sim:Call(player, "Shop_Buy", id, 1), "house bought twice")
				assert(data().Cash == cash)
				break
			end
		end
	end,

	["rewards are paid out and described"] = function(Sim)
		local sim, player, data = boot(Sim)
		local cash, gems = data().Cash, data().Gems
		local list = sim:Require("Services.RewardService").Grant(player, {
			Cash = 1500, Gems = 3, Items = { food_cake = 2 }, Pet = "bunny",
		}, "test")
		assert(data().Cash == cash + 1500 and data().Gems == gems + 3 and data().Inventory.food_cake == 2)
		assert(#list == 4 and list[1]:find("1.500 Cash", 1, true), table.concat(list, "|"))
	end,

	["daily reward: once per day, streak, cycle and week bonus"] = function(Sim)
		local sim, player, data = boot(Sim)
		local base = sim.Epoch // DAY + 1
		for day = 1, 8 do
			goToDay(sim, base, day)
			sim:Advance(3)
			local cash = data().Cash
			local ok, result = sim:Call(player, "Daily_Claim")
			assert(ok, result)
			assert(result.Streak == day and result.Day == (day - 1) % 7 + 1)
			if day == 8 then
				assert(data().Cash == cash + 60, "week bonus missing") -- 50 + 20 %
			end
			sim:Advance(3)
			assert(not sim:Call(player, "Daily_Claim"), "claimed twice")
		end
		assert(data().Inventory.gift_big == 1 and data().Inventory.egg_basic == 1)
	end,

	["daily reward: rejoin and clock set back do not reopen it"] = function(Sim)
		local sim, player = boot(Sim)
		assert(sim:Call(player, "Daily_Claim"))
		player = rejoin(sim, player)
		assert(not sim:Call(player, "Daily_Claim"))
		sim:Advance(3)
		sim.Epoch -= 3 * DAY
		assert(not sim:Call(player, "Daily_Claim"))
	end,

	["daily reward: one missed day is forgiven once a week"] = function(Sim)
		local sim = Sim.new()
		local Economy = sim:Require("Shared.Config.Economy")
		local function at(day) return day * DAY + 5 end
		local status = Economy.DailyStatus({ LastDay = 100, Streak = 4 }, at(102))
		assert(status.Streak == 5 and status.Grace)
		status = Economy.DailyStatus({ LastDay = 104, Streak = 6, GraceDay = 102 }, at(106))
		assert(status.Streak == 1 and not status.Grace and status.Lost)
		status = Economy.DailyStatus({ LastDay = 107, Streak = 9, GraceDay = 102 }, at(109))
		assert(status.Streak == 10 and status.Grace)
		status = Economy.DailyStatus({ LastDay = 100, Streak = 4 }, at(103))
		assert(status.Streak == 1 and status.Claimable)
		assert(Economy.DailyStatus({ LastDay = 1, Streak = 400 }, at(2)).Bonus == 1, "bonus not capped")
	end,

	["playtime rewards need real playtime and reset daily"] = function(Sim)
		local sim, player = boot(Sim)
		local base = sim.Epoch // DAY + 1
		goToDay(sim, base, 0)
		sim:Advance(6)
		assert(not sim:Call(player, "Daily_Playtime", 1), "too early")
		assert(not sim:Call(player, "Daily_Playtime", 9))
		-- leave with 200 s on the clock; the time offline must not be added
		sim:RemovePlayer(player)
		sim:Advance(5)
		local record = sim.StoreData[STORE].player_7.Data.Daily
		record.PlaySeconds = 200
		record.PlayAt = 0
		player = sim:AddPlayer("Anna", 7)
		sim:Advance(10)
		assert(not sim:Call(player, "Daily_Playtime", 1), "offline time counted")
		sim:Advance(95)
		assert(sim:Call(player, "Daily_Playtime", 1))
		sim:Advance(1)
		assert(not sim:Call(player, "Daily_Playtime", 1), "claimed twice")
		player = rejoin(sim, player)
		assert(not sim:Call(player, "Daily_Playtime", 1), "claimed again after rejoin")
		goToDay(sim, base, 1)
		sim:Advance(6)
		assert(not sim:Call(player, "Daily_Playtime", 1), "playtime was not reset")
		assert(next(sim:Require("Services.DataService").Get(player).Daily.PlayClaimed) == nil)
	end,

	["paycheck pays regularly and rewards activity"] = function(Sim)
		local sim, player = boot(Sim)
		local pays = {}
		sim:Require("Bus").On("CashEarned", function(_, info)
			if info.Reason == "paycheck" then table.insert(pays, info.Amount) end
		end)
		sim:Advance(186)
		assert(#pays == 1 and pays[1] == 12, "idle paycheck")
		for _ = 1, 50 do
			sim:Require("Bus").Fire("HouseVisited", player, { OwnerId = 1 })
		end
		sim:Advance(186)
		assert(#pays == 2 and pays[2] == 42, "activity bonus or cap wrong")
	end,

	["gifts are consumed and pay server rolled loot"] = function(Sim)
		local sim, player, data = boot(Sim)
		assert(not sim:Call(player, "Gift_Open", "gift_small"), "not owned")
		assert(not sim:Call(player, "Gift_Open", "food_apple"), "not a gift")
		sim:Require("Services.InventoryService").Add(player, "gift_big", 30)
		for i = 1, 30 do
			local ok, result = sim:Call(player, "Gift_Open", "gift_big")
			assert(ok and #result > 0, tostring(result))
			assert((data().Inventory.gift_big or 0) == 30 - i)
			sim:Advance(0.5)
		end
		assert(not sim:Call(player, "Gift_Open", "gift_big"))
	end,

	["codes work once, survive rejoin and cannot be brute forced"] = function(Sim)
		local sim, player, data = boot(Sim)
		local cash = data().Cash
		assert(sim:Call(player, "Code_Redeem", " willkommen "))
		assert(data().Cash == cash + 150)
		sim:Advance(2)
		assert(not sim:Call(player, "Code_Redeem", "WILLKOMMEN"))
		player = rejoin(sim, player)
		assert(not sim:Call(player, "Code_Redeem", "WILLKOMMEN"))
		sim:Require("Services.CodeService")._codes.ALT = { Reward = { Cash = 1 }, Expires = 5 }
		sim:Advance(2)
		assert(not sim:Call(player, "Code_Redeem", "ALT"), "expired code")
		for i = 1, 8 do
			sim:Advance(2)
			assert(not sim:Call(player, "Code_Redeem", "FALSCH" .. i))
		end
		sim:Advance(2)
		assert(not sim:Call(player, "Code_Redeem", "PFOTENPARTY"), "no lockout")
		sim:Advance(61)
		assert(sim:Call(player, "Code_Redeem", "PFOTENPARTY"))
	end,

	["gem exchange"] = function(Sim)
		local sim, player, data = boot(Sim)
		assert(not sim:Call(player, "Gems_Exchange", "exchange_small"), "only 10 gems")
		sim:Require("Services.EconomyService").Add(player, "Gems", 90, "test")
		local cash = data().Cash
		assert(sim:Call(player, "Gems_Exchange", "exchange_medium"))
		assert(data().Cash == cash + 1100 and data().Gems == 0)
		sim:Advance(1)
		assert(not sim:Call(player, "Gems_Exchange", "nope"))
	end,

	["receipts are idempotent and only confirmed after saving"] = function(Sim)
		local sim, player, data = boot(Sim)
		sim:Require("Shared.Config.Products").Products.gems_pouch.ProductId = 555
		local process = sim:Require("Services.MonetizationService")._processReceipt
		local gems = data().Gems
		local function receipt(id, product, user)
			return sim:Await(function()
				return process({ PlayerId = user or 7, ProductId = product or 555, PurchaseId = id })
			end)
		end
		assert(receipt("a").Name == "PurchaseGranted")
		assert(data().Gems == gems + 80)
		assert(sim.StoreData[STORE].player_7.Data.Receipts.a, "not stored before confirming")
		assert(receipt("a").Name == "PurchaseGranted")
		assert(data().Gems == gems + 80, "granted twice")
		sim.StoreFail = true
		assert(receipt("b").Name == "NotProcessedYet", "confirmed without saving")
		sim.StoreFail = false
		assert(receipt("b").Name == "PurchaseGranted")
		assert(data().Gems == gems + 160, "retry granted again")
		assert(receipt("c", 999).Name == "NotProcessedYet")
		assert(receipt("d", 0).Name == "NotProcessedYet", "placeholder id matched")
		assert(receipt("e", 555, 12345).Name == "NotProcessedYet")
		player = rejoin(sim, player)
		assert(receipt("a").Name == "PurchaseGranted")
		assert(sim:Require("Services.DataService").Get(player).Gems == gems + 160)
	end,

	["old receipts are pruned, young ones are kept"] = function(Sim)
		local sim, player, data = boot(Sim)
		sim:Require("Shared.Config.Products").Products.gems_pouch.ProductId = 555
		for i = 1, 250 do
			data().Receipts["old" .. i] = 1000 + i
			data().Receipts["new" .. i] = sim.Epoch
		end
		sim:Await(function()
			return sim:Require("Services.MonetizationService")._processReceipt({ PlayerId = 7, ProductId = 555, PurchaseId = "x" })
		end)
		assert(player and data().Receipts.x and data().Receipts.new250 and not data().Receipts.old1)
	end,

	["placeholder products are never prompted"] = function(Sim)
		local sim, player = boot(Sim)
		local ok, message = sim:Call(player, "Premium_Prompt", "gems_pouch")
		assert(not ok and message:find("Bald"))
		sim:Advance(3)
		assert(not sim:Call(player, "Premium_Prompt", "pass_daily"))
		sim:Advance(3)
		assert(not sim:Call(player, "Premium_Prompt", "nope"))
	end,

	["daily menu opens on join and pays through the UI"] = function(Sim)
		local sim, player, data = boot(Sim)
		local client = sim:StartClient(player)
		local Menus = client.Require("MenuController")
		if Menus.Current() then Menus.Close() end
		assert(player:GetAttribute("TitleScreen"))
		sim:Advance(6)
		assert(Menus.Current() ~= "Daily", "opened over the title screen")
		player:SetAttribute("TitleScreen", false)
		sim:Advance(6)
		assert(Menus.Current() == "Daily", "not opened automatically: " .. tostring(Menus.Current()))
		assert(hasText(player.PlayerGui, "Starte heute deine Serie!"))
		sim:Click(player, "Belohnung abholen", player.PlayerGui.Menu_Daily)
		assert(data().Daily.Streak == 1)
		assert(hasText(player.PlayerGui.Rewards, "50 Cash"))
		sim:Click(player, "Super!")
		assert(not player.PlayerGui:FindFirstChild("Rewards"))
		assert(hasText(player.PlayerGui.Menu_Daily, "1 Tag in Folge") and hasText(player.PlayerGui.Menu_Daily, "Wieder in"))
		assert(hasText(player.PlayerGui.Menu_Daily, "Noch 4:"))
		sim:Advance(300)
		sim:Click(player, "Abholen", player.PlayerGui.Menu_Daily)
		assert(data().Daily.PlayClaimed["1"], "playtime not claimed")
		Menus.Close()
		sim:AssertClean()
	end,

	["supermarket: tabs, quantity, buying, opening gifts"] = function(Sim)
		local sim, player, data = boot(Sim)
		sim:Call(player, "Daily_Claim")
		local client = sim:StartClient(player)
		client.Require("MenuController").Open("Shop")
		local function gui() return player.PlayerGui.Menu_Shop end
		sim:Click(player, "Karotte", gui())
		sim:Click(player, "+1", gui()) -- "+10" or "+1": both start with +1
		local count = tonumber(gui():FindFirstChild("Count", true).Text)
		assert(count > 1)
		local cash = data().Cash
		sim:Click(player, "Kaufen", gui())
		assert(data().Inventory.food_carrot == count and data().Cash == cash - 8 * count)
		assert(hasText(gui(), `Im Rucksack: {count}`))
		for _, tab in { "Trinken", "Spielzeug", "Erste Hilfe", "Geschenke" } do
			sim:Click(player, tab, gui())
		end
		assert(hasText(gui(), "Mögliche Inhalte"), "odds must be visible")
		sim:Click(player, "Kaufen", gui())
		assert(data().Inventory.gift_small == 1)
		sim:Click(player, "Geschenk öffnen", gui())
		assert(data().Inventory.gift_small == nil and player.PlayerGui:FindFirstChild("Rewards"))
		sim:Click(player, "Super!")
		sim:Require("Services.EconomyService").TrySpend(player, "Cash", data().Cash, "test")
		sim:Advance(0.3)
		assert(hasText(gui(), "Dir fehlen"))
		client.Require("MenuController").Close()
		sim:AssertClean()
	end,

	["pet shop: preview, traits and purchase with confirmation"] = function(Sim)
		local sim, player, data, Economy = boot(Sim)
		Economy.Add(player, "Cash", 5000, "test")
		local client = sim:StartClient(player)
		client.Require("MenuController").Open("PetShop")
		local function gui() return player.PlayerGui.Menu_PetShop end
		sim:Click(player, "Papagei", gui())
		assert(hasText(gui(), "Körnermix") and hasText(gui(), "fehlt im Sammelbuch"))
		sim:Click(player, "Als Baby ansehen", gui())
		local cash = data().Cash
		sim:Click(player, "Aufnehmen", gui())
		sim:Click(player, "Abbrechen", player.PlayerGui.Confirm)
		assert(data().Cash == cash)
		sim:Click(player, "Aufnehmen", gui())
		sim:Click(player, "Ja, gern!", player.PlayerGui.Confirm)
		assert(data().Cash == cash - 2500)
		assert(hasText(gui(), "schon im Sammelbuch"))
		client.Require("MenuController").Close()
		sim:AssertClean()
	end,

	["premium: placeholders, exchange and codes"] = function(Sim)
		local sim, player, data = startWithGems(Sim, 100)
		local client = sim:StartClient(player)
		client.Require("MenuController").Open("Premium")
		local function gui() return player.PlayerGui.Menu_Premium end
		assert(hasText(gui(), "Heute im Schaufenster") and hasText(gui(), "Für dich ausgesucht"))
		for _, tab in { "Eier & Tiere", "Fahrzeuge", "Häuser" } do
			sim:Click(player, tab, gui():FindFirstChild("Tabs", true))
			assert(gui():FindFirstChild("Goods", true) and gui():FindFirstChild("Price", true), tab)
		end
		sim:Click(player, "Eier & Tiere", gui():FindFirstChild("Tabs", true))
		data().Cash = 1000
		sim:Require("Services.DataService").MarkDirty(player, "Cash")
		sim:Advance(0.5)
		local eggs = data().Inventory.egg_basic or 0
		sim.task.spawn(function()
			gui():FindFirstChild("Good_egg_basic", true).Price.Activated:Fire()
		end)
		sim:Advance(0.3)
		assert(hasText(player.PlayerGui.Confirm, "Chancen"), "no chances before the purchase")
		sim:Click(player, "Kaufen", player.PlayerGui.Confirm)
		sim:Advance(0.5)
		assert(data().Inventory.egg_basic == eggs + 1 and data().Cash == 650)
		sim:Click(player, "Gems", gui():FindFirstChild("Tabs", true))
		assert(hasText(gui(), "Bald verfügbar"))
		sim:Click(player, "Tauschen", gui()) -- tab
		local gems, cash = data().Gems, data().Cash
		sim:Click(player, "Tauschen", gui():FindFirstChild("Body", true))
		sim:Click(player, "Tauschen", player.PlayerGui.Confirm)
		assert(data().Gems == gems - 25 and data().Cash == cash + 250)
		sim:Click(player, "Extras", gui())
		assert(hasText(gui(), "Glückskalender"))
		sim:Click(player, "Codes", gui())
		gui():FindFirstChild("CodeInput", true).Text = "kuschelzeit"
		sim:Click(player, "Einlösen", gui())
		assert(data().Inventory.toy_plush == 1)
		sim:Click(player, "Super!")
		client.Require("MenuController").Close()
		client.Require("MenuController").Open("Premium", { Tab = "codes" })
		assert(gui():FindFirstChild("CodeInput", true))
		sim:AssertClean()
	end,
}
