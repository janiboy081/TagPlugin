--!strict
-- Swimmers without legs: "Fish" (goldfish, dolphin, shark) and "Seahorse". They float above the ground.
local Features = require(script.Parent.Features)
local Kit = require(script.Parent.Kit)

local v3 = Vector3.new
local Aquatic = {}

function Aquatic.Fish(kit: Kit.Kit, look: any, colors: Features.Colors)
	local size: Vector3 = look.Body
	local center = v3(0, size.Y * 0.62, 0)
	local body: Features.Anchor = { Center = center, Size = size }
	local fin = Features.Color(colors, "Fin", "Accent")
	kit:Joint("Body", "Root", center)
	kit:Add("Body", size, center, colors.Body, { Name = "Body" })
	kit:Add("Body", size * v3(0.86, 0.76, 0.9), center + v3(0, -size.Y * 0.13, -size.Z * 0.045), Features.Color(colors, "Belly", "Belly"), { Name = "Belly" })
	-- the face sits directly on the body
	Features.Face(kit, body, look.Face, colors, "Body")

	-- tail stem and fluke; "vertical" flukes (fish, shark) wag sideways, flat ones (dolphin) up and down
	local stem = center + v3(0, size.Y * 0.05, size.Z * 0.36)
	kit:Joint("Tail", "Body", stem)
	kit:Add("Tail", v3(size.X * 0.42, size.Y * 0.42, size.Z * 0.5), stem + v3(0, 0, size.Z * 0.12), colors.Body, { Name = "Tail" })
	local tip = stem + v3(0, 0, size.Z * 0.32)
	kit:Joint("Tail2", "Tail", tip)
	local f: Vector3 = look.Fluke
	if look.FlatFluke then
		kit:Pair("Tail2", v3(f.Y, f.X, f.Z), tip + v3(f.Y * 0.32, 0, f.Z * 0.3), fin, { Name = "Fluke", Rot = v3(0, -32, 0), Glow = true })
	else
		kit:Add("Tail2", f, tip + v3(0, f.Y * 0.3, f.Z * 0.3), fin, { Name = "Fluke", Rot = v3(38, 0, 0), Glow = true })
		kit:Add("Tail2", f * v3(1, look.LowerFluke or 1, 1), tip + v3(0, -f.Y * 0.28, f.Z * 0.3), fin, { Name = "Fluke", Rot = v3(-38, 0, 0), Glow = true })
	end

	local side: Vector3 = look.SideFin
	local at = center + v3(size.X * 0.42, -size.Y * 0.16, -size.Z * 0.04)
	kit:Joint("WingR", "Body", at)
	kit:Joint("WingL", "Body", v3(-at.X, at.Y, at.Z))
	kit:Pair("Wing*", side, at + v3(side.X * 0.36, -side.X * 0.16, side.Z * 0.15), fin, { Name = "Fin", Rot = v3(0, -24, -26), Glow = true })
	local dorsal: Vector3 = look.Dorsal
	kit:Add("Body", dorsal, center + v3(0, size.Y * 0.46 + dorsal.Y * 0.18, dorsal.Z * 0.15), fin, { Name = "Dorsal", Rot = v3(look.DorsalTilt or 28, 0, 0), Glow = true })
	Features.Extras(kit, { Body = body }, look.Extras, colors)
end

function Aquatic.Seahorse(kit: Kit.Kit, look: any, colors: Features.Colors)
	local body: Vector3, headSize: Vector3 = look.Body, look.Head
	local center = v3(0, 1.75, 0)
	local anchor: Features.Anchor = { Center = center, Size = body }
	kit:Joint("Body", "Root", center)
	kit:Add("Body", body, center, colors.Body, { Name = "Body" })
	kit:Add("Body", body * v3(0.78, 0.86, 0.8), center + v3(0, 0, -body.Z * 0.14), colors.Belly, { Name = "Belly" })
	-- curled tail
	local points = { v3(0, 0.95, 0.12), v3(0, 0.52, -0.02), v3(0, 0.26, -0.36), v3(0, 0.42, -0.66) }
	local width = { 0.8, 0.62, 0.48, 0.36 }
	local parent = "Body"
	for i, p in points do
		local name = if i == 1 then "Tail" else "Tail" .. i
		kit:Joint(name, parent, p + v3(0, 0.15, 0))
		kit:Add(name, v3(width[i], width[i] * 1.15, width[i]), p, if i % 2 == 0 then colors.Accent else colors.Body, { Name = "Tail" })
		parent = name
	end
	local headCenter = center + v3(0, body.Y * 0.42 + headSize.Y * 0.34, -body.Z * 0.2)
	local head: Features.Anchor = { Center = headCenter, Size = headSize }
	kit:Joint("Head", "Body", center + v3(0, body.Y * 0.4, 0))
	kit:Add("Head", headSize, headCenter, colors.Body, { Name = "Head" })
	Features.Face(kit, head, look.Face, colors)
	-- crown-like crest down the back
	for i, c in { { 0.52, -0.02, 0.62 }, { 0.44, 0.3, 0.52 }, { 0.2, 0.5, 0.42 } } do
		kit:Add("Head", v3(0.16, c[3], c[3] * 0.62), headCenter + v3(0, headSize.Y * c[1], headSize.Z * c[2]), colors.Fin, { Name = "Crest", Rot = v3((i - 1) * 42, 0, 0), Glow = true })
	end
	local back = center + v3(0, 0.1, body.Z * 0.46)
	kit:Joint("Fin", "Body", back)
	kit:Add("Fin", v3(0.12, 0.9, 0.7), back + v3(0, 0, 0.18), colors.Fin, { Name = "Fin", Glow = true })
	Features.Extras(kit, { Head = head, Body = anchor }, look.Extras, colors)
end

return Aquatic
