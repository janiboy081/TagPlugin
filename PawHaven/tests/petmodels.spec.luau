local KINDS = { "Normal", "Neon", "Mega" }

local function baseParts(model)
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- Rendered pets without carried eggs (new players start with an egg in the incubator).
local function petCount(sim)
	local n = 0
	for _, model in sim.workspace.LocalPets:GetChildren() do
		n += if model.Name:sub(1, 4) == "egg_" then 0 else 1
	end
	return n
end

local function finite(cf)
	for _, n in { cf:GetComponents() } do
		if n ~= n or math.abs(n) > 1e6 then
			return false
		end
	end
	return true
end

-- Server with one player, a client and `petId` equipped. Returns everything a render test needs.
local function setup(Sim, petIds, kind, xp)
	local sim = Sim.new()
	sim:StartServer()
	local player = sim:AddPlayer("Anna")
	local PetService = sim:Require("Services.PetService")
	local uids = {}
	for _, id in petIds do
		local pet = assert(PetService.Create(player, id, { Kind = kind, Xp = xp, Origin = "test" }))
		assert(PetService.Equip(player, pet.Uid))
		table.insert(uids, pet.Uid)
	end
	local client = sim:StartClient(player)
	-- the camera of the simulator stands still at the origin
	sim.workspace.CurrentCamera.CFrame = player.Character.HumanoidRootPart.CFrame
	sim:Advance(1)
	return sim, player, client, client.Require("Controllers.PetRenderController"), PetService, uids
end

return {
	["every pet, kind and age builds a sane model"] = function(Sim)
		local sim = Sim.new()
		local Pets, Looks = sim:Require("Shared.Config.Pets"), sim:Require("Shared.Config.PetLooks")
		local Builder, PetMath = sim:Require("Shared.Builders.PetModelBuilder"), sim:Require("Shared.PetMath")
		for id in Looks do
			assert(Pets[id], "look without pet: " .. id)
		end
		for id in Pets do
			assert(Looks[id], "no look for " .. id)
			for _, kind in KINDS do
				local lastHeight = 0
				for age = 1, #PetMath.Ages do
					local where = `{id}/{kind}/{age}`
					local model = Builder.Build(id, kind, age)
					local parts = baseParts(model)
					assert(#parts >= 12 and #parts <= 44, `{where}: {#parts} parts`)
					local body = assert(model.PrimaryPart, where)
					local x, y, z = body.CFrame:ToOrientation()
					assert(math.abs(x) + math.abs(y) + math.abs(z) < 1e-3, where .. ": body is rotated")
					local height = model:GetAttribute("Height")
					assert(height > lastHeight and height > 0.8 and height < 8, `{where}: height {height}`)
					lastHeight = height
					local glow, mega = 0, 0
					for _, part in parts do
						assert(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch and part.Massless, where)
						assert(finite(part.CFrame) and part.Position.Y > 0 and part.Position.Y < height + 0.1, where)
						if part:GetAttribute("Glow") then
							glow += 1
							assert((tostring(part.Material):find("Neon") ~= nil) == (kind ~= "Normal"), where .. ": wrong glow material")
						end
						mega += if part:HasTag("MegaGlow") then 1 else 0
					end
					assert(glow > 0 and mega == (if kind == "Mega" then glow else 0), where .. ": glow parts")
				end
			end
		end
		assert(not pcall(Builder.Build, "nonsense"), "unknown pet accepted")
	end,

	["species are visually distinct"] = function(Sim)
		local sim = Sim.new()
		local Builder = sim:Require("Shared.Builders.PetModelBuilder")
		local seen = {}
		for id in sim:Require("Shared.Config.Pets") do
			local keys = {}
			for _, part in baseParts(Builder.Build(id)) do
				local s = part.Size
				table.insert(keys, string.format("%.1f,%.1f,%.1f", s.X, s.Y, s.Z))
			end
			local key = table.concat(keys, ";")
			assert(not seen[key], `{id} looks like {seen[key]}`)
			seen[key] = id
		end
	end,

	["pixel pets and the pixel egg are made of blocks only"] = function(Sim)
		local sim = Sim.new()
		local Pets = sim:Require("Shared.Config.Pets")
		local models = { sim:Require("Shared.Builders.EggModelBuilder").Build("egg_pixel") }
		for id, pet in Pets do
			if pet.Origin == "pixel" then
				table.insert(models, sim:Require("Shared.Builders.PetModelBuilder").Build(id))
			end
		end
		assert(#models == 9)
		for _, model in models do
			for _, part in baseParts(model) do
				assert(not part:FindFirstChildOfClass("SpecialMesh") and part.Shape.Name == "Block", model.Name .. "/" .. part.Name)
			end
		end
	end,

	["eggs have separable halves"] = function(Sim)
		local sim = Sim.new()
		local Builder = sim:Require("Shared.Builders.EggModelBuilder")
		for id in sim:Require("Shared.Config.Eggs") do
			local egg = Builder.Build(id)
			assert(egg.PrimaryPart and #baseParts(egg) <= 60, id)
			for _, part in baseParts(egg) do
				local cf, s = part.CFrame, part.Size / 2
				local down = if part:FindFirstChildOfClass("SpecialMesh")
					then math.sqrt((cf.RightVector.Y * s.X) ^ 2 + (cf.UpVector.Y * s.Y) ^ 2 + (cf.LookVector.Y * s.Z) ^ 2)
					else math.abs(cf.RightVector.Y * s.X) + math.abs(cf.UpVector.Y * s.Y) + math.abs(cf.LookVector.Y * s.Z)
				assert(cf.Position.Y - down > -0.06, `{id}: {part.Name} sticks in the ground ({cf.Position.Y - down})`)
			end
			for _, name in { "Top", "Bottom" } do
				local half = assert(egg:FindFirstChild(name), id)
				assert(half.PrimaryPart and #baseParts(half) >= 3, `{id}: {name} is not decorated`)
			end
		end
	end,

	["the rig rebuilds the rest pose exactly"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local client = sim:StartClient(sim:AddPlayer("Anna"))
		local Rig, Builder = client.Require("PetRender.Rig"), client.Require("Shared.Builders.PetModelBuilder")
		local CFrame = client.Env.CFrame
		for id in client.Require("Shared.Config.Pets") do
			local model = Builder.Build(id, "Normal", 2)
			local before = {}
			for _, part in baseParts(model) do
				before[part] = part.Position
			end
			local rig = Rig.Read(model)
			local parts, cframes = {}, {}
			local root = CFrame.new(model.PrimaryPart.Position.X, 0, model.PrimaryPart.Position.Z)
			local n = Rig.Solve(rig, root, {}, 1, parts, cframes, 0)
			assert(n == #rig.Parts)
			for i, part in parts do
				assert((cframes[i].Position - before[part]).Magnitude < 1e-3, `{id}: {part.Name} moved`)
			end
		end
	end,

	["every species animates every action without invalid numbers"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local client = sim:StartClient(sim:AddPlayer("Anna"))
		local Animator, Looks = client.Require("PetRender.Animator"), client.Require("Shared.Config.PetLooks")
		local actions = { "", "Eat", "Drink", "Sleep", "Shower", "Play", "Sit", "Stroke" }
		for _, trick in client.Require("Shared.Config.Tricks").List do
			table.insert(actions, "Trick_" .. trick.Id)
		end
		for id, look in Looks do
			for _, action in actions do
				local rest = Animator.Pose({ Gait = look.Gait, Lazy = false, FlatFluke = false, Hover = 0, HoverMove = 0, Height = 3, Seed = 0.3,
					Time = 1.234, Phase = 0, Move = 0, Action = "", ActionWeight = 0, ActionTime = 0 }, {})
				local changed = false
				for i = 0, 40 do
					local pose = {}
					local root = Animator.Pose({ Gait = look.Gait, Lazy = i % 2 == 0, FlatFluke = look.FlatFluke == true, Hover = look.Hover or 0,
						HoverMove = look.HoverMove or 0, Height = 3, Seed = 0.3, Time = i * 0.13, Phase = i * 0.7, Move = i / 40, Action = action,
						ActionWeight = if action == "" then 0 else 1, ActionTime = i * 0.13, ActionLeft = 5.2 - i * 0.13, Run = i % 5 / 4,
						Turn = i % 3 - 1, Rest = i }, pose)
					assert(finite(root) and root.Position.Magnitude < 8, `{id} {action}`)
					for name, cf in pose do
						assert(finite(cf), `{id} {action} {name}`)
					end
					changed = changed or root ~= rest or pose.Body ~= nil
				end
				assert(changed)
			end
		end
	end,

	["rolling pets do not dip into the ground"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local client = sim:StartClient(sim:AddPlayer("Anna"))
		local Animator, Rig = client.Require("PetRender.Animator"), client.Require("PetRender.Rig")
		local Builder, Looks = client.Require("Shared.Builders.PetModelBuilder"), client.Require("Shared.Config.PetLooks")
		for id, look in Looks do
			local rig = Rig.Read(Builder.Build(id))
			for i = 0, 15 do
				local pose, parts, cframes = {}, {}, {}
				local root = Animator.Pose({ Gait = look.Gait, Lazy = false, FlatFluke = false, Hover = look.Hover or 0, HoverMove = look.HoverMove or 0,
					Height = rig.Height, Seed = 0, Time = 1, Phase = 0, Move = 0, Action = "Trick_roll", ActionWeight = 1, ActionTime = i / 10 }, pose)
				Rig.Solve(rig, root, pose, 1, parts, cframes, 0)
				for k, cf in cframes do
					assert(cf.Position.Y > -0.35 * rig.Height * 0.5, `{id}: {parts[k].Name} at {cf.Position.Y}`)
				end
			end
		end
	end,

	["equipped pets appear, follow and disappear"] = function(Sim)
		local sim, player, client, Controller, PetService, uids = setup(Sim, { "puppy", "owl" }, "Normal", 0)
		assert(petCount(sim) == 2, "models: " .. petCount(sim))
		local model = assert(Controller.GetModel(uids[1]))
		local root = player.Character.HumanoidRootPart
		local function distance()
			return ((model.PrimaryPart.Position - root.Position) * client.Env.Vector3.new(1, 0, 1)).Magnitude
		end
		assert(distance() < 6 and distance() > 1.5, "start distance " .. distance())
		local before = model.PrimaryPart.Position
		sim:MoveTo(player, root.Position + client.Env.Vector3.new(30, 0, 0))
		sim:Advance(0.1)
		assert((model.PrimaryPart.Position - before).Magnitude < 25, "teleported instead of running")
		sim:Advance(4)
		assert(distance() < 7, "did not catch up: " .. distance())
		sim:MoveTo(player, root.Position + client.Env.Vector3.new(500, 0, 0))
		sim.workspace.CurrentCamera.CFrame = root.CFrame
		sim:Advance(0.1)
		assert(distance() < 7, "did not teleport: " .. distance())
		assert(PetService.Unequip(player, uids[1]))
		sim:Advance(0.2)
		assert(petCount(sim) == 1 and Controller.GetModel(uids[1]) == nil, "model leaked")
		sim:AssertClean()
	end,

	["the feet stand on the ground found by the raycast"] = function(Sim)
		local sim, player, client, Controller, _, uids = setup(Sim, { "puppy" }, "Normal", 0)
		local Vector3 = client.Env.Vector3
		sim.Raycast = function(origin)
			return { Position = Vector3.new(origin.X, 1, origin.Z), Material = client.Env.Enum.Material.Grass }
		end
		sim:Advance(3)
		local lowest = math.huge
		for _, part in baseParts(Controller.GetModel(uids[1])) do
			if part.Name == "Paw" then
				lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2)
			end
		end
		assert(math.abs(lowest - 1) < 0.15, "paws at " .. lowest)
	end,

	["actions animate and end on time"] = function(Sim)
		local sim, player, _, Controller, PetService, uids = setup(Sim, { "kitten" }, "Normal", 0)
		local model = Controller.GetModel(uids[1])
		PetService.SetAction(player, uids[1], "Sleep", 2)
		sim:Advance(1)
		assert(model:FindFirstChild("Emote"), "no Zzz")
		sim:Advance(2)
		assert(not model:FindFirstChild("Emote"), "emote stays")
		PetService.SetAction(player, uids[1], "Shower")
		sim:Advance(1)
		assert(model:FindFirstChild("Bubble"), "no bubbles")
		PetService.SetAction(player, uids[1], nil)
		sim:Advance(1)
		assert(not model:FindFirstChild("Bubble"), "bubbles stay")
		sim:AssertClean()
	end,

	["every species reaches its bowl"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local client = sim:StartClient(sim:AddPlayer("Anna"))
		local Props, Rig = client.Require("PetRender.Props"), client.Require("PetRender.Rig")
		local Builder, Looks = client.Require("Shared.Builders.PetModelBuilder"), client.Require("Shared.Config.PetLooks")
		for id, look in Looks do
			for _, age in { 1, 6 } do
				local rig = Rig.Read(Builder.Build(id, "Normal", age))
				local anim = { Gait = look.Gait, Lazy = false, FlatFluke = look.FlatFluke == true, Hover = look.Hover or 0, HoverMove = look.HoverMove or 0,
					Height = rig.Height, Seed = 0, Time = 0, Phase = 0, Move = 0, Action = "Eat", ActionWeight = 1, ActionTime = 1, ActionLeft = 3 }
				local reach, front = Props.Fit(rig, anim)
				local spot = Props.Spot(rig, anim, reach)
				assert(front > 0.2 and front < 5 and spot.Z < -0.1, `{id}: front {front}, spot {spot}`)
				assert(spot.Y > -0.2 and spot.Y < rig.Height * 0.6, `{id}/{age}: mouth stays at {spot.Y} of {rig.Height}`)
			end
		end
	end,

	["winged species take off, beat their wings without walking and land again"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local client = sim:StartClient(sim:AddPlayer("Anna"))
		local Animator, Flight, Rig = client.Require("PetRender.Animator"), client.Require("PetRender.Flight"), client.Require("PetRender.Rig")
		local Builder, Looks = client.Require("Shared.Builders.PetModelBuilder"), client.Require("Shared.Config.PetLooks")
		local count = 0
		for id, look in Looks do
			assert((look.Flight ~= nil) == (look.Wings ~= nil and id ~= "penguin"), id .. ": wings without flying")
			for _, age in if look.Flight then { 1, 6 } else {} do
				count += 1
				local where = `{id}/{age}`
				local rig = Rig.Read(Builder.Build(id, "Normal", age))
				local flight = Flight.Read(rig, look)
				flight.Beat, flight.Glide = 0.6, 0 -- slow motion: every larger step is a jump in the pose
				local h = rig.Height
				local anim = { Gait = look.Gait, Lazy = false, FlatFluke = false, Hover = 0, HoverMove = 0, Height = h, Seed = 0, Time = 0,
					Phase = 0, Move = 0, Action = "", ActionWeight = 0, ActionTime = 0, Run = 0, Turn = 0, Rest = 0, Flight = flight }
				local pose, parts, cframes, last, rest = {}, {}, {}, nil, nil
				local tip, high, low = nil, -math.huge, math.huge
				local legs = {}
				for i = 0, 600 do
					local flying = i > 30 and i <= 360
					Flight.Step(flight, 1 / 60, flying)
					anim.Time += 1 / 60
					anim.Move = math.clamp(anim.Move + (if flying then 0.08 else -0.08), 0, 1)
					anim.Phase += anim.Move * 0.2
					local root = Animator.Pose(anim, pose)
					Rig.Solve(rig, root, pose, 1, parts, cframes, 0)
					local lowest = math.huge
					for k, cf in cframes do
						assert(finite(cf), where)
						lowest = math.min(lowest, cf.Position.Y)
						local moved = if last then (cf.Position - last[k]).Magnitude else 0
						local wing = parts[k]:GetAttribute("Group"):match("^Wing") or parts[k]:GetAttribute("Group"):match("^Hand") -- unfold quickly
						assert(moved < (if wing then 0.3 else 0.08) * h, `{where}: {parts[k].Name} jumps {moved} at {i}`)
						-- the tip of the right wing: the part farthest from the middle in a level wing
						if i == 200 and parts[k]:GetAttribute("Group"):match("^%a+%d?R$") and (not tip or math.abs(cf.Position.X) > math.abs(cframes[tip].Position.X)) then
							tip = k
						end
					end
					assert(lowest > -0.02 * h, `{where}: {lowest} below the ground at {i}`)
					last = {}
					for k, cf in cframes do
						last[k] = cf.Position
					end
					if i == 0 then
						rest = last
					elseif i >= 200 and i <= 360 then
						assert(lowest > 0.6, `{where}: only {lowest} above the ground`)
						local at = root:PointToObjectSpace(cframes[tip].Position)
						local mirrored = math.huge
						for _, cf in cframes do
							mirrored = math.min(mirrored, (root:PointToObjectSpace(cf.Position) * client.Env.Vector3.new(-1, 1, 1) - at).Magnitude)
						end
						assert(mirrored < 0.01, where .. ": left and right wing differ")
						local y = at.Y
						high, low = math.max(high, y), math.min(low, y)
						for _, name in { "LegR", "LegL", "LegFR", "LegBL" } do
							if pose[name] and rig.Has[name] then
								local x = pose[name]:ToOrientation()
								legs[name] = legs[name] or x
								assert(math.abs(x - legs[name]) < 0.02, where .. " walks in the air")
							end
						end
					end
				end
				assert(high - low > 0.5 * flight.Span, `{where}: the wings move only {high - low}`)
				assert(flight.Air == 0 and flight.Open == 0, where .. " did not land")
				for k, position in last do
					local wing = parts[k]:GetAttribute("Group"):match("^Wing") or parts[k]:GetAttribute("Group"):match("^Hand")
					assert(not wing or flight.RestOpen > 0 or (position - rest[k]).Magnitude < 0.1 * h, `{where}: {parts[k].Name} is not folded`)
				end
			end
		end
		assert(count >= 28)
	end,

	["ducks fly after their owner, penguins waddle, meals wait for the landing"] = function(Sim)
		local sim, player, client, Controller, PetService, uids = setup(Sim, { "duckling", "penguin" }, "Normal", 0)
		local V3 = client.Env.Vector3
		sim.Raycast = function(origin)
			return { Position = V3.new(origin.X, 0, origin.Z), Material = client.Env.Enum.Material.Grass }
		end
		local root = player.Character.HumanoidRootPart
		local function foot(uid)
			local y = math.huge
			for _, part in baseParts(Controller.GetModel(uid)) do
				y = if part.Name == "Foot" then math.min(y, part.Position.Y) else y
			end
			return y
		end
		sim:Advance(1)
		local still = foot(uids[1])
		assert(still < 0.3, "duck starts at " .. still)
		local function run(seconds)
			root.AssemblyLinearVelocity = V3.new(16, 0, 0)
			for _ = 1, seconds * 30 do
				root.CFrame += V3.new(16 / 30, 0, 0)
				sim:Advance(1 / 30, 1 / 30)
				assert(foot(uids[2]) < 0.5, "penguin in the air")
			end
			root.AssemblyLinearVelocity = V3.zero
		end
		run(2)
		assert(foot(uids[1]) > 1.2, "duck at " .. foot(uids[1]))
		PetService.SetAction(player, uids[1], "Eat", 4.4)
		sim:Advance(0.1, 1 / 30)
		local model = Controller.GetModel(uids[1])
		assert(not model:FindFirstChild("Prop"), "eats in the air")
		sim:Advance(2)
		assert(model:FindFirstChild("Prop") and foot(uids[1]) < 0.4, "does not eat on the ground")
		sim:Advance(4)
		run(2)
		assert(foot(uids[1]) > 1.2, "no second take-off")
		sim:Advance(3)
		assert(math.abs(foot(uids[1]) - still) < 0.05, "did not land")
		-- the same action again gets a new bowl
		PetService.SetAction(player, uids[1], "Eat", 4.4)
		sim:Advance(1)
		assert(model:FindFirstChild("Prop"), "no second bowl")
		sim:Advance(5)
		-- out of the air into the bed and to the stroking hand
		player:SetAttribute("TitleScreen", nil)
		for name, start in {
			Sleep = function()
				PetService.SetAction(player, uids[1], "Sleep", 6)
			end,
			Stroke = function()
				client.Require("Controllers.StrokeController").Stroke(uids[1])
			end,
		} do
			run(2)
			local before = model.PrimaryPart.Position
			assert(foot(uids[1]) > 1.2 and Controller.Pick(before + V3.new(0, 5, 10), V3.new(0, -5, -10), 60) == uids[1], name .. ": tap misses the flying duck")
			sim.workspace.CurrentCamera.CFrame = root.CFrame -- symbols are only drawn nearby
			sim.task.spawn(start)
			sim:Advance(2.2, 1 / 30)
			assert(model:FindFirstChild("Emote") and foot(uids[1]) < 0.4, `{name} at {foot(uids[1])}`)
			sim:Advance(6)
		end
		sim:AssertClean()
	end,

	["loading screens: winged companions fly over the paw prints, inside the picture"] = function(Sim)
		local sim = Sim.new()
		sim:StartServer()
		local client = sim:StartClient(sim:AddPlayer("Anna"))
		local PetRun, ClientData = client.Require("Hud.PetRun"), client.Require("ClientData")
		local get = ClientData.Get
		for id, look in client.Require("Shared.Config.PetLooks") do
			if not look.Wings then
				continue
			end
			ClientData.Get = function()
				return { EquippedPets = { uid = true }, Pets = { uid = { Id = id, Kind = "Normal", Xp = 0 } } }
			end
			local run = PetRun.Build(440, false, {})
			ClientData.Get = get
			local camera, model = run.Frame.Pet.CurrentCamera.CFrame, run.Frame.Pet:FindFirstChildOfClass("Model")
			local lowest, high, low = math.huge, -math.huge, math.huge
			for _ = 1, 40 do
				for _, part in baseParts(model) do
					assert(finite(part.CFrame), id)
					local at = camera:PointToObjectSpace(part.Position)
					local edge = -at.Z * math.tan(math.rad(15))
					assert(math.abs(at.X) < edge and math.abs(at.Y) < edge, `{id}: {part.Name} leaves the picture`)
					lowest = if part.Name == "Foot" then math.min(lowest, part.Position.Y) else lowest
					if part:GetAttribute("Group"):match("^Wing%d?R$") or part:GetAttribute("Group"):match("^Hand%d?R$") then
						high, low = math.max(high, part.Position.Y), math.min(low, part.Position.Y)
					end
				end
				sim:Advance(1 / 30, 1 / 30)
			end
			local height = model:GetAttribute("Height")
			assert((lowest > 0.12 * height) == (look.Flight ~= nil), `{id}: feet at {lowest}`)
			assert(high - low > 0.05 * height, id .. ": wings do not move")
			run.Destroy()
		end
		sim:AssertClean()
	end,

	["food, toys: a model for every item, shown and cleaned up"] = function(Sim)
		local sim, player, client, Controller, PetService, uids = setup(Sim, { "kitten" }, "Normal", 0)
		local Models = client.Require("PetRender.PropModels")
		for id, item in client.Require("Shared.Config.Items") do
			assert(item.Category == "Gift" or item.Restores == "sick" or Models.Has(id), "no model for " .. id)
		end
		local model = Controller.GetModel(uids[1])
		local function props()
			local n, volume = 0, 0
			for _, child in model:GetChildren() do
				if child.Name == "Prop" then
					n += 1
					volume += child.Size.X * child.Size.Y * child.Size.Z
				end
			end
			return n, volume
		end
		PetService.SetAction(player, uids[1], "Eat", 4.4, "food_cake")
		sim:Advance(0.6)
		local n, full = props()
		assert(n >= 8, "no bowl")
		sim:Advance(2.8)
		local _, eaten = props()
		assert(eaten < full * 0.95, "nothing is eaten")
		sim:Advance(3)
		assert(props() == 0, "bowl stays")
		PetService.SetAction(player, uids[1], "Play", 10, "toy_yarn")
		sim:Advance(2)
		assert(props() == 4, "no toy")
		PetService.Unequip(player, uids[1])
		sim:Advance(1)
		assert(petCount(sim) == 0)
		sim:AssertClean()
	end,

	["stroking: the pet comes to the hand and the player bends down"] = function(Sim)
		local sim, player, client, Controller, _, uids = setup(Sim, { "puppy" }, "Normal", 0)
		local V3 = client.Env.Vector3
		local character = player.Character
		local root = character.HumanoidRootPart
		local joint = client.Env.Instance.new("Motor6D")
		joint.Name = "RightShoulder"
		joint.Transform = client.Env.CFrame.identity
		local arm = client.Env.Instance.new("Part")
		arm.Name = "RightUpperArm"
		joint.Parent = arm
		arm.Parent = character
		character.Humanoid.HipHeight = 2
		local model = Controller.GetModel(uids[1])
		local at = model.PrimaryPart.Position
		assert(Controller.Pick(at + V3.new(0, 5, 10), V3.new(0, -5, -10), 60) == uids[1], "tap misses the pet")
		assert(Controller.Pick(at + V3.new(0, 5, 10), V3.new(0, 5, -10), 60) == nil, "tap into the sky")
		player:SetAttribute("TitleScreen", nil)
		sim.task.spawn(function()
			client.Require("Controllers.StrokeController").Stroke(uids[1])
		end)
		sim:Advance(2)
		local to = root.CFrame:PointToObjectSpace(model.PrimaryPart.Position)
		assert(to.Z < -1 and to.Z > -4.5 and math.abs(to.X) < 1, `pet at {to}`)
		assert(model.PrimaryPart.CFrame.LookVector:Dot(root.CFrame.LookVector) < -0.8, "does not look at the player")
		assert(model:FindFirstChild("Emote"), "no hearts")
		local _, y = joint.Transform:ToEulerAnglesXYZ()
		assert(joint.Transform ~= client.Env.CFrame.identity and y == y, "arm does not move")
		-- walking away ends it
		sim:MoveTo(player, root.Position + V3.new(20, 0, 0))
		sim:Advance(0.6)
		assert(not model:FindFirstChild("Emote"), "still stroked")
		sim:AssertClean()
	end,

	["growing and changing the kind rebuilds the model once"] = function(Sim)
		local sim, player, _, Controller, PetService, uids = setup(Sim, { "fox" }, "Normal", 0)
		local old = Controller.GetModel(uids[1])
		PetService.AddXp(player, uids[1], 100000)
		sim:Advance(2)
		local new = Controller.GetModel(uids[1])
		assert(new ~= old and old.Parent == nil and new:GetAttribute("Age") == 6, "not rebuilt")
		assert(petCount(sim) == 1)
		local expected = sim:Require("Shared.Builders.PetModelBuilder").Build("fox", "Normal", 6).PrimaryPart.Size
		assert((new.PrimaryPart.Size - expected).Magnitude < 1e-3, "grow animation did not finish")
		sim:AssertClean()
	end,

	["mega pets cycle their colors"] = function(Sim)
		local sim, _, _, Controller, _, uids = setup(Sim, { "phoenix" }, "Mega", 100000)
		local part
		for _, p in baseParts(Controller.GetModel(uids[1])) do
			part = if p:HasTag("MegaGlow") then p else part
		end
		local first = part.Color
		sim:Advance(1)
		assert(part.Color ~= first, "color is static")
		sim:AssertClean()
	end,

	["other players: setting, distance and leaving"] = function(Sim)
		local sim, player, client, _, PetService = setup(Sim, { "puppy" }, "Normal", 0)
		local other = sim:AddPlayer("Ben")
		local pet = PetService.Create(other, "crab", { Origin = "test" })
		assert(PetService.Equip(other, pet.Uid))
		sim:Advance(0.5)
		assert(petCount(sim) == 2, "pet of the other player missing")
		local ok = client.Require("Shared.Net").Call
		sim.task.spawn(function()
			ok("Settings_Set", "ShowOtherPets", false)
		end)
		sim:Advance(1)
		assert(petCount(sim) == 1, "setting ignored")
		sim.task.spawn(function()
			ok("Settings_Set", "ShowOtherPets", true)
		end)
		sim:Advance(1)
		assert(petCount(sim) == 2)
		sim:MoveTo(other, client.Env.Vector3.new(400, 5, 0))
		sim:Advance(1)
		assert(petCount(sim) == 1, "distant pet not culled")
		sim:MoveTo(other, player.Character.HumanoidRootPart.Position)
		sim:Advance(1)
		assert(petCount(sim) == 2, "pet did not come back")
		sim:RemovePlayer(other)
		sim:Advance(1)
		assert(petCount(sim) == 1, "leaked after leaving")
		sim:AssertClean()
	end,

	["an incubating egg floats beside its owner"] = function(Sim)
		local sim, player, _, Controller = setup(Sim, {}, "Normal", 0)
		local state = sim.game:GetService("ReplicatedStorage").PetState:FindFirstChild("egg_" .. player.UserId)
		if not state then
			sim:Call(player, "Egg_Incubate", "egg_starter")
			sim:Advance(1)
			state = assert(sim.game:GetService("ReplicatedStorage").PetState:FindFirstChild("egg_" .. player.UserId), "no egg state")
		end
		local egg = assert(Controller.GetModel(state.Name), "egg not rendered")
		assert(egg.Parent and (egg.PrimaryPart.Position - player.Character.HumanoidRootPart.Position).Magnitude < 5)
		state:SetAttribute("Progress", 0.5)
		sim:Advance(0.2)
		assert(egg.NameTag.Subtitle.Text == "50 %", egg.NameTag.Subtitle.Text)
		state:Destroy()
		sim:Advance(0.2)
		assert(#sim.workspace.LocalPets:GetChildren() == 0, "egg leaked")
		sim:AssertClean()
	end,
}
