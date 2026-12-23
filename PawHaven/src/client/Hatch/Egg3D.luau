--!strict
-- The egg inside the stage: wiggle, growing cracks, shell halves and shards that fly apart.
local EggModelBuilder = require(game:GetService("ReplicatedStorage").Shared.Builders.EggModelBuilder)
local Shell = require(game:GetService("ReplicatedStorage").Shared.Builders.Egg.Shell)

export type Egg = {
	Radius: number,
	Center: Vector3,
	Pose: (offset: CFrame) -> (), -- offset around the base of the egg
	Crack: (progress: number) -> (), -- 0..1
	Break: () -> (),
	Fly: (dt: number) -> (), -- after Break
	Destroy: () -> (),
}

local CRACKS = 14
local SHARDS = 16
local FLIGHT = 0.7
local GRAVITY = 14

local function block(parent: Instance, name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.Color = color
	part.Parent = parent
	return part
end

local Egg3D = {}

function Egg3D.new(parent: Instance, eggId: string, base: Color3, accent: Color3): Egg
	local model = EggModelBuilder.Build(eggId)
	local core, size = model:GetBoundingBox()
	-- put the base on the origin; everything below works relative to that point
	model:PivotTo(CFrame.new(0, size.Y / 2, 0) * (core:Inverse() * model:GetPivot()))
	model.Parent = parent
	local shell = model.PrimaryPart
	local width: number = if shell then shell.Size.X else size.X
	local shellTop: number = if shell then shell.Position.Y + shell.Size.Y / 2 else size.Y
	local shellBottom: number = if shell then shell.Position.Y - shell.Size.Y / 2 else 0
	local top, bottom = model:FindFirstChild("Top"), model:FindFirstChild("Bottom")
	local seam = shellBottom + (shellTop - shellBottom) * Shell.SEAM / (Shell.SEAM + Shell.TOP)

	-- Zigzag around the front (-Z) just above the shell surface, from the middle outwards.
	local function onShell(angle: number, y: number): Vector3
		local ry = if y >= seam then shellTop - seam else seam - shellBottom
		local ring = math.sqrt(math.max(0, 1 - ((y - seam) / ry) ^ 2)) * width / 2 + 0.03
		return Vector3.new(math.sin(angle) * ring, y, -math.cos(angle) * ring)
	end
	local cracks: { Part } = {}
	local glow = accent:Lerp(Color3.new(1, 1, 1), 0.7)
	local points: { Vector3 } = {}
	for i = 0, CRACKS do
		points[i + 1] = onShell(math.rad((i / CRACKS - 0.5) * 170), seam + (if i % 2 == 0 then 0.17 else -0.13))
	end
	for i = 1, CRACKS do
		local a, b = points[i], points[i + 1]
		local part = block(model, "Crack", Vector3.new(0.075, 0.075, (b - a).Magnitude + 0.05), glow)
		part.Material = Enum.Material.Neon
		part.CFrame = CFrame.lookAt((a + b) / 2, b)
		part.Transparency = 1
		cracks[i] = part
	end

	local home = model:GetPivot()
	local halves: { { Model: Model, CFrame: CFrame, Velocity: Vector3, Spin: number } } = {}
	local shards: { { Part: Part, Velocity: Vector3, Spin: Vector3 } } = {}
	local fading: { { Part: BasePart, Start: number } } = {}
	local flight = 0

	return {
		Radius = math.max(size.X, size.Y) / 2,
		Center = Vector3.new(0, size.Y / 2, 0),
		Pose = function(offset: CFrame)
			model:PivotTo(offset * home)
		end,
		Crack = function(progress: number)
			-- index of the segment counted from the middle
			for i, part in cracks do
				local distance = math.abs(i - (CRACKS + 1) / 2) / (CRACKS / 2)
				part.Transparency = if progress > 0 and distance <= progress then 0 else 1
			end
		end,
		Break = function()
			for _, part in cracks do
				part:Destroy()
			end
			for i, half in { top, bottom } do
				if half and half:IsA("Model") then
					table.insert(halves, {
						Model = half,
						CFrame = half:GetPivot(),
						Velocity = if i == 1 then Vector3.new(0.8, 7, 1.5) else Vector3.new(0, -4, 1.5),
						Spin = if i == 1 then 5 else 0.6,
					})
					for _, part in half:GetDescendants() do
						if part:IsA("BasePart") then
							table.insert(fading, { Part = part, Start = part.Transparency })
						end
					end
				end
			end
			for i = 1, SHARDS do
				local angle = i / SHARDS * math.pi * 2
				local part = block(model, "Shard", Vector3.new(0.45, 0.35 + (i % 3) * 0.12, 0.07), if i % 3 == 0 then accent else base)
				local at = onShell(angle, seam + ((i % 4) - 1.5) * 0.35)
				part.CFrame = CFrame.lookAt(at, at * Vector3.new(2, 1, 2)) * CFrame.Angles(0, 0, i)
				table.insert(shards, {
					Part = part,
					Velocity = Vector3.new(math.sin(angle) * 5, 3 + (i % 5), -math.cos(angle) * 5),
					Spin = Vector3.new(i % 3 + 2, i % 4, i % 5) * 2,
				})
			end
		end,
		Fly = function(dt: number)
			flight += dt
			local alpha = math.clamp(flight / FLIGHT, 0, 1)
			for _, half in halves do
				half.CFrame = CFrame.new(half.Velocity * dt) * half.CFrame * CFrame.Angles(half.Spin * dt, 0, 0)
				half.Model:PivotTo(half.CFrame)
			end
			for _, entry in fading do
				entry.Part.Transparency = entry.Start + (1 - entry.Start) * alpha
			end
			for _, shard in shards do
				shard.Velocity -= Vector3.new(0, GRAVITY * dt, 0)
				shard.Part.CFrame = (shard.Part.CFrame + shard.Velocity * dt) * CFrame.Angles(shard.Spin.X * dt, shard.Spin.Y * dt, shard.Spin.Z * dt)
			end
		end,
		Destroy = function()
			model:Destroy()
		end,
	}
end

return Egg3D
