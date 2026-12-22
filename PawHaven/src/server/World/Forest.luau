--!strict
-- Whispering forest: dense trees, winding path, hollow tree and a hidden fairy clearing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material
local v2, v3 = Vector2.new, Vector3.new

local Forest = {}

local PATHS = {
	{ v2(154, 0), v2(112, 0), v2(74, -12), v2(42, 14), v2(0, 0) },
	{ v2(0, 0), v2(24, -52), v2(8, -100), v2(10, -166) }, -- north: camp site
	{ v2(0, 0), v2(-14, 44), v2(26, 78), v2(26, 112), v2(-10, 140), v2(-40, 220), v2(-60, 330) }, -- south: stargazer hill
}
local CLEARING = v2(-74, -70)
local HOLLOW = v2(10, 97)
local TRAIL = { v2(-10, -14), v2(-22, -28), v2(-34, -38), v2(-46, -48), v2(-54, -58) } -- glowing mushrooms

local function distanceToSegment(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude
end

local function free(p: Vector2): boolean
	for _, path in PATHS do
		for i = 1, #path - 1 do
			if distanceToSegment(p, path[i], path[i + 1]) < 8 then
				return false
			end
		end
	end
	for i = 1, #TRAIL - 1 do
		if distanceToSegment(p, TRAIL[i], TRAIL[i + 1]) < 5 then
			return false
		end
	end
	return (p - CLEARING).Magnitude > 23 and (p - HOLLOW).Magnitude > 13 and (p - v2(62, 22)).Magnitude > 12
end

local function mushroom(f: Kit.Kit, x: number, z: number, size: number, color: Color3, glow: boolean?)
	local cap = f:Mushroom(x, z, size, color, glow)
	if glow then
		Kit.MakeLamp(cap, 12, 1, true, color)
	end
end

function Forest.Build(map: Kit.Kit)
	local c = WorldLayout.Areas.forest.Center
	local f = map:Sub("Forest", CFrame.new(c))
	local rng = Random.new(91)
	for i, path in PATHS do
		f:Path(path, 7, C.Dirt, Mat.Ground, 0.14 + i * 0.02)
	end
	f:Box(0, -1, 0, 216, 1.1, 256, Color3.fromRGB(92, 166, 84), Mat.Grass, { Name = "ForestFloor", Shadow = false })

	-- jittered grid: dense but never intersecting
	for gx = -7, 7 do
		for gz = -9, 9 do
			local p = v2(gx * 14.6 + rng:NextNumber(-4, 4), gz * 13.6 + rng:NextNumber(-3.6, 3.6))
			if math.abs(p.X) < 106 and math.abs(p.Y) < 126 and free(p) then
				local kind = rng:NextInteger(1, 10)
				if kind <= 6 then
					f:Pine(p.X, p.Y, rng:NextNumber(1.3, 2.1), rng)
				elseif kind <= 9 then
					f:Tree(p.X, p.Y, rng:NextNumber(1.2, 1.7), rng, if kind == 9 then C.LeafDark else nil)
				else
					mushroom(f, p.X, p.Y, rng:NextNumber(3, 6), if rng:NextInteger(1, 2) == 1 then C.Red else C.Purple)
				end
			end
		end
	end
	for i = 1, 26 do
		local p = v2(rng:NextNumber(-100, 100), rng:NextNumber(-120, 120))
		if free(p) then
			if i % 3 == 0 then
				mushroom(f, p.X, p.Y, rng:NextNumber(0.9, 1.8), C.Red)
			else
				f:Bush(p.X, p.Y, rng:NextNumber(2.4, 4), nil, nil, if i % 4 == 1 then C.Purple else nil)
			end
		end
	end

	for i = 1, 34 do
		local p = v2(rng:NextNumber(-100, 100), rng:NextNumber(-120, 120))
		if free(p) then
			if i % 6 == 0 then
				f:Rock(p.X, p.Y, rng:NextNumber(2.5, 4.5), true)
			elseif i % 6 == 1 then
				f:Stump(p.X, p.Y, rng:NextNumber(1.8, 3))
			elseif i % 6 == 2 then
				f:Log(p.X, p.Y, rng:NextNumber(5, 8), i * 40)
			else
				f:Grass(p.X, p.Y, rng:NextNumber(1.2, 2))
			end
		end
	end

	-- gate
	for _, z in { -7, 7 } do
		f:Box(108, 0, z, 1.8, 13, 1.8, C.DarkWood, Mat.Wood)
		f:Box(108, 0, z, 2.8, 1.4, 2.8, C.DarkWood, Mat.Wood)
	end
	f:Box(108, 13, 0, 2, 2, 18, C.DarkWood, Mat.Wood)
	f:Sign("🌲 Flüsterwald", 109.2, 12.8, 0, 14, 2.4, -90, C.LeafDark)

	for _, p in TRAIL do
		mushroom(f, p.X, p.Y, 1.6, C.Mint, true)
	end
	-- fairy clearing: stone circle around a glowing altar, open towards the trail
	f:Cyl(CLEARING.X, -1, CLEARING.Y, 19, 1.14, C.LeafLight, Mat.Grass, { Name = "Path", Shadow = false })
	f:Cyl(CLEARING.X, -1, CLEARING.Y, 7, 1.7, C.Stone, Mat.Marble, { Shadow = false })
	f:Cyl(CLEARING.X, -1, CLEARING.Y, 5, 1.76, C.Mint, Mat.Neon, { Shadow = false, Ghost = true })
	f:Cyl(CLEARING.X, -1, CLEARING.Y, 4.6, 1.85, C.White, Mat.Marble, { Shadow = false })
	for i = 1, 8 do
		local a = i / 9 * math.pi * 2 + 0.55
		local x, z = CLEARING.X + math.cos(a) * 14, CLEARING.Y + math.sin(a) * 14
		f:Box(x, -0.5, z, 2.2, rng:NextNumber(4, 7), 1.4, C.DarkStone, Mat.Slate, { Rot = CFrame.Angles(rng:NextNumber(-0.1, 0.1), -a, rng:NextNumber(-0.1, 0.1)) })
		mushroom(f, CLEARING.X + math.cos(a + 0.3) * 17, CLEARING.Y + math.sin(a + 0.3) * 17, rng:NextNumber(1, 2), Kit.Rainbow[(i - 1) % 6 + 1], i % 3 == 0)
	end
	f:Fx("FairyDust", CLEARING.X, 4, CLEARING.Y, v3(26, 7, 26))
	f:PetSpot("deer", CLEARING.X + 9, 0.14, CLEARING.Y - 4, 2, 4)

	-- hollow tree: ring of bark pieces with an opening to the east, where the path passes
	local h = f:Sub("HollowTree", CFrame.new(HOLLOW.X, 0, HOLLOW.Y))
	for i = 1, 9 do
		local a = math.rad(i * 36)
		h:Box(math.cos(a) * 6.4, -1, math.sin(a) * 6.4, 1.6, 24, 4.6, C.DarkWood:Lerp(C.Wood, i % 2 * 0.3), Mat.Wood, { Rot = CFrame.Angles(0, -a, 0) })
	end
	h:Box(6.2, 9, 0, 1.6, 14, 5.6, C.DarkWood, Mat.Wood)
	h:Cyl(0, 22, 0, 7, 1.4, C.DarkWood, Mat.Wood)
	for i, at in { { 0, 19, 0, 22 }, { 9, 18, 4, 15 }, { -9, 17, 5, 16 }, { 2, 18, -9, 14 }, { -3, 28, 2, 14 } } do
		h:Box(at[1], at[2], at[3], at[4], at[4] * 0.6, at[4], C.LeafDark:Lerp(C.Leaf, i % 3 * 0.25), nil, { Ghost = true, Shadow = i == 1, Tag = "Knobs", Name = "Leaves" })
	end
	local lantern = h:Ball(0, 8, 0, 1.4, C.Glow, Mat.Neon, { Ghost = true })
	Kit.MakeLamp(lantern, 14, 1, true)

	-- resting place with a berry bush
	f:Bench(62, 24, 0)
	f:Bush(68, 22, 5, C.LeafDark)
	for i = 1, 6 do
		f:Ball(66.4 + i % 3 * 1.6, 1 + i % 2, 19.6 + i % 2 * 0.5, 0.7, C.Purple, nil, { Ghost = true })
	end
	f:Interact("Need", "hungry", 67, 2.4, 18.6, { Prompt = "Beeren naschen", Object = "Beerenstrauch" })
	for _, at in { { 96, -8 }, { 50, 2 }, { 12, -34 }, { 0, 34 }, { 30, 70 } } do
		f:LanternPost(at[1], at[2], at[1] * 7)
	end
	f:PetSpot("fox", 88, 0, 10, 3, 5)
	f:PetSpot("owl", -8, 0, 62, 1, 5)
	f:Fx("Leaves", 20, 14, 0, v3(120, 4, 160))
	f:Fx("Fireflies", 10, 3, 20, v3(130, 6, 160))
end

return Forest
