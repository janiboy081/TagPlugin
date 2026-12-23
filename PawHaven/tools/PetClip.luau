--[[
	Records the real pet animations from the simulator as frames for tools/scene.html + tools/clip.js.
	From PawHaven/: lune run tools/PetClip.luau <folder> <walk|snack|eat|drink|play|stroke|idle> <petId> [petId2] [itemId] [age]
	snack = walk, then eat at once (winged pets have to land first).
	Writes <folder>/clip_<name>_<petId>.json, 24 frames per second.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Sim = require("../tests/sim")
local V3, CF = roblox.Vector3, roblox.CFrame
local out, mode, first, second, item, age = table.unpack(process.args, 1, 6)
second = if second == "" then nil else second
Sim.NoTown = true

local sim = Sim.new()
sim:StartServer()
sim.Raycast = function(origin)
	return { Position = V3.new(origin.X, 0, origin.Z), Material = roblox.Enum.Material.Grass, Normal = V3.new(0, 1, 0) }
end
local player = sim:AddPlayer("Anna")
local PetService, PetMath = sim:Require("Services.PetService"), sim:Require("Shared.PetMath")
local uids = {}
for _, id in { first, second } do
	local pet = PetService.Create(player, id, { Kind = "Normal", Xp = PetMath.XpForLevel(PetMath.Ages[tonumber(age or "3")].Level), Origin = "clip" })
	PetService.Equip(player, pet.Uid)
	table.insert(uids, pet.Uid)
end

-- R15 stand-in: name, parent, joint, pivot, center, size, color (relative to the root part, 3 studs above the ground)
local SKIN, SHIRT, PANTS = "#f2c79b", "#ff7a59", "#3f5b8c"
local BODY = {
	{ "LowerTorso", nil, "Root", V3.new(0, -1, 0), V3.new(0, -0.8, 0), V3.new(1.9, 0.5, 1), PANTS },
	{ "UpperTorso", "LowerTorso", "Waist", V3.new(0, -0.6, 0), V3.new(0, 0.2, 0), V3.new(2, 1.6, 1), SHIRT },
	{ "Head", "UpperTorso", "Neck", V3.new(0, 1, 0), V3.new(0, 1.6, 0), V3.new(1.2, 1.2, 1.2), SKIN },
	{ "Hair", "Head", "None", V3.new(0, 1.6, 0), V3.new(0, 1.95, 0.08), V3.new(1.36, 0.8, 1.36), "#5b3a29" },
}
for _, s in { { "Left", -1 }, { "Right", 1 } } do
	local n, x = s[1], s[2]
	table.insert(BODY, { n .. "UpperArm", "UpperTorso", n .. "Shoulder", V3.new(1.25 * x, 0.8, 0), V3.new(1.45 * x, 0.45, 0), V3.new(0.85, 1.2, 0.85), SHIRT })
	table.insert(BODY, { n .. "LowerArm", n .. "UpperArm", n .. "Elbow", V3.new(1.45 * x, 0, 0), V3.new(1.45 * x, -0.5, 0), V3.new(0.8, 1.2, 0.8), SKIN })
	table.insert(BODY, { n .. "UpperLeg", "LowerTorso", n .. "Hip", V3.new(0.5 * x, -1, 0), V3.new(0.5 * x, -1.5, 0), V3.new(0.92, 1.1, 0.92), PANTS })
	table.insert(BODY, { n .. "LowerLeg", n .. "UpperLeg", n .. "Knee", V3.new(0.5 * x, -2, 0), V3.new(0.5 * x, -2.35, 0), V3.new(0.88, 0.9, 0.88), PANTS })
	table.insert(BODY, { n .. "Foot", n .. "LowerLeg", n .. "Ankle", V3.new(0.5 * x, -2.8, 0), V3.new(0.5 * x, -2.85, -0.05), V3.new(0.95, 0.3, 1.1), "#ffffff" })
end
local character = player.Character
local root = character.HumanoidRootPart
local joints = {}
for _, b in BODY do
	local part = character:FindFirstChild(b[1]) or sim._create("Part")
	part.Name = b[1]
	local joint = sim._create("Motor6D")
	joint.Name = b[3]
	joint.Transform = CF.new()
	joint.Parent = part
	part.Parent = character
	joints[b[1]] = joint
end
character.Humanoid.HipHeight = 2
sim:MoveTo(player, V3.new(0, 3, 0))
local client = sim:StartClient(player)
sim.workspace.CurrentCamera.CFrame = CF.new(0, 5, 10)
sim:Advance(1)

local function hex(c)
	return string.format("#%02x%02x%02x", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end
local function components(cf)
	local t = { cf:GetComponents() }
	for i, v in t do
		t[i] = math.round(v * 1000) / 1000
	end
	return t
end
local frames = {}
local function record(focus)
	local parts, labels = {}, {}
	for _, model in sim.workspace.LocalPets:GetChildren() do
		if model.Name:sub(1, 4) == "egg_" then
			continue
		end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local shape = if p:FindFirstChildOfClass("SpecialMesh") then "Sphere" else p.Shape.Name
				table.insert(parts, { s = shape, cf = components(p.CFrame), z = { p.Size.X, p.Size.Y, p.Size.Z }, c = hex(p.Color), t = p.Transparency, m = p.Material.Name })
			end
		end
		local emote = model:FindFirstChild("Emote")
		if emote then
			local at = model.PrimaryPart.Position + emote.StudsOffsetWorldSpace
			for _, label in emote:GetChildren() do
				table.insert(labels, { text = label.Text, at = { at.X, at.Y, at.Z }, size = 0.7, alpha = 1 - label.TextTransparency,
					dx = (label.Position.X.Scale - 0.5) * 2.6, dy = (label.Position.Y.Scale - 0.5) * 2.6 })
			end
		end
	end
	local world = {}
	for _, b in BODY do
		local parent = if b[2] then world[b[2]] else { root.CFrame, V3.new() }
		local pivot = parent[1] * CF.new(b[4] - parent[2]) * joints[b[1]].Transform
		world[b[1]] = { pivot, b[4] }
		table.insert(parts, { s = if b[1] == "Head" or b[1] == "Hair" then "Sphere" else "Block", cf = components(pivot * CF.new(b[5] - b[4])), z = { b[6].X, b[6].Y, b[6].Z }, c = b[7], t = 0, m = "SmoothPlastic" })
	end
	table.insert(frames, { parts = parts, labels = labels, focus = { focus.X, 0, focus.Z } })
end

local seconds = ({ walk = 6.4, snack = 8.6, eat = 5, drink = 5, play = 5.4, stroke = 4.6, idle = 12 })[mode]
local Controller = client.Require("Controllers.PetRenderController")
if mode == "stroke" then
	player:SetAttribute("TitleScreen", nil)
	sim.task.spawn(function()
		client.Require("Controllers.StrokeController").Stroke(uids[1])
	end)
elseif mode ~= "walk" and mode ~= "snack" and mode ~= "idle" then
	local names = { eat = "Eat", drink = "Drink", play = "Play" }
	for _, uid in uids do
		PetService.SetAction(player, uid, names[mode], if mode == "play" then 10 else 4.4, if item ~= "" then item else nil)
	end
end
local at, yaw = V3.new(0, 3, 0), 0
for i = 0, math.floor(seconds * 24) do
	for _, joint in joints do
		joint.Transform = CF.new()
	end
	if mode == "snack" and i == 100 then
		PetService.SetAction(player, uids[1], "Eat", 4.4)
	end
	if mode == "walk" or mode == "snack" then
		local t = i / 24
		local speed = math.clamp((t - 0.3) * 20, 0, 16) * math.clamp((4.2 - t) * 6, 0, 1)
		yaw += (if t > 1.6 and t < 3.2 then 0.9 else 0) / 24
		local look = V3.new(-math.sin(yaw), 0, -math.cos(yaw))
		at += look * speed / 24
		root.CFrame = CF.new(at) * CF.Angles(0, yaw, 0)
		root.AssemblyLinearVelocity = look * speed
		local swing = math.sin(t * 11) * speed / 16
		for side, s in { Left = 1, Right = -1 } do
			joints[side .. "UpperLeg"].Transform = CF.Angles(swing * s * 0.8, 0, 0)
			joints[side .. "LowerLeg"].Transform = CF.Angles(-math.max(0, -swing * s) * 0.9, 0, 0)
			joints[side .. "UpperArm"].Transform = CF.Angles(-swing * s * 0.8, 0, 0)
		end
	end
	sim:Advance(1 / 24, 1 / 24)
	local pet = Controller.GetModel(uids[1]).PrimaryPart.Position
	record(if mode == "walk" then (at + pet) / 2 else pet:Lerp(at, 0.35))
end
fs.writeFile(`{out}/clip_{mode}_{first}.json`, serde.encode("json", { frames = frames }))
print(mode, first, #frames)
