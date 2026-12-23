--!strict
--[[
	Builds pets from primitive parts. Build() clones a cached template per pet, kind and age.

	Model attributes: PetId, Kind, Age, GroundOffset (height of the PrimaryPart center above the feet), Height,
	and the rig: J_<group> (pivot relative to the PrimaryPart) + P_<group> (parent group). Every part carries the
	attribute Group. client/PetRender/Rig reads this back for animation.
	Neon/Mega: parts marked as Glow use Material.Neon. Mega parts also carry the tag "MegaGlow" and the attribute
	GlowPhase; PetRenderController cycles their color in one shared loop, also inside ViewportFrames.
]]
local PetLooks = require(script.Parent.Parent.Config.PetLooks)
local PetMath = require(script.Parent.Parent.PetMath)
local Aquatic = require(script.Parent.Pet.Aquatic)
local Bird = require(script.Parent.Pet.Bird)
local Exotic = require(script.Parent.Pet.Exotic)
local Features = require(script.Parent.Pet.Features)
local Kit = require(script.Parent.Pet.Kit)
local Quadruped = require(script.Parent.Pet.Quadruped)
local Voxel = require(script.Parent.Pet.Voxel)

local ARCHETYPES: { [string]: (Kit.Kit, any, Features.Colors) -> () } = {
	Quadruped = Quadruped,
	Bird = Bird,
	Fish = Aquatic.Fish,
	Seahorse = Aquatic.Seahorse,
	Crab = Exotic.Crab,
	Frog = Exotic.Frog,
	Turtle = Exotic.Turtle,
	Serpent = Exotic.Serpent,
	Octopus = Exotic.Octopus,
	Moth = Exotic.Moth,
	Golem = Exotic.Golem,
	Spirit = Exotic.Spirit,
	Voxel = Voxel,
}

local PetModelBuilder = {}
PetModelBuilder.MEGA_TAG = "MegaGlow"

local templates: { [string]: Model } = {}
local fullAge = #PetMath.Ages

-- All pets have a big head, young ones an even bigger one.
local function headFactor(age: number): number
	return 1.14 + (fullAge - age) * 0.04
end

local function newPart(spec: Kit.PartSpec, size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = spec.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = spec.Material or Enum.Material.SmoothPlastic
	part.Color = spec.Color
	part.Transparency = spec.Transparency or 0
	-- tiny details do not need shadows
	part.CastShadow = size.Magnitude > 1
	if spec.Shape == "Sphere" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	elseif spec.Shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif spec.Shape == "Wedge" then
		part.Shape = Enum.PartType.Wedge
	end
	part.Size = size
	part.CFrame = cframe
	part:SetAttribute("Group", spec.Group)
	return part
end

-- Height of the lowest point of a rotated ellipsoid/box below its center.
local function reachDown(spec: Kit.PartSpec, size: Vector3): number
	local half = size / 2
	local cf = spec.CFrame
	local x, y, z = cf.RightVector.Y * half.X, cf.UpVector.Y * half.Y, cf.LookVector.Y * half.Z
	if spec.Shape == "Sphere" then
		return math.sqrt(x * x + y * y + z * z)
	end
	return math.abs(x) + math.abs(y) + math.abs(z)
end

local function buildTemplate(petId: string, kind: string, age: number): Model
	local look = PetLooks[petId]
	assert(look, "No look for pet " .. petId)
	local kit = Kit.new()
	ARCHETYPES[look.Archetype](kit, look, look.Colors)

	local parents: { [string]: string } = {}
	local pivots: { [string]: Vector3 } = {}
	for _, joint in kit.Joints do
		parents[joint.Name] = joint.Parent
		pivots[joint.Name] = joint.Pivot
	end
	local headPivot = pivots.Head
	local bigger = headFactor(age)
	local function inHead(group: string): boolean
		local node: string? = group
		while node do
			if node == "Head" then
				return true
			end
			node = parents[node]
		end
		return false
	end
	local function growHead(group: string, position: Vector3): Vector3
		if headPivot and inHead(group) then
			return headPivot + (position - headPivot) * bigger
		end
		return position
	end

	local scale: number = (look.Scale or 1) * PetMath.Ages[age].Scale
	local lowest, highest = math.huge, -math.huge
	local sizes: { Vector3 }, positions: { Vector3 } = {}, {}
	for i, spec in kit.Parts do
		local factor = if headPivot and inHead(spec.Group) then bigger else 1
		sizes[i] = spec.Size * factor * scale
		positions[i] = growHead(spec.Group, spec.CFrame.Position) * scale
		local reach = reachDown(spec, sizes[i])
		lowest = math.min(lowest, positions[i].Y - reach)
		highest = math.max(highest, positions[i].Y + reach)
	end

	local model = Instance.new("Model")
	model.Name = petId
	local lift = Vector3.new(0, -lowest, 0)
	local origin: Vector3? = nil
	for i, spec in kit.Parts do
		local position = positions[i] + lift
		local part = newPart(spec, sizes[i], CFrame.new(position) * spec.CFrame.Rotation)
		if spec.Glow then
			part:SetAttribute("Glow", true)
			if kind ~= "Normal" then
				part.Material = Enum.Material.Neon
				part.Color = look.Neon
				part.Transparency = 0
			end
			if kind == "Mega" then
				part:SetAttribute("GlowPhase", (i * 0.045) % 1)
				part:AddTag(PetModelBuilder.MEGA_TAG)
			end
		end
		part.Parent = model
		if not origin then -- the first part of every archetype is the unrotated body
			origin = position
			model.PrimaryPart = part
		end
	end
	assert(origin, "pet without parts")
	for _, joint in kit.Joints do
		local pivot = growHead(joint.Parent, joint.Pivot) * scale + lift
		model:SetAttribute("J_" .. joint.Name, pivot - origin)
		model:SetAttribute("P_" .. joint.Name, joint.Parent)
	end
	model:SetAttribute("PetId", petId)
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Age", age)
	model:SetAttribute("GroundOffset", origin.Y)
	model:SetAttribute("Height", highest - lowest)
	return model
end

-- kind: "Normal" (default) | "Neon" | "Mega"; age: 1..6 (default: full grown)
function PetModelBuilder.Build(petId: string, kind: string?, age: number?): Model
	local realKind = if kind == "Neon" or kind == "Mega" then kind else "Normal"
	local realAge = math.clamp(math.floor(age or fullAge), 1, fullAge)
	local key = `{petId}/{realKind}/{realAge}`
	local template = templates[key]
	if not template then
		template = buildTemplate(petId, realKind, realAge)
		templates[key] = template
	end
	return template:Clone()
end

return PetModelBuilder
