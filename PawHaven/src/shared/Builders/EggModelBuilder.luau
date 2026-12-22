--!strict
--[[
	Eggs: Model { Shell (PrimaryPart, invisible core), Top (Model), Bottom (Model) }.
	Top and Bottom both contain their own decoration (Egg/Patterns), so the hatch animation can move them apart
	with Model:PivotTo (each half has a PrimaryPart named "Dome"). About 2.6 studs wide and 3.3 studs high.
]]
local Eggs = require(script.Parent.Parent.Config.Eggs)
local Patterns = require(script.Parent.Egg.Patterns)
local Shell = require(script.Parent.Egg.Shell)

local EggModelBuilder = {}

local v3 = Vector3.new
local WIDTH, SEAM, TOP = Shell.WIDTH, Shell.SEAM, Shell.TOP

local templates: { [string]: Model } = {}

local function buildTemplate(eggId: string): Model
	local egg = Eggs[eggId]
	assert(egg, "Unknown egg " .. eggId)
	local look = egg.Look
	local model = Instance.new("Model")
	model.Name = eggId
	-- invisible, unrotated core: keeps pivot and bounding box stable while the halves move
	local core = Shell.Part(model, "Shell", "Block", v3(WIDTH, SEAM + TOP, WIDTH), CFrame.new(0, (SEAM + TOP) / 2, 0), look.Base, nil, 1)
	core.CastShadow = false
	model.PrimaryPart = core

	local top, bottom = Instance.new("Model"), Instance.new("Model")
	top.Name, bottom.Name = "Top", "Bottom"
	local center = CFrame.new(0, SEAM, 0)
	if look.Pattern == "Pixels" then
		-- small glowing cores; the layers of the pattern hide them until the egg opens
		for _, half in { top, bottom } do
			half.PrimaryPart = Shell.Part(half, "Dome", "Block", v3(1, 0.5, 1), center, Color3.fromRGB(255, 236, 170), Enum.Material.Neon)
		end
	else
		bottom.PrimaryPart = Shell.Part(bottom, "Dome", "Sphere", v3(WIDTH, SEAM * 2, WIDTH), center, look.Base)
		-- a hair smaller than the lower half, so the hidden caps never flicker
		top.PrimaryPart = Shell.Part(top, "Dome", "Sphere", v3(WIDTH - 0.01, SEAM * 2 - 0.01, WIDTH - 0.01), center, look.Base)
		for _, cone in Shell.CONES do
			Shell.Part(top, "Cone", "Sphere", v3(cone[2] * 2, cone[3] * 2, cone[2] * 2), CFrame.new(0, cone[1], 0), look.Base)
		end
	end
	top.Parent = model
	bottom.Parent = model
	local pattern = Patterns[look.Pattern] or Patterns.Dots
	pattern({ Top = top, Bottom = bottom }, look.Base, look.Accent)
	model:SetAttribute("EggId", eggId)
	model:SetAttribute("GroundOffset", (SEAM + TOP) / 2)
	return model
end

function EggModelBuilder.Build(eggId: string): Model
	local template = templates[eggId]
	if not template then
		template = buildTemplate(eggId)
		templates[eggId] = template
	end
	return template:Clone()
end

return EggModelBuilder
