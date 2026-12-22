--!strict
-- One-of-a-kind body plans.
local Features = require(script.Parent.Features)
local Kit = require(script.Parent.Kit)

local v3 = Vector3.new
local Exotic = {}

function Exotic.Crab(kit: Kit.Kit, look: any, colors: Features.Colors)
	local size: Vector3 = look.Body
	local center = v3(0, 0.55 + size.Y * 0.4, 0)
	local anchor: Features.Anchor = { Center = center, Size = size }
	kit:Joint("Body", "Root", v3(0, 0.6, 0))
	kit:Add("Body", size, center, colors.Body, { Name = "Body" })
	kit:Add("Body", size * v3(0.88, 0.7, 0.9), center + v3(0, -size.Y * 0.18, -size.Z * 0.06), colors.Belly, { Name = "Belly" })
	kit:Joint("Eyes", "Body", center + v3(0, size.Y * 0.75, -size.Z * 0.2))
	kit:Pair("Body", v3(0.2, 0.7, 0.2), center + v3(0.42, size.Y * 0.58, -size.Z * 0.24), colors.Body, { Name = "Stalk" })
	local eye = center + v3(0.42, size.Y * 0.58 + 0.45, -size.Z * 0.26)
	kit:Pair("Eyes", v3(0.66, 0.7, 0.6), eye, Color3.new(1, 1, 1), { Name = "EyeWhite" })
	Features.Eyes(kit, eye + v3(-0.03, 0, -0.2), v3(0.52, 0.6, 0.28), -8, colors.Eye)
	kit:Pair("Body", v3(0.3, 0.18, 0.12), center + v3(size.X * 0.27, -0.02, -size.Z * 0.43), colors.Cheek, { Name = "Cheek", Rot = v3(0, -30, 0) })
	kit:Pair("Body", v3(0.22, 0.06, 0.08), center + v3(0.1, 0.06, -size.Z * 0.5), colors.Eye, { Name = "Smile", Rot = v3(0, 0, 13) })
	kit:Joint("Mouth", "Body", center + v3(0, -0.05, -size.Z * 0.48))
	kit:Add("Mouth", v3(0.2, 0.16, 0.1), center + v3(0, -0.05, -size.Z * 0.49), colors.Mouth, { Name = "Mouth" })
	-- claws
	local claw = center + v3(size.X * 0.44, 0.1, -size.Z * 0.3)
	kit:Joint("ArmR", "Body", claw)
	kit:Joint("ArmL", "Body", v3(-claw.X, claw.Y, claw.Z))
	kit:Pair("Arm*", v3(0.7, 0.32, 0.32), claw + v3(0.22, 0.08, -0.1), colors.Accent, { Name = "Arm", Rot = v3(0, 30, 24) })
	kit:Pair("Arm*", v3(0.78, 0.92, 0.6), claw + v3(0.5, 0.5, -0.3), colors.Accent, { Name = "Claw", Rot = v3(0, 0, -14), Glow = true })
	kit:Pair("Arm*", v3(0.26, 0.56, 0.4), claw + v3(0.14, 0.82, -0.36), colors.Accent, { Name = "Pincer", Rot = v3(0, 0, -30), Glow = true })
	for i = 1, 3 do
		for _, side in { "R", "L" } do
			local sign = if side == "R" then 1 else -1
			local name = "Leg" .. i .. side
			local z = (i - 2) * size.Z * 0.28 + 0.1
			kit:Joint(name, "Root", v3(size.X * 0.34 * sign, 0.7, z))
			kit:Add(name, v3(0.3, 0.95, 0.3), v3((size.X * 0.34 + 0.3) * sign, 0.42, z), colors.Accent, { Name = "Leg", Rot = v3(0, 0, 38 * sign) })
		end
	end
	Features.Extras(kit, { Body = anchor }, look.Extras, colors)
end

function Exotic.Frog(kit: Kit.Kit, look: any, colors: Features.Colors)
	local size: Vector3 = look.Body
	local center = v3(0, 0.25 + size.Y * 0.48, 0)
	local anchor: Features.Anchor = { Center = center, Size = size }
	kit:Joint("Body", "Root", v3(0, 0.3, 0.3))
	kit:Add("Body", size, center, colors.Body, { Name = "Body" })
	kit:Add("Body", size * v3(0.88, 0.72, 0.92), center + v3(0, -size.Y * 0.16, -size.Z * 0.06), colors.Belly, { Name = "Belly" })
	local dome = center + v3(size.X * 0.27, size.Y * 0.44, -size.Z * 0.2)
	kit:Pair("Body", v3(0.86, 0.86, 0.86), dome, colors.Body, { Name = "EyeDome" })
	kit:Joint("Eyes", "Body", dome * v3(0, 1, 1))
	Features.Eyes(kit, dome + v3(0.02, 0.02, -0.32), v3(0.66, 0.74, 0.34), -10, colors.Eye)
	local mouth = center + v3(0, -size.Y * 0.03, -size.Z * 0.46)
	kit:Joint("Mouth", "Body", mouth)
	kit:Add("Mouth", v3(0.3, 0.2, 0.2), mouth - v3(0, 0.06, 0), colors.Mouth, { Name = "Mouth" })
	kit:Pair("Body", v3(0.5, 0.07, 0.12), mouth + v3(0.23, 0.06, -0.01), colors.Eye, { Name = "Smile", Rot = v3(0, -14, 8) })
	kit:Pair("Body", v3(0.3, 0.18, 0.12), center + v3(size.X * 0.36, -0.06, -size.Z * 0.37), colors.Cheek, { Name = "Cheek", Rot = v3(0, -44, 0) })
	for _, side in { "R", "L" } do
		local s = if side == "R" then 1 else -1
		kit:Joint("LegB" .. side, "Root", v3(size.X * 0.42 * s, 0.7, 0.4))
		kit:Add("LegB" .. side, v3(0.72, 0.95, 1.25), v3(size.X * 0.46 * s, 0.62, 0.45), colors.Body, { Name = "Thigh", Rot = v3(-20, 0, 0) })
		kit:Add("LegB" .. side, v3(0.72, 0.22, 1.05), v3(size.X * 0.52 * s, 0.11, 0.05), colors.Accent, { Name = "Foot", Rot = v3(0, -16 * s, 0), Glow = true })
		kit:Joint("LegF" .. side, "Root", v3(size.X * 0.3 * s, 0.8, -size.Z * 0.26))
		kit:Add("LegF" .. side, v3(0.36, 0.95, 0.36), v3(size.X * 0.31 * s, 0.46, -size.Z * 0.3), colors.Body, { Name = "Leg" })
		kit:Add("LegF" .. side, v3(0.52, 0.2, 0.58), v3(size.X * 0.33 * s, 0.1, -size.Z * 0.36), colors.Accent, { Name = "Foot", Glow = true })
	end
	Features.Extras(kit, { Body = anchor }, look.Extras, colors)
end

function Exotic.Turtle(kit: Kit.Kit, look: any, colors: Features.Colors)
	local size: Vector3 = look.Body -- shell
	local center = v3(0, 0.5 + size.Y * 0.36, 0)
	local anchor: Features.Anchor = { Center = center, Size = size }
	kit:Joint("Body", "Root", v3(0, 0.5, 0))
	kit:Add("Body", size, center, colors.Shell, { Name = "Body" })
	kit:Add("Body", v3(size.X * 1.08, size.Y * 0.3, size.Z * 1.06), center + v3(0, -size.Y * 0.2, 0), colors.Rim, { Name = "ShellRim", Glow = true })
	kit:Add("Body", size * v3(0.86, 0.5, 0.88), center + v3(0, -size.Y * 0.27, 0), colors.Belly, { Name = "Belly" })
	-- shell plates
	for i = 0, 5 do
		local a = math.rad(i * 60)
		local n = v3(math.sin(a) * 0.62, 0.72, math.cos(a) * 0.62)
		kit:Add("Body", v3(0.62, 0.16, 0.62), center + n * size * 0.49, colors.Accent, { Name = "Plate", Rot = v3(math.deg(math.cos(a)) * 0.72, 0, -math.deg(math.sin(a)) * 0.72), Glow = true })
	end
	kit:Add("Body", v3(0.8, 0.16, 0.8), center + v3(0, size.Y * 0.475, 0), colors.Accent, { Name = "Plate", Glow = true })
	for _, front in { "F", "B" } do
		for _, side in { "R", "L" } do
			local s = if side == "R" then 1 else -1
			local z = size.Z * 0.32 * (if front == "F" then -1 else 1)
			local name = "Leg" .. front .. side
			kit:Joint(name, "Root", v3(size.X * 0.32 * s, 0.6, z))
			kit:Add(name, v3(0.62, 0.8, 0.72), v3(size.X * 0.38 * s, 0.4, z * 1.1), colors.Body, { Name = "Leg", Rot = v3(0, 0, 14 * s) })
		end
	end
	local headSize: Vector3 = look.Head
	local headCenter = center + v3(0, size.Y * 0.18, -size.Z * 0.5 - headSize.Z * 0.3)
	local head: Features.Anchor = { Center = headCenter, Size = headSize }
	kit:Joint("Head", "Body", center + v3(0, -0.1, -size.Z * 0.36))
	kit:Add("Head", v3(0.75, 0.8, 1.1), center + v3(0, -0.05, -size.Z * 0.44), colors.Body, { Name = "Neck", Rot = v3(24, 0, 0) })
	kit:Add("Head", headSize, headCenter, colors.Body, { Name = "Head" })
	Features.Face(kit, head, look.Face, colors)
	Features.Tail(kit, { Center = center - v3(0, size.Y * 0.36, 0), Size = size }, look.Tail, colors)
	Features.Extras(kit, { Head = head, Body = anchor }, look.Extras, colors)
end

-- Serpent: raised front body, the rest lies on the ground as a chain of segments.
function Exotic.Serpent(kit: Kit.Kit, look: any, colors: Features.Colors)
	local headSize: Vector3 = look.Head
	local points = { v3(0, 1.0, -0.35), v3(0, 0.5, 0.1), v3(0, 0.42, 0.85), v3(0, 0.36, 1.55), v3(0, 0.29, 2.15), v3(0, 0.22, 2.62) }
	local width = { 0.98, 1.0, 0.86, 0.72, 0.56, 0.4 }
	kit:Joint("Body", "Root", v3(0, 0.45, 0))
	kit:Add("Body", v3(width[1], 1.5, width[1]), points[1], colors.Body, { Name = "Body" })
	kit:Add("Body", v3(width[1] * 0.78, 1.3, width[1] * 0.7), points[1] + v3(0, 0.02, -0.2), colors.Belly, { Name = "Belly" })
	local parent = "Body"
	for i = 2, #points do
		local name = "Seg" .. (i - 1)
		kit:Joint(name, parent, points[i] - v3(0, 0, width[i] * 0.4))
		kit:Add(name, v3(width[i], width[i] * 0.96, width[i] * 1.3), points[i], if i % 2 == 0 then colors.Accent else colors.Body, { Name = "Segment" })
		kit:Add(name, v3(0.18, 0.46 - i * 0.03, 0.5 - i * 0.03), points[i] + v3(0, width[i] * 0.5, 0), colors.Fin, { Name = "BackFin", Rot = v3(24, 0, 0), Glow = true })
		parent = name
	end
	local headCenter = v3(0, 1.72 + headSize.Y * 0.3, -0.55)
	local head: Features.Anchor = { Center = headCenter, Size = headSize }
	kit:Joint("Head", "Body", v3(0, 1.6, -0.35))
	kit:Add("Head", headSize, headCenter, colors.Body, { Name = "Head" })
	Features.Face(kit, head, look.Face, colors)
	Features.Ears(kit, head, look.Ears, colors)
	Features.Extras(kit, { Head = head, Body = { Center = points[1], Size = v3(1, 1.5, 1) } }, look.Extras, colors)
end

function Exotic.Octopus(kit: Kit.Kit, look: any, colors: Features.Colors)
	local size: Vector3 = look.Body
	local center = v3(0, 0.75 + size.Y * 0.45, 0)
	local anchor: Features.Anchor = { Center = center, Size = size }
	kit:Joint("Body", "Root", v3(0, 0.8, 0))
	kit:Add("Body", size, center, colors.Body, { Name = "Body" })
	kit:Add("Body", v3(size.X * 0.82, 0.7, size.Z * 0.82), v3(0, 0.82, 0), colors.Body, { Name = "Skirt" })
	Features.Face(kit, anchor, look.Face, colors, "Body")
	for i = 1, 6 do
		local a = math.rad(i * 60 - 30)
		local out = v3(math.sin(a), 0, math.cos(a))
		local name = "Arm" .. i
		local base = v3(0, 0.75, 0) + out * size.X * 0.32
		kit:Joint(name, "Body", base)
		kit:Add(name, v3(0.52, 0.52, 1.05), base + out * 0.3 + v3(0, -0.24, 0), colors.Body, { Name = "Arm", Rot = v3(0, math.deg(a), 0) })
		kit:Add(name, v3(0.4, 0.4, 0.62), base + out * 0.82 + v3(0, -0.4, 0), colors.Accent, { Name = "ArmTip", Rot = v3(0, math.deg(a), 0), Glow = true })
	end
	Features.Extras(kit, { Body = anchor }, look.Extras, colors)
end

function Exotic.Moth(kit: Kit.Kit, look: any, colors: Features.Colors)
	local size: Vector3, headSize: Vector3 = look.Body, look.Head
	local center = v3(0, 1.1, 0.1)
	local anchor: Features.Anchor = { Center = center, Size = size }
	kit:Joint("Body", "Root", center)
	kit:Add("Body", size, center, colors.Body, { Name = "Body" })
	kit:Add("Body", v3(size.X * 1.22, size.Y * 0.7, size.Z * 0.42), center + v3(0, 0.22, -size.Z * 0.22), colors.Belly, { Name = "Collar" })
	kit:Joint("Tail", "Body", center + v3(0, -0.1, size.Z * 0.35))
	kit:Add("Tail", v3(size.X * 0.76, size.Y * 0.76, size.Z * 0.7), center + v3(0, -0.22, size.Z * 0.5), colors.Accent, { Name = "Abdomen", Rot = v3(18, 0, 0) })
	local headCenter = center + v3(0, size.Y * 0.4, -size.Z * 0.42 - headSize.Z * 0.18)
	local head: Features.Anchor = { Center = headCenter, Size = headSize }
	kit:Joint("Head", "Body", center + v3(0, 0.25, -size.Z * 0.3))
	kit:Add("Head", headSize, headCenter, colors.Body, { Name = "Head" })
	Features.Face(kit, head, look.Face, colors)
	Features.Ears(kit, head, look.Ears, colors) -- feathered antennae
	Features.Wings(kit, anchor, look.Wings, colors, look.Flight ~= nil)
	-- small dangling feet
	kit:Joint("LegFR", "Body", center + v3(0.28, -0.4, -0.2))
	kit:Joint("LegFL", "Body", center + v3(-0.28, -0.4, -0.2))
	kit:Pair("LegF*", v3(0.26, 0.5, 0.26), center + v3(0.28, -0.66, -0.24), colors.Dark, { Name = "Leg" })
	Features.Extras(kit, { Head = head, Body = anchor }, look.Extras, colors)
end

function Exotic.Golem(kit: Kit.Kit, look: any, colors: Features.Colors)
	local size: Vector3, headSize: Vector3 = look.Body, look.Head
	local rock = Enum.Material.Slate
	local center = v3(0, 0.75 + size.Y * 0.5, 0)
	local anchor: Features.Anchor = { Center = center, Size = size }
	kit:Joint("Body", "Root", v3(0, 0.8, 0))
	kit:Add("Body", size, center, colors.Body, { Name = "Body", Shape = "Block", Material = rock })
	kit:Add("Body", v3(size.X * 1.14, size.Y * 0.42, size.Z * 1.1), center + v3(0, size.Y * 0.32, 0), colors.Accent, { Name = "Shoulders", Shape = "Block", Material = rock })
	for _, side in { "R", "L" } do
		local s = if side == "R" then 1 else -1
		kit:Joint("Leg" .. side, "Root", v3(size.X * 0.27 * s, 0.85, 0))
		kit:Add("Leg" .. side, v3(0.72, 0.9, 0.86), v3(size.X * 0.27 * s, 0.45, 0), colors.Dark, { Name = "Leg", Shape = "Block", Material = rock })
		local shoulder = center + v3((size.X * 0.57 + 0.3) * s, size.Y * 0.3, 0)
		kit:Joint("Arm" .. side, "Body", shoulder)
		kit:Add("Arm" .. side, v3(0.56, 0.9, 0.6), shoulder - v3(0, 0.32, 0), colors.Body, { Name = "Arm", Shape = "Block", Material = rock })
		kit:Add("Arm" .. side, v3(0.8, 0.72, 0.84), shoulder - v3(0, 0.98, 0.04), colors.Accent, { Name = "Fist", Shape = "Block", Material = rock })
	end
	local headCenter = center + v3(0, size.Y * 0.5 + headSize.Y * 0.44, -0.12)
	local head: Features.Anchor = { Center = headCenter, Size = headSize }
	kit:Joint("Head", "Body", center + v3(0, size.Y * 0.5, 0))
	kit:Add("Head", headSize, headCenter, colors.Body, { Name = "Head", Shape = "Block", Material = rock })
	-- flat front face, so the glowing eyes are placed on the block and not on an ellipsoid
	local eye = headCenter + v3(headSize.X * 0.24, 0.02, -headSize.Z * 0.5)
	kit:Joint("Eyes", "Head", eye * v3(0, 1, 1))
	Features.Eyes(kit, eye, v3(0.52, 0.62, 0.2), 0, colors.Eye, true)
	kit:Pair("Head", v3(0.26, 0.15, 0.08), headCenter + v3(headSize.X * 0.36, -headSize.Y * 0.27, -headSize.Z * 0.5), colors.Cheek, { Name = "Cheek" })
	kit:Joint("Mouth", "Head", headCenter + v3(0, -headSize.Y * 0.28, -headSize.Z * 0.5))
	kit:Add("Mouth", v3(0.2, 0.12, 0.08), headCenter + v3(0, -headSize.Y * 0.31, -headSize.Z * 0.5), colors.Mouth, { Name = "Mouth" })
	kit:Pair("Head", v3(0.24, 0.07, 0.08), headCenter + v3(0.1, -headSize.Y * 0.25, -headSize.Z * 0.51), colors.Mouth, { Name = "Smile", Rot = v3(0, 0, 13) })
	Features.Extras(kit, { Head = head, Body = anchor }, look.Extras, colors)
end

-- Floating spirit: a big hooded head that fades into a wispy tail.
function Exotic.Spirit(kit: Kit.Kit, look: any, colors: Features.Colors)
	local size: Vector3 = look.Body
	local center = v3(0, 1.25 + size.Y * 0.45, 0)
	local anchor: Features.Anchor = { Center = center, Size = size }
	kit:Joint("Body", "Root", center)
	kit:Add("Body", size, center, colors.Body, { Name = "Body" })
	kit:Add("Body", size * v3(0.82, 0.76, 0.5), center + v3(0, -0.06, -size.Z * 0.27), colors.Belly, { Name = "Mask" })
	Features.Face(kit, { Center = center - v3(0, 0, size.Z * 0.05), Size = size }, look.Face, colors, "Body")
	local points = { v3(0, 1.12, 0.15), v3(0, 0.62, 0.42), v3(0, 0.28, 0.8) }
	local parent = "Body"
	for i, p in points do
		local w = size.X * ({ 0.74, 0.5, 0.28 })[i]
		local name = if i == 1 then "Tail" else "Tail" .. i
		kit:Joint(name, parent, p + v3(0, 0.3, -0.1))
		kit:Add(name, v3(w, w * 0.9, w), p, colors.Body:Lerp(colors.Accent, i * 0.33), { Name = "Wisp", Transparency = i * 0.12, Glow = i > 1 })
		parent = name
	end
	local arm = center + v3(size.X * 0.46, -size.Y * 0.22, -0.1)
	kit:Joint("ArmR", "Body", arm)
	kit:Joint("ArmL", "Body", v3(-arm.X, arm.Y, arm.Z))
	kit:Pair("Arm*", v3(0.62, 0.36, 0.4), arm + v3(0.2, -0.04, -0.12), colors.Accent, { Name = "Arm", Rot = v3(0, 24, -20), Glow = true })
	Features.Extras(kit, { Body = anchor, Head = anchor }, look.Extras, colors)
end

return Exotic
