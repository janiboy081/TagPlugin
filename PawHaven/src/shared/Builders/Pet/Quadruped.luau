--!strict
-- Four-legged creatures, from hamster to dragon. Proportions come from the look table.
local Features = require(script.Parent.Features)
local Kit = require(script.Parent.Kit)

local v3 = Vector3.new

return function(kit: Kit.Kit, look: any, colors: Features.Colors)
	local bodySize: Vector3 = look.Body * v3(0.98, 0.98, 0.9) -- short and round
	local legs = look.Legs -- { Length, Width, Color?, Paw? }
	local legLength: number, legWidth: number = legs.Length * (if legs.Length > 0.6 then 0.78 else 0.9), legs.Width * 1.08
	local center = v3(0, legLength + bodySize.Y * 0.4, 0)
	local body: Features.Anchor = { Center = center, Size = bodySize }
	kit:Joint("Body", "Root", v3(0, legLength, 0))
	kit:Add("Body", bodySize, center, colors.Body, { Name = "Body", Material = look.Material })
	if look.Belly then
		kit:Add("Body", bodySize * v3(0.8, 0.8, 0.9), center + v3(0, -bodySize.Y * 0.13, -bodySize.Z * 0.075), Features.Color(colors, look.Belly, "Belly"), { Name = "Belly" })
	end

	-- legs hang below the body and stay on the ground when the body bobs
	local legColor = Features.Color(colors, legs.Color, "Body")
	local pawColor = Features.Color(colors, legs.Paw or legs.Color, "Body")
	local x, z = bodySize.X * 0.27, bodySize.Z * 0.27
	local height = legLength + bodySize.Y * 0.22
	for _, leg in { { "LegF", -z }, { "LegB", z } } do
		for _, side in { "R", "L" } do
			local px = if side == "R" then x else -x
			local name = leg[1] :: string .. side
			local pz = leg[2] :: number
			kit:Joint(name, "Root", v3(px, height, pz))
			kit:Add(name, v3(legWidth, height * 0.98, legWidth), v3(px, height * 0.53, pz), legColor, { Name = "Leg" })
			local paw = legWidth * 1.16
			kit:Add(name, v3(paw, legWidth * 0.62, paw * 1.2), v3(px, legWidth * 0.31, pz - legWidth * 0.14), pawColor, { Name = "Paw", Glow = legs.Glow })
		end
	end

	local headSize: Vector3 = look.Head
	local up: number, forward: number = look.HeadUp or 0.55, look.HeadForward or 0.5
	local headCenter = center + v3(0, bodySize.Y * up + headSize.Y * 0.2, -bodySize.Z * forward - headSize.Z * 0.08)
	local neck = center + v3(0, bodySize.Y * 0.22, -bodySize.Z * 0.3)
	kit:Joint("Head", "Body", neck)
	if look.Neck then
		local delta = headCenter - neck
		local pitch = math.deg(math.atan2(delta.Z, delta.Y))
		kit:Add("Head", v3(look.Neck, delta.Magnitude * 1.25, look.Neck * 1.1), neck + delta * 0.42, Features.Color(colors, look.NeckColor, "Body"), { Name = "Neck", Rot = v3(pitch, 0, 0) })
	end
	local head: Features.Anchor = { Center = headCenter, Size = headSize }
	kit:Add("Head", headSize, headCenter, Features.Color(colors, look.HeadColor, "Body"), { Name = "Head", Material = look.Material })

	Features.Face(kit, head, look.Face, colors)
	if look.Ears then
		Features.Ears(kit, head, look.Ears, colors)
	end
	if look.Tail then
		Features.Tail(kit, body, look.Tail, colors)
	end
	if look.Wings then
		Features.Wings(kit, body, look.Wings, colors, look.Flight ~= nil)
	end
	Features.Extras(kit, { Head = head, Body = body }, look.Extras, colors)
end
