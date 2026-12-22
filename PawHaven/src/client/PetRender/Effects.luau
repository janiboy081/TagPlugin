--!strict
-- Particles, action symbols, shower bubbles and the name tag of one rendered pet. Everything lives inside its model.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PetMath = require(ReplicatedStorage.Shared.PetMath)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Theme = require(script.Parent.Parent.UI.Theme)

local Effects = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

type Aura = { Texture: string, From: Color3, To: Color3, Rate: number, Rise: number, Size: number, Glow: number }

local rgb = Color3.fromRGB
local AURAS: { [string]: Aura } = {
	Fire = { Texture = FIRE, From = rgb(255, 210, 90), To = rgb(255, 80, 30), Rate = 7, Rise = 2.5, Size = 0.45, Glow = 0.8 },
	Stars = { Texture = SPARKLE, From = rgb(255, 246, 190), To = rgb(170, 200, 255), Rate = 4, Rise = 0.5, Size = 0.3, Glow = 1 },
	Spark = { Texture = SPARKLE, From = rgb(255, 240, 120), To = rgb(120, 190, 255), Rate = 7, Rise = 0, Size = 0.32, Glow = 1 },
	Leaf = { Texture = SPARKLE, From = rgb(180, 240, 120), To = rgb(90, 180, 80), Rate = 3, Rise = -0.6, Size = 0.26, Glow = 0.4 },
	Shadow = { Texture = SMOKE, From = rgb(120, 70, 200), To = rgb(40, 25, 70), Rate = 5, Rise = 0.8, Size = 0.7, Glow = 0.1 },
	Frost = { Texture = SPARKLE, From = rgb(255, 255, 255), To = rgb(140, 220, 255), Rate = 4, Rise = -0.8, Size = 0.26, Glow = 0.8 },
}

local function emitter(parent: Instance, aura: Aura, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = aura.Texture
	e.Color = ColorSequence.new(aura.From, aura.To)
	e.LightEmission = aura.Glow
	e.Rate = aura.Rate
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(0.3, 0.9)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, aura.Rise, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, aura.Size * size), NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = parent
	return e
end

-- Permanent aura of special species and of Neon/Mega pets. Returns a function that switches it on or off.
function Effects.Aura(body: BasePart, look: any, kind: string, size: number): (boolean) -> ()
	local items: { any } = {}
	local special = AURAS[look.Aura or ""]
	if special then
		table.insert(items, emitter(body, special, size))
	end
	if kind ~= "Normal" then
		local mega = kind == "Mega"
		local color: Color3 = if mega then Theme.Colors.Mega else look.Neon
		table.insert(items, emitter(body, {
			Texture = SPARKLE, From = color, To = if mega then Theme.Colors.Neon else Color3.new(1, 1, 1),
			Rate = if mega then 9 else 5, Rise = 0.7, Size = if mega then 0.4 else 0.32, Glow = 1,
		}, size))
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = if mega then 9 else 7
		light.Brightness = 0.7
		light.Shadows = false
		light.Parent = body
		table.insert(items, light)
	end
	return function(enabled: boolean)
		for _, item in items do
			item.Enabled = enabled
		end
	end
end

-- One-time sparkle for appearing, growing and fusing.
function Effects.Burst(body: BasePart, color: Color3)
	local e = emitter(body, { Texture = SPARKLE, From = Color3.new(1, 1, 1), To = color, Rate = 0, Rise = -3, Size = 0.6, Glow = 1 }, 1)
	e.Name = "Burst"
	e.Enabled = false
	e.Speed = NumberRange.new(4, 7)
	e.Drag = 3
	e:Emit(24)
	task.delay(2, function()
		e:Destroy()
	end)
end

-- Action symbols ----------------------------------------------------------------------------------

local SYMBOLS: { [string]: { string } } = {
	Sleep = { "Z", "z", "Z" },
	Eat = { "😋", "✨", "😋" },
	Drink = { "💧", "💧", "💧" },
	Play = { "❤️", "⭐", "❤️" },
	Stroke = { "❤️", "💕", "❤️" },
	Shower = { "🫧", "🫧", "🫧" },
	Trick_dance = { "🎵", "🎶", "🎵" },
}
local BUBBLES = 6

export type Emote = {
	Gui: BillboardGui?,
	Labels: { TextLabel },
	Bubbles: { Part },
	Radius: number,
	Height: number,
	Destroy: (self: Emote) -> (),
}

local Emote = {}
Emote.__index = Emote

function Emote:Destroy()
	if self.Gui then
		self.Gui:Destroy()
	end
	for _, bubble in self.Bubbles do
		bubble:Destroy()
	end
end

-- nil for actions without symbols
function Effects.Emote(model: Model, body: BasePart, action: string, height: number, lowDetail: boolean): Emote?
	local symbols = SYMBOLS[action]
	if not symbols then
		return nil
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Emote"
	gui.Adornee = body
	gui.Size = UDim2.fromScale(2.6, 2.6)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height * 0.6 + 1, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	local emote = setmetatable({ Gui = gui, Labels = {}, Bubbles = {}, Radius = body.Size.Magnitude * 0.5, Height = height }, Emote)
	for _, symbol in symbols do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.fromScale(0.36, 0.36)
		label.FontFace = Theme.Fonts.Title
		label.TextScaled = true
		label.TextColor3 = rgb(215, 228, 255)
		label.TextStrokeColor3 = Theme.Colors.Text
		label.TextStrokeTransparency = if action == "Sleep" then 0.3 else 1
		label.Text = symbol
		label.Parent = gui
		table.insert(emote.Labels, label)
	end
	gui.Parent = model
	if action == "Shower" and not lowDetail then
		for i = 1, BUBBLES do
			local part = Instance.new("Part")
			part.Name = "Bubble"
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.one * (0.24 + i % 3 * 0.12)
			part.Material = Enum.Material.SmoothPlastic
			part.Color = rgb(225, 245, 255)
			part.Transparency = 0.45
			part.Reflectance = 0.15
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.CFrame = body.CFrame
			part.Parent = model
			table.insert(emote.Bubbles, part)
		end
	end
	return (emote :: any) :: Emote
end

-- Symbols rise and fade one after the other; bubbles spiral around the body. Returns the new bulk move count.
function Effects.StepEmote(emote: Emote, time: number, position: Vector3, parts: { BasePart }, cframes: { CFrame }, count: number): number
	for i, label in emote.Labels do
		local p = (time * 0.55 + i / 3) % 1
		label.Position = UDim2.fromScale(0.5 + math.sin(p * 5 + i) * 0.16, 0.9 - p * 0.75)
		local alpha = math.clamp(math.abs(p - 0.5) * 4 - 1, 0, 1)
		label.TextTransparency = alpha
	end
	for i, bubble in emote.Bubbles do
		local p = (time * 0.4 + i / BUBBLES) % 1
		local a = i * 2.4 + time * 1.3
		count += 1
		parts[count] = bubble
		cframes[count] = CFrame.new(position + Vector3.new(math.sin(a) * emote.Radius, (p - 0.35) * emote.Height, math.cos(a) * emote.Radius))
	end
	return count
end

-- Name tag ----------------------------------------------------------------------------------------

local KIND_PREFIX: { [string]: string } = { Neon = "✨ Neon · ", Mega = "🌈 Mega · " }

export type Tag = { Gui: BillboardGui, Set: (title: string, subtitle: string, color: Color3) -> () }

function Effects.Tag(model: Model, body: BasePart, height: number): Tag
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Adornee = body
	gui.Size = UDim2.fromScale(5, 1.1)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height * 0.6 + 0.7, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	local function line(y: number, size: number, font: Font): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, y)
		label.Size = UDim2.fromScale(1, size)
		label.FontFace = font
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeColor3 = Theme.Colors.Text
		label.TextStrokeTransparency = 0.35
		label.Parent = gui
		return label
	end
	local title, subtitle = line(0, 0.58, Theme.Fonts.Title), line(0.58, 0.42, Theme.Fonts.Bold)
	title.Name, subtitle.Name = "Title", "Subtitle"
	gui.Parent = model
	return {
		Gui = gui,
		Set = function(a: string, b: string, color: Color3)
			title.Text = a
			subtitle.Text = b
			subtitle.TextColor3 = color
		end,
	}
end

function Effects.PetTexts(petId: string, kind: string, age: number, name: string?): (string, string, Color3)
	local species = Pets[petId]
	local rarity = Rarities.Info[species.Rarity] or Rarities.Info.Common
	local stage = PetMath.Ages[age] or PetMath.Ages[1]
	-- rarity colors are made for light UI; brighten them for text in the world
	return name or species.Name, (KIND_PREFIX[kind] or "") .. stage.Name, rarity.Color:Lerp(Color3.new(1, 1, 1), 0.35)
end

return Effects
