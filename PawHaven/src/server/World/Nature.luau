--!strict
-- Loose trees, bushes and flowers on the meadows between the areas.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Kit = require(script.Parent.Kit)
local Roads = require(script.Parent.Roads)
local C = Kit.C

local Nature = {}

local TREES, BUSHES, FLOWERS = 115, 45, 65
-- more places to keep free: centre x, z, size x, z
local RESERVED = {
	{ -222, 0, 80, 180 }, { -236, -190, 40, 100 }, { 287, 78, 100, 40 }, { 460, -290, 40, 70 }, { -480, 160, 110, 230 }, { -520, 330, 60, 60 },
	{ 305, -150, 24, 40 }, { -300, -80, 70, 24 }, { -420, -230, 24, 60 }, { -330, -265, 40, 30 }, { 0, -275, 40, 20 }, { 0, 95, 220, 20 },
}

function Nature.IsFree(x: number, z: number, margin: number): boolean
	if not Roads.ClearOfRoads(x, z, margin + 6) then
		return false
	end
	for _, area in WorldLayout.Areas do
		if math.abs(x - area.Center.X) < area.Size.X / 2 + margin and math.abs(z - area.Center.Z) < area.Size.Y / 2 + margin then
			return false
		end
	end
	for _, r in RESERVED do
		if math.abs(x - r[1]) < r[3] / 2 + margin and math.abs(z - r[2]) < r[4] / 2 + margin then
			return false
		end
	end
	return z < 396
end

function Nature.Build(map: Kit.Kit)
	local n = map:Sub("Nature")
	local rng = Random.new(141)
	local placed: { Vector2 } = {}
	local function spot(margin: number, distance: number): Vector2?
		for _ = 1, 12 do
			local p = Vector2.new(rng:NextNumber(-560, 560), rng:NextNumber(-470, 396))
			if Nature.IsFree(p.X, p.Y, margin) then
				local ok = true
				for _, other in placed do
					if (other - p).Magnitude < distance then
						ok = false
						break
					end
				end
				if ok then
					table.insert(placed, p)
					return p
				end
			end
		end
		return nil
	end
	-- plants on a hill stand on the surface of the terrain
	local function ground(p: Vector2): number
		return Kit.GroundHeight(p.X, p.Y)
	end
	for i = 1, TREES do
		local p = spot(5, 14)
		if p then
			if i % 3 == 0 then
				n:Pine(p.X, p.Y, rng:NextNumber(1, 1.8), rng, ground(p))
			else
				n:Tree(p.X, p.Y, rng:NextNumber(0.9, 1.5), rng, if i % 11 == 0 then Kit.Tints.Autumn elseif i % 7 == 0 then Kit.Tints.Cherry elseif i % 13 == 0 then Kit.Tints.Lilac else nil, ground(p))
			end
		end
	end
	for i = 1, BUSHES do
		local p = spot(3, 7)
		if p then
			n:Bush(p.X, p.Y, rng:NextNumber(2.4, 4.4), nil, ground(p), if i % 3 == 0 then C.Pink elseif i % 3 == 1 then C.Purple else nil)
		end
	end
	for i = 1, FLOWERS do
		local p = spot(2, 5)
		if p then
			local y = ground(p)
			n:Flower(p.X, p.Y, rng:NextNumber(1.5, 2.3), i, y)
			n:Flower(p.X + 1.4, p.Y + 0.8, rng:NextNumber(1.1, 1.8), i + 2, y)
			if i % 2 == 0 then
				n:Grass(p.X - 1.3, p.Y + 0.6, rng:NextNumber(1, 1.7), y)
			end
		end
	end
	for index, rock in { { 380, 40 }, { -380, 110 }, { 410, 60 }, { -540, 180 }, { 560, -20 }, { 230, -340 }, { -250, -330 }, { 330, -330 } } do
		n:Rock(rock[1], rock[2], 6 + index % 3, index % 2 == 0, Kit.GroundHeight(rock[1], rock[2]))
	end
	-- small finds on the meadows
	for i = 1, 40 do
		local p = spot(6, 11)
		if p then
			local y = ground(p)
			if i % 8 == 0 then
				n:Ruin(p.X, p.Y, 9, i * 50, y)
			elseif i % 4 == 1 then
				n:Stump(p.X, p.Y, rng:NextNumber(1.8, 2.8), y)
			elseif i % 4 == 2 then
				n:Log(p.X, p.Y, rng:NextNumber(5, 8), i * 40, y)
			elseif i % 4 == 3 then
				n:Rock(p.X, p.Y, rng:NextNumber(2.4, 4.4), i % 3 == 0, y)
			else
				n:Mushroom(p.X, p.Y, rng:NextNumber(1.4, 2.8), if i % 3 == 0 then C.Purple else C.Red, false, y)
			end
		end
	end
end

return Nature
