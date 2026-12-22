--!strict
-- Shared anatomy: faces, ears, tails, wings and free-form extras. Used by all archetype modules.
local Kit = require(script.Parent.Kit)

export type Extra = {
	On: string, -- group; positions are relative to the ellipsoid of the matching anchor ("Head" or "Body")
	At: Vector3, -- in half sizes of the anchor: (0, 1, 0) = top of the head/body
	Size: Vector3,
	Color: string,
	Rot: Vector3?,
	Shape: string?,
	Pair: boolean?,
	Glow: boolean?,
	Material: Enum.Material?,
	Transparency: number?,
}
export type Anchor = { Center: Vector3, Size: Vector3 }
export type Colors = { [string]: Color3 }

local Features = {}

local v3 = Vector3.new

function Features.Color(colors: Colors, key: string?, fallback: string): Color3
	return (if key then colors[key] else nil) or colors[fallback] or colors.Body
end

-- Point on the surface of the anchor ellipsoid for normalized x/y, on the front (-Z) side.
local function front(anchor: Anchor, x: number, y: number): Vector3
	local z = math.sqrt(math.max(0, 1 - x * x - y * y))
	return anchor.Center + v3(x, y, -z) * anchor.Size / 2
end
Features.Front = front

export type Face = {
	EyeX: number?, EyeY: number?, EyeSize: number?, EyeOut: number?, -- EyeOut: studs in front of a face patch
	 EyeColor: string?, White: boolean?,
	Muzzle: Vector3?, MuzzleY: number?, MuzzleColor: string?, MuzzleGlow: boolean?,
	Nose: Vector3?, NoseColor: string?, Snout: boolean?,
	Beak: Vector3?, BeakColor: string?, Cheeks: boolean?,
}

local WHITE = Color3.new(1, 1, 1)
local PUPIL = Color3.fromRGB(30, 24, 38)
local WARM_IRIS = Color3.fromRGB(134, 92, 104)

--[[ One pair of eyes: dark glossy ball, colored iris that shines through at the bottom, one big and one small highlight.
     `at` = right eye, `size` = width, height, depth; `yaw` turns it to the side. A bright `color` becomes the iris,
     the ball itself always stays dark, so that no pet stares with empty eyes. ]]
function Features.Eyes(kit: Kit.Kit, at: Vector3, size: Vector3, yaw: number, color: Color3, glow: boolean?)
	local brightness = math.max(color.R, color.G, color.B)
	local ball = if brightness > 0.3 then color:Lerp(PUPIL, 0.88) else color
	local iris = if brightness > 0.3 then color:Lerp(WHITE, 0.15) else WARM_IRIS
	kit:Pair("Eyes", size, at, ball, { Name = "Eye", Rot = v3(0, yaw, 0) })
	for _, side in { 1, -1 } do
		local center = v3(at.X * side, at.Y, at.Z)
		local turn = CFrame.Angles(0, math.rad(yaw * side), 0)
		-- x, y in half sizes of the ball; the part is sunk into the surface
		local function dot(x: number, y: number, w: number, h: number, c: Color3, name: string, isGlow: boolean?)
			local z = math.sqrt(math.max(0, 1 - x * x - y * y))
			kit:Add("Eyes", v3(size.X * w, size.Y * h, size.Z * 0.3), center + turn * (v3(x, y, -z * 0.86) * size / 2), c, { Name = name, Rot = v3(0, yaw * side, 0), Glow = isGlow })
		end
		dot(0, -0.46, 0.66, 0.4, iris, "EyeIris", glow)
		-- both highlights sit on the same side of the pupil, like a real reflection
		dot(-0.3, 0.4, 0.4, 0.4, WHITE, "EyeShine")
		dot(0.36, -0.22, 0.18, 0.18, WHITE, "EyeShine")
	end
end

-- Big eyes, rosy cheeks, small muzzle with a smile, or a beak. Eyes go to the group "Eyes", lower jaw to "Mouth".
function Features.Face(kit: Kit.Kit, head: Anchor, face: Face, colors: Colors, parent: string?)
	local s = head.Size
	local group = parent or "Head"
	-- wide apart and low on the head: baby proportions
	local ex, ey = math.max(face.EyeX or 0.5, 0.48), (face.EyeY or 0.1) - 0.08
	local size = math.max(face.EyeSize or 0.25, 0.25) * s.Y * 1.2
	local yaw = -math.deg(math.asin(math.clamp(ex, -1, 1))) * 0.8
	local eye = front(head, ex, ey) + CFrame.Angles(0, math.rad(yaw), 0) * v3(0, 0, -(face.EyeOut or 0))
	kit:Joint("Eyes", group, v3(0, eye.Y, eye.Z))
	if face.White then
		kit:Pair("Eyes", v3(size * 1.24, size * 1.42, size * 0.5), eye, WHITE, { Name = "EyeWhite", Rot = v3(0, yaw, 0) })
		eye += v3(-0.01, 0, -size * 0.16)
	end
	Features.Eyes(kit, eye, v3(size * 0.98, size * 1.2, size * 0.5), yaw, Features.Color(colors, face.EyeColor, "Eye"))

	if face.Cheeks ~= false then
		local cheek = front(head, math.min(ex + 0.2, 0.8), ey - 0.4)
		kit:Pair(group, v3(s.Y * 0.19, s.Y * 0.11, s.Y * 0.09), cheek + v3(0, 0, -(face.EyeOut or 0) * 0.5), colors.Cheek, { Name = "Cheek", Rot = v3(0, yaw * 1.3, 0) })
	end
	if face.Muzzle then
		local m = face.Muzzle * v3(0.84, 0.82, 0.76)
		local center = front(head, 0, (face.MuzzleY or -0.32) - 0.05) + v3(0, 0, m.Z * -0.02)
		local dark = Features.Color(colors, "Dark", "Eye")
		kit:Joint("Mouth", group, center + v3(0, -m.Y * 0.1, m.Z * 0.2))
		kit:Add(group, m, center, Features.Color(colors, face.MuzzleColor, "Belly"), { Name = "Muzzle", Glow = face.MuzzleGlow })
		-- a smile: the upper half of the open mouth is covered by a lip in the color of the muzzle
		local at = center + v3(0, -m.Y * 0.2, -m.Z * 0.4)
		kit:Add("Mouth", v3(m.X * 0.46, m.Y * 0.4, m.Z * 0.2), at, colors.Mouth:Lerp(dark, 0.25), { Name = "Mouth", Rot = v3(-22, 0, 0) })
		kit:Add(group, v3(m.X * 0.56, m.Y * 0.38, m.Z * 0.24), at + v3(0, m.Y * 0.12, -m.Z * 0.012), Features.Color(colors, face.MuzzleColor, "Belly"), { Name = "Lip", Rot = v3(-14, 0, 0), Glow = face.MuzzleGlow })
		if face.Nose then
			local nose = face.Nose * 0.9
			local up = if face.Snout then 0.1 else 0.26
			kit:Add(group, nose, center + v3(0, m.Y * up, -m.Z * (if face.Snout then 0.46 else 0.43)), Features.Color(colors, face.NoseColor, "Dark"), { Name = "Nose" })
			if face.Snout then
				kit:Pair(group, nose * v3(0.2, 0.4, 0.3), center + v3(nose.X * 0.2, m.Y * 0.1, -m.Z * 0.46 - nose.Z * 0.42), Features.Color(colors, "Mouth", "Dark"), { Name = "Nostril" })
			end
		end
	elseif face.Beak then
		local b = face.Beak * v3(0.92, 0.95, 0.78)
		local at = front(head, 0, (face.MuzzleY or -0.18) - 0.06)
		local color = Features.Color(colors, face.BeakColor, "Beak")
		kit:Joint("Mouth", group, at)
		kit:Add(group, b, at + v3(0, 0, -b.Z * 0.3), color, { Name = "Beak" })
		kit:Add("Mouth", v3(b.X * 0.8, b.Y * 0.55, b.Z * 0.8), at + v3(0, -b.Y * 0.38, -b.Z * 0.22), color:Lerp(Color3.new(0, 0, 0), 0.2), { Name = "BeakLower" })
	end
end

export type Ears = { Type: string, Size: Vector3, Color: string?, Inner: string?, Tilt: number?, X: number?, Y: number?, Tip: string?, Glow: boolean? }

-- Types: Round, Point (upright, layered to a tip), Long (bunny), Floppy (hangs down), Side (sticks out)
function Features.Ears(kit: Kit.Kit, head: Anchor, ears: Ears, colors: Colors)
	local s, size = head.Size, ears.Size
	local color = Features.Color(colors, ears.Color, "Body")
	local inner = if ears.Inner then Features.Color(colors, ears.Inner, "Accent") else nil
	local kind = ears.Type
	local x = ears.X or (if kind == "Floppy" or kind == "Side" then 0.78 elseif kind == "Long" then 0.36 else 0.62)
	local y = ears.Y or (if kind == "Floppy" then 0.55 elseif kind == "Side" then 0.35 else 0.72)
	local base = head.Center + v3(x * s.X / 2, y * s.Y / 2, 0)
	kit:Joint("EarR", "Head", base)
	kit:Joint("EarL", "Head", v3(-base.X, base.Y, base.Z))
	local tilt = ears.Tilt or (if kind == "Floppy" then 16 elseif kind == "Side" then -72 elseif kind == "Long" then -10 else -20)
	local rotation = CFrame.Angles(0, 0, math.rad(tilt))
	local dir = if kind == "Floppy" then -1 else 1
	local function along(distance: number, forward: number): Vector3
		return base + rotation * v3(0, distance * dir, 0) + v3(0, 0, -forward)
	end
	local rot = v3(0, 0, tilt)
	kit:Pair("Ear*", size, along(size.Y * 0.36, 0), color, { Rot = rot, Glow = ears.Glow })
	if kind == "Point" then
		-- a second, slimmer ellipsoid gives the ear its tip
		kit:Pair("Ear*", v3(size.X * 0.55, size.Y * 0.7, size.Z * 0.9), along(size.Y * 0.62, 0), Features.Color(colors, ears.Tip or ears.Color, "Body"), { Name = "EarTip", Rot = rot, Glow = ears.Glow })
	end
	if inner then
		kit:Pair("Ear*", v3(size.X * 0.56, size.Y * 0.66, size.Z * 0.5), along(size.Y * 0.36, size.Z * 0.34), inner, { Name = "EarInner", Rot = rot })
	end
end

export type Tail = { Type: string, Size: Vector3, Color: string?, Tip: string?, Angle: number?, Rings: number?, Glow: boolean? }

--[[ Types: Stub (one ball), Straight (2 links), Bushy (thick link + tip), Curl (rolled over the back),
     Long (3 links, S-shape), Hair (horse), Fan (spread, for birds) ]]
function Features.Tail(kit: Kit.Kit, body: Anchor, tail: Tail, colors: Colors)
	local size = tail.Size
	local base = body.Center + v3(0, body.Size.Y * 0.12, body.Size.Z * 0.44)
	local color = Features.Color(colors, tail.Color, "Body")
	local tip = Features.Color(colors, tail.Tip or tail.Color, "Body")
	local glow = tail.Glow
	kit:Joint("Tail", "Body", base)
	local kind = tail.Type
	if kind == "Stub" then
		kit:Add("Tail", size, base + v3(0, size.Y * 0.1, size.Z * 0.25), color, { Glow = glow })
		return
	elseif kind == "Curl" then
		kit:Add("Tail", v3(size.X, size.Y, size.Z), base + v3(0, size.Y * 0.4, size.Z * 0.12), color, { Glow = glow })
		kit:Add("Tail", v3(size.X * 1.04, size.Y * 0.5, size.Z * 0.5), base + v3(0, size.Y * 0.44, size.Z * 0.02), tip, { Name = "TailTip", Glow = glow })
		return
	elseif kind == "Fan" then
		local count = tail.Rings or 5
		for i = 1, count do
			local a = (i - (count + 1) / 2) / count * (tail.Angle or 150)
			local r = CFrame.Angles(math.rad(-20), 0, 0) * CFrame.Angles(0, 0, math.rad(a))
			kit:Add("Tail", size, base + r * v3(0, size.Y * 0.5, 0), color, { Name = "TailFeather", Rot = v3(-20, 0, a) })
			if tail.Tip then
				kit:Add("Tail", v3(size.X * 0.62, size.X * 0.7, size.Z * 0.9), base + r * v3(0, size.Y * 0.84, 0) + v3(0, 0, -size.Z * 0.25), tip, { Name = "TailEye", Rot = v3(-20, 0, a), Glow = glow })
			end
		end
		return
	end
	-- links along a curve: `angle` = elevation of the first link in degrees, `bend` per link
	local count = if kind == "Long" then 3 else 2
	local bend = if kind == "Long" then 32 elseif kind == "Hair" then -34 else 14
	local angle = tail.Angle or (if kind == "Hair" then -18 elseif kind == "Bushy" then 38 else 22)
	local at = base
	local parent = "Body"
	for i = 1, count do
		local direction = v3(0, math.sin(math.rad(angle)), math.cos(math.rad(angle)))
		local thick = if kind == "Bushy" then (if i == 1 then 1 else 0.86) elseif kind == "Hair" then (if i == 1 then 0.85 else 1) else 1 - (i - 1) * 0.14
		local name = if i == 1 then "Tail" else "Tail" .. i
		if i > 1 then
			kit:Joint(name, parent, at)
		end
		kit:Add(name, v3(size.X * thick, size.Y * thick, size.Z / count * 1.5), at + direction * (size.Z / count * 0.5),
			if i == count then tip elseif i % 2 == 0 and tail.Rings then tip else color, { Name = "Tail", Rot = v3(-angle, 0, 0), Glow = glow })
		at += direction * (size.Z / count * 0.84)
		angle += bend
		parent = name
	end
end

export type Wings = { Type: string, Size: Vector3, Color: string?, Tip: string?, Y: number?, Z: number?, Glow: boolean?, Spread: number? }

-- Types: Feather (folded up like an angel wing), Bat (dragon: membrane + finger), Fold (bird at the side), Moth (upper + lower)
-- flies: adds the joints and the hidden outer wing "Hand" for client/PetRender/Flight
function Features.Wings(kit: Kit.Kit, body: Anchor, wings: Wings, colors: Colors, flies: boolean?)
	local s, size = body.Size, wings.Size
	local color = Features.Color(colors, wings.Color, "Accent")
	local tip = Features.Color(colors, wings.Tip or wings.Color, "Accent")
	local kind = wings.Type
	local base = body.Center + v3(s.X * (if kind == "Moth" then 0.2 else 0.42), s.Y * (wings.Y or 0.2), s.Z * (wings.Z or -0.02))
	kit:Joint("WingR", "Body", base)
	kit:Joint("WingL", "Body", v3(-base.X, base.Y, base.Z))
	-- lies in or on the arm and points back to the shoulder; wrist: distance from `from` along the arm axes `r`
	local function hand(from: Vector3, r: CFrame, wrist: Vector3, stow: number, handSize: Vector3, c: Color3, name: string)
		if not flies then
			return
		end
		local pivot = from + r * wrist
		if name == "WingHand" then
			local arm = if kind == "Bat" then "Wing2" else "Wing"
			kit:Joint("HandR", arm .. "R", pivot)
			kit:Joint("HandL", arm .. "L", v3(-pivot.X, pivot.Y, pivot.Z))
		end
		local own = r * CFrame.Angles(0, -math.rad(stow), 0)
		local rx, ry, rz = own:ToEulerAnglesXYZ()
		kit:Pair("Hand*", handSize, pivot + own * v3(handSize.X * (if kind == "Fold" then 0.36 else 0.46), 0, 0), c, { Name = name, Rot = v3(math.deg(rx), math.deg(ry), math.deg(rz)) })
	end
	if kind == "Fold" then
		kit:Pair("Wing*", size, base + v3(size.X * 0.25, -size.Y * 0.3, size.Z * 0.1), color, { Rot = v3(14, 0, 8), Glow = wings.Glow })
		kit:Pair("Wing*", size * v3(0.8, 0.62, 0.7), base + v3(size.X * 0.35, -size.Y * 0.52, size.Z * 0.42), tip, { Name = "WingTip", Rot = v3(24, 0, 8), Glow = wings.Glow })
		-- unfolded, the plate is the inner half of the wing
		local center, r = base + v3(size.X * 0.25, -size.Y * 0.3, size.Z * 0.1), CFrame.Angles(math.rad(14), 0, math.rad(8 - 90))
		-- tall plates hide the hand upright, long ones pointing back
		local tall = size.Y > size.Z
		local length = if tall then size.Y * 1.08 else size.Z * 1.4
		local width = if tall then size.Z * 0.72 else size.Y * 0.85
		local wrist = if tall then v3(size.Y * 0.4, 0, -size.Z * 0.12) else v3(size.Y * 0.16, 0, -size.Z * 0.2)
		local stow = if tall then 170 else 100
		hand(center, r, wrist, stow, v3(length, size.X * 0.5, width), color, "WingHand")
		hand(center, r, wrist, stow + 14, v3(length * 0.84, size.X * 0.4, width * 0.8), tip, "WingQuill")
		return
	end
	local spread = wings.Spread or 38 -- degrees above the horizon
	local pitch = if kind == "Moth" then 50 else 42 -- turns the flat side to the viewer
	local function feather(length: number, width: number, elevation: number, back: number, c: Color3, name: string, glow: boolean?, group: string?): CFrame
		local r = CFrame.Angles(0, math.rad(-back), 0) * CFrame.Angles(0, 0, math.rad(elevation)) * CFrame.Angles(math.rad(pitch), 0, 0)
		local rx, ry, rz = r:ToEulerAnglesXYZ()
		kit:Pair(if group and flies then group else "Wing*", v3(length, size.Y, width), base + r * v3(length * 0.46, 0, 0), c,
			{ Name = name, Rot = v3(math.deg(rx), math.deg(ry), math.deg(rz)), Glow = glow })
		return r
	end
	for i = 2, if not flies then 1 elseif kind == "Feather" then 3 else 2 do
		kit:Joint(`Wing{i}R`, "Body", base)
		kit:Joint(`Wing{i}L`, "Body", v3(-base.X, base.Y, base.Z))
	end
	if kind == "Moth" then
		feather(size.X, size.Z, spread, -14, color, "WingUpper", wings.Glow)
		feather(size.X * 0.7, size.Z * 0.8, spread - 52, 24, tip, "WingLower", false, "Wing2*")
	elseif kind == "Bat" then
		feather(size.X, size.Z * 0.24, spread + 12, 8, color, "WingArm")
		local r = feather(size.X * 0.92, size.Z, spread - 6, 26, tip, "WingMembrane", wings.Glow, "Wing2*")
		hand(base, r, v3(size.X * 0.64, 0, 0), 180, v3(size.X * 0.84, size.Y * 0.8, size.Z * 0.88), tip, "WingHand")
	else
		local r = feather(size.X, size.Z, spread + 14, 14, color, "WingUpper")
		hand(base, r, v3(size.X * 0.66, 0, 0), 180, v3(size.X * 0.84, size.Y * 0.8, size.Z * 0.88), color, "WingHand")
		feather(size.X * 0.86, size.Z * 0.8, spread - 10, 28, tip, "WingMiddle", wings.Glow, "Wing2*")
		feather(size.X * 0.62, size.Z * 0.66, spread - 32, 40, color, "WingLower", false, "Wing3*")
	end
end

function Features.Extras(kit: Kit.Kit, anchors: { [string]: Anchor }, extras: { Extra }?, colors: Colors)
	for _, extra in extras or {} do
		local anchor = anchors[extra.On] or anchors.Body
		local position = anchor.Center + extra.At * anchor.Size / 2
		local options: Kit.Options = {
			Name = "Extra", Rot = extra.Rot, Shape = extra.Shape, Glow = extra.Glow,
			Material = extra.Material, Transparency = extra.Transparency,
		}
		local color = Features.Color(colors, extra.Color, "Accent")
		if extra.Pair then
			kit:Pair(extra.On, extra.Size, position, color, options)
		else
			kit:Add(extra.On, extra.Size, position, color, options)
		end
	end
end

return Features
