--!strict
-- Little models of food, drinks and toys. Unit size: about 1 stud wide, food stands on y = 0, toys are centered.
export type Spec = { Shape: string, Size: Vector3, At: Vector3, Rotation: CFrame, Color: Color3, Transparency: number? }

local PropModels = {}

local v3, rgb = Vector3.new, Color3.fromRGB
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
local WHITE, GREEN, BROWN = rgb(255, 250, 240), rgb(96, 180, 84), rgb(142, 92, 58)

local function rot(x: number?, y: number?, z: number?): CFrame
	return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

local function ball(size: Vector3, at: Vector3, color: Color3, rotation: CFrame?): Spec
	return { Shape = "Sphere", Size = size, At = at, Rotation = rotation or CFrame.identity, Color = color }
end

local function box(size: Vector3, at: Vector3, color: Color3, rotation: CFrame?): Spec
	return { Shape = "Block", Size = size, At = at, Rotation = rotation or CFrame.identity, Color = color }
end

-- upright disc or rod
local function disc(radius: number, height: number, at: Vector3, color: Color3, rotation: CFrame?): Spec
	return { Shape = "Cylinder", Size = v3(height, radius * 2, radius * 2), At = at, Rotation = (rotation or CFrame.identity) * UPRIGHT, Color = color }
end

-- a heap of small round things
local function heap(size: number, a: Color3, b: Color3): { Spec }
	local out = { ball(v3(size, size, size) * 1.1, v3(0, 0.26, 0), a) }
	for i = 1, 6 do
		local angle = i * math.pi / 3
		table.insert(out, ball(v3(size, size, size), v3(math.sin(angle) * 0.27, 0.1 + i % 2 * 0.06, math.cos(angle) * 0.27), if i % 2 == 0 then a else b))
	end
	return out
end

local function drink(color: Color3): { Spec }
	return { disc(0.42, 0.05, v3(0, -0.02, 0), color), disc(0.16, 0.055, v3(0.12, -0.018, 0.1), color:Lerp(WHITE, 0.45)) }
end

local MODELS: { [string]: { Spec } } = {
	kibble = heap(0.3, rgb(176, 116, 68), rgb(206, 148, 90)),
	food_apple = {
		ball(v3(0.66, 0.6, 0.66), v3(0, 0.28, 0), rgb(232, 62, 62)), disc(0.035, 0.2, v3(0, 0.62, 0), BROWN),
		ball(v3(0.26, 0.07, 0.14), v3(0.13, 0.66, 0), GREEN, rot(0, 0, 20)),
	},
	food_carrot = {
		ball(v3(0.3, 0.3, 0.95), v3(0, 0.2, 0), rgb(255, 146, 50), rot(-18)), ball(v3(0.1, 0.34, 0.1), v3(-0.07, 0.42, 0.42), GREEN, rot(40, 0, 20)),
		ball(v3(0.1, 0.38, 0.1), v3(0.07, 0.42, 0.44), GREEN, rot(48, 0, -20)),
	},
	food_bone = {
		disc(0.1, 0.7, v3(0, 0.2, 0), WHITE, rot(0, 0, 90)), ball(v3(0.26, 0.26, 0.26), v3(-0.36, 0.22, -0.1), WHITE), ball(v3(0.26, 0.26, 0.26), v3(-0.36, 0.22, 0.1), WHITE),
		ball(v3(0.26, 0.26, 0.26), v3(0.36, 0.22, -0.1), WHITE), ball(v3(0.26, 0.26, 0.26), v3(0.36, 0.22, 0.1), WHITE),
	},
	food_fish = {
		ball(v3(0.8, 0.36, 0.24), v3(0, 0.22, 0), rgb(110, 176, 214), rot(0, 20)), box(v3(0.2, 0.3, 0.06), v3(-0.44, 0.24, 0.16), rgb(76, 140, 186), rot(0, 20, 45)),
		ball(v3(0.08, 0.08, 0.08), v3(0.3, 0.27, -0.22), rgb(40, 40, 60)),
	},
	food_seeds = heap(0.24, rgb(240, 200, 90), rgb(110, 84, 60)),
	food_hay = {
		box(v3(0.8, 0.12, 0.2), v3(0, 0.1, 0), rgb(232, 200, 104), rot(0, 20, 8)), box(v3(0.8, 0.12, 0.2), v3(0, 0.2, 0), rgb(214, 178, 84), rot(0, 80, -8)),
		box(v3(0.76, 0.12, 0.2), v3(0, 0.3, 0), rgb(240, 212, 124), rot(0, 140, 6)),
	},
	food_berries = heap(0.28, rgb(92, 96, 206), rgb(214, 62, 98)),
	food_bamboo = {
		disc(0.1, 0.9, v3(-0.1, 0.24, 0), rgb(126, 196, 84), rot(0, 20, 78)), disc(0.1, 0.9, v3(0.1, 0.3, 0.1), rgb(102, 174, 72), rot(0, -40, 76)),
		ball(v3(0.42, 0.05, 0.14), v3(0.3, 0.52, 0), GREEN, rot(0, 0, 30)),
	},
	food_honey = {
		disc(0.28, 0.42, v3(0, 0.22, 0), rgb(255, 184, 46)), disc(0.31, 0.12, v3(0, 0.46, 0), WHITE), ball(v3(0.3, 0.12, 0.3), v3(0, 0.52, 0), rgb(255, 204, 84)),
	},
	food_pizza = {
		disc(0.44, 0.1, v3(0, 0.12, 0), rgb(226, 166, 92)), disc(0.37, 0.12, v3(0, 0.13, 0), rgb(255, 214, 98)), disc(0.09, 0.14, v3(0.16, 0.14, 0.08), rgb(214, 66, 54)),
		disc(0.09, 0.14, v3(-0.14, 0.14, 0.14), rgb(214, 66, 54)), disc(0.09, 0.14, v3(-0.02, 0.14, -0.2), rgb(214, 66, 54)),
	},
	food_steak = { ball(v3(0.86, 0.24, 0.6), v3(0, 0.16, 0), rgb(196, 74, 68)), ball(v3(0.3, 0.26, 0.22), v3(0.18, 0.17, 0.05), WHITE), ball(v3(0.9, 0.18, 0.64), v3(0, 0.12, 0), rgb(250, 214, 200)) },
	food_cake = {
		disc(0.27, 0.32, v3(0, 0.18, 0), rgb(236, 176, 108)), ball(v3(0.66, 0.36, 0.66), v3(0, 0.4, 0), rgb(255, 158, 196)), ball(v3(0.4, 0.28, 0.4), v3(0, 0.56, 0), rgb(255, 184, 212)),
		ball(v3(0.16, 0.16, 0.16), v3(0, 0.73, 0), rgb(226, 50, 66)),
	},
	food_star_cookie = {
		box(v3(0.56, 0.12, 0.56), v3(0, 0.14, 0), rgb(255, 206, 84)), box(v3(0.56, 0.12, 0.56), v3(0, 0.14, 0), rgb(255, 220, 110), rot(0, 45)),
		ball(v3(0.12, 0.08, 0.12), v3(0.1, 0.22, 0.06), rgb(150, 120, 240)), ball(v3(0.12, 0.08, 0.12), v3(-0.1, 0.22, -0.08), rgb(110, 200, 255)),
	},
	food_sandwich = {
		box(v3(0.66, 0.12, 0.6), v3(0, 0.1, 0), rgb(240, 200, 138)), box(v3(0.72, 0.06, 0.64), v3(0, 0.19, 0), GREEN), box(v3(0.7, 0.07, 0.62), v3(0, 0.25, 0), rgb(255, 210, 80)),
		box(v3(0.66, 0.14, 0.6), v3(0, 0.35, 0), rgb(226, 178, 112)),
	},
	food_pancakes = {
		disc(0.4, 0.11, v3(0, 0.1, 0), rgb(226, 160, 86)), disc(0.38, 0.11, v3(0.03, 0.21, 0), rgb(240, 180, 104)), disc(0.36, 0.11, v3(-0.02, 0.32, 0.02), rgb(226, 160, 86)),
		disc(0.24, 0.05, v3(0, 0.39, 0), rgb(164, 88, 34)), box(v3(0.16, 0.1, 0.16), v3(0, 0.45, 0), rgb(255, 236, 140)),
	},
	food_watermelon = {
		disc(0.42, 0.16, v3(0, 0.22, 0), rgb(72, 158, 74), rot(70)), disc(0.36, 0.17, v3(0, 0.23, 0), rgb(246, 84, 92), rot(70)),
		ball(v3(0.06, 0.09, 0.2), v3(0.12, 0.3, 0), rgb(50, 40, 50)), ball(v3(0.06, 0.09, 0.2), v3(-0.12, 0.26, 0), rgb(50, 40, 50)),
	},
	food_icecream = {
		ball(v3(0.42, 0.42, 0.42), v3(-0.18, 0.24, 0.06), rgb(255, 176, 200)), ball(v3(0.42, 0.42, 0.42), v3(0.18, 0.24, 0.06), rgb(150, 98, 66)),
		ball(v3(0.42, 0.42, 0.42), v3(0, 0.5, 0), rgb(255, 244, 208)), ball(v3(0.14, 0.14, 0.14), v3(0, 0.74, 0), rgb(226, 50, 66)),
	},
	food_water = drink(rgb(96, 186, 255)),
	food_juice = drink(rgb(206, 60, 132)),
	food_milk = drink(rgb(248, 246, 238)),
	food_lemonade = drink(rgb(255, 232, 96)),
	food_cocoa = drink(rgb(136, 84, 56)),
	food_smoothie = drink(rgb(190, 120, 240)),
	toy_ball = {
		ball(v3(1, 1, 1), Vector3.zero, rgb(255, 96, 92)), disc(0.505, 0.2, Vector3.zero, WHITE), ball(v3(0.34, 1.03, 0.34), Vector3.zero, rgb(84, 184, 255)),
	},
	toy_frisbee = { disc(0.62, 0.12, Vector3.zero, rgb(255, 150, 60)), disc(0.4, 0.15, Vector3.zero, rgb(255, 214, 92)) },
	toy_plush = {
		ball(v3(0.66, 0.66, 0.56), v3(0, -0.2, 0), rgb(190, 134, 86)), ball(v3(0.56, 0.52, 0.5), v3(0, 0.28, -0.02), rgb(206, 150, 100)),
		ball(v3(0.2, 0.2, 0.12), v3(0.22, 0.5, 0), rgb(190, 134, 86)), ball(v3(0.2, 0.2, 0.12), v3(-0.22, 0.5, 0), rgb(190, 134, 86)),
		ball(v3(0.26, 0.18, 0.16), v3(0, 0.2, -0.24), WHITE), ball(v3(0.1, 0.08, 0.08), v3(0, 0.25, -0.32), rgb(60, 44, 40)),
		ball(v3(0.2, 0.36, 0.2), v3(0.34, -0.12, -0.08), rgb(206, 150, 100), rot(0, 0, 40)), ball(v3(0.2, 0.36, 0.2), v3(-0.34, -0.12, -0.08), rgb(206, 150, 100), rot(0, 0, -40)),
	},
	toy_yarn = {
		ball(v3(0.94, 0.94, 0.94), Vector3.zero, rgb(236, 104, 168)), disc(0.49, 0.1, Vector3.zero, rgb(255, 150, 200), rot(30)),
		disc(0.49, 0.1, Vector3.zero, rgb(255, 150, 200), rot(-50, 0, 40)), disc(0.49, 0.1, Vector3.zero, rgb(214, 80, 146), rot(0, 0, 80)),
	},
	toy_drum = { disc(0.46, 0.62, Vector3.zero, rgb(226, 66, 72)), disc(0.49, 0.1, v3(0, 0.3, 0), rgb(255, 210, 90)), disc(0.49, 0.1, v3(0, -0.3, 0), rgb(255, 210, 90)), disc(0.43, 0.72, Vector3.zero, WHITE) },
	toy_kite = {
		box(v3(0.74, 0.74, 0.06), Vector3.zero, rgb(110, 120, 240), rot(0, 0, 45)), box(v3(0.38, 0.38, 0.09), Vector3.zero, rgb(255, 214, 90), rot(0, 0, 45)),
		box(v3(0.05, 0.6, 0.04), v3(0, -0.78, 0), WHITE), box(v3(0.26, 0.1, 0.05), v3(0, -0.76, 0), rgb(255, 110, 130), rot(0, 0, 20)),
		box(v3(0.26, 0.1, 0.05), v3(0, -1, 0), rgb(110, 210, 170), rot(0, 0, -20)),
	},
}
local FLYING: { [string]: boolean } = { toy_frisbee = true, toy_kite = true }

function PropModels.Has(id: string): boolean
	return MODELS[id] ~= nil
end

function PropModels.Get(id: string): { Spec }
	return MODELS[id]
end

function PropModels.Flies(id: string): boolean
	return FLYING[id] == true
end

function PropModels.CrumbColor(id: string): Color3
	return MODELS[id][1].Color
end

-- In studs. rim: height of the filling; high bowls stand on a foot.
function PropModels.Bowl(radius: number, rim: number): { Spec }
	local color, light = rgb(64, 178, 191), rgb(255, 244, 224)
	local depth = math.min(rim, radius * 0.75)
	local out = {
		disc(radius * 1.08, depth, v3(0, rim - depth / 2 + 0.02, 0), color),
		disc(radius * 0.93, 0.05, v3(0, rim + 0.005, 0), light),
	}
	if rim - depth > 0.05 then
		table.insert(out, disc(radius * 0.4, rim - depth, v3(0, (rim - depth) / 2, 0), color:Lerp(WHITE, 0.25)))
		table.insert(out, disc(radius * 0.9, 0.12, v3(0, 0.06, 0), color))
	end
	return out
end

return PropModels
