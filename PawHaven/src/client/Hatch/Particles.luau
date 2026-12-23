--!strict
-- Small 2D particle system made of GuiObjects. Coordinates are design pixels relative to the layer centre.
local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)

export type Spec = {
	Shape: "Rect" | "Round" | "Ring" | "Text",
	Text: string?,
	Color: Color3,
	Width: number,
	Height: number?,
	X: number,
	Y: number,
	VX: number?,
	VY: number?,
	Gravity: number?,
	Drag: number?, -- share of the speed lost per second
	Rotation: number?,
	Spin: number?,
	Sway: number?, -- horizontal amplitude
	Grow: number?, -- relative size at the end of life (1 = unchanged)
	Alpha: number?, -- start transparency
	Life: number,
	Delay: number?,
}

type Particle = { Gui: any, Stroke: any, Spec: Spec, X: number, Y: number, VX: number, VY: number, Time: number, Phase: number }

export type Particles = {
	Emit: (spec: Spec) -> (),
	Step: (dt: number) -> (),
	Count: () -> number,
}

local LIMIT = 160

local Particles = {}

function Particles.new(layer: Frame): Particles
	local list: { Particle } = {}

	local function place(p: Particle)
		local spec = p.Spec
		local t = math.clamp(p.Time / spec.Life, 0, 1)
		local size = 1 + ((spec.Grow or 1) - 1) * t
		local sway = if spec.Sway then math.sin(p.Time * 3 + p.Phase) * spec.Sway else 0
		p.Gui.Visible = p.Time >= 0
		p.Gui.Position = UDim2.new(0.5, p.X + sway, 0.5, p.Y)
		p.Gui.Size = UDim2.fromOffset(spec.Width * size, (spec.Height or spec.Width) * size)
		p.Gui.Rotation = (spec.Rotation or 0) + (spec.Spin or 0) * math.max(0, p.Time)
		-- opaque for the first 60 % of the life, then fading out
		local start = spec.Alpha or 0
		local alpha = start + (1 - start) * math.clamp((t - 0.6) / 0.4, 0, 1)
		if spec.Shape == "Text" then
			p.Gui.TextTransparency = alpha
		elseif p.Stroke then
			p.Stroke.Transparency = alpha
		else
			p.Gui.BackgroundTransparency = alpha
		end
	end

	return {
		Emit = function(spec: Spec)
			if #list >= LIMIT then
				return
			end
			local gui: any
			local stroke: any = nil
			if spec.Shape == "Text" then
				gui = UIKit.New("TextLabel", {
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Title,
					Text = spec.Text or "✦",
					TextColor3 = spec.Color,
					TextScaled = true,
				})
			else
				gui = UIKit.New("Frame", {
					BackgroundColor3 = spec.Color,
					BackgroundTransparency = if spec.Shape == "Ring" then 1 else 0,
				})
				if spec.Shape ~= "Rect" then
					UIKit.Corner(Theme.Corner.Pill).Parent = gui
				end
				if spec.Shape == "Ring" then
					stroke = UIKit.Stroke(spec.Color, 5)
					stroke.Parent = gui
				end
			end
			gui.AnchorPoint = Vector2.new(0.5, 0.5)
			local particle: Particle = {
				Gui = gui,
				Stroke = stroke,
				Spec = spec,
				X = spec.X,
				Y = spec.Y,
				VX = spec.VX or 0,
				VY = spec.VY or 0,
				Time = -(spec.Delay or 0),
				Phase = math.random() * 6.28,
			}
			place(particle)
			gui.Parent = layer
			table.insert(list, particle)
		end,
		Step = function(dt: number)
			for i = #list, 1, -1 do
				local p = list[i]
				p.Time += dt
				if p.Time >= p.Spec.Life then
					p.Gui:Destroy()
					list[i] = list[#list]
					list[#list] = nil
				else
					if p.Time >= 0 then
						local keep = math.max(0, 1 - (p.Spec.Drag or 0) * dt)
						p.VX *= keep
						p.VY = p.VY * keep + (p.Spec.Gravity or 0) * dt
						p.X += p.VX * dt
						p.Y += p.VY * dt
					end
					place(p)
				end
			end
		end,
		Count = function()
			return #list
		end,
	}
end

return Particles
