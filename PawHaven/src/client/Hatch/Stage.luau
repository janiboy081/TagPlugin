--!strict
--[[
	Full-screen stage for hatching and fusion: backdrop, light rays, one 3D view, 2D effects and a white flash.
	A single RenderStepped connection drives everything that was registered with Add().
]]
local RunService = game:GetService("RunService")

local Particles = require(script.Parent.Particles)
local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)

export type Stage = {
	Root: Frame,
	View: ViewportFrame,
	Particles: Particles.Particles,
	Skipped: boolean,
	Closed: boolean,
	Add: (step: (dt: number) -> ()) -> (),
	Wait: (seconds: number, step: ((t: number, dt: number) -> ())?) -> (),
	Flash: (color: Color3, strength: number) -> (),
	Shake: (amount: number) -> (),
	Frame: (center: Vector3, radius: number) -> (),
	Rays: (color: Color3, rank: number) -> (),
	Close: () -> (),
}

-- Everything is laid out around the centre; the 3D view is this much higher.
local VIEW_SIZE = 420
local VIEW_Y = -60

local Stage = {}
Stage.VIEW_SIZE = VIEW_SIZE
Stage.VIEW_Y = VIEW_Y

function Stage.new(tint: Color3): Stage
	local gui, root = UIKit.Screen("Hatch", Theme.Layer.Overlay)
	local dark = Theme.Colors.Shade:Lerp(tint, 0.12)
	local backdrop = UIKit.New("TextButton", {
		Name = "Backdrop",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
		-- larger than the root: also covers the top bar area
		Position = UDim2.fromScale(-0.5, -0.5),
		Size = UDim2.fromScale(2, 2),
		Parent = root,
	}, {
		UIKit.New("UIGradient", { Rotation = 90, Color = ColorSequence.new(dark:Lerp(tint, 0.25), dark) }),
	})
	local function layer(name: string, z: number): Frame
		return UIKit.New("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = root })
	end
	local rays = UIKit.New("Frame", {
		Name = "Rays",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, VIEW_Y),
		Size = UDim2.fromOffset(900, 900),
		ZIndex = 2,
		Parent = root,
	})
	local view = UIKit.New("ViewportFrame", {
		Name = "View",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, VIEW_Y),
		Size = UDim2.fromOffset(VIEW_SIZE, VIEW_SIZE),
		Ambient = Color3.fromRGB(190, 190, 200),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(0.6, -1.5, 1),
		ZIndex = 3,
		Parent = root,
	})
	local camera = UIKit.New("Camera", { FieldOfView = 40, Parent = view })
	view.CurrentCamera = camera
	local effects = layer("Effects", 4)
	effects.Position = UDim2.fromOffset(0, VIEW_Y)
	local flash = UIKit.New("Frame", {
		Name = "Flash",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(-0.5, -0.5),
		Size = UDim2.fromScale(2, 2),
		ZIndex = 5,
		Parent = root,
	})

	local steps: { (number) -> () } = {}
	local shake = 0
	local flashStrength = 0
	local stage: Stage
	stage = {
		Root = root,
		View = view,
		Particles = Particles.new(effects),
		Skipped = false,
		Closed = false,
	} :: any

	function stage.Add(step: (dt: number) -> ())
		table.insert(steps, step)
	end
	-- Runs step(t 0..1, dt) every frame. A click on the backdrop ends all waits.
	function stage.Wait(seconds: number, step: ((t: number, dt: number) -> ())?)
		local time = 0
		while time < seconds and not stage.Skipped and not stage.Closed do
			local dt = RunService.RenderStepped:Wait()
			time += dt
			if step then
				step(math.min(1, time / seconds), dt)
			end
		end
	end
	function stage.Flash(color: Color3, strength: number)
		flash.BackgroundColor3 = color
		flashStrength = strength
	end
	function stage.Shake(amount: number)
		shake = math.max(shake, amount)
	end
	function stage.Frame(center: Vector3, radius: number)
		local direction = Vector3.new(0, 0.22, -1).Unit
		camera.CFrame = CFrame.lookAt(center + direction * (radius / math.tan(math.rad(20))), center)
	end
	function stage.Rays(color: Color3, rank: number)
		rays:ClearAllChildren()
		local beams = 5 + rank
		for i = 1, beams do
			UIKit.New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(if i % 2 == 0 then 34 else 62, 900),
				Rotation = i * 180 / beams,
				BackgroundColor3 = if i % 2 == 0 then color:Lerp(Color3.new(1, 1, 1), 0.4) else color,
				Parent = rays,
			}, {
				UIKit.New("UIGradient", {
					Rotation = 90,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.5, 0.35),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}),
			})
		end
	end
	local connection = RunService.RenderStepped:Connect(function(dt)
		rays.Rotation += dt * 14
		stage.Particles.Step(dt)
		for _, step in steps do
			step(dt)
		end
		if shake > 0 then
			shake = math.max(0, shake - dt * 40)
			view.Position = UDim2.new(0.5, (math.random() - 0.5) * 2 * shake, 0.5, VIEW_Y + (math.random() - 0.5) * 2 * shake)
		end
		if flashStrength > 0 then
			flashStrength = math.max(0, flashStrength - dt * 2.2)
			flash.BackgroundTransparency = 1 - flashStrength
		end
	end)
	backdrop.Activated:Connect(function()
		stage.Skipped = true
	end)
	function stage.Close()
		if stage.Closed then
			return
		end
		stage.Closed = true
		connection:Disconnect()
		gui:Destroy()
	end
	return stage
end

return Stage
