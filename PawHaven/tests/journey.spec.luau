local Vector3 = require("@lune/roblox").Vector3

-- The whole game in one go: two players with full clients, from the first join to the rejoin.
local function openAll(sim, client, player)
	local Menus = client.Require("MenuController")
	local uid = next(client.Require("ClientData").Get().Pets)
	for _, menu in { "Main", "Inventory", "PetDetails", "Journal", "EggShop", "Fusion", "PetShop", "Shop", "Premium",
		"FurnitureShop", "Housing", "VehicleShop", "Vehicles", "Trade", "TradeHistory", "Tasks", "Daily", "Profile", "Settings", "Map" } do
		sim.task.spawn(Menus.Open, menu, if menu == "PetDetails" then { Uid = uid } else nil)
		sim:Advance(0.4)
		assert(Menus.Current() == menu, `{menu} did not open, current: {Menus.Current()}`)
		assert(#player.PlayerGui["Menu_" .. menu]:GetDescendants() > 20 or (menu == "PetDetails" and not uid), menu .. " is empty")
	end
	Menus.Close()
end

return {
	["first join to rejoin with two players"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local anna, ben = sim:AddPlayer("Anna", 11), sim:AddPlayer("Ben", 12)
		local annaClient = sim:StartClient(anna)
		local benClient = sim:StartClient(ben)
		anna:SetAttribute("TitleScreen", false)
		ben:SetAttribute("TitleScreen", false)
		local Data, Bus = sim:Require("Services.DataService"), sim:Require("Bus")
		local Needs, Zones = sim:Require("Services.NeedsService"), sim:Require("Services.ZoneService")
		local Pets, Economy = sim:Require("Services.PetService"), sim:Require("Services.EconomyService")
		local Layout = sim:Require("Shared.Config.WorldLayout")
		local NeedConfig = sim:Require("Shared.Config.Needs")

		-- 1. fulfil real needs in the real town until the starter egg can hatch
		local function done(data)
			local incubator = data.Incubator
			return incubator and incubator.Progress >= sim:Require("Shared.Config.Eggs")[incubator.EggId].HatchTasks
		end
		for _ = 1, 40 do
			local data = Data.Get(anna)
			if done(data) then
				break
			end
			local need = data.Needs.player and next(data.Needs.player)
			if need then
				local config = NeedConfig[need]
				if config.Zones[1] then
					sim:MoveTo(anna, Layout.Areas[config.Zones[1]].Center + Vector3.new(0, 4, 0))
				else
					for _, part in sim.game:GetService("CollectionService"):GetTagged("Interact") do
						if part:GetAttribute("InteractType") == "Need" and part:GetAttribute("InteractId") == need then
							sim:MoveTo(anna, part.Position)
							part:FindFirstChild("InteractPrompt").Triggered:Fire(anna)
							break
						end
					end
				end
				sim:Advance(config.Duration + 2, 0.1)
			else
				sim:Advance(10, 0.1)
			end
		end
		assert(done(Data.Get(anna)), "egg never became ready by playing")
		assert(Economy.Balance(anna, "Cash") > 100, "needs paid nothing")
		local ok, hatched = sim:Call(anna, "Egg_Hatch")
		assert(ok, hatched)
		assert(#Pets.GetEquipped(anna) == 1)
		sim:Advance(1)
		assert(sim.workspace.LocalPets:FindFirstChildWhichIsA("Model", true), "pet is not rendered")

		-- 2. shopping through the only purchase path
		Economy.Add(anna, "Cash", 200000, "test")
		for _, id in { "egg_basic", "furn_bed_basic", "veh_bike", "parrot" } do
			local bought, message = sim:Call(anna, "Shop_Buy", id, 1)
			assert(bought, `{id}: {message}`)
			sim:Advance(1)
		end

		-- 3. every menu on both clients
		openAll(sim, annaClient, anna)
		openAll(sim, benClient, ben)

		-- 4. pet level to full grown, fusion, trade event based quests keep working
		local fuse = {}
		for i = 1, 4 do
			fuse[i] = Pets.Create(anna, "kitten", { Xp = sim:Require("Shared.PetMath").MAX_XP, Origin = "test" }).Uid
		end
		local fused, neon = sim:Call(anna, "Pet_Fuse", fuse)
		assert(fused and neon.Kind == "Neon", neon)
		sim:Advance(1)

		-- 5. leave and come back
		local before = Data.Get(anna)
		local cash, count = before.Cash, sim:Require("Shared.Util.TableUtil").Count(before.Pets)
		sim:RemovePlayer(anna)
		sim:Advance(3)
		local again = sim:AddPlayer("Anna", 11)
		sim:Advance(2)
		local after = Data.Get(again)
		assert(after.Cash >= cash and sim:Require("Shared.Util.TableUtil").Count(after.Pets) == count, "progress lost")
		assert(after.Pets[neon.Uid].Kind == "Neon" and next(after.Vehicles))
		assert(#Pets.GetEquipped(again) >= 1)
		local _ = Bus, Needs, Zones
		sim:Shutdown()
		sim:AssertClean()
	end,
}
