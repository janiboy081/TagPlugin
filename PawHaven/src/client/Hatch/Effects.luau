--!strict
-- Every egg has its own way to wiggle (Motions) and to burst (Bursts); key = Look.HatchEffect.
local RunService = game:GetService("RunService")
local Stage = require(script.Parent.Stage)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local WHITE = Color3.new(1, 1, 1)
local TAU = math.pi * 2

local function rnd(low: number, high: number): number
	return low + math.random() * (high - low)
end

local Effects = {}

-- p: progress 0..1 (intensity grows with it), time in seconds -> offset of the egg around its base
Effects.Motions = {
	Confetti = function(p: number, time: number): CFrame -- happy tilting
		return CFrame.Angles(0, 0, math.sin(time * (8 + p * 10)) * (0.05 + p * 0.22))
	end,
	Pop = function(p: number, time: number): CFrame -- hopping
		local hop = math.abs(math.sin(time * (5 + p * 5)))
		return CFrame.new(0, hop * (0.1 + p * 0.45), 0) * CFrame.Angles(0, 0, math.sin(time * 9) * 0.06 * (1 + p))
	end,
	Leaves = function(p: number, time: number): CFrame -- rustling with pauses
		local gust = math.max(0, math.sin(time * 3.2)) ^ 0.5
		return CFrame.Angles(math.sin(time * 21) * 0.05 * gust, math.sin(time * 1.6) * 0.5, math.sin(time * 26) * (0.05 + p * 0.16) * gust)
	end,
	Bubbles = function(p: number, time: number): CFrame -- bobbing on waves
		return CFrame.new(math.sin(time * 2.4) * 0.16, math.sin(time * 4) * (0.08 + p * 0.16), 0)
			* CFrame.Angles(math.sin(time * 3) * 0.08, 0, math.sin(time * (3 + p * 7)) * (0.1 + p * 0.16))
	end,
	GoldBurst = function(p: number, time: number): CFrame -- majestic, ever faster pirouette while rising
		return CFrame.new(0, p * 0.35, 0) * CFrame.Angles(0, p * p * p * 26, math.sin(time * 16) * 0.05 * p)
	end,
	Blocks = function(p: number, time: number): CFrame -- jerky quarter steps, like an old video game
		local step = math.floor(time * (5 + p * 7))
		return CFrame.new(0, (step % 2) * (0.1 + p * 0.25), 0) * CFrame.Angles(0, (step // 2 % 4) * math.pi / 2 * (if p > 0.5 then 1 else 0), (step % 3 - 1) * (0.05 + p * 0.1))
	end,
	Lightning = function(p: number, time: number): CFrame -- electric jitter in shocks
		local shock = if math.sin(time * (4 + p * 8)) > 0.2 then 1 else 0.15
		local amount = (0.02 + p * 0.11) * shock
		return CFrame.new(rnd(-amount, amount), rnd(0, amount), 0) * CFrame.Angles(0, 0, rnd(-amount, amount) * 1.6)
	end,
} :: { [string]: (p: number, time: number) -> CFrame }

local function sparks(stage: Stage.Stage, count: number, colors: { Color3 }, speed: number, text: string?)
	for i = 1, count do
		local angle = i / count * TAU + rnd(-0.2, 0.2)
		local v = speed * rnd(0.45, 1.1)
		local size = rnd(12, 26)
		stage.Particles.Emit({
			Shape = if text then "Text" else "Round",
			Text = text,
			Color = colors[i % #colors + 1],
			Width = size,
			X = math.cos(angle) * 40,
			Y = math.sin(angle) * 40,
			VX = math.cos(angle) * v,
			VY = math.sin(angle) * v,
			Drag = 1.8,
			Spin = rnd(-180, 180),
			Grow = 0.4,
			Life = rnd(0.8, 1.5),
		} :: any)
	end
end

local function rings(stage: Stage.Stage, colors: { Color3 }, count: number)
	for i = 1, count do
		stage.Particles.Emit({ Shape = "Ring", Color = colors[i % #colors + 1], Width = 90, X = 0, Y = 0, Grow = 8, Life = 0.9, Delay = (i - 1) * 0.12 } :: any)
	end
end

Effects.Bursts = {
	Confetti = function(stage: Stage.Stage, base: Color3, accent: Color3)
		local colors = { accent, Color3.fromRGB(255, 205, 80), Color3.fromRGB(100, 200, 255), Color3.fromRGB(255, 130, 180), Color3.fromRGB(130, 220, 130) }
		stage.Flash(WHITE, 0.8)
		for i = 1, 80 do
			local angle = rnd(-math.pi * 0.92, -math.pi * 0.08) -- upward fan
			local v = rnd(350, 950)
			stage.Particles.Emit({
				Shape = "Rect",
				Color = colors[i % #colors + 1],
				Width = rnd(8, 14),
				Height = rnd(14, 24),
				X = 0,
				Y = 30,
				VX = math.cos(angle) * v,
				VY = math.sin(angle) * v,
				Gravity = 900,
				Drag = 0.9,
				Rotation = rnd(0, 360),
				Spin = rnd(-500, 500),
				Sway = rnd(4, 14),
				Life = rnd(1.8, 3),
			} :: any)
		end
	end,
	Pop = function(stage: Stage.Stage, base: Color3, accent: Color3)
		stage.Flash(WHITE, 0.9)
		stage.Shake(12)
		rings(stage, { accent, WHITE, base }, 4)
		sparks(stage, 34, { accent, WHITE, accent:Lerp(WHITE, 0.5) }, 620)
	end,
	Leaves = function(stage: Stage.Stage, base: Color3, accent: Color3)
		stage.Flash(base:Lerp(WHITE, 0.6), 0.7)
		local leaves = { "🍃", "🍂", "🍁", "🌿" }
		for i = 1, 46 do
			local angle = rnd(0, TAU)
			local v = rnd(150, 620)
			stage.Particles.Emit({
				Shape = "Text",
				Text = leaves[i % #leaves + 1],
				Color = WHITE,
				Width = rnd(24, 46),
				X = math.cos(angle) * 30,
				Y = math.sin(angle) * 30,
				VX = math.cos(angle) * v,
				VY = math.sin(angle) * v - 160,
				Gravity = 170,
				Drag = 1.5,
				Rotation = rnd(0, 360),
				Spin = rnd(-140, 140),
				Sway = rnd(16, 40),
				Life = rnd(2, 3.4),
			} :: any)
		end
	end,
	Bubbles = function(stage: Stage.Stage, base: Color3, accent: Color3)
		stage.Flash(accent, 0.7)
		rings(stage, { accent, base }, 2)
		for i = 1, 44 do
			stage.Particles.Emit({
				Shape = if i % 3 == 0 then "Round" else "Ring",
				Color = if i % 2 == 0 then accent else base:Lerp(WHITE, 0.4),
				Alpha = if i % 3 == 0 then 0.5 else 0.1,
				Width = rnd(12, 54),
				X = rnd(-90, 90),
				Y = rnd(-40, 90),
				VX = rnd(-220, 220),
				VY = rnd(-260, -60),
				Gravity = -130,
				Drag = 0.8,
				Sway = rnd(8, 26),
				Grow = 1.3,
				Life = rnd(1.4, 2.8),
				Delay = rnd(0, 0.5),
			} :: any)
		end
	end,
	GoldBurst = function(stage: Stage.Stage, base: Color3, accent: Color3)
		stage.Flash(accent:Lerp(WHITE, 0.4), 0.95)
		stage.Shake(10)
		for i = 1, 12 do -- beams shooting out of the centre
			local angle = i / 12 * TAU
			stage.Particles.Emit({
				Shape = "Rect",
				Color = if i % 2 == 0 then accent else accent:Lerp(WHITE, 0.5),
				Width = 10,
				Height = 130,
				X = math.cos(angle) * 60,
				Y = math.sin(angle) * 60,
				VX = math.cos(angle) * 700,
				VY = math.sin(angle) * 700,
				Drag = 1.6,
				Rotation = math.deg(angle) + 90,
				Grow = 1.8,
				Life = 0.9,
			} :: any)
		end
		sparks(stage, 44, { accent, WHITE, base:Lerp(WHITE, 0.4) }, 560, "✦")
		stage.Particles.Emit({ Shape = "Text", Text = "👑", Color = WHITE, Width = 90, X = 0, Y = 0, VY = -420, Gravity = 420, Life = 1.7 } :: any)
	end,
	Blocks = function(stage: Stage.Stage, base: Color3, accent: Color3)
		local colors = { base, accent, WHITE, Color3.fromRGB(255, 209, 92), Color3.fromRGB(180, 140, 255) }
		stage.Flash(WHITE, 0.8)
		stage.Shake(10)
		for i = 1, 60 do -- upright squares that burst apart and drop
			local angle = rnd(0, TAU)
			local v = rnd(180, 760)
			local size = 10 * math.random(1, 4)
			stage.Particles.Emit({
				Shape = "Rect",
				Color = colors[i % #colors + 1],
				Width = size,
				Height = size,
				X = math.cos(angle) * 40,
				Y = math.sin(angle) * 40,
				VX = math.cos(angle) * v,
				VY = math.sin(angle) * v - 260,
				Gravity = 900,
				Drag = 0.7,
				Life = rnd(1.2, 2.2),
			} :: any)
		end
	end,
	Lightning = function(stage: Stage.Stage, base: Color3, accent: Color3)
		stage.Flash(accent:Lerp(WHITE, 0.6), 0.6) -- one soft flash only, no strobing
		stage.Shake(18)
		rings(stage, { accent }, 2)
		sparks(stage, 30, { accent, WHITE }, 720)
		-- jagged bolts; their segments are created once and redrawn a few times
		local BOLTS, SEGMENTS, LENGTH = 7, 6, 62
		local layer = UIKit.New("Frame", { Name = "Bolts", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, Stage.VIEW_Y), Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = stage.Root })
		local parts: { Frame } = {}
		for i = 1, BOLTS * SEGMENTS do
			parts[i] = UIKit.New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = if i % 2 == 0 then WHITE else accent,
				Parent = layer,
			})
		end
		local function draw()
			local index = 0
			for bolt = 1, BOLTS do
				local heading = bolt / BOLTS * TAU + rnd(-0.25, 0.25)
				local x, y = math.cos(heading) * 40, math.sin(heading) * 40
				for segment = 1, SEGMENTS do
					index += 1
					local angle = heading + rnd(-0.75, 0.75)
					local nx, ny = x + math.cos(angle) * LENGTH, y + math.sin(angle) * LENGTH
					local part = parts[index]
					part.Position = UDim2.new(0.5, (x + nx) / 2, 0.5, (y + ny) / 2)
					part.Size = UDim2.fromOffset(LENGTH + 4, 9 - segment)
					part.Rotation = math.deg(angle)
					x, y = nx, ny
				end
			end
		end
		draw()
		task.spawn(function()
			local life, redraw = 0, 0
			while life < 0.8 and layer.Parent do
				local dt = RunService.RenderStepped:Wait()
				life += dt
				redraw += dt
				if redraw > 0.13 then
					redraw = 0
					draw()
				end
				for _, part in parts do
					part.BackgroundTransparency = life / 0.8
				end
			end
			layer:Destroy()
		end)
	end,
} :: { [string]: (stage: Stage.Stage, base: Color3, accent: Color3) -> () }

function Effects.Motion(name: string): (p: number, time: number) -> CFrame
	return Effects.Motions[name] or Effects.Motions.Confetti
end

function Effects.Burst(name: string, stage: Stage.Stage, base: Color3, accent: Color3)
	(Effects.Bursts[name] or Effects.Bursts.Pop)(stage, base, accent)
end

return Effects
