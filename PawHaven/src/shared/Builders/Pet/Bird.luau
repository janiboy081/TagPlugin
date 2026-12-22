--!strict
-- Two-legged birds: egg-shaped body, optional long neck, folded or spread wings.
local Features = require(script.Parent.Features)
local Kit = require(script.Parent.Kit)

local v3 = Vector3.new

return function(kit: Kit.Kit, look: any, colors: Features.Colors)
	local bodySize: Vector3 = look.Body
	local legLength: number = look.LegLength or 0.3
	local center = v3(0, legLength + bodySize.Y * 0.46, 0)
	local body: Features.Anchor = { Center = center, Size = bodySize }
	kit:Joint("Body", "Root", v3(0, legLength + bodySize.Y * 0.1, 0))
	kit:Add("Body", bodySize, center, colors.Body, { Name = "Body" })
	if look.Belly then
		kit:Add("Body", bodySize * v3(0.82, 0.86, 0.8), center + v3(0, -bodySize.Y * 0.04, -bodySize.Z * 0.13), Features.Color(colors, look.Belly, "Belly"), { Name = "Belly" })
	end

	local feet = Features.Color(colors, "Feet", "Beak")
	local w: number = look.FootSize or 0.55
	for _, side in { "R", "L" } do
		local px = bodySize.X * 0.22 * (if side == "R" then 1 else -1)
		kit:Joint("Leg" .. side, "Root", v3(px, legLength + 0.25, 0))
		kit:Add("Leg" .. side, v3(w * 0.32, legLength + 0.3, w * 0.32), v3(px, (legLength + 0.3) / 2 + 0.06, 0), feet, { Name = "Leg" })
		kit:Add("Leg" .. side, v3(w, w * 0.32, w * 1.3), v3(px, w * 0.16, -w * 0.3), feet, { Name = "Foot" })
	end

	local headSize: Vector3 = look.Head
	local neckBase = center + v3(0, bodySize.Y * 0.3, -bodySize.Z * 0.22)
	local neckLength: number = look.NeckLength or 0
	local headCenter = neckBase + v3(0, headSize.Y * 0.3 + neckLength, -headSize.Z * (look.HeadForward or 0.12))
	kit:Joint("Head", "Body", neckBase)
	if neckLength > 0 then
		local neck = look.Neck or 0.6
		kit:Joint("Neck", "Head", neckBase) -- stretched forward in flight
		kit:Add("Neck", v3(neck, neckLength + headSize.Y * 0.55, neck), neckBase + v3(0, neckLength * 0.42, -headSize.Z * 0.04), Features.Color(colors, look.NeckColor, "Body"), { Name = "Neck", Rot = v3(4, 0, 0) })
	end
	local head: Features.Anchor = { Center = headCenter, Size = headSize }
	kit:Add("Head", headSize, headCenter, Features.Color(colors, look.HeadColor, "Body"), { Name = "Head" })

	Features.Face(kit, head, look.Face, colors)
	if look.Ears then
		Features.Ears(kit, head, look.Ears, colors)
	end
	if look.Tail then
		Features.Tail(kit, body, look.Tail, colors)
	end
	Features.Wings(kit, body, look.Wings, colors, look.Flight ~= nil)
	Features.Extras(kit, { Head = head, Body = body }, look.Extras, colors)
end
