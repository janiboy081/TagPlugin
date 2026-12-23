local STORE = "PlayerData_v1"

return {
	["server boots and loads a new player"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local player = sim:AddPlayer("Anna")
		local data = sim:Require("Services.DataService").Get(player)
		assert(data and data.Cash >= 100, "no start cash")
		sim:AssertClean()
	end,

	["data survives leaving and rejoining"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local Economy = sim:Require("Services.EconomyService")
		local player = sim:AddPlayer("Anna", 7)
		local before = Economy.Balance(player, "Cash")
		assert(Economy.Add(player, "Cash", 250, "test"))
		sim:RemovePlayer(player)
		sim:Advance(3)
		assert(sim.StoreData[STORE].player_7.Lock == nil, "lock not released")
		local again = sim:AddPlayer("Anna", 7)
		sim:Advance(1)
		assert(Economy.Balance(again, "Cash") >= before + 250, "cash lost")
		sim:AssertClean()
	end,

	["a profile locked by another server is refused and untouched"] = function(Sim)
		local sim = Sim.new()
		sim.StoreData[STORE] = { player_7 = { Lock = { Id = "other", Time = sim.Epoch }, Data = { Cash = 42 } } }
		sim:StartServer()
		local player = sim:AddPlayer("Anna", 7)
		sim:Advance(60)
		assert(sim:KickMessage(player), "not kicked")
		assert(sim.StoreData[STORE].player_7.Data.Cash == 42)
		assert(sim.StoreData[STORE].player_7.Lock.Id == "other")
	end,

	["a stale lock is taken over"] = function(Sim)
		local sim = Sim.new()
		sim.StoreData[STORE] = { player_7 = { Lock = { Id = "dead", Time = sim.Epoch - 10000 }, Data = { Cash = 42 } } }
		sim:StartServer()
		local player = sim:AddPlayer("Anna", 7)
		sim:Advance(1)
		local data = sim:Require("Services.DataService").Get(player)
		assert(data and data.Cash >= 42 and data.Settings, "not loaded / reconciled")
	end,

	["datastore outage kicks instead of overwriting data"] = function(Sim)
		local sim = Sim.new()
		sim.StoreData[STORE] = { player_7 = { Data = { Cash = 42 } } }
		sim:StartServer()
		sim.StoreFail = true
		local player = sim:AddPlayer("Anna", 7)
		sim:Advance(60)
		assert(sim:KickMessage(player))
		sim.StoreFail = false
		sim:Advance(200)
		assert(sim.StoreData[STORE].player_7.Data.Cash == 42)
	end,

	["a rejoin during the final save gets the new data"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local Economy = sim:Require("Services.EconomyService")
		local player = sim:AddPlayer("Anna", 7)
		sim:Advance(1)
		Economy.Add(player, "Cash", 5000, "test")
		local cash = Economy.Balance(player, "Cash")
		sim.StoreFail = true -- the release save needs a retry
		sim:RemovePlayer(player)
		local again = sim:AddPlayer("Anna", 7)
		sim.StoreFail = false
		sim:Advance(10)
		assert(Economy.Balance(again, "Cash") >= cash, "old data was loaded")
		assert(sim.StoreData[STORE].player_7.Lock, "lock of the new session was cleared")
	end,

	["a failing load hook refuses the login and frees the lock"] = function(Sim)
		local sim = Sim.new()
		sim.StoreData[STORE] = { player_7 = { Data = { Cash = 42 } } }
		sim:StartServer()
		sim:Require("Services.DataService").AddLoadHook(function(_, data)
			data.Cash = 0
			error("broken")
		end)
		local player = sim:AddPlayer("Anna", 7)
		sim:Advance(3)
		assert(sim:KickMessage(player))
		assert(sim.StoreData[STORE].player_7.Lock == nil and sim.StoreData[STORE].player_7.Data.Cash == 42)
	end,

	["shutdown saves everybody"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		sim:AddPlayer("A", 1)
		sim:AddPlayer("B", 2)
		sim:Shutdown()
		for _, id in { 1, 2 } do
			local record = sim.StoreData[STORE]["player_" .. id]
			assert(record.Data.Cash >= 100 and record.Lock == nil)
		end
	end,

	["economy refuses overspending"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local Economy = sim:Require("Services.EconomyService")
		local player = sim:AddPlayer("Anna")
		local cash = Economy.Balance(player, "Cash")
		assert(not Economy.TrySpend(player, "Cash", cash + 1, "test"))
		assert(Economy.Balance(player, "Cash") == cash)
		assert(Economy.TrySpend(player, "Cash", cash, "test"))
		assert(Economy.Balance(player, "Cash") == 0)
	end,

	["pet math is consistent"] = function(Sim)
		local sim = Sim.new()
		local PetMath = sim:Require("Shared.PetMath")
		assert(PetMath.Level(0) == 1 and PetMath.Age(0) == 1)
		assert(PetMath.Level(PetMath.MAX_XP) == PetMath.MAX_LEVEL)
		assert(PetMath.Age(PetMath.MAX_XP) == 6 and PetMath.IsFullGrown(PetMath.MAX_XP))
		assert(not PetMath.IsFullGrown(PetMath.MAX_XP - 1))
	end,

	["drop tables reference existing pets"] = function(Sim)
		local sim = Sim.new()
		local Eggs, Pets, Catalog = sim:Require("Shared.Config.Eggs"), sim:Require("Shared.Config.Pets"), sim:Require("Shared.Config.Catalog")
		for id, egg in Eggs do
			local total = 0
			for _, drop in egg.Drops do
				assert(Pets[drop.Id], `{id}: unknown pet {drop.Id}`)
				assert(drop.Weight > 0)
				total += drop.Weight
			end
			assert(math.abs(total - 100) < 0.1, `{id}: weights sum to {total}`)
		end
		for id, pet in Pets do
			assert(Catalog.Get(pet.FavoriteFood), `{id}: unknown food`)
		end
	end,

	["client boots and mirrors data"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local player = sim:AddPlayer("Anna")
		local client = sim:StartClient(player)
		local ClientData = client.Require("ClientData")
		sim:Require("Services.EconomyService").Add(player, "Cash", 100, "test")
		sim:Advance(0.2)
		assert(ClientData.Get().Cash == sim:Require("Services.DataService").Get(player).Cash)
		sim:AssertClean()
	end,
}
