--!strict
--[[
	Eggs: Model { Shell (PrimaryPart, invisible core), Top (Model), Bottom (Model) }.
	Top and Bottom both contain their own decoration, so the hatch animation can move them apart with
	Model:PivotTo (each half has a PrimaryPart named "Dome"). About 2.4 studs wide and 3 studs high.
]]
local Eggs = require(script.Parent.Parent.Config.Eggs)

local EggModelBuilder = {}

local v3 = Vector3.new
local WIDTH = 2.3
local SEAM = 1.25 -- height of the widest point, where the halves meet
local TOP = 1.75 -- radius upwards

local templates: { [string]: Model } = {}

type Context = { Top: Model, Bottom: Model }

local function newPart(parent: Instance, name: string, shape: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = size.Magnitude > 1.2
	part.Material = material or Enum.Material.SmoothPlastic
	part.Color = color
	if shape == "Sphere" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	elseif shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	end
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

-- Point and outward frame on the shell. t: -1 (bottom) .. 1 (tip), angle in degrees (0 = front, -Z).
local function surface(t: number, angle: number): CFrame
	local a = math.rad(angle)
	local ry = if t >= 0 then TOP else SEAM
	local ring = math.sqrt(math.max(0, 1 - t * t)) * WIDTH / 2
	local position = v3(math.sin(a) * ring, SEAM + t * ry, -math.cos(a) * ring)
	local normal = v3(math.sin(a) * ring / (WIDTH / 2) ^ 2, t / ry, -math.cos(a) * ring / (WIDTH / 2) ^ 2).Unit
	local up = if math.abs(normal.Y) > 0.98 then v3(0, 0, 1) else v3(0, 1, 0)
	return CFrame.lookAt(position, position + normal, up)
end

local function half(ctx: Context, t: number): Model
	return if t >= 0 then ctx.Top else ctx.Bottom
end

-- Horizontal band around the shell.
local function band(ctx: Context, t: number, height: number, color: Color3, grow: number, material: Enum.Material?)
	local ry = if t >= 0 then TOP else SEAM
	local ring = math.sqrt(1 - t * t) * WIDTH
	newPart(half(ctx, t), "Band", "Cylinder", v3(height, ring + grow, ring + grow), CFrame.new(0, SEAM + t * ry, 0) * CFrame.Angles(0, 0, math.pi / 2), color, material)
end

local function star(parent: Instance, at: CFrame, size: number, color: Color3)
	for _, spin in { 0, 45 } do
		newPart(parent, "Star", "Block", v3(size, size, 0.12), at * CFrame.Angles(0, 0, math.rad(spin)), color, Enum.Material.Neon)
	end
end

local PATTERNS: { [string]: (Context, Color3, Color3) -> () } = {
	Dots = function(ctx, base, accent)
		local spots = { { 0.42, 0, 0.62 }, { 0.3, 95, 0.5 }, { 0.5, 180, 0.56 }, { 0.3, 268, 0.52 }, { 0.78, 60, 0.38 }, { 0.8, 235, 0.36 }, { 0.12, 48, 0.36 },
			{ -0.35, 28, 0.5 }, { -0.5, 100, 0.56 }, { -0.3, 160, 0.42 }, { -0.5, 222, 0.52 }, { -0.36, 318, 0.56 } }
		for i, s in spots do
			local color = if i % 3 == 0 then accent:Lerp(Color3.new(1, 1, 1), 0.45) else accent
			newPart(half(ctx, s[1]), "Dot", "Sphere", v3(s[3], s[3], 0.14), surface(s[1], s[2]), color)
		end
	end,
	Stripes = function(ctx, base, accent)
		band(ctx, 0.22, 0.26, accent, 0.05)
		band(ctx, 0.56, 0.2, accent, 0.08)
		band(ctx, 0.82, 0.12, accent, 0.12)
		band(ctx, -0.24, 0.24, accent, 0.05)
		band(ctx, -0.62, 0.2, accent, 0.12)
		for i = 0, 5 do -- buttons on the middle stripe
			newPart(ctx.Top, "Button", "Sphere", v3(0.24, 0.24, 0.16), surface(0.22, i * 60), Color3.new(1, 1, 1))
		end
	end,
	Moss = function(ctx, base, accent)
		local moss = base:Lerp(Color3.fromRGB(60, 120, 50), 0.6)
		for _, s in { { 0.9, 0, 1.25 }, { 0.7, 70, 0.9 }, { 0.72, 190, 0.95 }, { 0.6, 300, 0.8 }, { -0.2, 40, 0.8 }, { -0.45, 150, 0.9 }, { -0.3, 262, 0.84 } } do
			newPart(half(ctx, s[1]), "Moss", "Sphere", v3(s[3], s[3] * 0.8, 0.34), surface(s[1], s[2]), moss)
		end
		for i, s in { { 0.32, 20, 0.2 }, { 0.2, 130, 0.24 }, { 0.38, 236, 0.2 }, { -0.62, 340, 0.24 }, { -0.12, 330, 0.18 } } do
			newPart(half(ctx, s[1]), "Speckle", "Sphere", v3(s[3], s[3] * 1.4, 0.1), surface(s[1], s[2]), accent)
		end
		-- mushroom and leaf
		local at = surface(0.62, 28)
		newPart(ctx.Top, "Stem", "Sphere", v3(0.2, 0.2, 0.62), at * CFrame.new(0, 0, -0.24), Color3.fromRGB(255, 240, 215))
		newPart(ctx.Top, "Cap", "Sphere", v3(0.62, 0.62, 0.36), at * CFrame.new(0, 0, -0.52), Color3.fromRGB(226, 96, 74))
		newPart(ctx.Top, "Leaf", "Sphere", v3(0.4, 0.95, 0.12), CFrame.new(-0.18, SEAM + TOP + 0.24, 0) * CFrame.Angles(0, 0.4, math.rad(36)), Color3.fromRGB(166, 210, 90))
	end,
	Waves = function(ctx, base, accent)
		for i = 0, 9 do -- two wavy crests, one per half
			local wave = if i % 2 == 0 then 0.09 else -0.03
			newPart(ctx.Top, "Wave", "Sphere", v3(0.78, 0.28, 0.2), surface(0.3 + wave, i * 36) * CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 0 else 180)), accent)
			newPart(ctx.Bottom, "Wave", "Sphere", v3(0.74, 0.28, 0.2), surface(-0.38 + wave, i * 36 + 18), base:Lerp(accent, 0.45))
		end
		for _, s in { { 0.7, 20, 0.26 }, { 0.62, 140, 0.32 }, { 0.78, 250, 0.22 } } do
			newPart(ctx.Top, "Bubble", "Sphere", v3(s[3], s[3], s[3]), surface(s[1], s[2]), Color3.new(1, 1, 1), Enum.Material.Glass)
		end
		local shell = surface(0.62, -28) -- scallop shell
		for i = -2, 2 do
			newPart(ctx.Top, "Scallop", "Sphere", v3(0.17, 0.62, 0.16), shell * CFrame.Angles(0, 0, math.rad(i * 26)) * CFrame.new(0, 0.2, -0.04), Color3.fromRGB(255, 190, 170))
		end
	end,
	Crown = function(ctx, base, accent)
		local gold = Enum.Material.Metal
		band(ctx, 0.05, 0.2, accent, 0.1, gold)
		band(ctx, -0.55, 0.14, accent, 0.12, gold)
		band(ctx, 0.8, 0.3, accent, 0.24, gold)
		local gem = { Color3.fromRGB(235, 70, 90), Color3.fromRGB(80, 190, 255) }
		for i = 0, 5 do
			local a = i * 60
			local rim = surface(0.8, a)
			local out = v3(math.sin(math.rad(a)), 0, -math.cos(math.rad(a)))
			newPart(ctx.Top, "CrownPoint", "Sphere", v3(0.3, 0.86, 0.2), CFrame.lookAt(rim.Position + v3(0, 0.36, 0) + out * 0.12, rim.Position + v3(0, 0.36, 0) + out), accent, gold)
			newPart(ctx.Top, "Gem", "Sphere", v3(0.26, 0.32, 0.18), surface(0.05, a) * CFrame.new(0, 0, -0.06), gem[i % 2 + 1], Enum.Material.Glass)
		end
		for i = 0, 3 do
			newPart(ctx.Bottom, "Diamond", "Block", v3(0.34, 0.34, 0.14), surface(-0.26, i * 90 + 45) * CFrame.Angles(0, 0, math.pi / 4), accent, gold)
		end
		newPart(ctx.Top, "Orb", "Sphere", v3(0.42, 0.42, 0.42), CFrame.new(0, SEAM + TOP + 0.12, 0), gem[1], Enum.Material.Glass)
	end,
	Stars = function(ctx, base, accent)
		for _, s in { { 0.4, 0, 0.46 }, { 0.3, 110, 0.36 }, { 0.42, 230, 0.4 }, { 0.8, 60, 0.26 }, { 0.78, 190, 0.24 }, { -0.4, 50, 0.36 }, { -0.34, 170, 0.42 }, { -0.45, 290, 0.38 } } do
			star(half(ctx, s[1]), surface(s[1], s[2]), s[3], accent)
		end
		-- orbiting comet trail
		for i = 0, 6 do
			local a = math.rad(i * 26 - 110)
			local size = 0.12 + i * 0.045
			newPart(ctx.Bottom, "Comet", "Sphere", v3(size, size, size), CFrame.new(math.sin(a) * 1.5, SEAM - 0.1 + math.sin(a) * 0.34, -math.cos(a) * 1.5), accent:Lerp(Color3.new(1, 1, 1), i / 8), Enum.Material.Neon)
		end
		newPart(ctx.Top, "Tip", "Sphere", v3(0.62, 0.3, 0.62), CFrame.new(0, SEAM + TOP - 0.06, 0), accent, Enum.Material.Neon)
	end,
}

local function buildTemplate(eggId: string): Model
	local egg = Eggs[eggId]
	assert(egg, "Unknown egg " .. eggId)
	local look = egg.Look
	local model = Instance.new("Model")
	model.Name = eggId
	-- invisible, unrotated core: keeps pivot and bounding box stable while the halves move
	local core = newPart(model, "Shell", "Block", v3(WIDTH, SEAM + TOP, WIDTH), CFrame.new(0, (SEAM + TOP) / 2, 0), look.Base)
	core.Transparency = 1
	core.CastShadow = false
	model.PrimaryPart = core

	local top, bottom = Instance.new("Model"), Instance.new("Model")
	top.Name, bottom.Name = "Top", "Bottom"
	bottom.PrimaryPart = newPart(bottom, "Dome", "Sphere", v3(WIDTH, SEAM * 2, WIDTH), CFrame.new(0, SEAM, 0), look.Base)
	-- a hair wider than the lower half, so the hidden caps never flicker
	top.PrimaryPart = newPart(top, "Dome", "Sphere", v3(WIDTH + 0.01, TOP * 2 - (TOP - SEAM) * 1.5, WIDTH + 0.01), CFrame.new(0, SEAM, 0), look.Base)
	top.Parent = model
	bottom.Parent = model
	local pattern = PATTERNS[look.Pattern] or PATTERNS.Dots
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
