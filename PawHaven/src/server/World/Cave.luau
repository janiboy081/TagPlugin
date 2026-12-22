--!strict
-- Crystal cave: a hollow terrain mountain, entrance tunnel in the south, glowing crystals inside.
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material
local v2, v3 = Vector2.new, Vector3.new

local Cave = {}

local X, Z = 460, -384
local GLOW = {
	Color3.fromRGB(96, 220, 255), Color3.fromRGB(190, 130, 255), Color3.fromRGB(255, 130, 220), Color3.fromRGB(120, 255, 210),
}

local function cluster(c: Kit.Kit, x: number, z: number, size: number, rng: Random, light: boolean)
	local color = GLOW[rng:NextInteger(1, #GLOW)]
	for i = 1, 3 do
		local tall = size * (if i == 1 then 1 else rng:NextNumber(0.45, 0.7))
		local spread = if i == 1 then 0 else size * 0.24
		local a = i * 2.3 + x
		local part = c:Box(x + math.cos(a) * spread, -0.6, z + math.sin(a) * spread, size * 0.22, tall, size * 0.22, color, Mat.Neon, {
			Rot = CFrame.Angles(math.cos(a) * 0.3 * (i - 1), a, math.sin(a) * 0.3 * (i - 1)),
			T = 0.1, Ghost = i > 1, Shadow = false,
		})
		if i == 1 and light then
			Kit.MakeLamp(part, 28, 1.6, true, color)
		end
	end
end

local function dome(x: number, z: number, cx: number, cy: number, cz: number, radius: number): number?
	local d2 = (x - cx) ^ 2 + (z - cz) ^ 2
	return if d2 < radius ^ 2 then cy + math.sqrt(radius ^ 2 - d2) else nil
end

-- Studded blocks over the smooth terrain: one column per cell, open where chamber, niche and tunnel are.
local function shell(c: Kit.Kit)
	local CELL = 8
	local rock = Color3.fromRGB(140, 134, 152)
	for ix = -11, 11 do
		for iz = -10, 9 do
			local x, z = X + ix * CELL, Z + iz * CELL
			local top = math.max(dome(x, z, X, 0, Z, 68) or 0, dome(x, z, X - 34, -8, Z - 26, 46) or 0, dome(x, z, X + 30, -8, Z - 22, 48) or 0)
			if top > 1 then
				top = math.ceil((top + 2) / 4) * 4
				local low = -2
				for _, hollow in { { X, 6, Z - 6, 42 }, { X + 40, 4, Z, 16 } } do
					-- 6 = half the diagonal of a cell
					local d = math.max(0, math.sqrt((x - hollow[1]) ^ 2 + (z - hollow[3]) ^ 2) - 6)
					if d < hollow[4] then
						low = math.max(low, math.ceil(hollow[2] + math.sqrt(hollow[4] ^ 2 - d ^ 2)) + 1)
					end
				end
				if math.abs(x - X) < 13 and z > Z + 20 then
					low = math.max(low, 17)
				end
				if top - low >= 2 then
					c:Box(x, low, z, CELL, top - low, CELL, rock:Lerp(C.White, (ix + iz) % 3 * 0.05), Mat.Slate, { Name = "Rock", Shadow = false })
				end
			end
		end
	end
end

function Cave.Build(map: Kit.Kit)
	local c = map:Sub("CrystalCave")
	local rng = Random.new(111)
	-- smooth rock behind the blocks, hollowed out
	Kit.FillBall(v3(X - 34, -8, Z - 26), 38, Mat.Rock)
	Kit.FillBall(v3(X + 30, -8, Z - 22), 40, Mat.Rock)
	Kit.FillBall(v3(X, 0, Z), 60, Mat.Rock)
	Kit.FillBall(v3(X, 6, Z - 6), 42, Mat.Air)
	Kit.FillBall(v3(X + 40, 4, Z), 16, Mat.Air)
	Kit.FillBlock(CFrame.new(X, 8, -338), v3(16, 16, 64), Mat.Air)
	local floor = Color3.fromRGB(96, 88, 124)
	c:Box(X, -1, Z - 6, 84, 1.1, 84, floor, Mat.Ground, { Name = "Floor", Shadow = false })
	c:Box(X + 49, -1, Z, 14, 1.1, 30, floor, Mat.Ground, { Name = "Floor", Shadow = false })
	c:Box(X, -1, Z + 51, 16, 1.1, 30, floor, Mat.Ground, { Name = "Floor", Shadow = false })
	shell(c)

	c:Path({ v2(462, -274), v2(460, -292), v2(460, -316) }, 9, C.Dirt, Mat.Ground, 0.2)
	-- entrance: rock gate with vines and crystals
	for _, side in { -1, 1 } do
		c:Box(X + side * 11, -2, -314, 7, 18, 8, C.Rock, Mat.Slate, { Rot = CFrame.Angles(0.05, side * 0.2, side * 0.08) })
		c:Box(X + side * 16, -2, -318, 8, 11, 9, C.Rock, Mat.Slate, { Rot = CFrame.Angles(0, side * 0.5, side * 0.12) })
		cluster(c, X + side * 9, -306, 5, rng, true)
	end
	c:Box(X, 13.4, -315, 30, 6, 9, C.Rock, Mat.Slate, { Rot = CFrame.Angles(0.08, 0, 0.03) })
	c:Sign("💎 Kristallhöhle", X, 14.6, -309.8, 16, 2.8, 180, C.Dark, GLOW[1])
	for i = 1, 6 do
		c:Box(X - 7.5 + i * 2.2, 11.4 - i % 3 * 1.4, -310.4, 0.5, 2.4 + i % 3 * 1.4, 0.4, C.LeafDark, Mat.Grass, { Ghost = true })
	end
	for i = 1, 3 do -- lanterns in the tunnel
		local lamp = c:Ball(X + (if i % 2 == 0 then 6.4 else -6.4), 5, -322 - i * 11, 1.3, C.Glow, Mat.Neon, { Ghost = true })
		Kit.MakeLamp(lamp, 18, 1.2, true)
	end

	-- crystal ring along the chamber wall, bigger ones carry light
	for i = 1, 22 do
		local a = i / 22 * math.pi * 2
		local x, z = X + math.cos(a) * 36, Z - 6 + math.sin(a) * 36
		local inTunnel = z > Z + 20 and math.abs(x - X) < 13
		local inNiche = x > X + 26 and math.abs(z - Z) < 12
		if not inTunnel and not inNiche then
			cluster(c, x, z, rng:NextNumber(4, 10), rng, i % 3 == 0)
		end
	end
	-- ceiling crystals
	for i = 1, 12 do
		local a, r = i * 2.4, 5 + i * 1.6
		local y = 6 + math.sqrt(42 ^ 2 - r ^ 2) - 5
		c:Box(X + math.cos(a) * r, y - 2, Z - 6 + math.sin(a) * r, 1.4, 7, 1.4, GLOW[i % 4 + 1], Mat.Neon, { Rot = CFrame.Angles(0.15, a, 0.12), Ghost = true, Shadow = false })
	end
	-- the heart of the mountain: giant geode in a glowing lake
	c:Cyl(X - 2, -0.9, Z - 8, 12, 1.15, Color3.fromRGB(70, 200, 255), Mat.Neon, { Shadow = false, T = 0.35 })
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		c:Ball(X - 2 + math.cos(a) * 12.4, -1, Z - 8 + math.sin(a) * 12.4, 2.4, C.DarkStone, Mat.Slate)
	end
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		c:Box(X - 2 + math.cos(a) * 1.6, -1, Z - 8 + math.sin(a) * 1.6, 2.4, 13 - i, 2.4, GLOW[i % 4 + 1], Mat.Neon, { Rot = CFrame.Angles(math.sin(a) * 0.35, a, -math.cos(a) * 0.35), T = 0.1, Shadow = false })
	end
	c:Fx("CaveGlow", X, 8, Z - 6, v3(60, 14, 60))
	-- dragon nest in the niche: remains of an old legend
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		if math.cos(a) > -0.6 then
			c:Box(X + 42 + math.cos(a) * 7, -0.4, Z + math.sin(a) * 7, 1.4, 1.4, 5, C.DarkWood, Mat.Wood, { Rot = CFrame.Angles(0.1, -a, 0) })
		end
	end
	c:PetSpot("owl", X - 20, 0, Z + 10, 2, 5)
	c:Npc("miner", X + 14, 0, Z + 18, 20)
	c:Box(X + 19, 0, Z + 18, 3, 2.4, 4, C.Wood, Mat.WoodPlanks)
	for i = 1, 3 do
		c:Ball(X + 18 + i * 0.6, 2.2, Z + 16 + i, 1.2, GLOW[i], Mat.Neon, { Ghost = true })
	end
end

return Cave
