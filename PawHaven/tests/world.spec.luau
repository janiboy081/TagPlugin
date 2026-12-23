-- Geometry checks of the generated town plus secrets, rescue and the client-side ambience.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local PLACE = require("@lune/serde").decode("json", fs.readFile("default.project.json")) -- reading yields, so not inside a test
local MAP_FILE = roblox.deserializeModel(fs.readFile("map/Map.rbxm"))[1]
local MAX_PARTS = 20000 -- trees, plants and props in the block look are about half of them

-- Collision model: vertical columns through all solid parts and terrain fills. Enough for "can a player get there?".
local World = {}
World.__index = World
local BUCKET = 16

local function obb(cf, size, kind)
	local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	return { x = x, y = y, z = z, m = { a, b, c, d, e, f, g, h, i }, sx = size.X / 2, sy = size.Y / 2, sz = size.Z / 2, kind = kind }
end

-- y range in which the vertical line at (px, pz) is inside the shape; grow widens it horizontally
local function cut(s, px, pz, grow)
	local dx, dz, m = px - s.x, pz - s.z, s.m
	if s.kind == "Ball" then
		local q = (s.sx + grow) ^ 2 - dx * dx - dz * dz
		if q <= 0 then
			return nil
		end
		local h = math.min(math.sqrt(q), s.sx)
		return s.y - h, s.y + h
	elseif s.kind == "Disc" then
		if dx * dx + dz * dz > (s.radius + grow) ^ 2 then
			return nil
		end
		return s.y - s.half, s.y + s.half
	end
	local t0, t1 = -math.huge, math.huge
	for k = 1, 3 do
		local half = (if k == 1 then s.sx elseif k == 2 then s.sy else s.sz)
		local v = m[3 + k]
		if math.abs(v) < 0.5 then
			half += grow
		end
		local o = dx * m[k] + dz * m[6 + k]
		if math.abs(v) < 1e-5 then
			if math.abs(o) > half then
				return nil
			end
		else
			local a, b = (-half - o) / v, (half - o) / v
			t0, t1 = math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
		end
	end
	if t0 >= t1 then
		return nil
	end
	return s.y + t0, s.y + t1
end

function World.new(sim)
	local self = setmetatable({ parts = {}, all = {}, fills = {}, buckets = {}, fillBuckets = {} }, World)
	local function register(buckets, shape, reach)
		for bx = (shape.x - reach.X) // BUCKET, (shape.x + reach.X) // BUCKET do
			for bz = (shape.z - reach.Z) // BUCKET, (shape.z + reach.Z) // BUCKET do
				local key = bx * 4096 + bz
				buckets[key] = buckets[key] or {}
				table.insert(buckets[key], shape)
			end
		end
	end
	local Vector3 = require("@lune/roblox").Vector3
	for _, part in sim.workspace:FindFirstChild("Map"):GetDescendants() do
		if part:IsA("BasePart") then
			local kind = if part:IsA("Part") then part.Shape.Name else "Block"
			local shape = obb(part.CFrame, part.Size, kind)
			local m = shape.m
			if kind == "Cylinder" and math.abs(m[4]) > 0.98 then
				shape.kind, shape.radius, shape.half = "Disc", part.Size.Y / 2, part.Size.X / 2
			end
			shape.part = part
			local function reach(k)
				return math.abs(m[k]) * shape.sx + math.abs(m[k + 1]) * shape.sy + math.abs(m[k + 2]) * shape.sz
			end
			shape.reach = Vector3.new(reach(1), reach(4), reach(7))
			table.insert(self.all, shape)
			if part.CanCollide then
				table.insert(self.parts, shape)
				register(self.buckets, shape, shape.reach + Vector3.new(1, 0, 1))
			end
		end
	end
	for _, fill in sim:Require("World.Kit").Fills do
		local shape = obb(fill.CFrame, fill.Size, fill.Kind)
		if fill.Kind == "Cylinder" then
			shape.kind, shape.radius, shape.half = "Disc", fill.Size.X / 2, fill.Size.Y / 2
		end
		shape.air = fill.Material.Name == "Air"
		table.insert(self.fills, shape)
		local r = fill.Size.Magnitude / 2
		register(self.fillBuckets, shape, Vector3.new(math.min(r, fill.Size.X), 0, if fill.Kind == "Block" then r else fill.Size.X / 2))
	end
	return self
end

function World:Column(x, z, grow)
	local key = (x // BUCKET) * 4096 + z // BUCKET
	local out = {}
	for _, fill in self.fillBuckets[key] or {} do
		local lo, hi = cut(fill, x, z, 0)
		if lo then
			local new = {}
			for _, iv in out do
				if iv[2] <= lo or iv[1] >= hi then
					table.insert(new, iv)
				else
					if iv[1] < lo then
						table.insert(new, { iv[1], lo })
					end
					if iv[2] > hi then
						table.insert(new, { hi, iv[2] })
					end
				end
			end
			if not fill.air then
				table.insert(new, { lo, hi })
			end
			out = new
		end
	end
	for _, shape in self.buckets[key] or {} do
		local lo, hi = cut(shape, x, z, grow)
		if lo then
			table.insert(out, { lo, hi, shape.part })
		end
	end
	return out
end

-- Heights on which a player of the given height can stand in this column.
function World:Floors(x, z, headroom)
	local column = self:Column(x, z, 0.5)
	local floors = {}
	for _, iv in column do
		local y, free = iv[2], true
		for _, other in column do
			if other[2] > y + 0.05 and other[1] < y + headroom then
				free = false
				break
			end
		end
		if free then
			table.insert(floors, y)
		end
	end
	return floors
end

-- Breadth-first walk from the spawn: steps up to 2.6 studs, falling down is allowed. Returns cell -> heights.
function World:Walk(start, headroom, targets)
	local CELL, STEP, LIMIT = 2, 2.6, 345
	local seen, cache = {}, {}
	local originX, originZ = start.X // CELL, start.Z // CELL
	local queue, head = { { start.X // CELL, start.Z // CELL, start.Y } }, 1
	local missing = table.clone(targets)
	while queue[head] and next(missing) do
		local cx, cz, y = queue[head][1], queue[head][2], queue[head][3]
		head += 1
		for _, d in { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local nx, nz = cx + d[1], cz + d[2]
			if math.abs(nx - originX) <= LIMIT and math.abs(nz - originZ) <= LIMIT then
				local key = nx * 4096 + nz
				local floors = cache[key]
				if not floors then
					floors = self:Floors(nx * CELL + 1, nz * CELL + 1, headroom)
					cache[key] = floors
				end
				for _, floor in floors do
					local id = key * 1000 + math.floor(floor * 2)
					if floor <= y + STEP and floor > y - 30 and not seen[id] then
						seen[id] = true
						table.insert(queue, { nx, nz, floor })
						for name, target in missing do
							local p = target.Position
							local gx, gz, gy = p.X - nx * CELL - 1, p.Z - nz * CELL - 1, p.Y - floor - 3
							if gx * gx + gz * gz + gy * gy < target.Range ^ 2 then
								missing[name] = nil
							end
						end
					end
				end
			end
		end
	end
	return missing, head
end

local cached -- the world is static, one boot serves all geometry checks
local function world(Sim)
	if not cached then
		local sim = Sim.new()
		sim:StartServer()
		sim:AssertClean()
		cached = { Sim = sim, World = World.new(sim), Layout = sim:Require("Shared.Config.WorldLayout") }
	end
	return cached.World, cached.Layout, cached.Sim
end

local function interacts(sim)
	local out = {}
	for _, d in sim.workspace:FindFirstChild("Map"):GetDescendants() do
		if d:IsA("BasePart") and d:HasTag("Interact") then
			table.insert(out, d)
		end
	end
	return out
end

local function fail(list, what)
	if #list > 0 then
		error(`{#list} {what}:\n` .. table.concat(list, "\n", 1, math.min(#list, 25)), 2)
	end
end

local tests = {}

tests["parts: count, anchored, no broken builder"] = function(Sim)
	local w, _, sim = world(Sim)
	assert(#w.all < MAX_PARTS, `{#w.all} parts`)
	local bad = {}
	for _, s in w.all do
		if not s.part.Anchored then
			table.insert(bad, s.part:GetFullName())
		end
		if s.part.CanTouch and not s.part:IsA("Seat") and not s.part:IsA("SpawnLocation") and not s.part:HasTag("Trampoline") then
			table.insert(bad, "touch: " .. s.part:GetFullName())
		end
	end
	fail(bad, "parts not anchored / needless touch events")
	assert(#sim.Warnings == 0, sim.Warnings[1])
	local spawns = 0
	for _, s in w.all do
		if s.part:IsA("SpawnLocation") then
			spawns += 1
		end
	end
	assert(spawns >= 1, "no SpawnLocation")
end

tests["studs: ground, hills, trees and houses have them, glass and signs do not"] = function(Sim)
	local _, _, sim = world(Sim)
	local Enum = require("@lune/roblox").Enum
	local names, all = {}, 0
	for _, part in sim.workspace.Map:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and part.TopSurface == Enum.SurfaceType.Studs then
			all += 1
			names[part.Name] = (names[part.Name] or 0) + 1
			assert(part.Material == Enum.Material.Plastic and part.Transparency == 0, `{part:GetFullName()} {part.Material.Name} {part.Transparency}`)
			assert(not part:FindFirstChildWhichIsA("SurfaceGui"), "studs behind text: " .. part:GetFullName())
		end
	end
	assert(all > 6000, all .. " studded parts")
	for _, name in { "Ground", "Hill", "Bank", "Leaves", "Trunk", "Rock", "ForestFloor" } do
		assert(names[name], "no studs on " .. name)
	end
	local house = sim:Require("Shared.Builders.HouseModelBuilder").Build("house_starter")
	local studded = 0
	for _, part in house:GetDescendants() do
		studded += if part:IsA("BasePart") and part.TopSurface == Enum.SurfaceType.Studs then 1 else 0
	end
	assert(studded > 5, "house without studs")
end

tests["3D studs (Style = Model): near leaves and stones, limited, follow the player, off with simple graphics"] = function(Sim)
	local sim = Sim.new()
	sim:Require("Shared.Config.Studs").Style = "Model"
	sim:StartServer()
	local player = sim:AddPlayer("Anna", 7)
	local client = sim:StartClient(player)
	client.Require("Shared.Config.Studs").Style = "Model"
	local Knobs = client.Require("Controllers.KnobController")
	Knobs.Start()
	local V3 = client.Env.Vector3
	for _, place in { V3.new(0, 4, -330), V3.new(-430, 4, -60) } do
		sim:MoveTo(player, place)
		sim:Advance(6)
		local n, far = 0, 0
		for _, knob in sim.workspace.Knobs:GetChildren() do
			assert(knob.Anchored and not knob.CanCollide and not knob.CanTouch and not knob.CanQuery and not knob.CastShadow)
			if knob.Position.Y > -100 then
				n += 1
				far = math.max(far, (knob.Position - place).Magnitude)
			end
		end
		assert(n == Knobs.Count() and n > 300 and n <= 1500, n .. " knobs")
		assert(far < 170, "knob at a distance of " .. far)
	end
	assert(#Knobs._layout(V3.new(60, 4, 2)) <= 48)
	assert(sim:Call(player, "Settings_Set", "LowDetail", true))
	sim:Advance(2)
	assert(Knobs.Count() == 0, "still knobs with simple graphics")
	sim:AssertClean()
end

tests["zones cover their areas"] = function(Sim)
	local w, layout = world(Sim)
	local zones = {}
	for _, s in w.all do
		if s.part:HasTag("Zone") then
			zones[s.part:GetAttribute("ZoneId")] = s
		end
	end
	for id, area in layout.Areas do
		local z = assert(zones[id], "no zone " .. id)
		assert(z.part.Size.Y >= 60 and not z.part.CanCollide)
		assert(math.abs(z.x - area.Center.X) <= 1 and math.abs(z.z - area.Center.Z) <= 1 and z.sx * 2 >= area.Size.X and z.sz * 2 >= area.Size.Y, id)
		assert(z.y - z.sy < 0 and z.y + z.sy > 10, id)
	end
end

tests["house lots are empty and flat"] = function(Sim)
	local w, layout = world(Sim)
	local bad = {}
	for index, lot in layout.Lots do
		local hx, hz = layout.LotSize.X / 2, layout.LotSize.Y / 2
		for _, s in w.all do
			if not s.part:HasTag("Zone") and s.part.Name ~= "Barrier" and s.part.Name ~= "Ground" then
				if math.abs(s.x - lot.X) < hx + s.reach.X - 0.01 and math.abs(s.z - lot.Z) < hz + s.reach.Z - 0.01 then
					table.insert(bad, `lot {index}: {s.part:GetFullName()} at {s.x}, {s.z}`)
				end
			end
		end
		for dx = -hx, hx, 8 do
			for dz = -hz, hz, 8 do
				local top = -math.huge
				for _, iv in w:Column(lot.X + dx, lot.Z + dz, 0) do
					if not iv[3] or iv[3].Name ~= "Barrier" then
						top = math.max(top, iv[2])
					end
				end
				if math.abs(top) > 0.01 then
					table.insert(bad, `lot {index}: ground at {top}`)
				end
			end
		end
	end
	fail(bad, "obstacles on lots")
end

tests["roads are drivable: low steps, nothing in the way"] = function(Sim)
	local w, layout = world(Sim)
	local bad = {}
	for _, road in layout.Roads do
		local alongX = road.Axis == "X"
		local mid, half = (road.From + road.To) / 2, (road.To - road.From) / 2
		local cx, cz = if alongX then mid else road.At, if alongX then road.At else mid
		local hx, hz = if alongX then half else road.Width / 2, if alongX then road.Width / 2 else half
		for _, s in w.parts do
			if math.abs(s.x - cx) < hx + s.reach.X - 0.05 and math.abs(s.z - cz) < hz + s.reach.Z - 0.05 and s.part.Name ~= "Barrier" then
				if s.y + s.reach.Y > 1 and s.y - s.reach.Y < 14 then
					table.insert(bad, `{road.Name}: {s.part:GetFullName()} at {s.x}, {s.z}`)
				end
			end
		end
		-- cross sections from the meadow over sidewalk and asphalt to the other side
		local out = road.Width / 2 + road.Walk + 4
		for along = road.From + 1, road.To - 1, 7 do
			local last
			for across = -out, out, 0.5 do
				local x, z = if alongX then along else road.At + across, if alongX then road.At + across else along
				local top = 0
				for _, iv in w:Column(x, z, 0) do
					local part = iv[3]
					if part and iv[2] < 2.2 and iv[1] < 0.3 and part.Size.X >= 3 and part.Size.Z >= 3 then
						top = math.max(top, iv[2])
					end
				end
				if last and math.abs(top - last) > 1 then
					table.insert(bad, `{road.Name}: step of {math.abs(top - last)} at {x}, {z}`)
				end
				last = top
			end
		end
	end
	for i, cf in layout.VehicleSpawns do
		for dx = -5, 5, 2.5 do
			for dz = -5, 5, 2.5 do
				for _, iv in w:Column(cf.X + dx, cf.Z + dz, 0) do
					if iv[2] > 0.95 and iv[1] < 9 then
						table.insert(bad, `vehicle spawn {i} blocked by {iv[3] and iv[3]:GetFullName() or "terrain"}`)
					end
				end
			end
		end
	end
	fail(bad, "road problems")
end

tests["stations and menus exist inside their areas"] = function(Sim)
	local _, layout, sim = world(Sim)
	local NEEDS = { hungry = true, thirsty = true, shower = true, sleep = true, play = true, sick = true, school = true, camping = true }
	local MENUS = { EggShop = "eggshop", PetShop = "petshop", FurnitureShop = "furnitureshop", Shop = "market", VehicleShop = "dealership", Fusion = "lab", Housing = "plaza", Daily = "plaza" }
	local found, bad = {}, {}
	for _, part in interacts(sim) do
		local kind, id = part:GetAttribute("InteractType"), part:GetAttribute("InteractId")
		local p = part.Position
		for name, area in layout.Areas do
			if math.abs(p.X - area.Center.X) <= area.Size.X / 2 and math.abs(p.Z - area.Center.Z) <= area.Size.Y / 2 then
				found[`{name}/{kind}/{id}`] = true
			end
		end
		if kind == "Need" then
			if not NEEDS[id] or (part:GetAttribute("ObjectText") or "") == "" or (part:GetAttribute("PromptText") or "") == "" then
				table.insert(bad, `{part:GetFullName()}: need {id} without label or unknown`)
			end
		end
	end
	for menu, area in MENUS do
		if not found[`{area}/Menu/{menu}`] then
			table.insert(bad, `no {menu} in {area}`)
		end
	end
	for _, key in { "market/hungry", "market/thirsty", "market/play", "camping/sleep", "beach/shower", "hospital/sick", "playground/play", "beach/hungry", "camping/hungry", "camping/shower", "farm/thirsty" } do
		if not found[(key:gsub("/", "/Need/"))] then
			table.insert(bad, "missing station " .. key)
		end
	end
	fail(bad, "station problems")
end

tests["interactables are free and reachable on foot"] = function(Sim)
	local w, layout, sim = world(Sim)
	local bad, targets, low = {}, {}, {}
	for i, part in interacts(sim) do
		local p = part.Position
		for _, iv in w:Column(p.X, p.Z, 0) do
			if iv[3] ~= part and iv[1] < p.Y - 0.05 and iv[2] > p.Y + 0.05 then
				table.insert(bad, `{part:GetFullName()} is inside {iv[3] and iv[3]:GetFullName() or "terrain"}`)
			end
		end
		local target = { Position = p, Range = math.min((part:GetAttribute("Range") or 12) - 1, 6.5) }
		local name = `{part:GetFullName()} at {p}`
		targets[name] = target
		-- counters of shops must be reachable through doors at least 7 studs high
		if part:GetAttribute("InteractType") == "Menu" then
			low[name] = target
		end
	end
	for id in layout.Areas do
		if id ~= "plaza" and id ~= "residential" then
			targets["area " .. id] = { Position = sim:Require("Services.SocialService").ArrivalPoint(id).Position, Range = 4 }
		end
	end
	local start = require("@lune/roblox").Vector3.new(layout.Spawn.X, 1, layout.Spawn.Z)
	-- a place inside a closed town house proves that the walk does not pass through walls
	targets.sealed = { Position = require("@lune/roblox").Vector3.new(-236, 5, -70), Range = 3 }
	local missing = w:Walk(start, 5.2, targets)
	assert(missing.sealed, "the walk goes through walls")
	missing.sealed = nil
	for name in missing do
		table.insert(bad, "not reachable: " .. name)
	end
	for name in w:Walk(start, 7, low) do
		table.insert(bad, "door or ceiling below 7 studs: " .. name)
	end
	-- from the spawn to the portal, to every lot and back to the arrival point
	local home = {}
	for _, portal in layout.Portals do
		if portal.From == "Home" then
			home.portal = { Position = portal.Position + require("@lune/roblox").Vector3.new(0, 3, 0), Range = 3 }
		end
	end
	for i, lot in layout.Lots do
		home["lot " .. i] = { Position = lot.Position + lot.LookVector * 30, Range = 4 }
	end
	for name in w:Walk(layout.HomeSpawn.Position - require("@lune/roblox").Vector3.new(0, 3, 0), 5.2, home) do
		table.insert(bad, "not reachable from the spawn: " .. name)
	end
	fail(bad, "interactables blocked")
end

tests["arrival points and portals are free"] = function(Sim)
	local w, layout, sim = world(Sim)
	local bad = {}
	local function check(label, x, z, y)
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, iv in w:Column(x + dx, z + dz, 0) do
					if iv[2] > y + 1.2 and iv[1] < y + 5 then
						table.insert(bad, `{label} ({x}, {z}) blocked by {iv[3] and iv[3]:GetFullName() or "terrain"}`)
						return
					end
				end
			end
		end
	end
	for id in layout.Areas do
		local p = sim:Require("Services.SocialService").ArrivalPoint(id).Position
		check("arrival " .. id, p.X, p.Z, 0)
	end
	check("spawn", layout.HomeSpawn.X, layout.HomeSpawn.Z, 0)
	for _, portal in layout.Portals do
		for x = -4, 4 do
			check("portal " .. portal.From, portal.Position.X + x, portal.Position.Z, 0)
		end
	end
	fail(bad, "blocked places")
end

tests["characters, pets and effects of the world are known"] = function(Sim)
	local w, layout, sim = world(Sim)
	local pets = sim:Require("Shared.Config.Pets")
	pets = pets.List or pets
	local player = sim:AddPlayer("Nora", 501)
	local client = sim:StartClient(player)
	local people = client.Require("Controllers.NpcController").People
	local effects = client.Require("Controllers.AmbienceController").Effects
	for _, s in w.all do
		local part = s.part
		if part:HasTag("NpcSpot") then
			local person = people[part:GetAttribute("NpcId")]
			assert(person and #person.Lines >= 2, "npc " .. tostring(part:GetAttribute("NpcId")))
		elseif part:HasTag("PetSpot") then
			assert(pets[part:GetAttribute("PetId")], "pet " .. tostring(part:GetAttribute("PetId")))
		elseif part:HasTag("WorldFx") then
			assert(effects[part:GetAttribute("Effect")], "effect " .. tostring(part:GetAttribute("Effect")))
		end
	end
	sim:RemovePlayer(player)
	sim:Advance(1)
end

tests["plants of the town stand on the ground"] = function(Sim)
	local w, _, sim = world(Sim)
	local bad = {}
	for _, model in sim.workspace.Map.Nature:GetChildren() do
		local low, base = math.huge, nil
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part.Position.Y - part.Size.Y / 2 < low then
				low, base = part.Position.Y - part.Size.Y / 2, part
			end
		end
		if base then
			local top = 0
			for _, iv in w:Column(base.Position.X, base.Position.Z, 0) do
				if iv[3] and (iv[3].Name == "Hill" or iv[3].Name == "Ground") then
					top = math.max(top, iv[2])
				end
			end
			if low > top + 1.5 then
				table.insert(bad, `{model.Name} floats {low - top} studs above the ground at {base.Position}`)
			end
		end
	end
	fail(bad, "floating plants")
end

tests["portals: walk through, arrive on the other side, guidance leads there first"] = function(Sim)
	local V3 = require("@lune/roblox").Vector3
	local sim = Sim.new()
	sim:StartServer()
	local player = sim:AddPlayer("Lea", 502)
	local client = sim:StartClient(player)
	local Layout = sim:Require("Shared.Config.WorldLayout")
	local root = player.Character.HumanoidRootPart
	local function near(cf)
		return (root.Position - cf.Position).Magnitude < 8
	end
	sim:MoveTo(player, Layout.HomeSpawn.Position)
	sim:Advance(3)
	assert(near(Layout.HomeSpawn), "teleported without a portal")
	local Waypoint = client.Require("Controllers.WaypointController")
	local school = Layout.Areas.school.Center
	Waypoint.Show(school, "Schule")
	sim:Advance(0.2)
	local anchor = sim.workspace.Waypoint.Anchor
	assert((anchor.Position - Layout.Portals[2].Position).Magnitude < 1, "guidance ignores the portal")
	sim:MoveTo(player, Layout.Portals[2].Position + V3.new(0, 3, 0))
	sim:Advance(0.4)
	assert(player:GetAttribute("HouseTravel") == Layout.Portals[2].Text, "no loading screen")
	sim:Advance(4)
	assert(near(Layout.Spawn) and player:GetAttribute("HouseTravel") == nil, tostring(root.Position))
	assert((anchor.Position - school).Magnitude < 1, "guidance still points to the portal")
	sim:MoveTo(player, Layout.Portals[1].Position + V3.new(0, 3, 0))
	sim:Advance(4)
	assert(near(Layout.HomeSpawn), "no way back")
	-- falling out of the world or being stuck leads back to the same side
	sim:MoveTo(player, V3.new(20, -80, 3000))
	sim:Advance(1)
	assert(near(Layout.HomeSpawn), "rescued to the wrong side")
	sim:AssertClean()
end

tests["clock: 16 minute days, continuous"] = function(Sim)
	local _, layout = world(Sim)
	local last = layout.ClockTime(0)
	for t = 1, 2 * layout.DayLength do
		local clock = layout.ClockTime(t)
		assert(clock >= 0 and clock < 24)
		local d = (clock - last) % 24
		assert(d > 0 and d < 0.1, `jump of {d} at {t}`)
		last = clock
	end
	assert(math.abs(layout.ClockTime(100) - layout.ClockTime(100 + layout.DayLength)) < 1e-6)
	assert(layout.IsNight(0) and layout.IsNight(22) and not layout.IsNight(12))
end

local function secretParts(sim)
	local out = {}
	for _, part in interacts(sim) do
		if part:GetAttribute("InteractType") == "Secret" then
			out[part:GetAttribute("InteractId")] = part
		end
	end
	return out
end

tests["secrets: once per player, bonus once, survive a rejoin"] = function(Sim)
	local sim = Sim.new()
	sim:StartServer()
	local Secrets = sim:Require("Shared.Config.Secrets")
	local Data = sim:Require("Services.DataService")
	local parts = secretParts(sim)
	local player = sim:AddPlayer("Mia", 601)
	local other = sim:AddPlayer("Tom", 602)
	sim:Advance(2)
	local log = sim:Record(player)
	local found = {}
	sim:Require("Bus").On("SecretFound", function(who, info)
		local key = `{who.Name}/{info.SecretId}`
		found[key] = (found[key] or 0) + 1
	end)
	local function use(who, part)
		sim:Advance(0.5)
		part.InteractPrompt.Triggered:Fire(who)
		sim:Advance(0)
	end
	local ids = {}
	for id in Secrets.List do
		table.insert(ids, id)
		assert(parts[id], "no crystal for " .. id)
	end
	table.sort(ids)
	assert(#ids >= 15)

	-- too far away: nothing happens
	sim:MoveTo(player, parts[ids[1]].Position + parts[ids[1]].Position.Unit * 60)
	use(player, parts[ids[1]])
	assert(next(found) == nil, "collected from far away")

	local data = Data.Get(player)
	local gems = data.Gems
	local expected = Secrets.AllReward.Gems or 0
	for _, id in ids do
		expected += Secrets.List[id].Reward.Gems or 0
		sim:MoveTo(player, parts[id].Position)
		use(player, parts[id])
		use(player, parts[id])
		assert(data.Flags[Secrets.Flag(id)] == true, id)
	end
	for _, id in ids do
		assert(found["Mia/" .. id] == 1, `{id} fired {found["Mia/" .. id]} times`)
	end
	assert(data.Flags[Secrets.AllFlag] == true)
	assert(data.Gems - gems >= expected, `gems {data.Gems - gems} < {expected}`)
	local count, total = sim:Require("Services.SecretService").Count(player)
	assert(count == total and total == #ids)
	local shown = 0
	for _, entry in log do
		if entry.Name == "World_SecretFound" then
			shown += 1
		end
	end
	assert(shown == #ids, `{shown} client events`)

	-- independent for other players
	sim:MoveTo(other, parts[ids[1]].Position)
	use(other, parts[ids[1]])
	assert(found["Tom/" .. ids[1]] == 1)

	sim:RemovePlayer(player)
	sim:Advance(10)
	player = sim:AddPlayer("Mia", 601)
	sim:Advance(2)
	local before = Data.Get(player).Gems
	sim:MoveTo(player, parts[ids[3]].Position)
	use(player, parts[ids[3]])
	assert(found["Mia/" .. ids[3]] == 1 and Data.Get(player).Gems == before, "secret paid again after rejoin")
	sim:AssertClean()
end

tests["rescue from the void and unstuck"] = function(Sim)
	local sim = Sim.new()
	sim:StartServer()
	local layout = sim:Require("Shared.Config.WorldLayout")
	local player = sim:AddPlayer("Lea", 603)
	sim:Advance(2)
	local V = require("@lune/roblox").Vector3
	local function distance()
		return (player.Character.HumanoidRootPart.Position - layout.Spawn.Position).Magnitude
	end
	sim:MoveTo(player, V.new(400, -30, 0))
	sim:Advance(2)
	assert(distance() > 300, "moved although only below the ground")
	sim:MoveTo(player, V.new(400, -80, 0))
	sim:Advance(1.5)
	assert(distance() < 6, "not rescued")
	sim:MoveTo(player, V.new(300, 5, 300))
	assert(sim:Call(player, "World_Unstuck") == true and distance() < 6)
	sim:MoveTo(player, V.new(300, 5, 300))
	sim:Call(player, "World_Unstuck")
	assert(distance() > 100, "rate limit missing")
	sim:AssertClean()
end

tests["client: day, night, areas and low detail"] = function(Sim)
	local sim = Sim.new()
	sim:StartServer()
	local layout = sim:Require("Shared.Config.WorldLayout")
	local secrets = sim:Require("Shared.Config.Secrets")
	local player = sim:AddPlayer("Kim", 604)
	local client = sim:StartClient(player)
	sim:Advance(2)
	local ambience = client.Require("Controllers.AmbienceController")
	local npcs = client.Require("Controllers.NpcController")
	local V, CF = require("@lune/roblox").Vector3, require("@lune/roblox").CFrame
	local camera = sim.workspace.CurrentCamera
	local function go(position)
		sim:MoveTo(player, position)
		camera.CFrame = CF.new(position + V.new(0, 6, 10))
		sim:Advance(1.2, 1 / 20)
	end
	go(V.new(0, 4, 30))
	local total, visible = npcs.Count()
	assert(total >= 30 and visible >= 4, `{visible}/{total} characters`)
	go(layout.Areas.forest.Center + V.new(0, 4, 0))
	assert(ambience.State().Mood == "forest")
	go(layout.Areas.cave.Center + V.new(0, 4, 0))
	assert(ambience.State().Mood == "cave")
	go(layout.InteriorOrigin(1).Position + V.new(0, 4, 0))
	assert(ambience.State().Mood == "interior")
	assert(select(2, npcs.Count()) == 0, "characters rendered while nobody is near")
	-- one whole day
	local seen = {}
	go(V.new(0, 4, 30))
	for _ = 1, 32 do
		sim:Advance(30, 0.5)
		seen[ambience.State().Night] = true
	end
	assert(seen[true] and seen[false], "no day/night change")
	-- low detail in both directions
	local ok = sim:Call(player, "Settings_Set", "LowDetail", true)
	assert(ok, "Settings_Set")
	sim:Advance(1)
	assert(ambience.State().LowDetail == true)
	sim:Advance(2)
	sim:Call(player, "Settings_Set", "LowDetail", false)
	sim:Advance(1)
	assert(ambience.State().LowDetail == false)
	-- a collected crystal disappears for this player
	local part = secretParts(sim).stage
	go(secrets.List.stage.Position)
	part.InteractPrompt.Triggered:Fire(player)
	sim:Advance(1)
	assert(part.InteractPrompt.Enabled == false, "crystal still usable")
	sim:AssertClean()
end

tests["map file: complete, and an existing map is never rebuilt"] = function(Sim)
	local _, layout, sim = world(Sim)
	local map = MAP_FILE
	assert(map.Name == "Map" and PLACE.tree.Workspace.Map["$path"] == "map/Map.rbxm")
	for id in layout.Areas do
		assert(map.Zones["Zone_" .. id]:GetAttribute("ZoneId") == id, id)
	end
	local moving, kinds = 0, {}
	for _, d in map:GetDescendants() do
		assert(not d:IsA("ProximityPrompt"), "InteractionService ignores parts that already have a prompt")
		if d:HasTag("Moving") then
			moving += 1
			assert(d.PrimaryPart, d.Name .. " turns around the wrong point")
		elseif d:HasTag("Interact") then
			kinds[d:GetAttribute("InteractType")] = true
		elseif d:IsA("SpawnLocation") then
			kinds.Spawn = true
		end
	end
	assert(moving > 0 and kinds.Menu and kinds.Need and kinds.Secret and kinds.Spawn)

	local other = Sim.new()
	local mine = other._create("Folder")
	mine.Name = "Map"
	mine.Parent = other.workspace
	other:Require("Services.WorldService").Init()
	assert(other.workspace.Map == mine and #mine:GetChildren() == 0, "edits from Studio were replaced")
end

tests["streaming: little is loaded around a phone player, hills and ground always"] = function(Sim)
	local _, layout, sim = world(Sim)
	local settings = PLACE.tree.Workspace["$properties"]
	assert(settings.StreamingEnabled and settings.StreamOutBehavior == "Opportunistic")
	local map = sim.workspace.Map
	local land = map.Land
	assert(land.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Persistent)
	local always, parts = 0, {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			if d:IsDescendantOf(land) then
				always += 1
			else
				table.insert(parts, d)
			end
		end
	end
	for name, area in layout.Areas do
		local count = always
		for _, part in parts do
			if (part.Position - area.Center).Magnitude - part.Size.Magnitude / 2 < settings.StreamingTargetRadius then
				count += 1
			end
		end
		assert(count <= 12500, `{name}: {count} parts`)
	end
end

return tests
