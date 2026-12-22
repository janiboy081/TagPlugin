--!strict
--[[
	Placement rules for furniture. Pure functions, used by the client (ghost preview) and the server (truth).

	Coordinates are relative to the centre of the interior floor. X/Z = centre of the piece, Y = its underside,
	R = rotation around Y in degrees. The front of a piece is -Z, its back +Z. The entrance is in the middle
	of the +Z wall. Wall pieces have their back on a wall, so R decides which wall they hang on.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Types = require(ReplicatedStorage.Shared.Types)

export type Placed = Types.PlacedFurniture

local Rules = {}

Rules.GRID = 0.5
Rules.ROTATION_STEP = 15
Rules.DOOR_WIDTH = 5
Rules.DOOR_HEIGHT = 9
-- area in front of the entrance that must stay free (visitors arrive here)
Rules.ENTRY_WIDTH = 8
Rules.ENTRY_DEPTH = 7

local EPSILON = 0.02

local function snap(value: number, step: number): number
	return (math.floor(value / step + 0.5) * step) :: number
end

-- Half size of the axis-aligned box around the rotated footprint.
local function extents(size: Vector3, r: number): (number, number)
	local c, s = math.abs(math.cos(math.rad(r))), math.abs(math.sin(math.rad(r)))
	return (c * size.X + s * size.Z) / 2, (s * size.X + c * size.Z) / 2
end

-- Rounds to the grid; wall pieces are pushed exactly onto the wall behind them.
function Rules.Normalize(houseId: string, furnitureId: string, x: number, y: number, z: number, r: number): Placed
	local size = Furniture[furnitureId].Size
	local room = Houses[houseId].InteriorSize
	x = snap(x, Rules.GRID)
	z = snap(z, Rules.GRID)
	if Furniture[furnitureId].Surface ~= "Wall" then
		return { Id = furnitureId, X = x, Y = 0, Z = z, R = snap(r, Rules.ROTATION_STEP) % 360 }
	end
	r = snap(r, 90) % 360
	if r == 0 then
		z = room.Z / 2 - size.Z / 2
	elseif r == 90 then
		x = room.X / 2 - size.Z / 2
	elseif r == 180 then
		z = -room.Z / 2 + size.Z / 2
	else
		x = -room.X / 2 + size.Z / 2
	end
	return { Id = furnitureId, X = x, Y = snap(y, Rules.GRID), Z = z, R = r }
end

-- Moves a piece into the room (keeps the grid).
function Rules.Clamp(houseId: string, p: Placed): Placed
	local size = Furniture[p.Id].Size
	local room = Houses[houseId].InteriorSize
	local ex, ez = extents(size, p.R)
	local function limit(value: number, half: number, extent: number): number
		local max: number = math.floor((half - extent + EPSILON) / Rules.GRID) * Rules.GRID
		return math.clamp(value, -math.max(max, 0), math.max(max, 0))
	end
	local maxY = math.max(0, math.floor((room.Y - size.Y) / Rules.GRID) * Rules.GRID)
	return Rules.Normalize(
		houseId,
		p.Id,
		limit(p.X, room.X / 2, ex),
		math.clamp(p.Y, 0, maxY),
		limit(p.Z, room.Z / 2, ez),
		p.R
	)
end

-- Separating axis test for two rotated rectangles on the floor. Touching edges do not count as overlap.
local function footprintsOverlap(a: Placed, b: Placed): boolean
	local sa, sb = Furniture[a.Id].Size, Furniture[b.Id].Size
	local dx, dz = b.X - a.X, b.Z - a.Z
	local ca, na = math.cos(math.rad(a.R)), math.sin(math.rad(a.R))
	local cb, nb = math.cos(math.rad(b.R)), math.sin(math.rad(b.R))
	-- local X axis = (cos, -sin), local Z axis = (sin, cos) in (x, z)
	local function separated(ux: number, uz: number): boolean
		local ra = (sa.X * math.abs(ca * ux - na * uz) + sa.Z * math.abs(na * ux + ca * uz)) / 2
		local rb = (sb.X * math.abs(cb * ux - nb * uz) + sb.Z * math.abs(nb * ux + cb * uz)) / 2
		return math.abs(dx * ux + dz * uz) >= ra + rb - EPSILON
	end
	return not (separated(ca, -na) or separated(na, ca) or separated(cb, -nb) or separated(nb, cb))
end

function Rules.Overlaps(a: Placed, b: Placed): boolean
	local da, db = Furniture[a.Id], Furniture[b.Id]
	-- rugs only collide with other rugs
	if (da.Surface == "Rug") ~= (db.Surface == "Rug") then
		return false
	end
	if a.Y + da.Size.Y <= b.Y + EPSILON or b.Y + db.Size.Y <= a.Y + EPSILON then
		return false
	end
	return footprintsOverlap(a, b)
end

--[[
	Checks a normalized placement. placed = everything already in the house, ignoreId = the piece being moved.
	Returns (ok, German reason).
]]
function Rules.Check(houseId: string, placed: { [string]: Placed }, p: Placed, ignoreId: string?): (boolean, string?)
	local house, def = Houses[houseId], Furniture[p.Id]
	if not house or not def then
		return false, "Dieses Möbelstück gibt es nicht."
	end
	local room, size = house.InteriorSize, def.Size
	local ex, ez = extents(size, p.R)
	if
		math.abs(p.X) + ex > room.X / 2 + EPSILON
		or math.abs(p.Z) + ez > room.Z / 2 + EPSILON
		or p.Y < 0
		or p.Y + size.Y > room.Y + EPSILON
	then
		return false, "Das passt nicht in den Raum."
	end
	if def.Surface == "Wall" then
		if p.R == 0 and math.abs(p.X) < (Rules.DOOR_WIDTH + size.X) / 2 and p.Y < Rules.DOOR_HEIGHT then
			return false, "Hier ist die Tür."
		end
	elseif def.Surface == "Floor" then
		if math.abs(p.X) - ex < Rules.ENTRY_WIDTH / 2 and p.Z + ez > room.Z / 2 - Rules.ENTRY_DEPTH then
			return false, "Der Eingang muss frei bleiben."
		end
	end
	local count = 0
	for id, other in placed do
		count += 1
		if id ~= ignoreId and Furniture[other.Id] and Rules.Overlaps(p, other) then
			return false, `Hier steht schon etwas: {Furniture[other.Id].Name}.`
		end
	end
	if not ignoreId and count >= house.FurnitureLimit then
		return false, `Dein Haus ist voll ({house.FurnitureLimit} Möbel).`
	end
	return true, nil
end

-- World position of the model centre (= CFrame of its invisible root part).
function Rules.ToWorld(origin: CFrame, p: Placed): CFrame
	local height = Furniture[p.Id].Size.Y
	return origin * CFrame.new(p.X, p.Y + height / 2, p.Z) * CFrame.Angles(0, math.rad(p.R), 0)
end

--[[
	Where a piece lands when the player points with a ray (room coordinates). Always inside the room.
	Independent of physics, so furniture and characters in between do not disturb.
]]
function Rules.FromRay(houseId: string, furnitureId: string, from: Vector3, direction: Vector3, r: number): Placed
	local def, room = Furniture[furnitureId], Houses[houseId].InteriorSize
	local hx, hz = room.X / 2, room.Z / 2
	-- distance to the wall the ray leaves the room through
	local tx = if math.abs(direction.X) > 1e-4 then ((if direction.X > 0 then hx else -hx) - from.X) / direction.X else math.huge
	local tz = if math.abs(direction.Z) > 1e-4 then ((if direction.Z > 0 then hz else -hz) - from.Z) / direction.Z else math.huge
	local t = math.max(0, math.min(tx, tz))
	if t == math.huge then
		t = 0
	end
	if def.Surface == "Wall" then
		if tx < tz then
			r = if direction.X > 0 then 90 else 270
		else
			r = if direction.Z > 0 then 0 else 180
		end
	elseif direction.Y < -1e-4 then
		t = math.min(t, math.max(0, -from.Y / direction.Y))
	end
	local hit = from + direction * t
	return Rules.Clamp(houseId, Rules.Normalize(houseId, furnitureId, hit.X, hit.Y - def.Size.Y / 2, hit.Z, r))
end

-- Id of the placed piece that a ray (room coordinates) hits first.
function Rules.Pick(placed: { [string]: Placed }, from: Vector3, direction: Vector3): string?
	local best: string? = nil
	local bestT: number = math.huge
	for id, p in placed do
		local def = Furniture[p.Id]
		if def then
			local cf = Rules.ToWorld(CFrame.identity, p)
			local o, d = cf:PointToObjectSpace(from), cf:VectorToObjectSpace(direction)
			local near: number = 0
			local far: number = math.huge
			for _, axis in { { o.X, d.X, def.Size.X }, { o.Y, d.Y, def.Size.Y }, { o.Z, d.Z, def.Size.Z } } do
				local half = axis[3] / 2 + 0.05
				if math.abs(axis[2]) < 1e-6 then
					if math.abs(axis[1]) > half then
						near = math.huge
					end
				else
					local t1, t2 = (-half - axis[1]) / axis[2], (half - axis[1]) / axis[2]
					near = math.max(near, math.min(t1, t2))
					far = math.min(far, math.max(t1, t2))
				end
			end
			-- near = 0: the camera is inside of the box, the player cannot mean this piece
			if near > 0 and near <= far and near < bestT then
				best = id
				bestT = near
			end
		end
	end
	return best
end

return Rules
