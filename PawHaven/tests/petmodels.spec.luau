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
					assert(#parts >= 12 and #parts <= 35, `{where}: {#parts} parts`)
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

	["eggs have separable halves"] = function(Sim)
		local sim = Sim.new()
		local Builder = sim:Require("Shared.Builders.EggModelBuilder")
		for id in sim:Require("Shared.Config.Eggs") do
			local egg = Builder.Build(id)
			assert(egg.PrimaryPart and #baseParts(egg) <= 35, id)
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
		local actions = { "", "Eat", "Drink", "Sleep", "Shower", "Play", "Sit" }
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
						ActionWeight = if action == "" then 0 else 1, ActionTime = i * 0.13 }, pose)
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
