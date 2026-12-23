--!strict
-- Gate between the town and the residential area. PortalService moves everybody who walks through the light.
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material

local Portal = {}

local CENTER, RADIUS = 7.2, 7 -- height and radius of the ring
local RIM = 16 -- pieces of the ring

-- Local -Z is the front, floor = height of the ground. Text is shown on both sides.
function Portal.Build(map: Kit.Kit, position: Vector3, floor: number, text: string, light: Color3)
	local p = map:Sub("Portal", CFrame.new(position.X, floor, position.Z))
	for _, x in { -11, 11 } do
		p:Box(x, 0, 0, 4.4, 1.6, 4.4, C.Stone, Mat.Slate)
		p:Box(x, 1.6, 0, 2.8, 14.6, 2.8, C.Purple)
		p:Box(x, 6.4, 0, 3.4, 1, 3.4, C.Yellow, nil, { Shadow = false })
		Kit.MakeLamp(p:Ball(x, 16.4, 0, 3.4, C.Glow, Mat.SmoothPlastic, { Ghost = true, Name = "Lamp" }), 26, 1.4)
	end
	p:Box(0, 15.2, 0, 20, 3.4, 1.6, C.White)
	p:Sign(text, 0, 15.5, -1, 19, 2.8, 0, C.Purple)
	p:Sign(text, 0, 15.5, 1, 19, 2.8, 180, C.Purple)
	for i = 1, RIM do
		local a = i / RIM * math.pi * 2
		local y = CENTER + math.sin(a) * RADIUS
		p:Box(math.cos(a) * RADIUS, y - 1.45, 0, 1.3, 2.9, 1.8, if i % 2 == 0 then C.Yellow else C.Coral, nil, {
			Name = "Rim", Rot = CFrame.Angles(0, 0, a), Shadow = false, Ghost = y < 3,
		})
	end
	-- the light: two discs and turning rays
	local lying = CFrame.Angles(math.pi / 2, 0, 0)
	p:Cyl(0, CENTER - 0.15, 0, RADIUS - 0.5, 0.3, light, Mat.Neon, { Name = "Light", Rot = lying, Ghost = true, T = 0.15, Shadow = false })
	p:Cyl(0, CENTER - 0.25, 0, 3, 0.5, C.White, Mat.Neon, { Name = "Light", Rot = lying, Ghost = true, T = 0.3, Shadow = false })
	local rays = p:Sub("Rays", CFrame.new(0, CENTER, 0))
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		rays:Box(math.cos(a) * 4, math.sin(a) * 4 - 0.4, 0, 3.6, 0.8, 0.6, light:Lerp(C.White, 0.6), Mat.Neon, {
			Rot = CFrame.Angles(0, 0, a + 0.5), Ghost = true, T = 0.2, Shadow = false,
		})
	end
	rays:Animate("Spin", 0.12, Vector3.zAxis)
	p:Fx("FairyDust", 0, CENTER - 5, 0, Vector3.new(12, 10, 5))
end

return Portal
