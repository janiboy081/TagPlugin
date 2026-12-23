--!strict
-- Stargazer hill and the hidden crystals of Config/Secrets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Secrets = require(ReplicatedStorage.Shared.Config.Secrets)
local Kit = require(script.Parent.Kit)
local C, Mat = Kit.C, Enum.Material
local v3 = Vector3.new

local SecretPlaces = {}

local function stargazerHill(map: Kit.Kit)
	-- top of the terrain hill at (-520, 26, 330), see Ground
	local s = map:Sub("StargazerHill", CFrame.new(-520, 26, 330))
	s:Cyl(0, -4, 0, 13, 4.8, C.DarkStone, Mat.Slate, { Shadow = false })
	s:Cyl(0, -4, 0, 9, 4.9, Color3.fromRGB(64, 62, 110), Mat.Marble, { Shadow = false })
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2 + 0.2
		s:Ball(math.cos(a) * 7, 0.75, math.sin(a) * 7, 0.6, C.Glow, Mat.Neon, { Ghost = true })
		if i % 2 == 0 then
			s:Box(math.cos(a) * 11.4, 0.5, math.sin(a) * 11.4, 1.6, 6, 2.6, C.Stone, Mat.Slate, { Rot = CFrame.Angles(0, -a, 0) })
		end
	end
	s:Cyl(0, 0.8, 0, 0.5, 4, C.Metal, Mat.Metal)
	s:Beam(v3(-2, 3.6, 1), v3(3, 7.4, -2), 1.6, 1.6, C.Teal, Mat.Metal)
	s:Beam(v3(3, 7.4, -2), v3(3.8, 8, -2.5), 2, 2, C.Yellow, Mat.Metal)
	s:Bench(-6, 5, 0, 0.8)
	s:Sign("✨ Hier sind die Sterne ganz nah ✨", 6, 2.6, 7, 8, 1.8, 0, C.Purple, C.White, true)
	s:Box(6, 0.8, 7, 0.5, 2, 0.5, C.DarkWood, Mat.Wood)
	s:Fx("FairyDust", 0, 6, 0, v3(24, 8, 24))
end

function SecretPlaces.Build(map: Kit.Kit)
	stargazerHill(map)
	local crystals = map:Sub("Secrets")
	local ids = {}
	for id in Secrets.List do
		table.insert(ids, id)
	end
	table.sort(ids)
	for index, id in ids do
		local color = Kit.Rainbow[(index - 1) % #Kit.Rainbow + 1]
		local model = crystals:Sub("Secret_" .. id, CFrame.new(Secrets.List[id].Position))
		model:Box(0, -1.1, 0, 1.3, 2.2, 1.3, color, Mat.Neon, { Rot = CFrame.Angles(math.rad(45), 0, math.rad(35)), Ghost = true })
		model:Box(0, -0.7, 0, 1.4, 1.4, 1.4, color:Lerp(C.White, 0.5), Mat.Glass, { Rot = CFrame.Angles(math.rad(45), math.rad(45), 0), Ghost = true, T = 0.3 })
		model:Interact("Secret", id, 0, 0, 0, { Prompt = "Einsammeln", Object = "Funkelnder Kristall", Hold = 0.6, Range = 8 })
		model.Parent:SetAttribute("SecretId", id)
		model.Parent:AddTag("SecretCrystal")
		model:Animate("Spin", 0.2)
	end
end

return SecretPlaces
