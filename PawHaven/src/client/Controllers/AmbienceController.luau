--!strict
--[[
	Everything atmospheric, computed on the client only:
	  * day/night cycle shared by all players (WorldLayout.ClockTime of the server time), sky, clouds, colours
	  * mood of the current area (forest fog, cave glow, bright house interiors)
	  * lamps, lit windows, traffic lights, particles, moving decoration, trampolines
	  * hiding crystals the player already collected
	World objects are found by tags, so StreamingEnabled can load and unload them at any time. A slow loop decides
	what is near enough; the frame loop only touches moving models close to the camera.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Secrets = require(ReplicatedStorage.Shared.Config.Secrets)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local ClientData = require(script.Parent.Parent.ClientData)
local DetailController = require(script.Parent.DetailController)

local SLOW_TICK = 0.5
local LIGHT_TICK = 0.1
local LIGHT_RANGE, FX_RANGE, MOVE_RANGE = 150, 190, 260
local MAX_LIGHTS = 36
local TRAMPOLINE_SPEED = 88

local rgb = Color3.fromRGB
local localPlayer = Players.LocalPlayer

local AmbienceController = {}

type Mood = { Density: number, Haze: number, Color: Color3, Decay: Color3, Tint: Color3, Saturation: number, Ambient: Color3?, Brightness: number? }

local MOODS: { [string]: Mood } = {
	default = { Density = 0.26, Haze = 1.1, Color = rgb(206, 232, 246), Decay = rgb(120, 156, 190), Tint = rgb(255, 253, 248), Saturation = 0.12 },
	forest = { Density = 0.42, Haze = 2.2, Color = rgb(176, 222, 190), Decay = rgb(74, 120, 96), Tint = rgb(236, 255, 240), Saturation = 0.08 },
	beach = { Density = 0.22, Haze = 1.6, Color = rgb(255, 234, 206), Decay = rgb(110, 178, 210), Tint = rgb(255, 250, 238), Saturation = 0.2 },
	cave = { Density = 0.34, Haze = 0, Color = rgb(120, 104, 190), Decay = rgb(60, 48, 120), Tint = rgb(236, 230, 255), Saturation = 0.22, Ambient = rgb(92, 80, 150), Brightness = 0.6 },
	interior = { Density = 0, Haze = 0, Color = rgb(255, 255, 255), Decay = rgb(255, 255, 255), Tint = rgb(255, 252, 245), Saturation = 0.08, Ambient = rgb(168, 164, 170), Brightness = 2 },
}

-- STATE -------------------------------------------------------------------------------------------

local lowDetail = false
local night = false
local moodName = "default"
local current: { [string]: any } = {}
local effects: { [string]: any } = {}

local lamps: { [BasePart]: PointLight | boolean } = {}
local windows: { [BasePart]: boolean } = {}
local trafficLights: { [Instance]: boolean } = {}
local fx: { [BasePart]: { any } | boolean } = {}
local moving: { [Model]: { Base: CFrame, Phase: number } } = {}
local nearMoving: { Model } = {}
local crystals: { [Instance]: boolean } = {}

local function cameraPosition(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function focusPosition(): Vector3
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else cameraPosition()
end

-- Calls add for existing and new instances, remove when they stream out.
local function watch(tag: string, add: (any) -> (), remove: (any) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
end

-- LIGHT AND SKY -----------------------------------------------------------------------------------

local function make(className: string, name: string, parent: Instance): any
	local instance = Instance.new(className :: any)
	instance.Name = name
	instance.Parent = parent
	return instance
end

local function buildSky()
	effects.Atmosphere = make("Atmosphere", "TownAtmosphere", Lighting)
	effects.Correction = make("ColorCorrectionEffect", "TownColors", Lighting)
	effects.Bloom = make("BloomEffect", "TownBloom", Lighting)
	effects.Bloom.Intensity = 0.5
	effects.Bloom.Size = 22
	effects.Bloom.Threshold = 1.6
	effects.SunRays = make("SunRaysEffect", "TownSunRays", Lighting)
	effects.SunRays.Intensity = 0.05
	effects.SunRays.Spread = 0.6
	local sky = make("Sky", "TownSky", Lighting)
	sky.StarCount = 4000
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 13
	effects.Clouds = make("Clouds", "TownClouds", workspace.Terrain)
	effects.Clouds.Density = 0.55
end

-- 0 = day, 1 = night, smooth transitions at dawn and dusk
local function nightFactor(clock: number): number
	if clock >= 5 and clock <= 7 then
		return 1 - (clock - 5) / 2
	elseif clock >= 18 and clock <= 20 then
		return (clock - 18) / 2
	end
	return if clock > 7 and clock < 18 then 0 else 1
end

-- 1 around sunrise and sunset
local function goldenFactor(clock: number): number
	return math.clamp(1 - math.min(math.abs(clock - 6.3), math.abs(clock - 18.3)) / 1.3, 0, 1)
end

-- Moves a stored value towards the target and returns it.
local function approach(key: string, target: any, alpha: number): any
	local value = current[key]
	if value == nil or alpha >= 1 then
		value = target
	elseif type(target) == "number" then
		value += (target - value) * alpha
	else
		value = value:Lerp(target, alpha)
	end
	current[key] = value
	return value
end

function AmbienceController._updateLight(alpha: number)
	local clock = WorldLayout.ClockTime(workspace:GetServerTimeNow())
	local n, golden = nightFactor(clock), goldenFactor(clock)
	local mood = MOODS[moodName]
	local outside = mood.Ambient == nil
	Lighting.ClockTime = clock

	local ambient = mood.Ambient or rgb(116, 118, 130):Lerp(rgb(66, 70, 118), n)
	local outdoor = mood.Ambient or rgb(150, 152, 162):Lerp(rgb(88, 94, 146), n)
	Lighting.Ambient = approach("Ambient", ambient, alpha)
	Lighting.OutdoorAmbient = approach("Outdoor", outdoor, alpha)
	Lighting.Brightness = approach("Brightness", mood.Brightness or (2.6 - 1.7 * n), alpha)

	local air = mood.Color
	local decay = mood.Decay
	if outside then
		air = air:Lerp(rgb(255, 190, 150), golden * 0.6):Lerp(rgb(52, 60, 110), n * 0.85)
		decay = decay:Lerp(rgb(255, 150, 130), golden * 0.5):Lerp(rgb(26, 28, 66), n * 0.85)
	end
	effects.Atmosphere.Density = approach("Density", mood.Density, alpha)
	effects.Atmosphere.Haze = approach("Haze", mood.Haze, alpha)
	effects.Atmosphere.Glare = approach("Glare", if outside then golden * 0.4 else 0, alpha)
	effects.Atmosphere.Color = approach("Air", air, alpha)
	effects.Atmosphere.Decay = approach("Decay", decay, alpha)
	effects.Correction.TintColor = approach("Tint", if outside then mood.Tint:Lerp(rgb(226, 230, 255), n * 0.7) else mood.Tint, alpha)
	effects.Correction.Saturation = approach("Saturation", mood.Saturation, alpha)
	effects.Clouds.Color = approach("Clouds", rgb(255, 255, 255):Lerp(rgb(255, 196, 176), golden * 0.7):Lerp(rgb(84, 90, 140), n * 0.8), alpha)
	effects.Clouds.Cover = 0.5 + 0.12 * math.sin(workspace:GetServerTimeNow() / 170)
end

local function currentMood(): string
	local position = focusPosition()
	if position.Y > 800 then
		return "interior"
	end
	local area = WorldLayout.AreaAt(position)
	if area == "cave" and (position - WorldLayout.Areas.cave.Center).Magnitude > 64 then
		return "default" -- in front of the mountain
	end
	return if area and MOODS[area] then area else "default"
end

-- LAMPS -------------------------------------------------------------------------------------------

local function applyLampLook(part: BasePart)
	if not part:GetAttribute("Indoor") then
		part.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function applyWindow(part: BasePart)
	part.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
	-- about two thirds of the windows are lit
	local lit = night and (math.floor(part.Position.Y * 7 + part.Position.Z * 3 + part.Position.X) % 3 ~= 0)
	part.Color = if lit then rgb(255, 214, 130) elseif night then rgb(58, 70, 104) else rgb(190, 232, 250)
	if night and not lit then
		part.Material = Enum.Material.SmoothPlastic
	end
end

type LampEntry = { Part: BasePart, Distance: number }
local lampOrder: { LampEntry } = {}

local function updateLamps(position: Vector3)
	table.clear(lampOrder)
	for part, light in lamps do
		local distance = (part.Position - position).Magnitude
		if not lowDetail and distance < LIGHT_RANGE and (night or part:GetAttribute("Indoor")) then
			table.insert(lampOrder, { Part = part, Distance = distance })
		elseif type(light) ~= "boolean" then
			light.Enabled = false
		end
	end
	table.sort(lampOrder, function(a: LampEntry, b: LampEntry)
		return a.Distance < b.Distance
	end)
	for i, entry in lampOrder do
		local part = entry.Part
		local light = lamps[part]
		if i > MAX_LIGHTS then
			if type(light) ~= "boolean" then
				(light :: PointLight).Enabled = false
			end
			continue
		end
		if type(light) == "boolean" then
			local new = Instance.new("PointLight")
			new.Range = (part:GetAttribute("LightRange") :: number?) or 28
			new.Brightness = (part:GetAttribute("LightBrightness") :: number?) or 1
			new.Color = (part:GetAttribute("LightColor") :: Color3?) or rgb(255, 232, 170)
			new.Shadows = false
			new.Parent = part
			lamps[part] = new
			light = new
		end
		(light :: PointLight).Enabled = true
	end
end

local function setNight(value: boolean)
	night = value
	for part in lamps do
		applyLampLook(part)
	end
	for part in windows do
		applyWindow(part)
	end
end

local TRAFFIC = {
	Red = { rgb(255, 70, 70), rgb(96, 34, 40) },
	Yellow = { rgb(255, 206, 70), rgb(104, 82, 34) },
	Green = { rgb(96, 240, 120), rgb(32, 88, 48) },
} :: { [string]: { Color3 } }

local function updateTraffic()
	local now = workspace:GetServerTimeNow()
	for model in trafficLights do
		local t = (now + ((model:GetAttribute("Offset") :: number?) or 0)) % 14
		local active = if t < 6 then "Green" elseif t < 7 then "Yellow" elseif t < 13 then "Red" else "Yellow"
		for name, colors in TRAFFIC do
			local bulb = model:FindFirstChild(name) :: BasePart?
			if bulb then
				bulb.Color = if name == active then colors[1] else colors[2]
				bulb.Material = if name == active then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
end

-- PARTICLES ---------------------------------------------------------------------------------------

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local function fade(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 1 - peak),
		NumberSequenceKeypoint.new(0.7, 1 - peak),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function grow(from: number, to: number): NumberSequence
	return NumberSequence.new(from, to)
end

-- When: "Always" | "Day" | "Night"
local EFFECTS: { [string]: { When: string, Light: { any }?, Emitters: { { [string]: any } } } } = {
	Fountain = { When = "Always", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(196, 238, 255)), Size = grow(0.9, 0.5), Transparency = fade(0.8), Rate = 70,
		Lifetime = NumberRange.new(1.1, 1.4), Speed = NumberRange.new(15, 18), SpreadAngle = Vector2.new(24, 24), Acceleration = Vector3.new(0, -30, 0), LightEmission = 0.4,
	} } },
	Splash = { When = "Always", Emitters = { {
		Texture = SMOKE, Color = ColorSequence.new(rgb(232, 248, 255)), Size = grow(0.6, 1.6), Transparency = fade(0.35), Rate = 12,
		Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(50, 50),
	} } },
	Waterfall = { When = "Always", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(220, 246, 255)), Size = grow(1, 0.7), Transparency = fade(0.7), Rate = 60, EmissionDirection = Enum.NormalId.Bottom,
		Lifetime = NumberRange.new(0.9, 1), Speed = NumberRange.new(8, 10), SpreadAngle = Vector2.new(3, 3), Acceleration = Vector3.new(0, -12, 0),
	} } },
	Shower = { When = "Always", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(190, 236, 255)), Size = grow(0.35, 0.25), Transparency = fade(0.7), Rate = 22, EmissionDirection = Enum.NormalId.Bottom,
		Lifetime = NumberRange.new(0.6, 0.7), Speed = NumberRange.new(9, 10), SpreadAngle = Vector2.new(9, 9),
	} } },
	Campfire = { When = "Always", Light = { 26, 2, rgb(255, 160, 80) }, Emitters = {
		{
			Texture = FIRE, Color = ColorSequence.new(rgb(255, 214, 110), rgb(255, 96, 50)), Size = grow(3, 0.6), Transparency = fade(0.8), Rate = 26,
			Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(4, 6), SpreadAngle = Vector2.new(10, 10), LightEmission = 0.9,
		},
		{
			Texture = SMOKE, Color = ColorSequence.new(rgb(150, 146, 156)), Size = grow(1.2, 5), Transparency = fade(0.25), Rate = 5,
			Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(4, 6), SpreadAngle = Vector2.new(8, 8),
		},
	} },
	NeonSteam = { When = "Always", Emitters = { {
		Texture = SMOKE, Color = ColorSequence.new(rgb(120, 240, 255), rgb(255, 130, 220)), Size = grow(1.4, 4.4), Transparency = fade(0.35), Rate = 6,
		Lifetime = NumberRange.new(2, 3.4), Speed = NumberRange.new(3, 5), SpreadAngle = Vector2.new(12, 12), LightEmission = 0.8,
	} } },
	NeonBubbles = { When = "Always", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(140, 246, 255), rgb(255, 120, 216)), Size = grow(0.4, 0.8), Transparency = fade(0.8), Rate = 14,
		Lifetime = NumberRange.new(1.4, 2), Speed = NumberRange.new(2.4, 3.4), SpreadAngle = Vector2.new(4, 4), LightEmission = 1,
	} } },
	Butterflies = { When = "Day", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(255, 196, 90), rgb(255, 130, 190)), Size = grow(0.5, 0.5), Transparency = fade(0.95), Rate = 2,
		Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(1, 2.4), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.3, 0.1, -0.2), RotSpeed = NumberRange.new(-120, 120),
	} } },
	Fireflies = { When = "Night", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(236, 255, 130)), Size = grow(0.45, 0.3), Transparency = fade(0.95), Rate = 14,
		Lifetime = NumberRange.new(3, 6), Speed = NumberRange.new(0.4, 1.4), SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
	} } },
	FairyDust = { When = "Always", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(190, 255, 226), rgb(226, 190, 255)), Size = grow(0.5, 0.2), Transparency = fade(0.9), Rate = 12,
		Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.4, 1.2), SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
	} } },
	CaveGlow = { When = "Always", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(130, 220, 255), rgb(220, 150, 255)), Size = grow(0.7, 0.3), Transparency = fade(0.8), Rate = 18,
		Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.3, 1), SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
	} } },
	Leaves = { When = "Always", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(150, 206, 100), rgb(230, 180, 90)), Size = grow(0.45, 0.45), Transparency = fade(0.9), Rate = 8,
		Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(0.5, 1), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.3, -0.5, 0.2), RotSpeed = NumberRange.new(-90, 90),
	} } },
	Music = { When = "Night", Emitters = { {
		Texture = SPARKLE, Color = ColorSequence.new(rgb(255, 150, 200), rgb(150, 210, 255)), Size = grow(0.8, 0.4), Transparency = fade(0.9), Rate = 6,
		Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(60, 60), LightEmission = 0.8,
	} } },
}
AmbienceController.Effects = EFFECTS

local function buildFx(part: BasePart): { any }
	local def = EFFECTS[(part:GetAttribute("Effect") :: string?) or ""]
	local out = {}
	if not def then
		warn("[Ambience] unknown effect", part:GetAttribute("Effect"))
		return out
	end
	for _, props in def.Emitters do
		local emitter: any = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		for key, value in props do
			emitter[key] = value
		end
		emitter.Parent = part
		table.insert(out, emitter)
	end
	if def.Light then
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color = def.Light[1], def.Light[2], def.Light[3]
		light.Enabled = false
		light.Parent = part
		table.insert(out, light)
	end
	return out
end

local function updateFx(position: Vector3)
	for part, built in fx do
		local when = EFFECTS[(part:GetAttribute("Effect") :: string?) or ""]
		local reach = FX_RANGE + math.max(part.Size.X, part.Size.Z) / 2
		local active = not lowDetail
			and when ~= nil
			and (when.When == "Always" or (when.When == "Night") == night)
			and (part.Position - position).Magnitude < reach
		if active and type(built) == "boolean" then
			built = buildFx(part)
			fx[part] = built
		end
		if type(built) == "table" then
			for _, item in built :: { any } do
				item.Enabled = active
			end
		end
	end
end

-- MOVING DECORATION -------------------------------------------------------------------------------

function AmbienceController._pose(model: Model, base: CFrame, phase: number, t: number): CFrame
	local motion = model:GetAttribute("Motion")
	local speed = (model:GetAttribute("Speed") :: number?) or 0
	local axis = (model:GetAttribute("Axis") :: Vector3?) or Vector3.yAxis
	local amount = (model:GetAttribute("Amount") :: number?) or 1
	local angle = (t * speed + phase) % 1 * math.pi * 2
	if motion == "Spin" then
		return base * CFrame.fromAxisAngle(axis, angle)
	elseif motion == "Swing" then
		return base * CFrame.fromAxisAngle(axis, math.rad(amount) * math.sin(angle))
	end
	return base * CFrame.new(0, math.sin(angle) * amount, 0) * CFrame.Angles(math.sin(angle) * 0.04, 0, math.cos(angle) * 0.05)
end

local function updateMoving(position: Vector3)
	table.clear(nearMoving)
	local range = if lowDetail then MOVE_RANGE / 3 else MOVE_RANGE
	for model, info in moving do
		if (info.Base.Position - position).Magnitude < range then
			table.insert(nearMoving, model)
		end
	end
end

local function animate()
	local t = workspace:GetServerTimeNow() % 86400 -- keeps float precision
	for _, model in nearMoving do
		local info = moving[model]
		if info and model.Parent then
			model:PivotTo(AmbienceController._pose(model, info.Base, info.Phase, t))
		end
	end
end

-- TRAMPOLINES -------------------------------------------------------------------------------------

local lastJump = 0

local function onTrampoline(hit: BasePart)
	local character = localPlayer.Character
	if not character or not hit:IsDescendantOf(character) or os.clock() - lastJump < 0.35 then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 or humanoid.Sit or root.AssemblyLinearVelocity.Y > 20 then
		return
	end
	lastJump = os.clock()
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, TRAMPOLINE_SPEED, v.Z)
end

-- SECRETS -----------------------------------------------------------------------------------------

local function applyCrystal(model: Instance)
	local id = model:GetAttribute("SecretId") :: string?
	if not id or not ClientData.Get().Flags[Secrets.Flag(id)] then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 1
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = false
		end
	end
end

local function celebrate(id: string)
	local secret = Secrets.List[id]
	if not secret then
		return
	end
	local part = Instance.new("Part")
	part.Name = "SecretBurst"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.new(secret.Position)
	part.Parent = workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARKLE
	emitter.Color = ColorSequence.new(rgb(255, 226, 120), rgb(150, 230, 255))
	emitter.Size = grow(1, 0)
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Speed = NumberRange.new(8, 16)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 1
	emitter.Enabled = false
	emitter.Parent = part
	emitter:Emit(if lowDetail then 12 else 46)
	Debris:AddItem(part, 3)
end

-- LOOPS -------------------------------------------------------------------------------------------

function AmbienceController._slowUpdate()
	local position = cameraPosition()
	moodName = currentMood()
	local isNight = WorldLayout.IsNight(WorldLayout.ClockTime(workspace:GetServerTimeNow()))
	if isNight ~= night then
		setNight(isNight)
	end
	updateLamps(position)
	updateFx(position)
	updateMoving(position)
	updateTraffic()
end

function AmbienceController.State(): { Mood: string, Night: boolean, LowDetail: boolean }
	return { Mood = moodName, Night = night, LowDetail = lowDetail }
end

local function applySettings()
	lowDetail = DetailController.IsLow()
	effects.SunRays.Enabled = not lowDetail
	effects.Bloom.Enabled = not lowDetail
	effects.Clouds.Enabled = not lowDetail
	Lighting.GlobalShadows = not lowDetail
end

function AmbienceController.Start()
	buildSky()
	applySettings()
	DetailController.Changed:Connect(function()
		applySettings()
		AmbienceController._slowUpdate()
	end)
	ClientData.OnChanged("Flags", function()
		for model in crystals do
			applyCrystal(model)
		end
	end)
	Net.Listen("World_SecretFound", celebrate)

	watch("Lamp", function(part)
		lamps[part] = lamps[part] or true
		applyLampLook(part)
	end, function(part)
		lamps[part] = nil
	end)
	watch("NightWindow", function(part)
		windows[part] = true
		applyWindow(part)
	end, function(part)
		windows[part] = nil
	end)
	watch("TrafficLight", function(model)
		trafficLights[model] = true
	end, function(model)
		trafficLights[model] = nil
	end)
	watch("WorldFx", function(part)
		fx[part] = fx[part] or true
	end, function(part)
		fx[part] = nil
	end)
	watch("Moving", function(model)
		local base = model:GetPivot()
		moving[model] = { Base = base, Phase = (base.X * 0.13 + base.Z * 0.07) % 1 }
	end, function(model)
		moving[model] = nil
	end)
	watch("SecretCrystal", function(model)
		crystals[model] = true
		applyCrystal(model)
		-- the prompt is added by the server and may arrive later than the model
		model.DescendantAdded:Connect(function()
			applyCrystal(model)
		end)
	end, function(model)
		crystals[model] = nil
	end)
	watch("Trampoline", function(part)
		part.Touched:Connect(onTrampoline)
	end, function() end)

	AmbienceController._slowUpdate()
	AmbienceController._updateLight(1)
	local slow, light = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		slow += dt
		light += dt
		if slow >= SLOW_TICK then
			slow = 0
			AmbienceController._slowUpdate()
		end
		if light >= LIGHT_TICK then
			light = 0
			AmbienceController._updateLight(0.12)
		end
		animate()
	end)
end

return AmbienceController
