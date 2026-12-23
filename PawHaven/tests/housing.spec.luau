-- background errors of modules that are not part of housing
local UNFINISHED = {}

local function setup(Sim, names)
	local sim = Sim.new()
	-- the simulator has no default for Humanoid.Health
	function sim.SpawnCharacter(self, player)
		local character = Sim.SpawnCharacter(self, player)
		character:FindFirstChildOfClass("Humanoid").Health = 100
		return character
	end
	sim:StartServer()
	local players = {}
	for i, name in names do
		players[i] = sim:AddPlayer(name, 100 + i)
	end
	-- most tests need an empty room; the first furniture has its own test
	for _, player in players do
		local data = sim:Require("Services.DataService").Get(player)
		if data then
			data.Houses.house_starter.Placed = {}
		end
	end
	return sim, sim:Require("Services.HousingService"), sim:Require("Services.InventoryService"), sim:Require("Services.DataService"), table.unpack(players)
end

local function goHome(sim, player, owner)
	sim:Advance(1.5)
	local ok, message = sim:Call(player, "Housing_Visit", (owner or player).UserId)
	assert(ok, message)
end

-- furniture in inventory + all houses, to prove that nothing is lost or duplicated
local function total(data, id)
	local n = data.Inventory[id] or 0
	for _, house in data.Houses do
		for _, piece in house.Placed do
			n += if piece.Id == id then 1 else 0
		end
	end
	return n
end

local function count(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local Random = {
	new = function(seed)
		math.randomseed(seed)
		return {
			NextNumber = function(_, a, b)
				return a + math.random() * (b - a)
			end,
			NextInteger = function(_, a, b)
				return math.random(a, b)
			end,
		}
	end,
}

return {
	["first home: simple furniture once, empty lots show houses for sale"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local Layout, Rules = sim:Require("Shared.Config.WorldLayout"), sim:Require("Shared.PlacementRules")
		local Value = sim:Require("Shared.Config.Achievements").Value
		local show = sim.workspace.ShowHouses
		assert(#show:GetChildren() == #Layout.Lots)
		for _, model in show:GetDescendants() do
			assert(not model:HasTag("Interact"), "show houses cannot be entered")
		end
		local anna = sim:AddPlayer("Anna", 101)
		assert(not show:FindFirstChild("Show_1") and #show:GetChildren() == #Layout.Lots - 1)
		assert(math.abs(Layout.Lots[1].Position.X) < 60, "first lot is in the middle")
		local data = sim:Require("Services.DataService").Get(anna)
		local placed = data.Houses.house_starter.Placed
		assert(count(placed) == 9)
		for id, piece in placed do
			local ok, reason = Rules.Check("house_starter", placed, piece, id)
			assert(ok, piece.Id .. ": " .. tostring(reason))
		end
		assert(Value(data, "Decorated") == 0 and Value(data, "BestHouse") == 0, "starter furniture is not an achievement")
		goHome(sim, anna)
		assert(#sim.workspace.Interiors:GetChildren()[1].Furniture:GetChildren() == 9)
		sim:Advance(1)
		assert(sim:Call(anna, "Housing_PickupAll", "house_starter"))
		sim:RemovePlayer(anna)
		sim:Advance(3)
		assert(show:FindFirstChild("Show_1"), "lot is free again")
		anna = sim:AddPlayer("Anna", 101)
		data = sim:Require("Services.DataService").Get(anna)
		assert(count(data.Houses.house_starter.Placed) == 0 and data.Inventory.furn_bed_basic == 1, "furnished twice")
	end,

	["furniture models: every piece has a recipe, fits its box and stays small"] = function(Sim)
		local sim = Sim.new()
		local Builder = sim:Require("Shared.Builders.FurnitureModelBuilder")
		local Furniture = sim:Require("Shared.Config.Furniture")
		local Themes = sim:Require("Shared.Config.HouseThemes")
		local n, problems = 0, {}
		for id, def in Furniture do
			n += 1
			if not Builder.Recipes[id] then
				table.insert(problems, id .. ": no recipe")
			end
			if not table.find(Themes.FurnitureGroups, def.Group) then
				table.insert(problems, id .. ": unknown group " .. def.Group)
			end
			local model = Builder.Build(id)
			local parts, lights = 0, 0
			local min, max = { 1e9, 1e9, 1e9 }, { -1e9, -1e9, -1e9 }
			for _, p in model:GetDescendants() do
				lights += if p:IsA("PointLight") then 1 else 0
				if p:IsA("BasePart") then
					parts += 1
					assert(p.Anchored)
				end
				if p:IsA("BasePart") and p.Name ~= "Root" then
					-- a thin tube around the main axis is what matters for round parts
					local round = p.Shape.Name == "Cylinder" or p.Shape.Name == "Ball" or p:FindFirstChildOfClass("SpecialMesh")
					local h = p.Size / 2
					local cf = p.CFrame
					local r, u, b = cf.RightVector, cf.UpVector, cf.LookVector
					for i, axis in { "X", "Y", "Z" } do
						local reach
						if p.Shape.Name == "Cylinder" then
							reach = math.abs(r[axis]) * h.X + math.sqrt(math.max(0, 1 - r[axis] ^ 2)) * h.Y
						elseif round then
							reach = math.sqrt((r[axis] * h.X) ^ 2 + (u[axis] * h.Y) ^ 2 + (b[axis] * h.Z) ^ 2)
						else
							reach = math.abs(r[axis]) * h.X + math.abs(u[axis]) * h.Y + math.abs(b[axis]) * h.Z
						end
						min[i] = math.min(min[i], cf.Position[axis] - reach)
						max[i] = math.max(max[i], cf.Position[axis] + reach)
					end
				end
			end
			if parts > 20 then
				table.insert(problems, `{id}: {parts} parts`)
			end
			if def.Group == "Licht" and lights == 0 then
				table.insert(problems, id .. ": lamp without light")
			end
			local half = { def.Size.X / 2, def.Size.Y, def.Size.Z / 2 }
			for i, axis in { "X", "Y", "Z" } do
				local low = if i == 2 then 0 else -half[i]
				if min[i] < low - 0.12 or max[i] > half[i] + 0.12 then
					table.insert(problems, string.format("%s: sticks out on %s (%.2f..%.2f, allowed %.2f..%.2f)", id, axis, min[i], max[i], low, half[i]))
				elseif max[i] - min[i] < (half[i] - low) * 0.75 and def.Size[axis] > 1 then
					table.insert(problems, string.format("%s: only fills %.2f of %.2f on %s", id, max[i] - min[i], half[i] - low, axis))
				end
			end
		end
		assert(n >= 60, "only " .. n)
		assert(#problems == 0, "\n" .. table.concat(problems, "\n"))
	end,

	["house models: door at the ground, inside of the lot"] = function(Sim)
		local sim = Sim.new()
		local Builder = sim:Require("Shared.Builders.HouseModelBuilder")
		local Houses = sim:Require("Shared.Config.Houses")
		assert(count(Houses) >= 6)
		for id in Houses do
			local model = Builder.Build(id)
			local door = model:FindFirstChild("Door")
			assert(door and model.PrimaryPart, id)
			assert(door.Position.Y - door.Size.Y / 2 < 1, id .. ": door too high")
			local cf, size = model:GetBoundingBox()
			assert(math.abs(cf.Position.X) + size.X / 2 <= 32 and math.abs(cf.Position.Z) + size.Z / 2 <= 32, `{id}: leaves the lot {cf.Position} {size}`)
			assert(#model:GetDescendants() < 260, id .. ": too many instances " .. #model:GetDescendants())
		end
	end,

	["placement rules: bounds, overlap, rugs, walls, grid"] = function(Sim)
		local sim = Sim.new()
		local R = sim:Require("Shared.PlacementRules")
		local V3 = require("@lune/roblox").Vector3
		local H = "house_starter" -- 40 x 14 x 32
		local function check(placed, id, x, y, z, r, ignore)
			return R.Check(H, placed, R.Normalize(H, id, x, y, z, r), ignore)
		end
		local p = R.Normalize(H, "furn_sofa", 1.2, 5, -2.3, 22)
		assert(p.X == 1 and p.Y == 0 and p.Z == -2.5 and p.R == 15)
		assert(R.Normalize(H, "furn_sofa", 0, 0, 0, -15).R == 345)
		assert(check({}, "furn_sofa", 0, 0, 0, 0))
		assert(not check({}, "furn_sofa", 18, 0, 0, 0), "outside")
		assert(check({}, "furn_sofa", 18, 0, 0, 90), "fits when rotated")
		assert(not check({}, "furn_sofa", 0, 0, 14, 0), "entrance must stay free")
		assert(check({}, "furn_rug_round", 0, 0, 12, 0), "rug may lie at the entrance")
		local room = { a = R.Normalize(H, "furn_sofa", 0, 0, 0, 0) } -- 8 x 3.5
		assert(not check(room, "furn_chair", 3, 0, 1, 0), "overlap")
		assert(check(room, "furn_chair", 5, 0, 0, 0), "touching is fine")
		assert(not check(room, "furn_chair", 4.5, 0, 0, 45), "rotated corner overlaps")
		assert(check(room, "furn_chair", 5, 0, 2.5, 45), "diagonal gap")
		assert(check(room, "furn_rug_round", 0, 0, 0, 0), "rug below furniture")
		assert(check(room, "furn_sofa", 1, 0, 0, 0, "a"), "moved piece ignores itself")
		room.b = R.Normalize(H, "furn_rug_round", 0, 0, 0, 0)
		assert(not check(room, "furn_rug_paw", 2, 0, 0, 0), "rugs do not stack")
		-- walls
		local clock = R.Normalize(H, "furn_wall_clock", 3, 6, 0, 180)
		assert(clock.Z == -15.75 and clock.Y == 6)
		assert(R.Check(H, {}, clock))
		assert(not check({}, "furn_wall_clock", 0, 3, 0, 0), "door")
		assert(check({}, "furn_wall_clock", 0, 10, 0, 0), "above the door")
		assert(not check({}, "furn_wall_clock", 0, 13, 0, 180), "through the ceiling")
		local wardrobe = { w = R.Normalize(H, "furn_wardrobe", 3, 0, -14.5, 180) }
		assert(not check(wardrobe, "furn_wall_clock", 3, 5, 0, 180), "behind the wardrobe")
		assert(check(wardrobe, "furn_wall_clock", 3, 9, 0, 180), "above the wardrobe")
		-- limit
		local full = {}
		for i = 1, 60 do
			full["p" .. i] = { Id = "furn_wall_clock", X = 0, Y = 900, Z = 0, R = 0 }
		end
		assert(not check(full, "furn_chair", 0, 0, 0, 0), "limit")
		assert(check(full, "furn_chair", 0, 0, 0, 0, "p1"), "moving works in a full house")
		-- pointing: straight down, into a wall, up into the air. Result is always inside of the room
		local down = R.FromRay(H, "furn_chair", V3.new(5, 10, 5), V3.new(0.0001, -1, 0), 30)
		assert(down.X == 5 and down.Z == 5 and down.R == 30)
		for r, dir in { [0] = V3.new(0.2, 0, 1), [90] = V3.new(1, 0, 0.2), [180] = V3.new(0.2, 0, -1), [270] = V3.new(-1, 0, 0.2) } do
			local hung = R.FromRay(H, "furn_wall_clock", V3.new(0, 8, 0), dir, 0)
			assert(hung.R == r, `wall {r} got {hung.R}`)
			assert(R.Check(H, {}, hung) or r == 0)
		end
		local rng = Random.new(7)
		for _, id in { "furn_sofa", "furn_wall_painting", "furn_rug_runner", "furn_chair" } do
			for _ = 1, 200 do
				local from = V3.new(rng:NextNumber(-30, 30), rng:NextNumber(-5, 20), rng:NextNumber(-30, 30))
				local q = R.FromRay(H, id, from, V3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)), rng:NextInteger(0, 23) * 15)
				local ok, why = R.Check(H, {}, q)
				assert(ok or why:find("Eingang") or why:find("Tür"), `{id}: {why} {q.X} {q.Y} {q.Z} {q.R}`)
			end
		end
		assert(R.Pick(room, V3.new(0, 10, 0), V3.new(0, -1, 0)) == "a")
		assert(R.Pick(room, V3.new(15, 10, 0), V3.new(0, -1, 0)) == nil)
	end,

	["enter, place, move, pick up, leave"] = function(Sim)
		local sim, _, Inventory, Data, anna = setup(Sim, { "Anna" })
		local data = Data.Get(anna)
		assert(sim.workspace.Houses:FindFirstChild("House_1"))
		assert(not sim.workspace.Interiors:FindFirstChild("Interior_1"), "interior must be lazy")
		Inventory.Add(anna, "furn_bowl_food", 2)
		assert(not sim:Call(anna, "Housing_Place", "furn_bowl_food", 0, 0, 0, 0), "placing from outside")
		-- through the real door
		local door = sim.workspace.Houses.House_1.Door
		sim:MoveTo(anna, door.Position)
		door.InteractPrompt.Triggered:Fire(anna)
		sim:Advance(0.5)
		assert(anna:GetAttribute("InHouseLot") == 1 and anna:GetAttribute("CanDecorate") == true)
		assert(anna.Character:GetPivot().Position.Y > 1000)
		local interior = sim.workspace.Interiors.Interior_1
		local ok, id = sim:Call(anna, "Housing_Place", "furn_bowl_food", 3.2, 5, -4, 47)
		assert(ok, id)
		local saved = data.Houses.house_starter.Placed[id]
		assert(saved.X == 3 and saved.Y == 0 and saved.Z == -4 and saved.R == 45)
		assert(data.Inventory.furn_bowl_food == 1)
		local model = interior.Furniture:FindFirstChild(id)
		assert(model.Root:GetAttribute("InteractType") == "Need" and model.Root:GetAttribute("InteractId") == "hungry" and model.Root:FindFirstChild("InteractPrompt"))
		assert(not sim:Call(anna, "Housing_Place", "furn_bowl_food", 3, 0, -4, 0), "overlap")
		assert(sim:Call(anna, "Housing_Move", id, -6, 0, 2, 90))
		assert(model:GetAttribute("PX") == -6 and saved ~= data.Houses.house_starter.Placed[id])
		assert(not sim:Call(anna, "Housing_Move", id, 40, 0, 2, 90), "out of bounds")
		assert(sim:Call(anna, "Housing_Pickup", id))
		assert(not sim:Call(anna, "Housing_Pickup", id), "picked up twice")
		assert(data.Inventory.furn_bowl_food == 2 and count(data.Houses.house_starter.Placed) == 0)
		assert(#interior.Furniture:GetChildren() == 0)
		-- nothing left / unknown / not furniture / nonsense
		sim:Advance(2)
		assert(not sim:Call(anna, "Housing_Place", "furn_sofa", 0, 0, 0, 0), "placed without owning")
		assert(not sim:Call(anna, "Housing_Place", "food_apple", 0, 0, 0, 0))
		assert(not sim:Call(anna, "Housing_Place", "furn_bowl_food", 0 / 0, 0, 0, 0))
		assert(not sim:Call(anna, "Housing_Place", "furn_bowl_food", 1e9, 0, 0, 0))
		assert(data.Inventory.furn_bowl_food == 2)
		sim:MoveTo(anna, interior.Shell.ExitDoor.Position)
		interior.Shell.ExitDoor.InteractPrompt.Triggered:Fire(anna)
		sim:Advance(0.5)
		assert(anna:GetAttribute("InHouseLot") == nil and anna.Character:GetPivot().Position.Y < 10)
		sim:AssertClean(UNFINISHED)
	end,

	["furniture survives rejoining on another lot"] = function(Sim)
		local sim, _, Inventory, Data, anna = setup(Sim, { "Anna" })
		Inventory.Add(anna, "furn_bed_basic", 3)
		goHome(sim, anna)
		assert(sim:Call(anna, "Housing_Place", "furn_bed_basic", 5, 0, -5, 30))
		assert(sim:Call(anna, "Housing_Place", "furn_bed_basic", -8, 0, -5, 0))
		sim:RemovePlayer(anna)
		sim:Advance(2)
		assert(#sim.workspace.Houses:GetChildren() == 0 and #sim.workspace.Interiors:GetChildren() == 0, "lot not cleaned")
		sim:AddPlayer("Ben", 55) -- takes lot 1
		anna = sim:AddPlayer("Anna", 101)
		sim:Advance(1)
		assert(anna:GetAttribute("HomeLot") == 2)
		assert(total(Data.Get(anna), "furn_bed_basic") == 3 and Data.Get(anna).Inventory.furn_bed_basic == 1)
		goHome(sim, anna)
		local folder = sim.workspace.Interiors.Interior_2.Furniture
		assert(#folder:GetChildren() == 2)
		local origin = sim:Require("Shared.Config.WorldLayout").InteriorOrigin(2).Position
		for _, model in folder:GetChildren() do
			assert((model.Root.Position - origin).Magnitude < 20, "wrong lot")
		end
		sim:AssertClean(UNFINISHED)
	end,

	["access rights: nobody, friends, everyone, helpers, kick"] = function(Sim)
		local sim, _, _, Data, anna, ben = setup(Sim, { "Anna", "Ben" })
		local function visit()
			sim:Advance(1.5)
			return sim:Call(ben, "Housing_Visit", 101)
		end
		assert(not visit(), "friends only by default")
		sim.Friends["101_102"] = true
		sim:Advance(61) -- friendship cache
		assert(visit())
		assert(ben:GetAttribute("InHouseLot") == 1 and ben:GetAttribute("CanDecorate") == false)
		assert(sim:Call(anna, "Housing_SetAccess", "Nobody"))
		assert(ben:GetAttribute("InHouseLot") == nil and ben.Character:GetPivot().Position.Y < 10, "not moved out")
		assert(not visit(), "nobody")
		assert(sim:Call(anna, "Housing_SetAccess", "Everyone"))
		assert(not sim:Call(anna, "Housing_SetAccess", "Hackers"))
		assert(visit())
		assert(sim:Call(anna, "Housing_Kick", 102))
		assert(ben:GetAttribute("InHouseLot") == nil)
		assert(not visit(), "kicked players stay out")
		assert(not sim:Call(ben, "Housing_Kick", 101), "guests cannot kick")
		sim:Advance(301)
		assert(visit())
		assert(Data.Get(anna).HouseAccess == "Everyone")
		sim:AssertClean(UNFINISHED)
	end,

	["teleports leave the vehicle first, events for quests"] = function(Sim)
		local sim, _, Inventory, _, anna, ben = setup(Sim, { "Anna", "Ben" })
		local Bus, Vehicles = sim:Require("Bus"), sim:Require("Services.VehicleService")
		local exits, visits, placed = 0, {}, {}
		local original = Vehicles.Exit
		Vehicles.Exit = function(player)
			exits += 1
			return original(player)
		end
		Bus.On("HouseVisited", function(player, info)
			table.insert(visits, player.Name .. info.OwnerId)
		end)
		Bus.On("FurniturePlaced", function(player, info)
			table.insert(placed, player.Name .. info.Id)
		end)
		sim:Call(anna, "Housing_SetAccess", "Everyone")
		Inventory.Add(anna, "furn_chair", 1)
		local function expectExit(label, fn)
			local before = exits
			fn()
			assert(exits > before, label .. " does not leave the vehicle")
		end
		expectExit("enter", function()
			goHome(sim, anna)
		end)
		assert(#visits == 0, "own house is not a visit")
		expectExit("visit", function()
			goHome(sim, ben, anna)
		end)
		assert(#visits == 1 and visits[1] == "Ben101")
		assert(sim:Call(anna, "Housing_Place", "furn_chair", 0, 0, 0, 0))
		assert(#placed == 1 and placed[1] == "Annafurn_chair")
		expectExit("kick", function()
			assert(sim:Call(anna, "Housing_Kick", 102))
		end)
		expectExit("leave", function()
			assert(sim:Call(anna, "Housing_Leave"))
		end)
		sim:AssertClean(UNFINISHED)
	end,

	["friend check failing refuses politely"] = function(Sim)
		local sim, _, _, _, _, ben = setup(Sim, { "Anna", "Ben" })
		sim.Methods.IsFriendsWithAsync = function()
			error("HTTP 500")
		end
		local ok, message = sim:Call(ben, "Housing_Visit", 101)
		assert(not ok and message:find("Freundesliste"), message)
		sim:AssertClean(UNFINISHED)
	end,

	["guests cannot touch furniture, helpers use the owner's stock"] = function(Sim)
		local sim, _, Inventory, Data, anna, ben = setup(Sim, { "Anna", "Ben" })
		sim:Call(anna, "Housing_SetAccess", "Everyone")
		Inventory.Add(anna, "furn_sofa", 1)
		Inventory.Add(anna, "furn_chair", 1)
		Inventory.Add(ben, "furn_chair", 5)
		goHome(sim, anna)
		local _, sofa = sim:Call(anna, "Housing_Place", "furn_sofa", 0, 0, 0, 0)
		goHome(sim, ben, anna)
		assert(not sim:Call(ben, "Housing_Pickup", sofa))
		assert(not sim:Call(ben, "Housing_Move", sofa, 5, 0, 5, 0))
		assert(not sim:Call(ben, "Housing_Place", "furn_chair", 8, 0, 0, 0))
		assert(not sim:Call(ben, "Housing_Stock"))
		assert(not sim:Call(anna, "Housing_SetEditor", 101, true), "self")
		assert(not sim:Call(anna, "Housing_SetEditor", 999, true), "unknown player")
		assert(sim:Call(anna, "Housing_SetEditor", 102, true))
		assert(ben:GetAttribute("CanDecorate") == true)
		local ok, stock = sim:Call(ben, "Housing_Stock")
		assert(ok and stock.furn_chair == 1 and stock.food_apple == nil)
		assert(sim:Call(ben, "Housing_Place", "furn_chair", 8, 0, 0, 0))
		assert(not sim:Call(ben, "Housing_Place", "furn_chair", -8, 0, 0, 0), "owner has none left")
		assert(Inventory.Count(ben, "furn_chair") == 5, "helper paid")
		assert(sim:Call(ben, "Housing_Pickup", sofa))
		assert(Inventory.Count(ben, "furn_sofa") == 0 and Inventory.Count(anna, "furn_sofa") == 1)
		sim:Advance(2)
		assert(not sim:Call(ben, "Housing_PickupAll", "house_family"), "not owned")
		assert(sim:Call(anna, "Housing_SetEditor", 102, false))
		assert(not sim:Call(ben, "Housing_Place", "furn_sofa", 0, 0, 0, 0), "right revoked")
		assert(total(Data.Get(anna), "furn_chair") == 1 and total(Data.Get(anna), "furn_sofa") == 1)
		sim:AssertClean(UNFINISHED)
	end,

	["owner leaving moves guests out and keeps everything"] = function(Sim)
		local sim, _, Inventory, Data, anna, ben = setup(Sim, { "Anna", "Ben" })
		sim:Call(anna, "Housing_SetAccess", "Everyone")
		sim:Call(anna, "Housing_SetEditor", 102, true)
		Inventory.Add(anna, "furn_chair", 2)
		goHome(sim, ben, anna)
		assert(sim:Call(ben, "Housing_Place", "furn_chair", 0, 0, 0, 0))
		sim:RemovePlayer(anna)
		assert(ben:GetAttribute("InHouseLot") == nil and ben.Character:GetPivot().Position.Y < 10)
		assert(not sim:Call(ben, "Housing_Place", "furn_chair", 5, 0, 0, 0))
		sim:Advance(2)
		anna = sim:AddPlayer("Anna", 101)
		assert(total(Data.Get(anna), "furn_chair") == 2 and Inventory.Count(anna, "furn_chair") == 1)
		sim:AssertClean(UNFINISHED)
	end,

	["owner leaving while a guest is teleporting"] = function(Sim)
		local sim, Housing, _, _, anna, ben = setup(Sim, { "Anna", "Ben" })
		sim:Call(anna, "Housing_SetAccess", "Everyone")
		sim.Methods.RequestStreamAroundAsync = function()
			sim.task.wait(2)
		end
		local result
		sim.task.spawn(function()
			result = { Housing.Visit(ben, 101) }
		end)
		sim:Advance(1)
		sim:RemovePlayer(anna)
		sim:Advance(3)
		assert(result and result[1] == false, "entered a house without owner")
		assert(ben:GetAttribute("InHouseLot") == nil and ben.Character:GetPivot().Position.Y < 100)
		assert(#sim.workspace.Interiors:GetChildren() == 0)
		sim:AssertClean(UNFINISHED)
	end,

	["dying while teleporting or inside"] = function(Sim)
		local sim, Housing, _, _, anna = setup(Sim, { "Anna" })
		sim.Methods.RequestStreamAroundAsync = function()
			sim.task.wait(2)
		end
		local result
		sim.task.spawn(function()
			result = { Housing.Visit(anna, 101) }
		end)
		sim:Advance(1)
		sim:SpawnCharacter(anna)
		sim:Advance(3)
		assert(result[1] == false and anna:GetAttribute("InHouseLot") == nil)
		sim.Methods.RequestStreamAroundAsync = function() end
		goHome(sim, anna)
		assert(anna:GetAttribute("InHouseLot") == 1)
		sim:SpawnCharacter(anna)
		sim:Advance(0.2)
		assert(anna:GetAttribute("InHouseLot") == nil, "still inside after respawn")
		-- moved away by something else
		goHome(sim, anna)
		sim:MoveTo(anna, sim:Require("Shared.Config.WorldLayout").Spawn.Position)
		sim:Advance(4)
		assert(anna:GetAttribute("InHouseLot") == nil, "watchdog")
		sim:AssertClean(UNFINISHED)
	end,

	["buying, switching houses and packing never lose furniture"] = function(Sim)
		local sim, Housing, Inventory, Data, anna = setup(Sim, { "Anna" })
		local data = Data.Get(anna)
		sim:Require("Services.EconomyService").Add(anna, "Cash", 2600, "test")
		assert(not sim:Call(anna, "Housing_SetActive", "house_family"), "not owned")
		local cash = data.Cash
		assert(sim:Call(anna, "Shop_Buy", "house_family", 1))
		assert(data.Houses.house_family and data.Cash == cash - 2500)
		assert(not sim:Call(anna, "Shop_Buy", "house_family", 1), "bought twice")
		assert(not Housing.GrantHouse(anna, "house_family") and not Housing.GrantHouse(anna, "nope"))
		Inventory.Add(anna, "furn_chair", 3)
		goHome(sim, anna)
		assert(sim:Call(anna, "Housing_Place", "furn_chair", 0, 0, 0, 0))
		assert(sim:Call(anna, "Housing_Place", "furn_chair", 5, 0, 0, 0))
		sim:Advance(3)
		assert(sim:Call(anna, "Housing_SetActive", "house_family"))
		assert(anna:GetAttribute("InHouseLot") == nil and anna.Character:GetPivot().Position.Y < 10)
		assert(#sim.workspace.Houses:GetChildren() == 1 and #sim.workspace.Interiors:GetChildren() == 0)
		assert(not sim:Call(anna, "Housing_Place", "furn_chair", 0, 0, 0, 0))
		goHome(sim, anna)
		assert(sim.workspace.Interiors.Interior_1:GetAttribute("HouseId") == "house_family")
		assert(#sim.workspace.Interiors.Interior_1.Furniture:GetChildren() == 0)
		assert(total(data, "furn_chair") == 3)
		local ok, packed = sim:Call(anna, "Housing_PickupAll", "house_starter")
		assert(ok and packed == 2 and data.Inventory.furn_chair == 3)
		sim:Advance(3)
		assert(not sim:Call(anna, "Housing_PickupAll", "house_starter"), "packed twice")
		assert(total(data, "furn_chair") == 3)
		-- a full stack must not swallow furniture
		assert(sim:Call(anna, "Housing_Place", "furn_chair", 0, 0, 0, 0))
		data.Inventory.furn_chair = 9999
		local id = next(data.Houses.house_family.Placed)
		sim:Advance(3)
		assert(not sim:Call(anna, "Housing_Pickup", id) and not sim:Call(anna, "Housing_PickupAll", "house_family"))
		assert(data.Houses.house_family.Placed[id])
		sim:AssertClean(UNFINISHED)
	end,

	["themes: price, ownership, applied live"] = function(Sim)
		local sim, _, _, Data, anna = setup(Sim, { "Anna" })
		local data = Data.Get(anna)
		goHome(sim, anna)
		assert(not sim:Call(anna, "Housing_SetTheme", "wall_mint"), "not bought")
		local cash = data.Cash
		assert(sim:Call(anna, "Housing_BuyTheme", "wall_mint"))
		assert(not sim:Call(anna, "Housing_BuyTheme", "wall_mint"), "bought twice")
		assert(data.Cash == cash - 100)
		assert(not sim:Call(anna, "Housing_BuyTheme", "wall_night"), "too expensive")
		assert(not sim:Call(anna, "Housing_BuyTheme", "nope"))
		sim:Advance(1)
		assert(sim:Call(anna, "Housing_SetTheme", "wall_mint"))
		local wall = sim.workspace.Interiors.Interior_1.Shell.Wall
		assert(wall.Color == sim:Require("Shared.Config.HouseThemes").Themes.wall_mint.Color)
		assert(data.Houses.house_starter.Wall == "wall_mint")
		assert(sim:Call(anna, "Housing_SetTheme", "wall_cream"), "free default")
		sim:AssertClean(UNFINISHED)
	end,

	["17th player waits for a lot"] = function(Sim)
		local names = {}
		for i = 1, 17 do
			names[i] = "P" .. i
		end
		local sim = setup(Sim, names)
		local players = sim._services.Players:GetPlayers()
		local last = players[17]
		assert(last:GetAttribute("HomeLot") == nil)
		assert(not sim:Call(last, "Housing_Visit", last.UserId))
		sim:RemovePlayer(players[5])
		assert(last:GetAttribute("HomeLot") == 5)
	end,

	["client: decorate mode places, moves and packs"] = function(Sim)
		local sim, _, Inventory, Data, anna = setup(Sim, { "Anna" })
		local data = Data.Get(anna)
		Inventory.Add(anna, "furn_chair", 2)
		Inventory.Add(anna, "furn_wall_clock", 1)
		local client = sim:StartClient(anna)
		local Decorate = client.Require("Controllers.DecorateController")
		local Menus = client.Require("MenuController")
		Decorate.Enter()
		sim:Advance(0.2)
		assert(not Decorate.IsActive(), "outside of the house")
		goHome(sim, anna)
		sim:Advance(1)
		Menus.Close()
		local bar = anna.PlayerGui:FindFirstChild("HouseBar")
		assert(bar and bar.Root.Bar.Position.Y.Offset == -110)
		sim:Click(anna, "Einrichten", bar)
		assert(Decorate.IsActive() and bar.Enabled == false)
		local gui = anna.PlayerGui.Decorate
		-- camera of the test looks horizontally from a point inside of the room
		local origin = sim:Require("Shared.Config.WorldLayout").InteriorOrigin(1)
		local roblox = require("@lune/roblox")
		local function look(x, y, z)
			sim.workspace.CurrentCamera.CFrame = origin * roblox.CFrame.new(x, y, z)
			sim:Advance(0.2)
		end
		look(6, 5, 0)
		sim:Click(anna, "Wand (", gui)
		sim:Click(anna, "Wanduhr", gui)
		local ghost = sim.workspace:FindFirstChild("DecorateGhost")
		assert(ghost and gui.Root.Action.Visible and not gui.Root.Browse.Visible)
		look(8, 5, 0)
		assert(math.abs(ghost.Root.Position.X - origin.Position.X - 8) < 0.3, "ghost does not follow")
		sim:Click(anna, "Hinstellen", gui)
		local id, piece = next(data.Houses.house_starter.Placed)
		assert(id and piece.R == 180 and piece.X == 8, "clock not placed")
		assert(not sim.workspace:FindFirstChild("DecorateGhost") and gui.Root.Browse.Visible)
		-- select the clock by pointing at it, cancel, then pack it
		local UIS = sim._services.UserInputService
		local function click()
			sim.Event(UIS, "InputBegan"):Fire({ UserInputType = roblox.Enum.UserInputType.MouseButton1, KeyCode = roblox.Enum.KeyCode.Z }, false)
			sim:Advance(0.3)
		end
		look(8, 4.5, 0)
		click()
		assert(sim.workspace:FindFirstChild("DecorateGhost"), "piece not selected")
		look(3, 4.5, 0)
		click() -- pinned: only moves the ghost
		assert(piece.X == 8)
		sim:Click(anna, "Hinstellen", gui)
		assert(data.Houses.house_starter.Placed[id].X == 3, "not moved")
		click()
		sim:Click(anna, "Einpacken", gui)
		assert(count(data.Houses.house_starter.Placed) == 0 and data.Inventory.furn_wall_clock == 1)
		-- floor piece: rotate, place, next chair stays in the hand, invalid position is refused
		sim:Click(anna, "Küche (", gui)
		sim:Click(anna, "Stuhl", gui)
		sim:Click(anna, "⟲", gui)
		click()
		local _, chair = next(data.Houses.house_starter.Placed)
		assert(chair and chair.Id == "furn_chair" and chair.R == 15)
		assert(sim.workspace:FindFirstChild("DecorateGhost"), "second chair")
		click()
		assert(count(data.Houses.house_starter.Placed) == 1, "placed on top of the first one")
		sim:Click(anna, "Abbrechen", gui)
		-- leaving the house ends the mode
		assert(sim:Call(anna, "Housing_Leave"))
		sim:Advance(0.5)
		assert(not Decorate.IsActive() and not anna.PlayerGui:FindFirstChild("Decorate") and not anna.PlayerGui:FindFirstChild("HouseBar"))
		assert(anna:GetAttribute("Decorating") == nil)
		sim:AssertClean(UNFINISHED)
	end,

	["client: touch taps pin the piece, helper sees the owner's stock"] = function(Sim)
		local sim, _, Inventory, Data, anna, ben = setup(Sim, { "Anna", "Ben" })
		sim:Call(anna, "Housing_SetAccess", "Everyone")
		sim:Call(anna, "Housing_SetEditor", 102, true)
		Inventory.Add(anna, "furn_chair", 1)
		rawget(sim._services.UserInputService, "_raw").overrides.TouchEnabled = true
		local client = sim:StartClient(ben)
		goHome(sim, ben, anna)
		client.Require("MenuController").Close()
		sim.workspace.CurrentCamera.CFrame = sim:Require("Shared.Config.WorldLayout").InteriorOrigin(1) * require("@lune/roblox").CFrame.new(4, 5, 0)
		sim:Click(ben, "Einrichten", ben.PlayerGui.HouseBar)
		local gui = ben.PlayerGui.Decorate
		sim:Click(ben, "Stuhl", gui)
		sim.Event(sim._services.UserInputService, "TouchTapInWorld"):Fire(require("@lune/roblox").Vector2.new(100, 100), false)
		sim:Advance(0.2)
		assert(count(Data.Get(anna).Houses.house_starter.Placed) == 0, "tap must not place yet")
		sim:Click(ben, "Hinstellen", gui)
		assert(count(Data.Get(anna).Houses.house_starter.Placed) == 1 and Inventory.Count(anna, "furn_chair") == 0)
		assert(not sim.workspace:FindFirstChild("DecorateGhost"))
		-- the owner takes the right away
		sim:Call(anna, "Housing_SetEditor", 102, false)
		sim:Advance(0.2)
		assert(not client.Require("Controllers.DecorateController").IsActive())
		sim:AssertClean(UNFINISHED)
	end,

	["mailbox: own one opens the house selection, others the visits"] = function(Sim)
		local sim, _, _, _, anna, ben = setup(Sim, { "Anna", "Ben" })
		local Menus = sim:StartClient(anna).Require("MenuController")
		anna:SetAttribute("TitleScreen", nil)
		local function use(player)
			local box = sim.workspace.Houses["House_" .. player:GetAttribute("HomeLot")].Mailbox.Box
			sim:MoveTo(anna, box.Position)
			box.InteractPrompt.Triggered:Fire(anna)
			sim:Advance(0.6)
			assert(Menus.Current() == "Housing")
			return anna.PlayerGui.Menu_Housing
		end
		assert(use(anna):FindFirstChild("House_house_castle", true), "no house selection")
		Menus.Close()
		sim:Advance(0.5)
		assert(use(ben):FindFirstChild("Visit_102", true), "no visits")
		Menus.Close()
		sim:AssertClean(UNFINISHED)
	end,

	["black loading screen: covers the teleport and always disappears"] = function(Sim)
		local sim, Housing, _, _, anna, ben = setup(Sim, { "Anna", "Ben" })
		sim:StartClient(anna)
		sim.Methods.RequestStreamAroundAsync = function()
			sim.task.wait(1)
		end
		local function go(fn, ...)
			sim.task.spawn(fn, anna, ...)
		end
		local function screen()
			return anna.PlayerGui:FindFirstChild("HouseLoading")
		end
		go(Housing.Visit, anna.UserId)
		sim:Advance(0.8)
		assert(anna:GetAttribute("InHouseLot") == nil and screen(), "not covered before the teleport")
		local shade = screen():FindFirstChild("Shade", true)
		assert(shade.BackgroundColor3.R == 0 and screen():FindFirstChild("PetRun", true) and screen():FindFirstChild("Title", true).Text == "Willkommen zu Hause!")
		sim:Advance(3)
		assert(anna:GetAttribute("InHouseLot") and not screen(), "loading screen stays")
		go(Housing.Leave)
		sim:Advance(0.8)
		assert(screen())
		sim:Advance(3)
		assert(not anna:GetAttribute("InHouseLot") and not screen())
		-- refused: no flicker
		sim:Call(ben, "Housing_SetAccess", "Nobody")
		go(Housing.Visit, ben.UserId)
		sim:Advance(0.5)
		assert(not screen() and not anna:GetAttribute("HouseTravel"))
		-- dying in between
		go(Housing.Visit, anna.UserId)
		sim:Advance(0.8)
		sim:SpawnCharacter(anna)
		sim:Advance(4)
		assert(not screen(), "stuck behind the loading screen")
		sim:AssertClean(UNFINISHED)
	end,

	["client: menus"] = function(Sim)
		local sim, _, Inventory, Data, anna, ben = setup(Sim, { "Anna", "Ben" })
		local data = Data.Get(anna)
		sim:Require("Services.EconomyService").Add(anna, "Cash", 5000, "test")
		sim:Call(ben, "Housing_SetAccess", "Everyone")
		local client = sim:StartClient(anna)
		local Menus = client.Require("MenuController")
		-- furniture shop
		Menus.Open("FurnitureShop")
		sim:Advance(0.2)
		local gui = anna.PlayerGui.Menu_FurnitureShop
		sim:Click(anna, "Bad", gui)
		sim:Click(anna, "Waschbecken", gui)
		sim:Click(anna, "+", gui)
		sim:Click(anna, "Kaufen", gui)
		sim:Advance(0.5)
		assert(data.Inventory.furn_sink == 2, "not bought")
		-- houses
		Menus.Open("Housing")
		sim:Advance(0.2)
		gui = anna.PlayerGui.Menu_Housing
		sim:Click(anna, "Familienhaus", gui)
		sim:Click(anna, "Kaufen für", gui)
		sim:Click(anna, "Ja, kaufen!")
		sim:Advance(0.5)
		assert(data.Houses.house_family)
		sim:Click(anna, "Ja, einziehen!")
		sim:Advance(0.5)
		assert(data.ActiveHouse == "house_family")
		sim:Advance(2)
		sim:Click(anna, "Gemütliche Hütte", gui)
		sim:Click(anna, "Hier einziehen", gui)
		sim:Advance(2)
		assert(data.ActiveHouse == "house_starter")
		sim:Click(anna, "Familienhaus", gui)
		sim:Click(anna, "Hier einziehen", gui)
		sim:Advance(0.5)
		assert(data.ActiveHouse == "house_family")
		-- design
		sim:Click(anna, "Wände", gui)
		sim:Click(anna, "Minze", gui)
		sim:Click(anna, "Kaufen", anna.PlayerGui.Confirm)
		sim:Advance(0.5)
		assert(data.Houses.house_family.Wall == "wall_mint")
		-- access
		sim:Click(anna, "Besuch & Helfer", gui)
		sim:Click(anna, "Niemand", gui)
		sim:Advance(0.3)
		assert(data.HouseAccess == "Nobody")
		sim:Click(anna, "Als Helfer", gui)
		sim:Advance(0.3)
		assert(data.HouseEditors["102"])
		sim:Click(anna, "Entfernen", gui)
		sim:Advance(0.3)
		assert(not data.HouseEditors["102"])
		-- visit
		sim:Click(anna, "Besuchen", gui)
		sim:Advance(0.5)
		sim:Click(anna, "Besuchen", gui:FindFirstChild("Visit_102", true))
		sim:Advance(1)
		assert(anna:GetAttribute("InHouseLot") == ben:GetAttribute("HomeLot"))
		assert(Menus.Current() ~= "Housing")
		-- pack everything
		assert(sim:Call(anna, "Housing_Leave"))
		goHome(sim, anna)
		assert(sim:Call(anna, "Housing_Place", "furn_sink", 0, 0, 0, 0))
		Menus.Open("Housing")
		sim:Advance(0.2)
		sim:Click(anna, "Alles einpacken", anna.PlayerGui.Menu_Housing)
		sim:Click(anna, "Einpacken", anna.PlayerGui.Confirm)
		sim:Advance(0.5)
		assert(Inventory.Count(anna, "furn_sink") == 2)
		Menus.Close()
		sim:AssertClean(UNFINISHED)
	end,
}
