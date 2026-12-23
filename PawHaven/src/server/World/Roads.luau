--!strict
-- Asphalt, sidewalks, markings, crossings, lamps, traffic lights and signposts from WorldLayout.Roads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)

local C, Mat = Kit.C, Enum.Material
local ROAD_Y, WALK_Y = WorldLayout.RoadHeight, WorldLayout.WalkHeight

local Roads = {}

type Span = { number }

-- [from, to] minus all holes
local function subtract(from: number, to: number, holes: { Span }): { Span }
	table.sort(holes, function(a: Span, b: Span)
		return a[1] < b[1]
	end)
	local out: { Span } = {}
	local cursor = from
	for _, hole in holes do
		if hole[1] > cursor then
			table.insert(out, { cursor, math.min(hole[1], to) })
		end
		cursor = math.max(cursor, hole[2])
		if cursor >= to then
			break
		end
	end
	if cursor < to then
		table.insert(out, { cursor, to })
	end
	local solid: { Span } = {}
	for _, span in out do
		if span[2] - span[1] > 0.1 then
			table.insert(solid, span)
		end
	end
	return solid
end

-- Zebra crossings: position on the road and direction in which the road runs.
local CROSSINGS = {
	{ -105, -50, "Z" }, { -105, 50, "Z" }, { -105, 0, "Z" }, { 105, -50, "Z" }, { 105, 50, "Z" },
	{ -40, -120, "X" }, { 40, -120, "X" }, { -150, -120, "X" }, { 150, -120, "X" }, { 0, -265, "X" },
	{ -40, 115, "X" }, { 40, 115, "X" }, { -76, -200, "Z" }, { 76, -200, "Z" }, { 215, 30, "Z" }, { 215, -100, "Z" },
	{ -30, 3000, "X" }, { 30, 3000, "X" }, { -290, 3000, "X" }, { 290, 3000, "X" }, { -30, 385, "X" }, { 30, 385, "X" },
	{ -264, -80, "Z" }, { 305, -120, "X" },
}

-- Junctions with traffic lights: x, z and half extents of the asphalt.
local JUNCTIONS = {
	{ -105, -120, 10, 12 }, { 105, -120, 10, 12 }, { -105, 115, 10, 12 }, { 105, 115, 10, 12 },
	{ 215, -120, 10, 12 },
}

local function clearOfRoads(x: number, z: number, margin: number): boolean
	for _, road in WorldLayout.Roads do
		local along, across = if road.Axis == "X" then x else z, if road.Axis == "X" then z else x
		if math.abs(across - road.At) < road.Width / 2 + margin and along > road.From - margin and along < road.To + margin then
			return false
		end
	end
	return true
end
Roads.ClearOfRoads = clearOfRoads

function Roads.Build(map: Kit.Kit)
	local surface = map:Sub("Roads")
	local lamps = map:Sub("StreetLamps")

	for _, road in WorldLayout.Roads do
		local isX = road.Axis == "X"
		local half = road.Width / 2
		local asphaltHoles: { Span } = {}
		local walkHoles: { [number]: { Span } } = { [-1] = {}, [1] = {} }
		local dashHoles: { Span } = {}
		for _, other in WorldLayout.Roads do
			if other.Axis ~= road.Axis and other.At >= road.From - 1 and other.At <= road.To + 1 then
				local oh = other.Width / 2
				local touches = road.At >= other.From - half and road.At <= other.To + half
				if touches then
					table.insert(dashHoles, { other.At - oh - 7, other.At + oh + 7 })
					if not isX then
						-- X roads own the junction
						table.insert(asphaltHoles, { other.At - oh, other.At + oh })
					end
				end
				for _, side in { -1, 1 } do
					local lane = road.At + side * (half + road.Walk / 2)
					if isX then
						if lane >= other.From and lane <= other.To then
							table.insert(walkHoles[side], { other.At - oh, other.At + oh })
						end
					elseif lane >= other.From - 1 and lane <= other.To + 1 then
						table.insert(walkHoles[side], { other.At - oh - other.Walk, other.At + oh + other.Walk })
					end
				end
			end
		end

		local function slab(span: Span, across: number, width: number, height: number, color: Color3, material: Enum.Material, name: string)
			local mid, length = (span[1] + span[2]) / 2, span[2] - span[1]
			if isX then
				surface:Box(mid, -1, across, length, 1 + height, width, color, material, { Name = name, Shadow = false })
			else
				surface:Box(across, -1, mid, width, 1 + height, length, color, material, { Name = name, Shadow = false })
			end
		end

		for _, span in subtract(road.From, road.To, asphaltHoles) do
			slab(span, road.At, road.Width, ROAD_Y, C.Asphalt, Mat.Asphalt, "Road")
		end
		for _, side in { -1, 1 } do
			local lane = road.At + side * (half + road.Walk / 2)
			for _, span in subtract(road.From, road.To, walkHoles[side]) do
				slab(span, lane, road.Walk, WALK_Y, C.Walk, Mat.Concrete, "Sidewalk")
				-- street lamps on the outer edge, alternating sides
				local step = 72
				local offset = if side == 1 then step / 2 else 0
				local at = math.ceil((span[1] + 6 - offset) / step) * step + offset
				while at <= span[2] - 6 do
					local edge = road.At + side * (half + road.Walk - 0.9)
					lamps:StreetLamp(if isX then at else edge, if isX then edge else at, WALK_Y)
					at += step
				end
			end
		end
		for _, crossing in CROSSINGS do
			local along, across = if isX then crossing[1] :: number else crossing[2] :: number, if isX then crossing[2] else crossing[1]
			if crossing[3] == road.Axis and across == road.At and along > road.From and along < road.To then
				table.insert(dashHoles, { along - 7, along + 7 })
				local count = math.floor(road.Width / 3)
				for i = 1, count do
					local offset = (i - (count + 1) / 2) * 3
					local x, z = if isX then along else road.At + offset, if isX then road.At + offset else along
					surface:Box(x, ROAD_Y - 0.1, z, if isX then 7 else 1.6, 0.14, if isX then 1.6 else 7, C.White, nil, { Name = "Zebra", Ghost = true })
				end
			end
		end
		for _, span in subtract(road.From + 4, road.To - 4, dashHoles) do
			local count = math.floor((span[2] - span[1] + 10) / 18)
			for i = 1, count do
				local at = (span[1] + span[2]) / 2 + (i - (count + 1) / 2) * 18
				local x, z = if isX then at else road.At, if isX then road.At else at
				surface:Box(x, ROAD_Y - 0.1, z, if isX then 7 else 0.5, 0.13, if isX then 0.5 else 7, C.Cream, nil, { Name = "Dash", Ghost = true })
			end
		end
	end

	-- outer edge of the four L-shaped corners and of the open ends
	for _, cap in { { 275, 115, 36 }, { -275, 385, 32 }, { 275, 385, 32 }, { -275, 115, 36 }, { -275, -120, 36 } } do
		surface:Box(cap[1], -1, cap[2], 6, 1 + WALK_Y, cap[3], C.Walk, Mat.Concrete, { Name = "Sidewalk", Shadow = false })
	end
	-- turning circles at both ends of the residential street
	local homeZ = WorldLayout.HomeCenter.Z
	for _, side in { -1, 1 } do
		local x = 362 * side
		surface:Cyl(x, -1, homeZ, 22, 1 + WALK_Y - 0.02, C.Walk, Mat.Concrete, { Name = "Sidewalk", Shadow = false })
		surface:Cyl(x, -1, homeZ, 17, 1 + WALK_Y + 0.01, C.Asphalt, Mat.Asphalt, { Name = "Road", Shadow = false })
		surface:Cyl(x, 0, homeZ, 6, 1.2, C.Stone, Mat.Cobblestone, { Shadow = false })
		surface:Cyl(x, 0, homeZ, 5.4, 1.5, C.LeafDark, Mat.Grass, { Shadow = false })
		surface:Tree(x, homeZ, 1.3, Random.new(77 + side), Kit.Tints.Cherry, 1.4)
	end

	-- traffic lights on two opposite corners
	local lights = map:Sub("TrafficLights")
	for _, j in JUNCTIONS do
		for _, side in { -1, 1 } do
			local x, z = j[1] + side * (j[3] + 1.4), j[2] + side * (j[4] + 1.4)
			local model = lights:Sub("TrafficLight", CFrame.new(x, WALK_Y, z) * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0))
			model:Cyl(0, 0, 0, 0.3, 9, C.Metal, Mat.Metal, { Shadow = false })
			model:Box(0, 8.4, 0, 1.5, 4.2, 1.3, C.Dark)
			for i, light in { { "Red", C.Red }, { "Yellow", C.Yellow }, { "Green", C.LeafLight } } do
				model:Ball(0, 11.6 - i * 0.02 - (i - 1) * 1.3 - 0.4, 0.55, 1, light[2] :: Color3, nil, { Name = light[1] :: string, Ghost = true })
			end
			local instance = model.Parent
			instance:SetAttribute("Offset", (math.abs(j[1]) + math.abs(j[2])) % 12)
			instance:AddTag("TrafficLight")
		end
	end

	local posts = map:Sub("Signposts")
	local A = WorldLayout.Areas
	for _, post in {
		{ 87, -95, { "plaza", "school", "hospital", "playground" } },
		{ -87, 93.5, { "plaza", "residential", "beach", "furnitureshop" } },
		{ 87, 93.5, { "market", "dealership", "residential", "beach" } },
		{ -61, -248, { "park", "camping", "school", "playground" } },
		{ 61, -248, { "park", "cave", "hospital", "sports" } },
		{ -246, -100, { "forest", "camping", "eggshop", "lab" } },
		{ 232, -100, { "farm", "sports", "dealership", "hospital" } },
		{ 13.5, 366, { "beach", "residential", "plaza" } },
	} do
		local entries = {}
		for _, id in post[3] :: { string } do
			table.insert(entries, { Text = A[id].Icon .. " " .. A[id].Name, To = if id == "residential" then WorldLayout.Portals[1].Position else A[id].Center })
		end
		posts:Signpost(post[1] :: number, post[2] :: number, entries)
	end
	-- street names
	for i, road in WorldLayout.Roads do
		if road.To - road.From > 100 then
			local at = road.From + math.min(60, (road.To - road.From) * 0.25)
			local edge = road.At - road.Width / 2 - road.Walk - 0.8
			local x, z = if road.Axis == "X" then at else edge, if road.Axis == "X" then edge else at
			if clearOfRoads(x, z, 5) then
				posts:Cyl(x, 0, z, 0.2, 8, C.Metal, Mat.Metal, { Shadow = false })
				posts:Sign(road.Name, x, 7.4, z, 6, 1.3, if road.Axis == "X" then 0 else 90, C.Teal, C.White, true)
			end
		end
	end
end

return Roads
