--!strict
-- Gives blocks the studded look chosen in Config/Studs.
local Config = require(script.Parent.Parent.Config.Studs)

local Studs = {}

local M = Enum.Material
local SMOOTH: { [Enum.Material]: boolean } = {
	[M.Neon] = true, [M.Glass] = true, [M.Metal] = true, [M.DiamondPlate] = true, [M.Fabric] = true, [M.Asphalt] = true,
	[M.Concrete] = true, [M.Ice] = true, [M.ForceField] = true, [M.Foil] = true, [M.Marble] = true,
}
-- thin layers on the ground that are studded as well (paths, forest floor)
local GROUND: { [Enum.Material]: boolean } = { [M.Grass] = true, [M.Sand] = true, [M.Ground] = true, [M.Cobblestone] = true, [M.WoodPlanks] = true }
local FACES = { "TopSurface", "BottomSurface", "LeftSurface", "RightSurface", "FrontSurface", "BackSurface" }

function Studs.Fits(part: BasePart): boolean
	if SMOOTH[part.Material] or part.Transparency > 0 or part:HasTag("NightWindow") or part:FindFirstChildWhichIsA("SurfaceGui") or part:FindFirstChildWhichIsA("DataModelMesh") then
		return false
	end
	if part:IsA("Part") and part.Shape ~= Enum.PartType.Block and part.Shape ~= Enum.PartType.Wedge then
		return false
	end
	local s = part.Size
	local small = math.min(s.X, s.Y, s.Z)
	local middle = s.X + s.Y + s.Z - small - math.max(s.X, s.Y, s.Z)
	return middle >= 1 and (small >= 0.5 or GROUND[part.Material] == true)
end

function Studs.Apply(part: BasePart)
	if Studs.Fits(part) then
		local surface = Config.Style == "Surface"
		-- only plain Plastic shows surface studs
		part.Material = if surface then M.Plastic else M.SmoothPlastic
		for _, face in FACES do
			(part :: any)[face] = if surface then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
		end
	end
end

function Studs.ApplyAll(root: Instance)
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			Studs.Apply(part)
		end
	end
end

return Studs
