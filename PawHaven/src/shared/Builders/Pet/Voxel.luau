--!strict
--[[
	Pixel pets: four-legged creatures made of blocks only, with square pixel eyes (own PawHaven designs).
	look: Body, Head, Legs { Length, Width, Color?, Paw? }, Belly?, Snout? { Size, Color?, Nose? },
	Ears? { Size, Color?, Inner?, X?, Y?, Tilt? }, Tail? { Size, Color?, Tip?, Angle?, Glow? } (2 links),
	Wings? { Size, Color?, Tip?, Glow? } (two steps), Extras (Shape = "Block" is set here).
	Group names are the ones of Quadruped, so all animations work.
]]
local Features = require(script.Parent.Features)
local Kit = require(script.Parent.Kit)

local v3 = Vector3.new
local WHITE = Color3.new(1, 1, 1)

return function(kit: Kit.Kit, look: any, colors: Features.Colors)
	local function block(group: string, size: Vector3, at: Vector3, color: Color3, name: string?, glow: boolean?, rot: Vector3?)
		kit:Add(group, size, at, color, { Name = name, Shape = "Block", Glow = glow, Rot = rot, Material = look.Material })
	end
	local function pair(group: string, size: Vector3, at: Vector3, color: Color3, name: string?, glow: boolean?, rot: Vector3?)
		kit:Pair(group, size, at, color, { Name = name, Shape = "Block", Glow = glow, Rot = rot, Material = look.Material })
	end
	local function color(key: string?, fallback: string): Color3
		return Features.Color(colors, key, fallback)
	end

	local size: Vector3, legs = look.Body, look.Legs
	local length: number, width: number = legs.Length, legs.Width
	local center = v3(0, length + size.Y / 2, 0)
	kit:Joint("Body", "Root", v3(0, length, 0))
	block("Body", size, center, colors.Body, "Body")
	if look.Belly then
		block("Body", v3(size.X * 0.7, size.Y * 0.3, size.Z * 0.86), center - v3(0, size.Y * 0.38, 0), color(look.Belly, "Belly"), "Belly")
	end

	local x, z = size.X / 2 - width * 0.52, size.Z / 2 - width * 0.56
	for _, leg in { { "LegF", -z }, { "LegB", z } } :: { { any } } do
		for _, side in { "R", "L" } do
			local name, pz: number = leg[1] .. side, leg[2]
			local px = if side == "R" then x else -x
			kit:Joint(name, "Root", v3(px, length + 0.15, pz))
			block(name, v3(width, length + 0.15, width), v3(px, (length + 0.15) / 2, pz), color(legs.Color, "Body"), "Leg")
			block(name, v3(width * 1.12, width * 0.42, width * 1.2), v3(px, width * 0.21, pz - width * 0.06), color(legs.Paw or legs.Color, "Dark"), "Paw", legs.Glow)
		end
	end

	local head: Vector3 = look.Head
	local at = center + v3(0, size.Y * 0.32 + head.Y * 0.36, -size.Z * 0.5 - head.Z * 0.08)
	local face = at.Z - head.Z / 2 -- plane of the face
	kit:Joint("Head", "Body", v3(0, at.Y - head.Y * 0.45, -size.Z * 0.3))
	block("Head", head, at, color(look.HeadColor, "Body"), "Head")

	-- eyes: 2 x 3 pixels, dark with a colored foot and one white pixel each
	local px = head.Y * 0.115
	local eye = v3(head.X * 0.29, at.Y - head.Y * 0.02, face)
	kit:Joint("Eyes", "Head", v3(0, eye.Y, eye.Z))
	pair("Eyes", v3(px * 2, px * 3, 0.1), eye, colors.Eye, "Eye")
	pair("Eyes", v3(px * 2, px, 0.14), eye - v3(0, px, 0), color("Iris", "Accent"), "EyeIris", true)
	for _, side in { 1, -1 } do -- both on the same side, like a real reflection
		block("Eyes", v3(px, px, 0.16), v3(eye.X * side - px / 2, eye.Y + px, face), WHITE, "EyeShine")
	end
	pair("Head", v3(px * 1.5, px * 0.9, 0.08), v3(head.X * 0.37, at.Y - head.Y * 0.28, face), colors.Cheek, "Cheek")

	local snout = look.Snout or { Size = v3(0.62, 0.42, 0.24) }
	local s: Vector3 = snout.Size
	local mouth = v3(0, at.Y - head.Y / 2 + s.Y * 0.5 + 0.1, face - s.Z / 2 + 0.04)
	block("Head", s, mouth, color(snout.Color, "Belly"), "Muzzle")
	block("Head", v3(px * 1.5, px, 0.12), mouth + v3(0, s.Y / 2 - px * 0.45, -s.Z / 2), color(snout.Nose, "Dark"), "Nose")
	kit:Joint("Mouth", "Head", mouth + v3(0, -s.Y * 0.3, s.Z * 0.4))
	block("Mouth", v3(s.X * 0.5, s.Y * 0.24, s.Z), mouth + v3(0, -s.Y * 0.32, -0.04), colors.Mouth, "Mouth")

	local ears = look.Ears
	if ears then
		local e: Vector3 = ears.Size
		local base = at + v3(head.X / 2 * (ears.X or 0.66), head.Y / 2 * (ears.Y or 0.94), 0)
		kit:Joint("EarR", "Head", base)
		kit:Joint("EarL", "Head", v3(-base.X, base.Y, base.Z))
		local tilt = ears.Tilt or 0
		local up = CFrame.Angles(0, 0, math.rad(tilt)) * v3(0, e.Y / 2, 0)
		pair("Ear*", e, base + up, color(ears.Color, "Body"), "Ear", ears.Glow, v3(0, 0, tilt))
		pair("Ear*", v3(e.X * 0.5, e.Y * 0.6, 0.1), base + up - v3(0, 0, e.Z / 2), color(ears.Inner, "Accent"), "EarInner", false, v3(0, 0, tilt))
	end

	local tail = look.Tail
	if tail then
		local t: Vector3 = tail.Size -- of one link, Z = length
		local pitch = tail.Angle or 35
		local link = v3(0, math.sin(math.rad(pitch)), math.cos(math.rad(pitch))) * t.Z * 0.85
		local base = center + v3(0, size.Y * 0.2, size.Z / 2 - 0.05)
		kit:Joint("Tail", "Body", base)
		block("Tail", t, base + link / 2, color(tail.Color, "Body"), "Tail", false, v3(-pitch, 0, 0))
		kit:Joint("Tail2", "Tail", base + link)
		block("Tail2", t * v3(1.25, 1.25, 0.8), base + link * 1.45, color(tail.Tip or tail.Color, "Accent"), "TailTip", tail.Glow, v3(-pitch, 0, 0))
	end

	local wings = look.Wings
	if wings then
		local w: Vector3 = wings.Size
		local base = center + v3(size.X / 2 - 0.05, size.Y * 0.36, 0)
		kit:Joint("WingR", "Body", base)
		kit:Joint("WingL", "Body", v3(-base.X, base.Y, base.Z))
		-- stairs of blocks that rise outwards
		for i = 0, 2 do
			local step = v3(w.X * (i + 0.5), w.Y * i * 0.75, w.Z * 0.12 * i)
			local group = if i == 0 then "Wing" elseif i == 1 then "Hand" else "Hand2"
			if i > 0 then
				local pivot = base + step - v3(w.X * 0.5, 0, 0)
				local parent = if i == 1 then "Wing" else "Hand"
				kit:Joint(group .. "R", parent .. "R", pivot)
				kit:Joint(group .. "L", parent .. "L", v3(-pivot.X, pivot.Y, pivot.Z))
			end
			pair(group .. "*", v3(w.X * 1.04, w.Y, w.Z * (1 - i * 0.24)), base + step, if i == 2 then color(wings.Tip, "Accent") else color(wings.Color, "Accent"), "Wing", i == 2 and wings.Glow)
		end
	end

	local extras: { Features.Extra } = {}
	for _, extra in look.Extras or {} do
		local copy = table.clone(extra)
		copy.Shape = "Block"
		table.insert(extras, copy)
	end
	Features.Extras(kit, { Head = { Center = at, Size = head }, Body = { Center = center, Size = size } }, extras, colors)
end
