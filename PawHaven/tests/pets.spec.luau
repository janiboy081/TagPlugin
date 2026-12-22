local Vector3 = require("@lune/roblox").Vector3
local STORE = "PlayerData_v1"

local function setup(Sim, name, id)
	local sim = Sim.new()
	sim:StartServer()
	local player = sim:AddPlayer(name or "Anna", id or 7)
	local env = {
		sim = sim,
		player = player,
		Data = sim:Require("Services.DataService"),
		Pets = sim:Require("Services.PetService"),
		Eggs = sim:Require("Services.EggService"),
		Inv = sim:Require("Services.InventoryService"),
		Bus = sim:Require("Bus"),
		Math = sim:Require("Shared.PetMath"),
		Rules = sim:Require("Shared.PetRules"),
	}
	env.data = function()
		return env.Data.Get(env.player)
	end
	env.make = function(petId, options)
		options = options or {}
		options.Origin = options.Origin or "test"
		return assert(env.Pets.Create(env.player, petId, options))
	end
	env.state = function(entry)
		return env.Pets.StateFolder:FindFirstChild(entry)
	end
	env.count = function(event)
		local events = {}
		env.Bus.On(event, function(_, info)
			table.insert(events, info)
		end)
		return events
	end
	-- waits for the rate limit first
	env.call = function(...)
		sim:Advance(2.5)
		return sim:Call(env.player, ...)
	end
	return env
end

local function size(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function four(e, petId, options)
	local uids = {}
	for i = 1, 4 do
		local o = table.clone(options or { Xp = e.Math.MAX_XP })
		uids[i] = e.make(petId, o).Uid
	end
	return uids
end

return {
	["new player: starter egg incubates, hatches once and the first pet is equipped"] = function(Sim)
		local e = setup(Sim)
		assert(e.data().Incubator.EggId == "egg_starter", "starter egg not placed")
		assert(e.Inv.Count(e.player, "egg_starter") == 0, "starter egg duplicated")
		assert(e.state("egg_7"):GetAttribute("EggId") == "egg_starter")
		local ok = e.call("Egg_Hatch")
		assert(not ok, "hatched without progress")
		local hatched = e.count("EggHatched")
		for _ = 1, 3 do
			e.Bus.Fire("NeedCompleted", e.player, { NeedId = "hungry", OwnerKey = "player" })
		end
		assert(e.state("egg_7"):GetAttribute("Progress") == 1)
		e.sim:Advance(3)
		-- spam in the same frame, straight into the handler queue
		local wins = 0
		for _ = 1, 10 do
			local done, result = e.sim:Call(e.player, "Egg_Hatch")
			if done then
				wins += 1
				assert(result.IsNew and result.EggId == "egg_starter")
				assert(e.data().Pets[result.Pet.Uid].Origin == "egg_starter")
				assert(e.Pets.GetEquipped(e.player)[1] == result.Pet.Uid, "not equipped")
				local s = e.state(result.Pet.Uid)
				assert(s:GetAttribute("OwnerId") == 7 and s:GetAttribute("Slot") == 1 and s:GetAttribute("Age") == 1)
				assert(s:GetAttribute("Action") == "" and s:GetAttribute("ActionUntil") == 0)
			end
		end
		assert(wins == 1 and size(e.data().Pets) == 1 and #hatched == 1, "double hatch")
		assert(e.data().Incubator == nil and e.state("egg_7") == nil)
		e.sim:AssertClean()
	end,

	["incubator: swap, cancel, bad ids"] = function(Sim)
		local e = setup(Sim)
		e.Inv.Add(e.player, "egg_basic", 1)
		assert(not e.call("Egg_Incubate", "egg_basic"), "incubator already used")
		assert(e.Inv.Count(e.player, "egg_basic") == 1)
		assert(e.call("Egg_Cancel"))
		assert(e.Inv.Count(e.player, "egg_starter") == 1 and e.state("egg_7") == nil)
		assert(not e.call("Egg_Cancel"), "cancelled twice")
		assert(e.Inv.Count(e.player, "egg_starter") == 1)
		assert(not e.call("Egg_Incubate", "food_apple"))
		assert(not e.call("Egg_Incubate", "egg_royal"))
		assert(e.call("Egg_Incubate", "egg_basic"))
		assert(e.Inv.Count(e.player, "egg_basic") == 0 and e.data().Incubator.Progress == 0)
		e.sim:AssertClean()
	end,

	["eggs progress slowly by playtime and never above the goal"] = function(Sim)
		local e = setup(Sim)
		local log = e.sim:Record(e.player)
		e.sim:Advance(245)
		local p = e.data().Incubator.Progress
		assert(p > 0.9 and p < 1.2, "progress " .. p)
		e.sim:Advance(600)
		assert(e.data().Incubator.Progress == 3)
		e.Eggs.AddProgress(e.player, 0 / 0)
		e.Eggs.AddProgress(e.player, 5)
		assert(e.data().Incubator.Progress == 3)
		local ready = 0
		for _, entry in log do
			if entry.Name == "Notify" and tostring(entry.Args[1]):find("bereit zum", 1, true) then
				ready += 1
			end
		end
		assert(ready == 1, "ready notification sent " .. ready .. " times")
	end,

	["drop rates match the configured weights"] = function(Sim)
		local e = setup(Sim)
		local Eggs = e.sim:Require("Shared.Config.Eggs")
		local rng = Random and Random.new(1234) or e.sim.ServerEnv.Random.new(1234)
		local ROLLS = 20000
		for id, egg in Eggs do
			local counts = {}
			for _ = 1, ROLLS do
				local pet = e.Eggs.Roll(id, 0, rng)
				counts[pet] = (counts[pet] or 0) + 1
			end
			local total = 0
			for _, drop in egg.Drops do
				total += drop.Weight
			end
			for _, drop in egg.Drops do
				local p = drop.Weight / total
				local sigma = math.sqrt(p * (1 - p) / ROLLS)
				local got = (counts[drop.Id] or 0) / ROLLS
				assert(math.abs(got - p) < 4.5 * sigma, `{id}/{drop.Id}: expected {p}, got {got}`)
			end
		end
	end,

	["pity guarantees a legendary and resets"] = function(Sim)
		local e = setup(Sim)
		local Pets = e.sim:Require("Shared.Config.Pets")
		for id, limit in e.Rules.Pity do
			for _ = 1, 200 do
				assert(Pets[e.Eggs.Roll(id, limit - 1, e.sim.ServerEnv.Random.new())].Rarity == "Legendary", id)
			end
		end
		e.data().Incubator = { EggId = "egg_basic", Progress = 6 }
		e.data().Flags.Pity_egg_basic = e.Rules.Pity.egg_basic - 1
		local ok, result = e.call("Egg_Hatch")
		assert(ok and result.Pet.Id == "starlight_pony" and e.data().Flags.Pity_egg_basic == nil)
	end,

	["a full pet inventory keeps the egg"] = function(Sim)
		local e = setup(Sim)
		for _ = 1, e.Rules.InventoryLimit do
			e.make("puppy")
		end
		assert(e.Pets.Create(e.player, "puppy", { Origin = "test" }) == nil and not e.Pets.HasSpace(e.player))
		e.Eggs.AddProgress(e.player, 3)
		assert(not e.call("Egg_Hatch"))
		assert(e.data().Incubator.Progress == 3)
		assert(size(e.data().Pets) == e.Rules.InventoryLimit, "uids collided")
		assert(e.Pets.Create(e.player, "no_such_pet", { Origin = "test" }) == nil)
	end,

	["equip: limit, ownership, slots"] = function(Sim)
		local e = setup(Sim)
		local a, b, c = e.make("puppy").Uid, e.make("kitten").Uid, e.make("bunny").Uid
		assert(e.call("Pet_Equip", a) and e.call("Pet_Equip", b))
		assert(e.call("Pet_Equip", a), "equip is idempotent")
		assert(not e.call("Pet_Equip", c) and not e.data().EquippedPets[c], "three pets")
		assert(e.state(b):GetAttribute("Slot") == 2)
		assert(e.call("Pet_Unequip", a) and e.state(a) == nil)
		assert(e.call("Pet_Equip", c) and e.state(c):GetAttribute("Slot") == 1)
		assert(not e.call("Pet_Equip", "nonsense") and not e.call("Pet_Unequip", a))
		local other = e.sim:AddPlayer("Ben", 8)
		assert(not e.sim:Call(other, "Pet_Equip", a), "equipped a foreign pet")
		assert(not e.sim:Call(other, "Pet_Release", a) and e.data().Pets[a])
		e.sim:AssertClean()
	end,

	["state follows load, leave and stale data"] = function(Sim)
		local sim = Sim.new()
		local function pet(uid, id)
			return { Uid = uid, Id = id, Kind = "Neon", Xp = 1e9, ObtainedAt = 1, Origin = "x", Name = "Bo" }
		end
		sim.StoreData[STORE] = { player_7 = { Data = {
			Pets = { a = pet("a", "fox"), b = pet("b", "wolf"), c = pet("c", "owl") },
			EquippedPets = { a = true, b = true, c = true, gone = true },
			Flags = { StarterEggPlaced = true },
		} } }
		sim:StartServer()
		local player = sim:AddPlayer("Anna", 7)
		local PetService = sim:Require("Services.PetService")
		local data = sim:Require("Services.DataService").Get(player)
		assert(#PetService.GetEquipped(player) == 2 and size(data.EquippedPets) == 2 and not data.EquippedPets.gone)
		assert(data.Pets.a.Xp == sim:Require("Shared.PetMath").MAX_XP, "xp not clamped")
		local state = PetService.StateFolder:FindFirstChild("a")
		assert(state:GetAttribute("Kind") == "Neon" and state:GetAttribute("Age") == 6 and state:GetAttribute("DisplayName") == "Bo")
		PetService.SetAction(player, "a", "Sleep")
		sim:RemovePlayer(player)
		sim:Advance(3)
		assert(#PetService.StateFolder:GetChildren() == 0, "state left behind")
		player = sim:AddPlayer("Anna", 7)
		state = PetService.StateFolder:FindFirstChild("a")
		assert(state and state:GetAttribute("Action") == "", "action survived rejoin")
		sim:AssertClean()
	end,

	["xp: levels, ageing, cap, bad amounts"] = function(Sim)
		local e = setup(Sim)
		local ups, log = e.count("PetLevelUp"), e.sim:Record(e.player)
		local pet = e.make("foal") -- XpRate 1
		e.Pets.Equip(e.player, pet.Uid)
		for _, bad in { 0 / 0, -5, 0 } do
			e.Pets.AddXp(e.player, pet.Uid, bad)
		end
		assert(pet.Xp == 0)
		e.Pets.AddXp(e.player, pet.Uid, 30)
		assert(#ups == 1 and ups[1].Level == 2 and not ups[1].AgedUp)
		e.Pets.AddXp(e.player, pet.Uid, 1e7)
		assert(pet.Xp == e.Math.MAX_XP and #ups == 29 and ups[29].Level == 30)
		local aged = 0
		for _, up in ups do
			aged += if up.AgedUp then 1 else 0
		end
		assert(aged == 5, "aged " .. aged)
		assert(e.state(pet.Uid):GetAttribute("Age") == 6)
		e.Pets.AddXp(e.player, pet.Uid, 100)
		assert(#ups == 29)
		e.sim:Advance(0.1)
		local notes = 0
		for _, entry in log do
			notes += if entry.Name == "Notify" and tostring(entry.Args[1]):find("wachsen", 1, true) then 1 else 0
		end
		assert(notes == 1, "notes " .. notes)
		local slow, fast = e.make("stone_golem"), e.make("hamster")
		e.Pets.AddXp(e.player, slow.Uid, 100)
		e.Pets.AddXp(e.player, fast.Uid, 100)
		assert(slow.Xp == 80 and fast.Xp == 130)
	end,

	["rename: trim, limit, filter, reset, races"] = function(Sim)
		local e = setup(Sim)
		local pet = e.make("puppy")
		local uid = pet.Uid
		e.Pets.Equip(e.player, uid)
		local ok, name = e.call("Pet_Rename", uid, "  Bello \n  der <b>Große ")
		assert(ok and name == "Bello der bGroße", tostring(name))
		assert(e.state(uid):GetAttribute("DisplayName") == name)
		assert(e.call("Pet_Rename", uid, ("ä"):rep(20)))
		assert(not e.call("Pet_Rename", uid, ("ä"):rep(21)))
		assert(not e.call("Pet_Rename", uid, "badword"))
		assert(pet.Name == ("ä"):rep(20))
		assert(not e.call("Pet_Rename", "foreign", "Bo"))

		local TextService = e.sim._services.TextService
		local original = TextService.FilterStringAsync
		local mode = "fail"
		local raw = rawget(TextService, "_raw")
		local target = if raw then raw.overrides or raw.props else TextService
		local function patch(fn)
			if raw then
				raw.overrides = raw.overrides or {}
				raw.overrides.FilterStringAsync = fn
			else
				target.FilterStringAsync = fn
			end
		end
		patch(function(...)
			if mode == "fail" then
				error("filter down")
			end
			e.sim.task.wait(1)
			return original(...)
		end)
		ok = e.call("Pet_Rename", uid, "Neu")
		assert(not ok and pet.Name ~= "Neu", "renamed without filter")
		mode = "slow"
		e.sim:Advance(3)
		e.sim.task.spawn(function()
			e.sim.task.wait(0.5)
			e.Pets.Remove(e.player, uid)
		end)
		ok = e.sim:Call(e.player, "Pet_Rename", uid, "Neu")
		assert(not ok and e.data().Pets[uid] == nil, "rename revived a removed pet")
		patch(original)

		local second = e.make("puppy")
		assert(e.call("Pet_Rename", second.Uid, "Bo"))
		ok, name = e.call("Pet_Rename", second.Uid, "\u{200B}  ")
		assert(ok and name == "Welpe" and second.Name == nil)
	end,

	["release: favourite, last pet, locked"] = function(Sim)
		local e = setup(Sim)
		assert(e.call("Egg_Cancel"))
		e.Inv.TryRemove(e.player, "egg_starter", 1)
		local a = e.make("puppy")
		assert(not e.call("Pet_Release", a.Uid), "last pet released without an egg")
		local b = e.make("kitten")
		assert(e.call("Pet_Favorite", a.Uid, true) and a.Favorite == true)
		assert(not e.call("Pet_Release", a.Uid))
		e.Pets.Equip(e.player, b.Uid)
		e.Pets.SetLocked(e.player, b.Uid, true)
		assert(not e.call("Pet_Release", b.Uid) and not e.call("Pet_Rename", b.Uid, "Bo"))
		e.Pets.SetLocked(e.player, b.Uid, false)
		e.data().Needs[b.Uid] = {}
		assert(e.call("Pet_Release", b.Uid))
		assert(not e.data().Pets[b.Uid] and not e.data().EquippedPets[b.Uid] and not e.state(b.Uid) and not e.data().Needs[b.Uid])
		assert(e.call("Pet_Favorite", a.Uid, false) and a.Favorite == nil)
		e.Inv.Add(e.player, "egg_basic", 1)
		assert(e.call("Pet_Release", a.Uid), "an egg is enough")
	end,

	["feeding: one item, favourite food, cooldown, bad items"] = function(Sim)
		local e = setup(Sim)
		local pet = e.make("foal") -- XpRate 1, loves hay
		local uid = pet.Uid
		e.Inv.Add(e.player, "food_hay", 5)
		e.Inv.Add(e.player, "med_bandage", 1)
		assert(not e.call("Pet_UseItem", uid, "food_hay"), "not equipped")
		e.Pets.Equip(e.player, uid)
		e.data().Needs[uid] = {}
		assert(e.call("Pet_UseItem", uid, "food_hay"))
		assert(pet.Xp == 10 and e.Inv.Count(e.player, "food_hay") == 4, "xp " .. pet.Xp)
		assert(e.state(uid):GetAttribute("Action") == "Eat")
		assert(e.state(uid):GetAttribute("ActionUntil") > 0)
		for _ = 1, 20 do
			e.sim:Call(e.player, "Pet_UseItem", uid, "food_hay")
		end
		assert(pet.Xp == 10 and e.Inv.Count(e.player, "food_hay") == 4, "spam consumed items")
		e.sim:Advance(5)
		assert(e.state(uid):GetAttribute("Action") == "", "action does not end")
		e.sim:Advance(15)
		e.data().Needs[uid] = {}
		for _, bad in { "egg_basic", "gift_small", "puppy", "med_bandage", "toy_ball", "nonsense" } do
			assert(not e.call("Pet_UseItem", uid, bad), bad)
		end
		assert(e.Inv.Count(e.player, "med_bandage") == 1)
		assert(not e.sim:Call(e.sim:AddPlayer("Ben", 8), "Pet_UseItem", uid, "food_apple"))
	end,

	["feeding an active need calls NeedsService"] = function(Sim)
		local e = setup(Sim)
		local services = e.sim.Server.Services
		if not services:FindFirstChild("NeedsService") then
			return
		end
		local Needs = e.sim:Require("Services.NeedsService")
		local pet = e.make("foal")
		e.Pets.Equip(e.player, pet.Uid)
		e.Inv.Add(e.player, "food_apple", 1)
		e.data().Needs[pet.Uid] = { hungry = { StartedAt = 0, Progress = 0 } }
		local done = e.count("NeedCompleted")
		local calls = {}
		local original = Needs.UseItem
		Needs.UseItem = function(...)
			table.insert(calls, { ... })
			return original(...)
		end
		assert(e.sim:Call(e.player, "Pet_UseItem", pet.Uid, "food_apple"))
		assert(#calls == 1 and calls[1][2] == "hungry" and calls[1][3] == pet.Uid)
		assert(#done == 1 and done[1].OwnerKey == pet.Uid, "need not completed")
	end,

	["tricks: age, equipped, background action returns"] = function(Sim)
		local e = setup(Sim)
		local pet = e.make("puppy")
		assert(not e.call("Pet_Trick", pet.Uid, "sit"))
		e.Pets.Equip(e.player, pet.Uid)
		e.Pets.SetAction(e.player, pet.Uid, "Sleep")
		assert(not e.call("Pet_Trick", pet.Uid, "dance"), "too young")
		assert(not e.call("Pet_Trick", pet.Uid, "fly"))
		assert(e.call("Pet_Trick", pet.Uid, "sit"))
		assert(e.state(pet.Uid):GetAttribute("Action") == "Trick_sit")
		e.sim:Advance(6)
		assert(e.state(pet.Uid):GetAttribute("Action") == "Sleep")
		e.Pets.SetAction(e.player, pet.Uid, nil)
		assert(e.state(pet.Uid):GetAttribute("Action") == "")
		e.Pets.AddXp(e.player, pet.Uid, 1e6)
		assert(e.call("Pet_Trick", pet.Uid, "dance"))
	end,

	["stroking: everyone nearby, busy pets, little XP"] = function(Sim)
		local e = setup(Sim)
		local pet = e.make("puppy")
		local uid = pet.Uid
		assert(not e.call("Pet_Stroke", uid), "pet is not out")
		e.Pets.Equip(e.player, uid)
		e.Pets.SetAction(e.player, uid, "Sleep")
		local ben = e.sim:AddPlayer("Ben", 8)
		e.sim:MoveTo(ben, e.player.Character.HumanoidRootPart.Position)
		assert(e.sim:Call(ben, "Pet_Stroke", uid), "a friend may stroke")
		local state = e.state(uid)
		assert(state:GetAttribute("Action") == "Stroke" and state:GetAttribute("StrokeBy") == 8 and pet.Xp == 2)
		assert(not e.call("Pet_Stroke", uid), "already being stroked")
		e.sim:Advance(6)
		assert(state:GetAttribute("Action") == "Sleep" and state:GetAttribute("StrokeBy") == nil, "sleep does not continue")
		assert(e.call("Pet_Stroke", uid))
		assert(pet.Xp == 2, "XP by clicking fast")
		e.sim:Advance(61)
		assert(e.call("Pet_Stroke", uid) and pet.Xp == 4)
		e.sim:Advance(6)
		e.sim:MoveTo(ben, e.player.Character.HumanoidRootPart.Position + Vector3.new(80, 0, 0))
		assert(not e.sim:Call(ben, "Pet_Stroke", uid), "too far away")
		for _, bad in { "nonsense", "", 5 } do
			assert(not e.call("Pet_Stroke", bad))
		end
		e.Inv.Add(e.player, "food_hay", 1)
		assert(e.call("Pet_UseItem", uid, "food_hay"))
		assert(state:GetAttribute("ActionItem") == "food_hay")
		assert(not e.call("Pet_Stroke", uid), "interrupts the meal")
		e.sim:Advance(6)
		assert(state:GetAttribute("ActionItem") == nil)
	end,

	["fusion: normal to neon to mega"] = function(Sim)
		local e = setup(Sim)
		local fused = e.count("PetFused")
		local neons = {}
		for i = 1, 4 do
			local uids = four(e, "fox")
			if i == 1 then
				e.Pets.Equip(e.player, uids[2])
			end
			local ok, pet = e.call("Pet_Fuse", uids)
			assert(ok and pet.Kind == "Neon" and pet.Xp == 0 and pet.Id == "fox", tostring(pet))
			assert(size(e.data().Pets) == i)
			neons[i] = pet.Uid
		end
		assert(e.Pets.GetEquipped(e.player)[1] == neons[1], "result not equipped")
		assert(not e.call("Pet_Fuse", neons), "babies fused")
		for _, uid in neons do
			e.Pets.AddXp(e.player, uid, 1e6)
		end
		local ok, mega = e.call("Pet_Fuse", neons)
		assert(ok and mega.Kind == "Mega" and size(e.data().Pets) == 1 and #fused == 5)
		local journal = e.data().Journal.fox
		assert(journal.Normal and journal.Neon and journal.Mega)
		assert(not e.call("Pet_Fuse", four(e, "fox", { Kind = "Mega", Xp = 1e6 })), "mega fused")
		e.sim:AssertClean()
	end,

	["fusion abuse"] = function(Sim)
		local e = setup(Sim)
		local uids = four(e, "fox")
		local a, b, c, d = table.unpack(uids)
		local other = e.make("wolf", { Xp = 1e6 }).Uid
		local neon = e.make("fox", { Xp = 1e6, Kind = "Neon" }).Uid
		local baby = e.make("fox", { Xp = e.Math.MAX_XP - 1 }).Uid
		local before = size(e.data().Pets)
		local ben = e.sim:AddPlayer("Ben", 8)
		local foreign = e.Pets.Create(ben, "fox", { Xp = 1e6, Origin = "test" }).Uid
		for name, list in {
			duplicate = { a, a, a, a }, pair = { a, b, c, c }, short = { a, b, c }, long = { a, b, c, d, baby },
			species = { a, b, c, other }, kind = { a, b, c, neon }, age = { a, b, c, baby }, foreign = { a, b, c, foreign },
			empty = {}, map = { x = a, y = b, z = c, w = d },
		} do
			assert(not e.call("Pet_Fuse", list), name)
		end
		e.Pets.Get(e.player, d).Favorite = true
		assert(not e.call("Pet_Fuse", uids), "favourite")
		e.Pets.Get(e.player, d).Favorite = nil
		e.Pets.SetLocked(e.player, b, true)
		assert(not e.call("Pet_Fuse", uids), "locked")
		assert(not e.call("Pet_Equip", b), "locked pet equipped")
		e.Pets.SetLocked(e.player, b, false)
		assert(size(e.data().Pets) == before, "a refused fusion changed pets")
		-- same list twice: only one succeeds
		assert(e.call("Pet_Fuse", uids) and not e.call("Pet_Fuse", uids))
		assert(size(e.data().Pets) == before - 3)
		e.sim:AssertClean()
	end,

	["insert/remove move a pet between players"] = function(Sim)
		local e = setup(Sim)
		local ben = e.sim:AddPlayer("Ben", 8)
		local pet = e.make("fox", { Kind = "Neon", Xp = 500 })
		e.Pets.Equip(e.player, pet.Uid)
		e.Pets.SetLocked(e.player, pet.Uid, true)
		local removed = e.Pets.Remove(e.player, pet.Uid)
		assert(removed and e.Pets.Remove(e.player, pet.Uid) == nil and not e.Pets.IsLocked(e.player, pet.Uid))
		assert(e.state(pet.Uid) == nil)
		assert(e.Pets.Insert(ben, removed))
		local got = e.Pets.Get(ben, pet.Uid)
		assert(got ~= removed and got.Xp == 500 and e.Data.Get(ben).Journal.fox.Neon)
		assert(e.Pets.Equip(ben, pet.Uid) and e.state(pet.Uid):GetAttribute("OwnerId") == 8)
	end,

	["persistence: pets, incubator, journal, no second starter egg"] = function(Sim)
		local e = setup(Sim)
		e.Eggs.AddProgress(e.player, 3)
		local ok, result = e.call("Egg_Hatch")
		assert(ok)
		local uid = result.Pet.Uid
		e.Pets.AddXp(e.player, uid, 200)
		assert(e.call("Pet_Rename", uid, "Bello"))
		e.Inv.Add(e.player, "egg_basic", 1)
		assert(e.call("Egg_Incubate", "egg_basic"))
		e.Eggs.AddProgress(e.player, 2)
		local xp, progress = e.data().Pets[uid].Xp, e.data().Incubator.Progress
		e.sim:RemovePlayer(e.player)
		e.sim:Advance(3)
		assert(#e.Pets.StateFolder:GetChildren() == 0)
		e.player = e.sim:AddPlayer("Anna", 7)
		local data = e.data()
		assert(data.Pets[uid].Name == "Bello" and data.Pets[uid].Xp == xp)
		assert(e.Pets.GetEquipped(e.player)[1] == uid and e.state(uid):GetAttribute("DisplayName") == "Bello")
		assert(data.Incubator.EggId == "egg_basic" and math.abs(data.Incubator.Progress - progress) < 0.1)
		assert(data.Journal[result.Pet.Id].Normal and data.Flags.Pity_egg_starter == nil)
		assert(e.Inv.Count(e.player, "egg_starter") == 0, "rejoining refills the starter egg (DataService Reconcile on Inventory)")
		e.sim:AssertClean()
	end,
}
