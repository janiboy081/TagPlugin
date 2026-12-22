--!strict
--[[
	Appearance of every species (original PawHaven designs). Key = id in Config/Pets.
	  Archetype  builder module (see Builders/PetModelBuilder)
	  Gait       animation style used by client/PetRender/Animator:
	             walk, hop, waddle, scuttle, slither, swim, float
	  Scale      size of the species, Neon = glow color of the Neon kind
	  Hover      height above the ground while idle, HoverMove while following
	  Flight     species that flies instead of walking when it follows (needs Wings): Height in studs, Beat = wing beats
	             per second, Glide = 0 always flapping .. 1 long glides. Gait is used on the ground.
	  Aura       permanent particles for special species: "Fire", "Stars", "Spark", "Leaf", "Shadow", "Frost"
	Parts with Glow = true turn into neon for Neon and Mega pets. Extras are placed in half sizes of head/body.
]]
local PetLooks: { [string]: any } = {}

local v3 = Vector3.new
local GLASS = Enum.Material.Glass

local function rgb(hex: number): Color3
	return Color3.fromRGB(bit32.rshift(hex, 16), bit32.band(bit32.rshift(hex, 8), 255), bit32.band(hex, 255))
end

local function colors(map: { [string]: number }): { [string]: Color3 }
	local out: { [string]: Color3 } = {
		Eye = rgb(0x2A2230), Dark = rgb(0x3A2F38), Mouth = rgb(0xB5525F), Belly = rgb(0xFFF6E8), Accent = rgb(0xF2A7B0), Cheek = rgb(0xF7A8A8),
		White = rgb(0xFFFFFF), Gold = rgb(0xFFC94A), Beak = rgb(0xFFA53A),
	}
	for key, hex in map do
		out[key] = rgb(hex)
	end
	return out
end

local function extra(on: string, at: Vector3, size: Vector3, color: string, more: { [string]: any }?): any
	local out: { [string]: any } = { On = on, At = at, Size = size, Color = color }
	for key, value in more or {} :: { [string]: any } do
		out[key] = value
	end
	return out
end

-- Quadruped with cute default proportions; `look` overrides single fields.
local function quad(look: { [string]: any }): any
	local out: { [string]: any } = {
		Archetype = "Quadruped", Gait = "walk", Scale = 1,
		Body = v3(1.7, 1.5, 2.1), Head = v3(1.95, 1.75, 1.7), Belly = "Belly",
		Legs = { Length = 0.55, Width = 0.52 },
	}
	for key, value in look do
		out[key] = value
	end
	return out
end

local function bird(look: { [string]: any }): any
	local out: { [string]: any } = {
		Archetype = "Bird", Gait = "waddle", Scale = 1,
		Body = v3(1.6, 1.6, 1.8), Head = v3(1.45, 1.4, 1.4), Belly = "Belly",
	}
	for key, value in look do
		out[key] = value
	end
	return out
end

-- STARTER -----------------------------------------------------------------------------------------

PetLooks.puppy = quad({
	Neon = rgb(0xFFB04A), Colors = colors({ Body = 0xE0A86A, Belly = 0xFFF1DC, Accent = 0x9A6238, Collar = 0x4AB8E8 }),
	Face = { Muzzle = v3(0.95, 0.68, 0.7), Nose = v3(0.36, 0.26, 0.24), EyeSize = 0.26 },
	Ears = { Type = "Floppy", Size = v3(0.6, 1.15, 0.4), Color = "Accent", Glow = true },
	Tail = { Type = "Straight", Size = v3(0.34, 0.34, 1.05), Tip = "Belly", Angle = 48, Glow = true },
	Legs = { Length = 0.55, Width = 0.54, Paw = "Belly", Glow = true },
	Extras = {
		extra("Head", v3(0.48, 0.16, -0.74), v3(0.92, 0.98, 0.3), "Accent", { Rot = v3(0, -30, 0) }), -- eye patch
		extra("Body", v3(0, 0.42, -0.74), v3(1.25, 0.24, 0.9), "Collar", { Rot = v3(28, 0, 0) }),
	},
})
PetLooks.kitten = quad({
	Neon = rgb(0xFF8FD0), Colors = colors({ Body = 0xB9BEC9, Belly = 0xFFFFFF, Accent = 0x7E8696, Eye = 0x2F6B4F, Pink = 0xFFB3C4 }),
	Body = v3(1.45, 1.35, 1.95), Head = v3(2.0, 1.7, 1.65), Legs = { Length = 0.58, Width = 0.44, Paw = "Belly" },
	Face = { Muzzle = v3(0.72, 0.46, 0.4), Nose = v3(0.2, 0.14, 0.14), NoseColor = "Pink", EyeSize = 0.3, EyeX = 0.44 },
	Ears = { Type = "Point", Size = v3(0.72, 0.8, 0.36), Inner = "Pink", Glow = true },
	Tail = { Type = "Long", Size = v3(0.32, 0.32, 2.0), Tip = "Accent", Rings = 1, Angle = 30, Glow = true },
	Extras = {
		extra("Head", v3(0, 0.86, -0.42), v3(0.2, 0.16, 0.7), "Accent", { Glow = true, Rot = v3(-24, 0, 0) }),
		extra("Head", v3(0.26, 0.84, -0.36), v3(0.16, 0.14, 0.52), "Accent", { Glow = true, Pair = true, Rot = v3(-24, 0, 0) }),
		extra("Body", v3(0, 0.95, 0.1), v3(1.0, 0.16, 0.24), "Accent", { Glow = true }),
		extra("Body", v3(0, 0.9, 0.46), v3(0.9, 0.16, 0.22), "Accent", { Glow = true }),
	},
})
PetLooks.bunny = quad({
	Gait = "hop", Neon = rgb(0xFF9EC8), Colors = colors({ Body = 0xFBE9DC, Belly = 0xFFFFFF, Accent = 0xF7B7C2, Cheek = 0xFFC2C9 }),
	Body = v3(1.55, 1.5, 1.75), Head = v3(1.85, 1.65, 1.6), Legs = { Length = 0.34, Width = 0.54 }, HeadUp = 0.6, HeadForward = 0.34,
	Face = { Muzzle = v3(0.66, 0.44, 0.36), Nose = v3(0.2, 0.15, 0.14), NoseColor = "Accent", EyeSize = 0.29, Cheeks = true },
	Ears = { Type = "Long", Size = v3(0.5, 1.55, 0.34), Inner = "Accent", Glow = true },
	Tail = { Type = "Stub", Size = v3(0.72, 0.72, 0.68), Color = "White", Glow = true },
})

-- BASIC -------------------------------------------------------------------------------------------

PetLooks.hamster = quad({
	Scale = 0.86, Neon = rgb(0xFFC24A), Colors = colors({ Body = 0xF2B566, Belly = 0xFFF8EC, Accent = 0xD98C44, Pink = 0xFFB5B0 }),
	Body = v3(1.95, 1.75, 1.9), Head = v3(2.05, 1.65, 1.6), Legs = { Length = 0.26, Width = 0.42, Color = "Pink" }, HeadUp = 0.3, HeadForward = 0.4,
	Face = { Muzzle = v3(0.62, 0.42, 0.34), Nose = v3(0.18, 0.14, 0.14), NoseColor = "Pink", EyeSize = 0.26, EyeX = 0.5 },
	Ears = { Type = "Round", Size = v3(0.52, 0.54, 0.26), Inner = "Pink", Glow = true },
	Tail = { Type = "Stub", Size = v3(0.26, 0.26, 0.32), Color = "Pink" },
	Extras = {
		extra("Head", v3(0.7, -0.38, -0.42), v3(0.8, 0.72, 0.7), "Belly", { Pair = true }), -- stuffed cheeks
		extra("Body", v3(0, 0.82, 0.1), v3(0.62, 0.34, 1.5), "Accent", { Glow = true }),
	},
})
PetLooks.duckling = bird({
	Scale = 0.82, Neon = rgb(0xFFE84A), Colors = colors({ Body = 0xFFDD57, Belly = 0xFFEFA0, Accent = 0xF7C531, Beak = 0xFF9838 }),
	Head = v3(1.6, 1.5, 1.45), LegLength = 0.28,
	Face = { Beak = v3(0.72, 0.28, 0.72), EyeSize = 0.26, EyeX = 0.52, Cheeks = true },
	Wings = { Type = "Fold", Size = v3(0.3, 0.85, 1.05), Glow = true },
	Flight = { Height = 1.9, Beat = 3.6, Glide = 0 },
	Tail = { Type = "Stub", Size = v3(0.6, 0.5, 0.6), Glow = true },
	Extras = { extra("Head", v3(0, 1.12, 0.05), v3(0.18, 0.5, 0.24), "Accent", { Rot = v3(30, 0, 0), Glow = true }), extra("Head", v3(0.12, 1.06, 0.25), v3(0.16, 0.42, 0.2), "Accent", { Rot = v3(56, 0, 0), Glow = true }) },
})
PetLooks.piglet = quad({
	Scale = 0.95, Neon = rgb(0xFF7DB4), Colors = colors({ Body = 0xF8B4BE, Belly = 0xFFD3D6, Accent = 0xEE8E9E, Hoof = 0x9C5A66, Mud = 0xB98468 }),
	Body = v3(1.9, 1.7, 2.2), Head = v3(1.9, 1.65, 1.5), Legs = { Length = 0.42, Width = 0.5, Paw = "Hoof" }, HeadUp = 0.35,
	Face = { Muzzle = v3(0.86, 0.62, 0.56), MuzzleColor = "Accent", MuzzleY = -0.2, Snout = true, Nose = v3(0.7, 0.5, 0.12), NoseColor = "Belly", EyeSize = 0.25, MuzzleGlow = true },
	Ears = { Type = "Floppy", Size = v3(0.62, 0.62, 0.26), Color = "Accent", Y = 0.92, X = 0.6, Tilt = 40, Glow = true },
	Tail = { Type = "Curl", Size = v3(0.2, 0.42, 0.42), Color = "Accent", Glow = true },
	Extras = { extra("Body", v3(0.72, 0.4, 0.4), v3(0.4, 0.62, 0.7), "Mud", { Rot = v3(0, 0, 26) }) },
})
PetLooks.hedgehog = quad({
	Scale = 0.82, Neon = rgb(0x6AF0C8), Colors = colors({ Body = 0xE8CDA6, Belly = 0xFFF2DC, Accent = 0x7A5A44, Spike = 0x5C4234, Tip = 0xC9A67E }),
	Body = v3(1.8, 1.45, 2.0), Head = v3(1.6, 1.4, 1.55), Legs = { Length = 0.26, Width = 0.4 }, HeadUp = 0.12,
	Face = { Muzzle = v3(0.6, 0.48, 0.7), Nose = v3(0.28, 0.24, 0.22), MuzzleColor = "Body", EyeSize = 0.25, Cheeks = true },
	Ears = { Type = "Round", Size = v3(0.42, 0.42, 0.22), Color = "Accent" },
	Extras = {
		extra("Body", v3(0, 0.36, 0.16), v3(2.0, 1.6, 1.95), "Accent"),
		extra("Body", v3(0, 1.3, -0.35), v3(0.34, 0.8, 0.34), "Spike", { Rot = v3(22, 0, 0), Glow = true }),
		extra("Body", v3(0, 1.38, 0.35), v3(0.34, 0.8, 0.34), "Spike", { Rot = v3(42, 0, 0), Glow = true }),
		extra("Body", v3(0, 0.95, 1.0), v3(0.34, 0.8, 0.34), "Spike", { Rot = v3(76, 0, 0), Glow = true }),
		extra("Body", v3(0.62, 1.15, -0.1), v3(0.32, 0.76, 0.32), "Tip", { Rot = v3(28, 0, -32), Pair = true, Glow = true }),
		extra("Body", v3(0.62, 0.95, 0.68), v3(0.32, 0.76, 0.32), "Tip", { Rot = v3(56, 0, -30), Pair = true, Glow = true }),
		extra("Body", v3(1.08, 0.62, 0.3), v3(0.32, 0.72, 0.32), "Spike", { Rot = v3(34, 0, -66), Pair = true, Glow = true }),
	},
})
PetLooks.lamb = quad({
	Neon = rgb(0x9CD8FF), Colors = colors({ Body = 0xFFFDF6, Belly = 0xFFFDF6, Accent = 0xF6EFE2, Skin = 0x6B5A60, Pink = 0xF2B3B8, Bell = 0xFFC94A }),
	Head = v3(1.55, 1.55, 1.5), HeadColor = "Skin", Legs = { Length = 0.72, Width = 0.4, Color = "Skin" },
	Face = { Muzzle = v3(0.78, 0.56, 0.5), MuzzleColor = "Skin", Nose = v3(0.24, 0.16, 0.14), NoseColor = "Pink", EyeSize = 0.29, White = true },
	Ears = { Type = "Side", Size = v3(0.42, 0.86, 0.26), Color = "Skin", Inner = "Pink", Tilt = -100 },
	Tail = { Type = "Stub", Size = v3(0.6, 0.6, 0.7), Glow = true },
	Extras = { -- wool
		extra("Head", v3(0, 0.95, 0.1), v3(1.2, 0.8, 1.1), "Body", { Glow = true }),
		extra("Head", v3(0.5, 0.75, 0.3), v3(0.78, 0.7, 0.9), "Accent", { Pair = true }),
		extra("Body", v3(0.72, 0.42, -0.35), v3(0.95, 0.95, 1.0), "Accent", { Pair = true }),
		extra("Body", v3(0.72, 0.36, 0.45), v3(1.0, 1.0, 1.0), "Body", { Pair = true, Glow = true }),
		extra("Body", v3(0, 0.8, 0.1), v3(1.2, 0.8, 1.5), "Accent"),
		extra("Head", v3(0, -1.15, -0.1), v3(0.34, 0.36, 0.34), "Bell"),
	},
})
PetLooks.foal = quad({
	Scale = 1.05, Neon = rgb(0xFF9A5A), Colors = colors({ Body = 0xB87848, Belly = 0xF3DEC2, Accent = 0x5E3A28, Hoof = 0x4A3230 }),
	Body = v3(1.45, 1.4, 2.1), Head = v3(1.4, 1.5, 1.45), HeadUp = 0.98, HeadForward = 0.52, Neck = 0.82,
	Legs = { Length = 1.15, Width = 0.4, Paw = "Hoof", Glow = true },
	Face = { Muzzle = v3(0.94, 0.8, 0.9), MuzzleY = -0.36, Nose = v3(0.4, 0.14, 0.14), EyeSize = 0.29, EyeX = 0.56 },
	Ears = { Type = "Point", Size = v3(0.36, 0.62, 0.24), Inner = "Belly" },
	Tail = { Type = "Hair", Size = v3(0.44, 0.44, 1.5), Color = "Accent", Glow = true },
	Extras = {
		extra("Head", v3(0, 0.78, -0.52), v3(0.42, 0.62, 0.4), "Accent", { Rot = v3(-34, 0, 0), Glow = true }),
		extra("Head", v3(0, 0.46, 0.95), v3(0.3, 1.0, 0.56), "Accent", { Rot = v3(-8, 0, 0), Glow = true }),
		extra("Head", v3(0, -0.6, 1.3), v3(0.28, 1.0, 0.52), "Accent", { Rot = v3(-32, 0, 0), Glow = true }),
		extra("Head", v3(0, 0.14, -0.98), v3(0.2, 0.62, 0.14), "Belly"),
	},
})
PetLooks.goose = bird({
	Scale = 0.95, Neon = rgb(0x8CE0FF), Colors = colors({ Body = 0xF4F3EE, Belly = 0xFFFFFF, Accent = 0xC9C6BE, Beak = 0xFF8A2E, Scarf = 0xE2574C }),
	Body = v3(1.6, 1.5, 2.2), Head = v3(1.15, 1.1, 1.2), NeckLength = 1.15, Neck = 0.6, LegLength = 0.42, FootSize = 0.62,
	Face = { Beak = v3(0.5, 0.34, 0.72), EyeSize = 0.3, EyeX = 0.6 },
	Wings = { Type = "Fold", Size = v3(0.34, 0.95, 1.5), Tip = "Belly", Glow = true },
	Flight = { Height = 2.1, Beat = 3, Glide = 0.35 },
	Tail = { Type = "Straight", Size = v3(0.8, 0.4, 0.8), Angle = 26, Glow = true },
	Extras = { extra("Head", v3(0, -1.35, 0.12), v3(0.86, 0.34, 0.9), "Scarf"), extra("Head", v3(0.42, -1.9, -0.5), v3(0.3, 0.74, 0.18), "Scarf", { Rot = v3(10, 0, 12) }) },
})
PetLooks.panda = quad({
	Scale = 1.08, Neon = rgb(0x8CFFB0), Colors = colors({ Body = 0xFCFBF7, Belly = 0xFFFFFF, Accent = 0x484452, Eye = 0x1C1A22, Leaf = 0x6CC04A }),
	Body = v3(2.05, 1.8, 2.1), Head = v3(2.15, 1.85, 1.75), Legs = { Length = 0.42, Width = 0.68, Color = "Accent" },
	Face = { Muzzle = v3(0.82, 0.54, 0.46), Nose = v3(0.3, 0.2, 0.18), EyeSize = 0.25, EyeOut = 0.1, EyeColor = "Eye" },
	Ears = { Type = "Round", Size = v3(0.72, 0.7, 0.38), Color = "Accent", Glow = true },
	Tail = { Type = "Stub", Size = v3(0.52, 0.52, 0.5), Color = "White" },
	Extras = {
		extra("Head", v3(0.48, -0.02, -0.78), v3(0.84, 0.98, 0.28), "Accent", { Pair = true, Rot = v3(0, -28, 24), Glow = true }),
		extra("Body", v3(0, 0.12, -0.42), v3(2.12, 1.66, 0.72), "Accent", { Glow = true }),
		extra("Head", v3(0.5, 0.98, -0.1), v3(0.34, 0.74, 0.14), "Leaf", { Rot = v3(0, 20, -50) }),
	},
})
PetLooks.starlight_pony = quad({
	Scale = 1.12, Neon = rgb(0x7DB8FF), Aura = "Stars", Colors = colors({ Body = 0x4C4A9C, Belly = 0x7A78CF, Accent = 0xBFE4FF, Star = 0xFFF2A8, Hoof = 0xE6EEFF }),
	Body = v3(1.5, 1.45, 2.1), Head = v3(1.5, 1.55, 1.45), HeadUp = 0.98, HeadForward = 0.5, Neck = 0.84,
	Legs = { Length = 1.08, Width = 0.42, Paw = "Hoof", Glow = true },
	Face = { Muzzle = v3(0.92, 0.74, 0.82), MuzzleY = -0.36, Nose = v3(0.36, 0.12, 0.12), EyeSize = 0.31, EyeX = 0.55, EyeColor = "Star" },
	Ears = { Type = "Point", Size = v3(0.36, 0.66, 0.24), Inner = "Accent" },
	Tail = { Type = "Hair", Size = v3(0.62, 0.62, 1.8), Color = "Accent", Tip = "Star", Glow = true },
	Extras = {
		extra("Head", v3(0, 0.82, -0.5), v3(0.62, 0.62, 0.46), "Accent", { Rot = v3(-34, 0, 0), Glow = true }),
		extra("Head", v3(0, 0.4, 0.98), v3(0.42, 1.2, 0.72), "Accent", { Glow = true }),
		extra("Head", v3(0, -0.7, 1.35), v3(0.38, 1.1, 0.66), "Star", { Rot = v3(-32, 0, 0), Glow = true }),
		extra("Body", v3(0.86, 0.36, 0.5), v3(0.14, 0.44, 0.44), "Star", { Shape = "Block", Pair = true, Rot = v3(45, 0, 20), Glow = true }),
		extra("Body", v3(0.97, 0.1, 0.0), v3(0.12, 0.24, 0.24), "Star", { Shape = "Block", Pair = true, Rot = v3(45, 0, 0), Glow = true }),
	},
})

-- FOREST ------------------------------------------------------------------------------------------

PetLooks.squirrel = quad({
	Gait = "hop", Scale = 0.86, Neon = rgb(0xFF8A3C), Colors = colors({ Body = 0xC8703A, Belly = 0xFCE8CF, Accent = 0xA4552A, Nut = 0x8A5A34, Cap = 0x5C3A22 }),
	Body = v3(1.35, 1.45, 1.6), Head = v3(1.75, 1.55, 1.5), Legs = { Length = 0.36, Width = 0.44 }, HeadUp = 0.62, HeadForward = 0.36,
	Face = { Muzzle = v3(0.62, 0.46, 0.44), Nose = v3(0.2, 0.15, 0.14), EyeSize = 0.29, Cheeks = true },
	Ears = { Type = "Point", Size = v3(0.42, 0.66, 0.28), Tip = "Accent", Inner = "Belly" },
	Tail = { Type = "Bushy", Size = v3(1.15, 1.25, 2.3), Tip = "Accent", Angle = 74, Glow = true },
	Extras = { extra("Body", v3(0, -0.15, -1.15), v3(0.5, 0.56, 0.46), "Nut"), extra("Body", v3(0, 0.22, -1.15), v3(0.56, 0.26, 0.52), "Cap") },
})
PetLooks.frog = {
	Archetype = "Frog", Gait = "hop", Scale = 0.92, Neon = rgb(0x7CFF5A), Body = v3(2.05, 1.5, 1.95),
	Colors = colors({ Body = 0x7CC95A, Belly = 0xF2F7C8, Accent = 0x4E9E48, Cheek = 0xF5A58E, Spot = 0x5AAE4C }),
	Extras = {
		extra("Body", v3(0.3, 0.9, 0.35), v3(0.5, 0.16, 0.5), "Spot", { Rot = v3(20, 0, -18), Glow = true }),
		extra("Body", v3(-0.36, 0.82, 0.5), v3(0.38, 0.16, 0.38), "Spot", { Rot = v3(28, 0, 20), Glow = true }),
		extra("Body", v3(-0.02, 0.86, 0.6), v3(0.3, 0.16, 0.3), "Spot", { Rot = v3(34, 0, 0), Glow = true }),
	},
}
PetLooks.raccoon = quad({
	Neon = rgb(0x8AC8FF), Colors = colors({ Body = 0x8E94A0, Belly = 0xD9DCE2, Accent = 0x4A4858, White = 0xF6F7FA, Eye = 0x17151C }),
	Legs = { Length = 0.5, Width = 0.5, Color = "Accent" },
	Face = { Muzzle = v3(0.74, 0.5, 0.6), MuzzleColor = "White", Nose = v3(0.3, 0.22, 0.2), EyeSize = 0.25, EyeOut = 0.1, EyeColor = "Eye" },
	Ears = { Type = "Round", Size = v3(0.6, 0.66, 0.32), Inner = "White" },
	Tail = { Type = "Long", Size = v3(0.74, 0.74, 2.0), Color = "Body", Tip = "Accent", Rings = 1, Angle = 26, Glow = true },
	Extras = {
		extra("Head", v3(0.5, -0.0, -0.76), v3(1.0, 0.74, 0.34), "Accent", { Pair = true, Rot = v3(0, -32, -14), Glow = true }), -- bandit mask
		extra("Head", v3(0.42, 0.52, -0.7), v3(0.66, 0.24, 0.24), "White", { Pair = true, Rot = v3(-14, -28, -14) }),
	},
})
PetLooks.badger = quad({
	Neon = rgb(0xF0F6FF), Colors = colors({ Body = 0x5B5A66, Belly = 0x33313B, Accent = 0x484552, White = 0xF7F6F1, Eye = 0x141218, Pink = 0xD98E95 }),
	Body = v3(2.0, 1.45, 2.4), HeadColor = "White", Head = v3(1.7, 1.45, 1.75), Legs = { Length = 0.34, Width = 0.56, Color = "Accent" }, HeadUp = 0.22,
	Face = { Muzzle = v3(0.76, 0.56, 0.72), MuzzleColor = "White", Nose = v3(0.34, 0.26, 0.24), EyeSize = 0.25, EyeX = 0.48, EyeOut = 0.14 },
	Ears = { Type = "Round", Size = v3(0.42, 0.42, 0.24), Color = "Accent", Inner = "White" },
	Tail = { Type = "Straight", Size = v3(0.5, 0.42, 0.8), Tip = "White" },
	Extras = {
		extra("Head", v3(0.45, 0.3, -0.26), v3(0.52, 1.06, 1.42), "Accent", { Pair = true, Rot = v3(0, 6, 14) }), -- face stripes
		extra("Head", v3(0, 0.94, 0.05), v3(0.3, 0.2, 1.1), "White", { Glow = true }),
		extra("Body", v3(0, 0.86, 0.1), v3(0.62, 0.36, 2.0), "White", { Glow = true }),
	},
})
PetLooks.deer = quad({
	Scale = 1.06, Neon = rgb(0xFFD27A), Colors = colors({ Body = 0xC98B5A, Belly = 0xFFF0DA, Accent = 0x8C5A3C, Horn = 0xE8D3AE, Hoof = 0x5A4038 }),
	Body = v3(1.4, 1.35, 2.0), Head = v3(1.5, 1.45, 1.4), HeadUp = 0.95, HeadForward = 0.5, Neck = 0.68,
	Legs = { Length = 1.1, Width = 0.34, Paw = "Hoof" },
	Face = { Muzzle = v3(0.68, 0.56, 0.66), Nose = v3(0.28, 0.2, 0.18), EyeSize = 0.32, EyeX = 0.56 },
	Ears = { Type = "Side", Size = v3(0.44, 0.9, 0.26), Inner = "Belly", Tilt = -58 },
	Tail = { Type = "Stub", Size = v3(0.42, 0.52, 0.36), Color = "White", Glow = true },
	Extras = {
		extra("Head", v3(0.32, 1.3, 0.1), v3(0.17, 0.9, 0.17), "Horn", { Pair = true, Rot = v3(14, 0, -18), Glow = true }),
		extra("Head", v3(0.52, 1.75, -0.1), v3(0.14, 0.62, 0.14), "Horn", { Pair = true, Rot = v3(-26, 0, -46), Glow = true }),
		extra("Head", v3(0.3, 1.95, 0.3), v3(0.14, 0.62, 0.14), "Horn", { Pair = true, Rot = v3(24, 0, 10), Glow = true }),
		extra("Body", v3(0.6, 0.78, 0.35), v3(0.24, 0.12, 0.24), "Belly", { Pair = true, Rot = v3(0, 0, -34), Glow = true }),
		extra("Body", v3(0.42, 0.9, -0.05), v3(0.2, 0.12, 0.2), "Belly", { Pair = true, Rot = v3(0, 0, -22), Glow = true }),
	},
})
PetLooks.owl = bird({
	Neon = rgb(0xFFCF5A), Colors = colors({ Body = 0x9B7050, Belly = 0xF2DDB8, Accent = 0x6E4B36, Disc = 0xFFF1D6, Beak = 0xF2A53A }),
	Body = v3(1.75, 1.9, 1.6), Head = v3(2.0, 1.6, 1.6), LegLength = 0.16,
	Face = { Beak = v3(0.28, 0.44, 0.36), EyeSize = 0.32, EyeX = 0.4, EyeY = 0.08, MuzzleY = -0.14 },
	Wings = { Type = "Fold", Size = v3(0.36, 1.45, 1.1), Glow = true },
	Flight = { Height = 2, Beat = 2.6, Glide = 0.6 },
	Tail = { Type = "Straight", Size = v3(0.7, 0.26, 0.7), Color = "Accent", Angle = -24 },
	Ears = { Type = "Point", Size = v3(0.42, 0.62, 0.3), Color = "Accent", Tilt = -34, Glow = true },
	Extras = {
		extra("Head", v3(0.42, 0.06, -0.78), v3(0.92, 0.98, 0.3), "Disc", { Pair = true, Rot = v3(0, -22, 0) }),
		extra("Body", v3(0.2, 0.0, -0.98), v3(0.24, 0.16, 0.1), "Accent", { Pair = true }),
		extra("Body", v3(0, -0.3, -0.97), v3(0.24, 0.16, 0.1), "Accent"),
	},
})
PetLooks.fox = quad({
	Neon = rgb(0xFF7A2A), Colors = colors({ Body = 0xEE7F35, Belly = 0xFFF5E8, Accent = 0x46302E, White = 0xFFFAF2 }),
	Body = v3(1.45, 1.35, 2.1), Head = v3(1.95, 1.55, 1.55), Legs = { Length = 0.72, Width = 0.42, Paw = "Accent" },
	Face = { Muzzle = v3(0.62, 0.48, 0.84), MuzzleColor = "White", Nose = v3(0.26, 0.2, 0.2), EyeSize = 0.27 },
	Ears = { Type = "Point", Size = v3(0.74, 1.05, 0.36), Tip = "Accent", Inner = "White", Glow = true },
	Tail = { Type = "Bushy", Size = v3(0.86, 0.86, 2.3), Tip = "White", Angle = 24, Glow = true },
	Extras = { extra("Head", v3(0.6, -0.36, -0.46), v3(0.72, 0.52, 0.62), "White", { Pair = true, Rot = v3(0, -20, -20) }), extra("Body", v3(0, -0.05, -0.92), v3(0.86, 0.9, 0.42), "White") },
})
PetLooks.wolf = quad({
	Scale = 1.16, Neon = rgb(0x6AB4FF), Colors = colors({ Body = 0x7B8494, Belly = 0xE7EBF1, Accent = 0x4C5363, Eye = 0x2C4C7A }),
	Body = v3(1.65, 1.5, 2.3), Head = v3(1.85, 1.6, 1.6), Legs = { Length = 0.88, Width = 0.5, Paw = "Belly" }, HeadUp = 0.62,
	Face = { Muzzle = v3(0.76, 0.6, 0.98), Nose = v3(0.32, 0.24, 0.22), EyeSize = 0.24, White = true },
	Ears = { Type = "Point", Size = v3(0.6, 0.92, 0.34), Color = "Accent", Inner = "Belly", Glow = true },
	Tail = { Type = "Bushy", Size = v3(0.72, 0.72, 2.1), Color = "Accent", Tip = "Body", Angle = -8, Glow = true },
	Extras = {
		extra("Body", v3(0, 0.36, -0.62), v3(1.85, 1.5, 0.9), "Accent", { Glow = true }), -- ruff
		extra("Head", v3(0, 0.72, -0.6), v3(0.36, 0.3, 0.8), "Accent", { Rot = v3(-38, 0, 0) }),
		extra("Head", v3(0.72, -0.34, -0.3), v3(0.56, 0.6, 0.66), "Belly", { Pair = true, Rot = v3(0, 0, -24) }),
	},
})

local function dragon(look: { [string]: any }): any
	local out = quad({
		Scale = 1.15, Body = v3(1.75, 1.7, 2.1), Head = v3(1.95, 1.65, 1.6), HeadUp = 0.72, HeadForward = 0.44,
		Legs = { Length = 0.5, Width = 0.62, Paw = "Accent" },
		Face = { Muzzle = v3(1.05, 0.62, 0.8), MuzzleColor = "Body", EyeSize = 0.29 },
		Tail = { Type = "Long", Size = v3(0.72, 0.72, 2.3), Tip = "Accent", Angle = 6, Glow = true },
	})
	for key, value in look do
		out[key] = value
	end
	return out
end

PetLooks.moss_dragon = dragon({
	Neon = rgb(0x8CFF6A), Aura = "Leaf", Colors = colors({ Body = 0x6E9A54, Belly = 0xE6E2B0, Accent = 0x8A6A46, Moss = 0x4C7A36, Leaf = 0xA6D25A, Cap = 0xE2604A, Eye = 0x3A2A1E }),
	Ears = { Type = "Side", Size = v3(0.5, 0.95, 0.2), Color = "Leaf", Glow = true },
	Wings = { Type = "Feather", Size = v3(1.7, 0.16, 0.8), Color = "Leaf", Tip = "Moss", Spread = 40, Glow = true },
	Flight = { Height = 2, Beat = 2.3, Glide = 0.4 },
	Extras = {
		extra("Head", v3(0, 0.86, 0.1), v3(1.35, 0.5, 1.2), "Moss", { Glow = true }),
		extra("Head", v3(0.42, 1.3, -0.1), v3(0.24, 0.72, 0.24), "Accent", { Pair = true, Rot = v3(12, 0, -20) }),
		extra("Body", v3(0, 0.82, 0.2), v3(1.3, 0.56, 1.5), "Moss", { Glow = true }),
		extra("Body", v3(-0.3, 1.28, 0.42), v3(0.18, 0.44, 0.18), "Belly"),
		extra("Body", v3(-0.3, 1.52, 0.42), v3(0.56, 0.34, 0.56), "Cap", { Glow = true }), -- mushroom
	},
})
PetLooks.forest_spirit = {
	Archetype = "Spirit", Gait = "float", Hover = 0.5, HoverMove = 0.8, Neon = rgb(0x8CFFD0), Aura = "Leaf", Body = v3(1.95, 1.95, 1.75),
	Colors = colors({ Body = 0xBFE8C8, Belly = 0xF6FFF2, Accent = 0x7CC8A0, Leaf = 0x6DB84E, Wood = 0x7A5638, Berry = 0xE8566A, Eye = 0x24423A }),
	Face = { EyeSize = 0.24, EyeX = 0.4, EyeY = 0.02, Cheeks = true },
	Extras = {
		extra("Body", v3(0.42, 1.2, 0), v3(0.18, 0.95, 0.18), "Wood", { Pair = true, Rot = v3(0, 0, -26), Glow = true }), -- twig antlers
		extra("Body", v3(0.72, 1.42, 0), v3(0.15, 0.55, 0.15), "Wood", { Pair = true, Rot = v3(0, 0, -72), Glow = true }),
		extra("Body", v3(0, 0.98, -0.15), v3(0.9, 0.2, 0.5), "Leaf", { Rot = v3(0, 30, 12), Glow = true }),
		extra("Body", v3(0.1, 0.98, 0.2), v3(0.9, 0.2, 0.5), "Leaf", { Rot = v3(0, -36, -12), Glow = true }),
		extra("Body", v3(0, 1.1, -0.2), v3(0.28, 0.28, 0.28), "Berry"),
	},
}

-- OCEAN -------------------------------------------------------------------------------------------

PetLooks.crab = {
	Archetype = "Crab", Gait = "scuttle", Scale = 0.9, Neon = rgb(0xFF6A4A), Body = v3(2.3, 1.25, 1.7),
	Colors = colors({ Body = 0xF26A4F, Belly = 0xFFD9B8, Accent = 0xE0503C, Spot = 0xFFB08C }),
	Extras = {
		extra("Body", v3(0.46, 0.76, 0.3), v3(0.36, 0.16, 0.36), "Spot", { Pair = true, Rot = v3(18, 0, -26), Glow = true }),
		extra("Body", v3(0, 0.92, 0.36), v3(0.44, 0.16, 0.44), "Spot", { Rot = v3(18, 0, 0), Glow = true }),
	},
}
PetLooks.goldfish = {
	Archetype = "Fish", Gait = "swim", Hover = 1.1, HoverMove = 1.3, Scale = 0.88, Neon = rgb(0xFFA02A), Body = v3(1.65, 1.8, 2.0),
	Colors = colors({ Body = 0xFF9A35, Belly = 0xFFE3A8, Accent = 0xFF6E30, Fin = 0xFFB65C, White = 0xFFFFFF }),
	Face = { EyeSize = 0.26, EyeX = 0.7, EyeY = 0.12, White = true, Muzzle = v3(0.5, 0.34, 0.26), MuzzleColor = "Accent", MuzzleY = -0.16 },
	Fluke = v3(0.14, 0.95, 1.7), SideFin = v3(0.9, 0.12, 0.6), Dorsal = v3(0.14, 1.0, 1.2),
	Extras = {
		extra("Body", v3(0, 0.1, 0.1), v3(1.7, 1.68, 0.34), "White", { Glow = true }),
		extra("Body", v3(0, 0.12, 0.62), v3(1.36, 1.32, 0.26), "Accent"),
	},
}
PetLooks.turtle = {
	Archetype = "Turtle", Gait = "walk", Scale = 0.95, Neon = rgb(0x5CFFB0), Body = v3(2.2, 1.5, 2.4), Head = v3(1.45, 1.3, 1.3),
	Colors = colors({ Body = 0x8CCB82, Belly = 0xF2E6B4, Shell = 0x4B8A6E, Rim = 0xD9C07A, Accent = 0x6FB58C }),
	Face = { EyeSize = 0.29, EyeX = 0.52, Cheeks = true, Muzzle = v3(0.76, 0.4, 0.34), MuzzleColor = "Body" },
	Tail = { Type = "Stub", Size = v3(0.32, 0.3, 0.6) },
}
PetLooks.seahorse = {
	Archetype = "Seahorse", Gait = "swim", Hover = 0.9, HoverMove = 1.1, Scale = 0.98, Neon = rgb(0xC07AFF),
	Body = v3(1.1, 1.5, 1.15), Head = v3(1.25, 1.2, 1.2),
	Colors = colors({ Body = 0xB68BE8, Belly = 0xF6E2FF, Accent = 0x9468D0, Fin = 0xFFB46E }),
	Face = { EyeSize = 0.32, EyeX = 0.56, Muzzle = v3(0.38, 0.38, 1.0), MuzzleColor = "Body", MuzzleY = -0.22, Cheeks = true },
	Extras = { extra("Body", v3(0, 0.2, -0.9), v3(0.8, 0.13, 0.2), "Accent"), extra("Body", v3(0, -0.15, -0.9), v3(0.8, 0.13, 0.2), "Accent"), extra("Body", v3(0, -0.5, -0.8), v3(0.7, 0.13, 0.2), "Accent") },
}
PetLooks.penguin = bird({
	Neon = rgb(0x6AD0FF), Colors = colors({ Body = 0x3C4A66, Belly = 0xFFFFFF, Accent = 0x2E3A54, Beak = 0xFFA640, Scarf = 0x58C2D8 }),
	Body = v3(1.75, 2.0, 1.65), Head = v3(1.7, 1.5, 1.5), LegLength = 0.14, FootSize = 0.66,
	Face = { Beak = v3(0.4, 0.28, 0.5), EyeSize = 0.25, EyeX = 0.42, Cheeks = true },
	Wings = { Type = "Fold", Size = v3(0.3, 1.35, 0.74), Glow = true },
	Tail = { Type = "Stub", Size = v3(0.44, 0.24, 0.6) },
	Extras = {
		extra("Head", v3(0.38, -0.08, -0.72), v3(0.84, 1.0, 0.4), "Belly", { Pair = true, Rot = v3(0, -20, 0) }),
		extra("Body", v3(0, 0.62, -0.02), v3(1.62, 0.36, 1.56), "Scarf", { Glow = true }),
		extra("Body", v3(0.42, 0.24, -0.94), v3(0.36, 0.8, 0.2), "Scarf", { Rot = v3(-8, 0, 8), Glow = true }),
	},
})
PetLooks.otter = quad({
	Neon = rgb(0x5AE0E0), Colors = colors({ Body = 0x8A5F45, Belly = 0xE6CBA6, Accent = 0x6A4634, Shell = 0xFFC9BE }),
	Body = v3(1.5, 1.3, 2.6), Head = v3(1.75, 1.4, 1.5), Legs = { Length = 0.32, Width = 0.46, Paw = "Accent" }, HeadUp = 0.5,
	Face = { Muzzle = v3(0.92, 0.58, 0.52), Nose = v3(0.38, 0.24, 0.2), EyeSize = 0.24, Cheeks = true },
	Ears = { Type = "Round", Size = v3(0.34, 0.32, 0.22), Color = "Accent" },
	Tail = { Type = "Long", Size = v3(0.62, 0.42, 2.0), Tip = "Accent", Angle = -6, Glow = true },
	Extras = { -- carries its favourite shell on the back
		extra("Body", v3(0, 1.16, 0.1), v3(0.86, 0.3, 0.78), "Shell", { Glow = true }),
		extra("Body", v3(0.2, 1.24, 0.06), v3(0.16, 0.26, 0.66), "White", { Pair = true, Rot = v3(0, 16, 0) }),
	},
})
PetLooks.dolphin = {
	Archetype = "Fish", Gait = "swim", Hover = 1.2, HoverMove = 1.5, Scale = 1.12, Neon = rgb(0x4AC8FF), Body = v3(1.6, 1.5, 2.8),
	Colors = colors({ Body = 0x6FB3DC, Belly = 0xF2FAFF, Accent = 0x4A8EBF, Fin = 0x5A9FCF }),
	Face = { EyeSize = 0.24, EyeX = 0.72, EyeY = 0.02, Muzzle = v3(0.62, 0.42, 1.0), MuzzleColor = "Body", MuzzleY = -0.14, Cheeks = false },
	Fluke = v3(0.14, 1.0, 0.62), FlatFluke = true, SideFin = v3(0.95, 0.14, 0.56), Dorsal = v3(0.16, 0.85, 0.75), DorsalTilt = 38,
	Extras = { extra("Body", v3(0.86, 0.02, 0.05), v3(0.2, 0.22, 1.5), "Accent", { Pair = true, Glow = true }) },
}
PetLooks.shark = {
	Archetype = "Fish", Gait = "swim", Hover = 1.1, HoverMove = 1.4, Scale = 1.16, Neon = rgb(0x5A8CFF), Body = v3(1.75, 1.6, 2.9),
	Colors = colors({ Body = 0x6C7E98, Belly = 0xF1F4F8, Accent = 0x52627C, Fin = 0x55667F, White = 0xFFFFFF, Mouth = 0xC65A68 }),
	Face = { EyeSize = 0.2, EyeX = 0.68, EyeY = 0.14, White = true },
	Fluke = v3(0.18, 0.7, 1.45), LowerFluke = 0.72, SideFin = v3(1.2, 0.16, 0.7), Dorsal = v3(0.18, 1.35, 0.9), DorsalTilt = 34,
	Extras = {
		extra("Body", v3(0, -0.36, -0.86), v3(0.9, 0.3, 0.4), "Mouth"),
		extra("Body", v3(0.16, -0.26, -0.95), v3(0.18, 0.2, 0.12), "White", { Shape = "Block", Pair = true, Rot = v3(0, 0, 45) }), -- teeth
		extra("Body", v3(0.4, -0.27, -0.86), v3(0.16, 0.18, 0.12), "White", { Shape = "Block", Pair = true, Rot = v3(0, -20, 45) }),
		extra("Body", v3(0.93, 0.0, -0.22), v3(0.1, 0.5, 0.1), "Accent", { Pair = true, Glow = true }),
		extra("Body", v3(0.97, 0.0, -0.08), v3(0.1, 0.46, 0.1), "Accent", { Pair = true, Glow = true }),
	},
}
PetLooks.coral_serpent = {
	Archetype = "Serpent", Gait = "slither", Scale = 1.18, Neon = rgb(0xFF6AA0), Head = v3(1.7, 1.35, 1.6),
	Colors = colors({ Body = 0x38B6B0, Belly = 0xFFE9C9, Accent = 0x2C98A0, Fin = 0xFF7F8E, Pearl = 0xFFF4FA }),
	Face = { EyeSize = 0.3, EyeX = 0.52, Muzzle = v3(0.96, 0.5, 0.7), MuzzleColor = "Body", Cheeks = true },
	Ears = { Type = "Side", Size = v3(0.3, 1.0, 0.62), Color = "Fin", Tilt = -62, Glow = true },
	Extras = {
		extra("Head", v3(0.3, 1.2, 0.1), v3(0.2, 0.75, 0.2), "Fin", { Pair = true, Rot = v3(16, 0, -20), Glow = true }), -- coral horns
		extra("Head", v3(0.52, 1.36, 0.0), v3(0.16, 0.42, 0.16), "Fin", { Pair = true, Rot = v3(0, 0, -66), Glow = true }),
		extra("Head", v3(0, 0.78, -0.62), v3(0.32, 0.32, 0.24), "Pearl"),
	},
}
PetLooks.kraken_kid = {
	Archetype = "Octopus", Gait = "float", Hover = 0.35, HoverMove = 0.7, Scale = 1.1, Neon = rgb(0xB45CFF), Body = v3(2.2, 2.05, 2.0),
	Colors = colors({ Body = 0x7A55C0, Belly = 0xC9A8F0, Accent = 0xF08AC0, Hat = 0x2E3352, Gold = 0xFFC94A, Cheek = 0xF08AC0 }),
	Face = { EyeSize = 0.27, EyeX = 0.38, EyeY = -0.12, White = true, Cheeks = true, Muzzle = v3(0.4, 0.22, 0.16), MuzzleColor = "Accent", MuzzleY = -0.42 },
	Extras = {
		extra("Body", v3(0.05, 0.9, 0.0), v3(1.9, 0.3, 1.7), "Hat", { Rot = v3(0, 0, -10) }), -- captain's hat
		extra("Body", v3(0.12, 1.16, 0.05), v3(1.2, 0.72, 1.1), "Hat", { Rot = v3(0, 0, -10) }),
		extra("Body", v3(0.1, 1.08, -0.56), v3(0.36, 0.36, 0.14), "Gold"),
		extra("Body", v3(-0.7, 0.5, 0.3), v3(0.3, 0.3, 0.3), "Accent", { Glow = true }),
		extra("Body", v3(0.78, 0.36, 0.3), v3(0.36, 0.36, 0.3), "Accent", { Glow = true }),
	},
}

-- ROYAL -------------------------------------------------------------------------------------------

PetLooks.royal_poodle = quad({
	Neon = rgb(0xFFB0E8), Colors = colors({ Body = 0xF3DDE8, Belly = 0xF3DDE8, Accent = 0xFFF7FB, Bow = 0x9A5AD0, Gold = 0xFFC94A }),
	Body = v3(1.3, 1.25, 1.9), Head = v3(1.45, 1.4, 1.4), HeadUp = 0.95, HeadForward = 0.46, Neck = 0.62, Legs = { Length = 0.95, Width = 0.34 },
	Face = { Muzzle = v3(0.58, 0.48, 0.92), MuzzleColor = "Body", Nose = v3(0.26, 0.2, 0.18), EyeSize = 0.3 },
	Ears = { Type = "Floppy", Size = v3(0.72, 1.1, 0.6), Color = "Accent", Glow = true },
	Tail = { Type = "Straight", Size = v3(0.24, 0.24, 1.0), Tip = "Body", Angle = 60 },
	Extras = {
		extra("Head", v3(0, 1.05, 0.12), v3(1.35, 1.15, 1.25), "Accent", { Glow = true }), -- pompoms
		extra("Body", v3(0, 0.12, -0.45), v3(1.65, 1.5, 1.2), "Accent", { Glow = true }),
		extra("Tail2", v3(0, 1.25, 1.35), v3(0.72, 0.72, 0.72), "Accent", { Glow = true }),
		extra("Head", v3(0.24, 1.0, -0.78), v3(0.46, 0.34, 0.2), "Bow", { Pair = true, Rot = v3(0, 0, 22) }),
		extra("Head", v3(0, 1.0, -0.86), v3(0.2, 0.22, 0.2), "Gold"),
		extra("LegBR", v3(0.54, -0.9, 0.54), v3(0.58, 0.46, 0.58), "Accent"),
		extra("LegBL", v3(-0.54, -0.9, 0.54), v3(0.58, 0.46, 0.58), "Accent"),
		extra("LegFR", v3(0.54, -0.9, -0.54), v3(0.58, 0.46, 0.58), "Accent"),
		extra("LegFL", v3(-0.54, -0.9, -0.54), v3(0.58, 0.46, 0.58), "Accent"),
	},
})
PetLooks.peacock = bird({
	Neon = rgb(0x4AFFD8), Colors = colors({ Body = 0x2F7FC8, Belly = 0x3FA0D8, Accent = 0x2C9C7C, Spot = 0xFFCB55, Beak = 0xE8D8B0, Wing = 0xB89468 }),
	Body = v3(1.4, 1.4, 1.8), Head = v3(1.2, 1.15, 1.15), NeckLength = 0.72, Neck = 0.62, LegLength = 0.5,
	Face = { Beak = v3(0.28, 0.26, 0.46), EyeSize = 0.31, EyeX = 0.55, White = true },
	Wings = { Type = "Fold", Size = v3(0.28, 0.85, 1.3), Color = "Wing" },
	Flight = { Height = 1.8, Beat = 3.2, Glide = 0.2 },
	Tail = { Type = "Fan", Size = v3(0.95, 2.5, 0.16), Color = "Accent", Tip = "Spot", Rings = 5, Angle = 170, Glow = true },
	Extras = { extra("Head", v3(0, 1.4, 0.1), v3(0.09, 0.55, 0.09), "Accent"), extra("Head", v3(0, 1.86, 0.1), v3(0.24, 0.24, 0.24), "Spot", { Glow = true }), extra("Head", v3(0.3, 1.3, 0.1), v3(0.2, 0.2, 0.2), "Spot", { Pair = true, Glow = true }) },
})
PetLooks.corgi_knight = quad({
	Scale = 0.98, Neon = rgb(0xFFD24A), Colors = colors({ Body = 0xE59B52, Belly = 0xFFFAF0, Accent = 0xC97D3A, Steel = 0xC4CEDB, Plume = 0xD84A56, White = 0xFFFAF0 }),
	Body = v3(1.6, 1.35, 2.5), Head = v3(1.85, 1.5, 1.55), Legs = { Length = 0.3, Width = 0.5, Paw = "White" },
	Face = { Muzzle = v3(0.76, 0.54, 0.74), MuzzleColor = "White", Nose = v3(0.32, 0.22, 0.2), EyeSize = 0.26 },
	Ears = { Type = "Point", Size = v3(0.62, 0.95, 0.32), Inner = "White", X = 0.78, Tilt = -28 },
	Tail = { Type = "Stub", Size = v3(0.56, 0.5, 0.52), Color = "White" },
	Extras = {
		extra("Head", v3(0, 0.62, 0.12), v3(1.55, 0.95, 1.5), "Steel", { Material = Enum.Material.Metal }), -- helmet
		extra("Head", v3(0, 1.32, 0.05), v3(0.2, 0.62, 0.62), "Plume", { Glow = true }),
		extra("Head", v3(0, 1.2, 0.56), v3(0.22, 0.56, 0.86), "Plume", { Rot = v3(26, 0, 0), Glow = true }),
		extra("Body", v3(0, 0.24, -0.06), v3(1.72, 1.16, 1.15), "Steel", { Material = Enum.Material.Metal, Glow = true }), -- armour
		extra("Body", v3(0.95, 0.1, -0.06), v3(0.16, 0.5, 0.42), "Plume", { Pair = true }),
	},
})
PetLooks.swan = bird({
	Scale = 1.05, Neon = rgb(0xD0E8FF), Colors = colors({ Body = 0xFFFFFF, Belly = 0xFFFFFF, Accent = 0xEAF0FA, Beak = 0xF58A3C, Mask = 0x2B2A33, Gold = 0xFFC94A }),
	Body = v3(1.65, 1.35, 2.4), Head = v3(1.05, 1.0, 1.1), NeckLength = 1.5, Neck = 0.48, LegLength = 0.26,
	Face = { Beak = v3(0.36, 0.28, 0.66), EyeSize = 0.29, EyeX = 0.6 },
	Wings = { Type = "Feather", Size = v3(1.5, 0.18, 1.0), Color = "Belly", Tip = "Accent", Spread = 56, Glow = true },
	Flight = { Height = 2.2, Beat = 2.4, Glide = 0.4 },
	Tail = { Type = "Straight", Size = v3(0.72, 0.4, 0.95), Angle = 32, Glow = true },
	Extras = {
		extra("Head", v3(0, -0.02, -0.92), v3(0.34, 0.2, 0.2), "Mask"),
		extra("Head", v3(0, 1.02, 0), v3(0.56, 0.16, 0.56), "Gold"), -- tiara
		extra("Head", v3(0, 1.35, -0.4), v3(0.16, 0.4, 0.12), "Gold", { Glow = true }),
		extra("Head", v3(0.4, 1.24, -0.28), v3(0.13, 0.3, 0.12), "Gold", { Pair = true, Glow = true }),
	},
})
PetLooks.lion = quad({
	Scale = 1.18, Neon = rgb(0xFFB020), Colors = colors({ Body = 0xF0BC62, Belly = 0xFFF0CC, Accent = 0xB5652C, Mane = 0xC9762F, ManeLight = 0xDE9240, Gold = 0xFFC94A }),
	Body = v3(1.7, 1.5, 2.3), Head = v3(1.75, 1.6, 1.5), Legs = { Length = 0.72, Width = 0.56, Paw = "Belly" }, HeadUp = 0.64,
	Face = { Muzzle = v3(0.88, 0.62, 0.62), Nose = v3(0.36, 0.22, 0.2), NoseColor = "Accent", EyeSize = 0.24 },
	Ears = { Type = "Round", Size = v3(0.5, 0.5, 0.3), Inner = "Belly", Y = 1.0, X = 0.72 },
	Tail = { Type = "Long", Size = v3(0.26, 0.26, 1.9), Tip = "Accent", Angle = 24, Glow = true },
	Extras = { -- mane as a wreath behind the face
		extra("Head", v3(0, 0.1, 0.36), v3(2.5, 2.35, 1.25), "Mane", { Glow = true }),
		extra("Head", v3(0, -0.86, 0.02), v3(1.7, 1.1, 1.1), "ManeLight", { Glow = true }),
		extra("Head", v3(0.98, -0.3, 0.2), v3(0.8, 1.1, 0.9), "ManeLight", { Pair = true, Glow = true }),
		extra("Head", v3(0.86, 0.72, 0.3), v3(0.85, 0.85, 0.8), "ManeLight", { Pair = true, Glow = true }),
		extra("Head", v3(0, 1.12, 0.05), v3(0.9, 0.7, 0.8), "ManeLight", { Glow = true }),
	},
})
PetLooks.snow_leopard = quad({
	Scale = 1.08, Neon = rgb(0x8AF0FF), Aura = "Frost", Colors = colors({ Body = 0xE9EEF5, Belly = 0xFFFFFF, Accent = 0x7C8CA6, Eye = 0x2C7FA8, Nose = 0xE09AA6 }),
	Body = v3(1.6, 1.35, 2.3), Head = v3(1.85, 1.55, 1.55), Legs = { Length = 0.66, Width = 0.54 },
	Face = { Muzzle = v3(0.82, 0.54, 0.5), Nose = v3(0.26, 0.18, 0.16), NoseColor = "Nose", EyeSize = 0.28 },
	Ears = { Type = "Round", Size = v3(0.56, 0.56, 0.32), Inner = "Accent" },
	Tail = { Type = "Long", Size = v3(0.72, 0.72, 2.7), Tip = "Accent", Rings = 1, Angle = 12, Glow = true },
	Extras = {
		extra("Head", v3(0, 0.86, -0.4), v3(0.3, 0.16, 0.3), "Accent", { Rot = v3(-24, 0, 0), Glow = true }),
		extra("Head", v3(0.4, 0.8, -0.2), v3(0.26, 0.14, 0.32), "Accent", { Pair = true, Rot = v3(-14, 0, -24), Glow = true }),
		extra("Body", v3(0.52, 0.84, -0.25), v3(0.42, 0.14, 0.46), "Accent", { Pair = true, Rot = v3(0, 0, -30), Glow = true }),
		extra("Body", v3(0.56, 0.78, 0.3), v3(0.46, 0.14, 0.4), "Accent", { Pair = true, Rot = v3(0, 0, -34), Glow = true }),
		extra("Body", v3(0.94, 0.28, 0.12), v3(0.14, 0.36, 0.42), "Accent", { Pair = true, Glow = true }),
	},
})
PetLooks.griffin = quad({
	Scale = 1.2, Neon = rgb(0xFFD45A), Colors = colors({ Body = 0xC99556, Belly = 0xEFD9AE, Accent = 0x8A5E38, Feather = 0xFBF6EA, Beak = 0xFFB23C, Claw = 0xF0B24A }),
	Head = v3(1.65, 1.6, 1.55), HeadColor = "Feather", HeadUp = 0.78, Legs = { Length = 0.7, Width = 0.52, Paw = "Claw" },
	Face = { Beak = v3(0.46, 0.5, 0.72), EyeSize = 0.25, EyeX = 0.5 },
	Ears = { Type = "Point", Size = v3(0.36, 0.72, 0.28), Color = "Accent", Tilt = -32 },
	Tail = { Type = "Long", Size = v3(0.3, 0.3, 2.0), Tip = "Accent", Angle = 14 },
	Wings = { Type = "Feather", Size = v3(2.3, 0.2, 1.05), Color = "Feather", Tip = "Accent", Spread = 36, Glow = true },
	Flight = { Height = 2.2, Beat = 2.1, Glide = 0.7 },
	Extras = {
		extra("Body", v3(0, 0.4, -0.66), v3(1.7, 1.55, 1.0), "Feather", { Glow = true }),
		extra("Head", v3(0, 0.95, 0.5), v3(0.3, 0.52, 0.9), "Accent", { Rot = v3(24, 0, 0), Glow = true }),
	},
})
PetLooks.phoenix = bird({
	Scale = 1.15, Neon = rgb(0xFF6A1E), Aura = "Fire",
	Colors = colors({ Body = 0xE8472E, Belly = 0xFFB53D, Accent = 0xFF7F2A, Flame = 0xFFD84F, Beak = 0xFFE08A }),
	Body = v3(1.4, 1.5, 1.7), Head = v3(1.45, 1.35, 1.35), NeckLength = 0.2, Neck = 0.8,
	Face = { Beak = v3(0.32, 0.32, 0.56), EyeSize = 0.3, EyeX = 0.52, White = true },
	Wings = { Type = "Feather", Size = v3(2.3, 0.18, 0.95), Color = "Body", Tip = "Flame", Spread = 34, Glow = true },
	Flight = { Height = 2.2, Beat = 2.2, Glide = 0.7 },
	Tail = { Type = "Fan", Size = v3(0.42, 2.1, 0.16), Color = "Accent", Tip = "Flame", Rings = 3, Angle = 80, Glow = true },
	Extras = {
		extra("Head", v3(0, 1.3, 0.1), v3(0.28, 0.95, 0.36), "Flame", { Rot = v3(14, 0, 0), Glow = true }),
		extra("Head", v3(0, 1.1, 0.56), v3(0.26, 0.85, 0.34), "Accent", { Rot = v3(40, 0, 0), Glow = true }),
		extra("Head", v3(0, 0.75, 0.98), v3(0.24, 0.72, 0.3), "Body", { Rot = v3(66, 0, 0), Glow = true }),
	},
})

-- LEGENDARY EGG -----------------------------------------------------------------------------------

PetLooks.moon_moth = {
	Archetype = "Moth", Gait = "waddle", Scale = 1.05, Neon = rgb(0xB8A8FF), Aura = "Stars", Body = v3(1.2, 1.2, 1.3), Head = v3(1.4, 1.3, 1.2),
	Colors = colors({ Body = 0xE9E4FA, Belly = 0xFFFFFF, Accent = 0xB7A8E6, Wing = 0x8F86D8, Moon = 0xFFF1A8, Night = 0x5E57A8 }),
	Face = { EyeSize = 0.34, EyeX = 0.48, Cheeks = true },
	Ears = { Type = "Point", Size = v3(0.26, 0.95, 0.16), Color = "Accent", Tilt = -30, X = 0.36, Y = 0.8, Glow = true },
	Wings = { Type = "Moth", Size = v3(2.2, 0.14, 1.6), Color = "Wing", Tip = "Night", Spread = 34, Glow = true },
	Flight = { Height = 2, Beat = 2.8, Glide = 0.15 },
	Extras = {
		extra("WingR", v3(2.0, 1.55, -0.2), v3(0.62, 0.2, 0.62), "Moon", { Rot = v3(0, 14, 34) }),
		extra("WingL", v3(-2.0, 1.55, -0.2), v3(0.62, 0.2, 0.62), "Moon", { Rot = v3(0, -14, -34) }),
		extra("Head", v3(0, 0.72, -0.74), v3(0.3, 0.3, 0.14), "Moon"),
	},
}
PetLooks.ember_lizard = quad({
	Scale = 1.02, Neon = rgb(0xFF5A1E), Aura = "Fire", Colors = colors({ Body = 0x4A3A42, Belly = 0xF58B3C, Accent = 0xFF6A2A, Lava = 0xFFB53A, Eye = 0x2A1010 }),
	Body = v3(1.65, 1.15, 2.4), Head = v3(1.85, 1.3, 1.65), HeadUp = 0.35, Legs = { Length = 0.3, Width = 0.52, Paw = "Accent", Glow = true },
	Face = { Muzzle = v3(1.2, 0.54, 0.74), MuzzleColor = "Body", EyeSize = 0.33, EyeY = 0.26, White = true },
	Tail = { Type = "Long", Size = v3(0.8, 0.66, 2.7), Tip = "Lava", Angle = -4, Glow = true },
	Extras = {
		extra("Head", v3(0, 0.92, 0.1), v3(0.26, 0.56, 0.46), "Lava", { Rot = v3(18, 0, 0), Glow = true }),
		extra("Head", v3(0, 0.84, 0.62), v3(0.26, 0.62, 0.46), "Accent", { Rot = v3(34, 0, 0), Glow = true }),
		extra("Body", v3(0, 1.0, -0.3), v3(0.28, 0.74, 0.5), "Lava", { Rot = v3(20, 0, 0), Glow = true }),
		extra("Body", v3(0, 1.04, 0.15), v3(0.28, 0.8, 0.5), "Accent", { Rot = v3(24, 0, 0), Glow = true }),
		extra("Body", v3(0, 0.95, 0.58), v3(0.26, 0.66, 0.46), "Lava", { Rot = v3(30, 0, 0), Glow = true }),
		extra("Body", v3(0.86, 0.18, 0.1), v3(0.2, 0.3, 0.7), "Accent", { Pair = true, Glow = true }),
	},
})
PetLooks.pegasus = quad({
	Scale = 1.18, Neon = rgb(0xBFE0FF), Aura = "Stars", Gait = "walk", Colors = colors({ Body = 0xFDFCFF, Belly = 0xF1EDFA, Accent = 0xF7B8D6, Sky = 0xA8D8FF, Hoof = 0xFFC94A }),
	Body = v3(1.5, 1.45, 2.2), Head = v3(1.45, 1.5, 1.45), HeadUp = 1.0, HeadForward = 0.52, Neck = 0.84, Belly = false,
	Legs = { Length = 1.15, Width = 0.42, Paw = "Hoof" },
	Face = { Muzzle = v3(0.92, 0.76, 0.86), MuzzleY = -0.36, Nose = v3(0.34, 0.12, 0.12), NoseColor = "Accent", EyeSize = 0.31, EyeX = 0.55 },
	Ears = { Type = "Point", Size = v3(0.34, 0.62, 0.24), Inner = "Accent" },
	Tail = { Type = "Hair", Size = v3(0.6, 0.6, 1.9), Color = "Accent", Tip = "Sky", Glow = true },
	Wings = { Type = "Feather", Size = v3(2.6, 0.2, 1.0), Color = "Body", Tip = "Sky", Spread = 42, Glow = true },
	Flight = { Height = 2.2, Beat = 2, Glide = 0.7 },
	Extras = {
		extra("Head", v3(0, 0.82, -0.5), v3(0.56, 0.62, 0.44), "Accent", { Rot = v3(-34, 0, 0), Glow = true }),
		extra("Head", v3(0, 0.4, 0.98), v3(0.38, 1.2, 0.7), "Accent", { Glow = true }),
		extra("Head", v3(0, -0.7, 1.35), v3(0.34, 1.1, 0.64), "Sky", { Rot = v3(-32, 0, 0), Glow = true }),
	},
})
PetLooks.crystal_dragon = dragon({
	Scale = 1.22, Neon = rgb(0x6AF0FF), Aura = "Frost", Colors = colors({ Body = 0x86B8F0, Belly = 0xEAF6FF, Accent = 0x5E8CDE, Crystal = 0xB4F2FF, Violet = 0xC6A6FF, Eye = 0x2A3A78 }),
	Wings = { Type = "Bat", Size = v3(2.3, 0.14, 1.35), Color = "Accent", Tip = "Crystal", Spread = 34, Glow = true },
	Flight = { Height = 2.2, Beat = 2, Glide = 0.7 },
	Extras = {
		extra("Head", v3(0.42, 1.24, 0.2), v3(0.3, 0.95, 0.3), "Crystal", { Shape = "Block", Pair = true, Rot = v3(26, 45, -18), Material = GLASS, Glow = true }),
		extra("Head", v3(0, 1.0, -0.36), v3(0.24, 0.56, 0.24), "Violet", { Shape = "Block", Rot = v3(-10, 45, 0), Material = GLASS, Glow = true }),
		extra("Head", v3(0.94, 0.0, 0.2), v3(0.6, 0.24, 0.24), "Violet", { Shape = "Block", Pair = true, Rot = v3(45, 24, 14), Material = GLASS, Glow = true }),
		extra("Body", v3(0, 1.16, -0.05), v3(0.34, 0.86, 0.34), "Crystal", { Shape = "Block", Rot = v3(18, 45, 0), Material = GLASS, Glow = true }),
		extra("Body", v3(0, 1.06, 0.5), v3(0.3, 0.72, 0.3), "Violet", { Shape = "Block", Rot = v3(36, 45, 0), Material = GLASS, Glow = true }),
		extra("Body", v3(0, 0.1, -1.0), v3(0.46, 0.46, 0.2), "Crystal", { Shape = "Block", Rot = v3(0, 0, 45), Material = GLASS, Glow = true }),
	},
})
PetLooks.shadow_panther = quad({
	Scale = 1.16, Neon = rgb(0x9A4AFF), Aura = "Shadow", Colors = colors({ Body = 0x2C2838, Belly = 0x3A3450, Accent = 0x7A4AD8, Eye = 0xC9A2FF, Dark = 0x18151F }),
	Body = v3(1.5, 1.3, 2.5), Head = v3(1.75, 1.45, 1.5), Legs = { Length = 0.82, Width = 0.46, Paw = "Belly" },
	Face = { Muzzle = v3(0.8, 0.52, 0.56), Nose = v3(0.26, 0.18, 0.16), NoseColor = "Accent", EyeSize = 0.27, EyeColor = "Eye" },
	Ears = { Type = "Point", Size = v3(0.5, 0.62, 0.3), Inner = "Accent" },
	Tail = { Type = "Long", Size = v3(0.34, 0.34, 2.5), Tip = "Accent", Angle = 20, Glow = true },
	Extras = { -- glowing runes
		extra("Head", v3(0, 0.7, -0.74), v3(0.2, 0.46, 0.16), "Accent", { Shape = "Block", Rot = v3(-42, 0, 45), Glow = true }),
		extra("Body", v3(0.86, 0.36, -0.4), v3(0.14, 0.7, 0.18), "Accent", { Pair = true, Rot = v3(24, 0, 18), Glow = true }),
		extra("Body", v3(0.92, 0.28, 0.0), v3(0.14, 0.7, 0.18), "Accent", { Pair = true, Rot = v3(24, 0, 14), Glow = true }),
		extra("Body", v3(0.84, 0.3, 0.42), v3(0.14, 0.62, 0.18), "Accent", { Pair = true, Rot = v3(24, 0, 18), Glow = true }),
	},
})
PetLooks.celestial_fox = quad({
	Scale = 1.12, Neon = rgb(0x8A9CFF), Aura = "Stars", Colors = colors({ Body = 0xF3F0FF, Belly = 0xFFFFFF, Accent = 0x8C9CF2, Gold = 0xFFD66B, Eye = 0x3A4AA8, Dusk = 0xE3A6E8 }),
	Body = v3(1.4, 1.3, 2.0), Head = v3(1.9, 1.5, 1.5), Legs = { Length = 0.78, Width = 0.4, Paw = "Accent", Glow = true },
	Face = { Muzzle = v3(0.58, 0.44, 0.74), Nose = v3(0.22, 0.17, 0.17), NoseColor = "Accent", EyeSize = 0.28 },
	Ears = { Type = "Point", Size = v3(0.66, 1.2, 0.34), Tip = "Accent", Inner = "Dusk", Glow = true },
	Tail = { Type = "Bushy", Size = v3(0.82, 0.82, 2.5), Color = "Accent", Tip = "Dusk", Angle = 46, Glow = true },
	Extras = {
		extra("Tail", v3(0.8, 0.86, 1.6), v3(0.6, 0.6, 1.9), "Accent", { Pair = true, Rot = v3(-30, 34, 0), Glow = true }), -- side tails
		extra("Tail", v3(1.45, 1.3, 2.2), v3(0.5, 0.5, 0.9), "Dusk", { Pair = true, Rot = v3(-30, 34, 0), Glow = true }),
		extra("Head", v3(0, 0.66, -0.76), v3(0.26, 0.26, 0.14), "Gold", { Shape = "Block", Rot = v3(-40, 0, 45), Glow = true }),
		extra("Body", v3(0, 0.3, -0.72), v3(1.15, 0.28, 0.9), "Gold", { Rot = v3(26, 0, 0) }),
	},
})
PetLooks.thunderbird = bird({
	Scale = 1.2, Neon = rgb(0xFFE93A), Aura = "Spark",
	Colors = colors({ Body = 0x31549C, Belly = 0x7FB4F0, Accent = 0x223C78, Bolt = 0xFFDF3F, Beak = 0xFFC53A }),
	Body = v3(1.6, 1.6, 1.8), Head = v3(1.55, 1.4, 1.45),
	Face = { Beak = v3(0.42, 0.42, 0.62), EyeSize = 0.27, EyeX = 0.5, White = true },
	Ears = { Type = "Point", Size = v3(0.34, 0.95, 0.26), Color = "Bolt", Tilt = -52, Glow = true },
	Wings = { Type = "Bat", Size = v3(2.5, 0.18, 1.15), Color = "Accent", Tip = "Body", Spread = 36, Glow = true },
	Flight = { Height = 2.3, Beat = 2.2, Glide = 0.75 },
	Tail = { Type = "Fan", Size = v3(0.52, 1.5, 0.18), Color = "Accent", Tip = "Bolt", Rings = 3, Angle = 70, Glow = true },
	Extras = { -- lightning on the chest
		extra("Body", v3(0.1, 0.16, -0.99), v3(0.2, 0.52, 0.12), "Bolt", { Shape = "Block", Rot = v3(0, 0, -26), Glow = true }),
		extra("Body", v3(-0.04, -0.2, -0.99), v3(0.2, 0.52, 0.12), "Bolt", { Shape = "Block", Rot = v3(0, 0, -26), Glow = true }),
		extra("Body", v3(0.02, -0.02, -1.0), v3(0.4, 0.15, 0.12), "Bolt", { Shape = "Block", Glow = true }),
		extra("Head", v3(0, 0.96, 0.3), v3(0.24, 0.5, 0.9), "Bolt", { Rot = v3(26, 0, 0), Glow = true }),
	},
})

-- SHOP --------------------------------------------------------------------------------------------

PetLooks.parrot = bird({
	Scale = 0.9, Neon = rgb(0x4AFF7A), Colors = colors({ Body = 0x4DBB5A, Belly = 0xFFD94F, Accent = 0x2D8FE0, Red = 0xEE5148, Beak = 0x4A4450, Feet = 0x7A7480 }),
	Body = v3(1.35, 1.7, 1.45), Head = v3(1.55, 1.45, 1.4), HeadColor = "Red",
	Face = { Beak = v3(0.46, 0.56, 0.52), EyeSize = 0.26, White = true },
	Wings = { Type = "Fold", Size = v3(0.32, 1.25, 1.1), Tip = "Belly", Glow = true },
	Flight = { Height = 2, Beat = 3.6, Glide = 0.25 },
	Tail = { Type = "Straight", Size = v3(0.42, 0.22, 1.9), Color = "Accent", Tip = "Red", Angle = -32, Glow = true },
	Extras = { extra("Head", v3(0, 1.04, 0.2), v3(0.22, 0.62, 0.5), "Belly", { Rot = v3(26, 0, 0), Glow = true }) },
})
PetLooks.alpaca = quad({
	Scale = 1.1, Neon = rgb(0xFFC8A0), Colors = colors({ Body = 0xF1DFC4, Belly = 0xFFF6E6, Accent = 0xE0C6A2, Skin = 0xC9A27C, Blanket = 0xE2604A, Stripe = 0x3FB0A8 }),
	Body = v3(1.75, 1.65, 2.0), Head = v3(1.3, 1.3, 1.3), HeadUp = 1.05, HeadForward = 0.42, Neck = 0.98, Legs = { Length = 0.72, Width = 0.5, Paw = "Skin" },
	Face = { Muzzle = v3(0.76, 0.56, 0.6), Nose = v3(0.26, 0.16, 0.14), EyeSize = 0.3, EyeX = 0.52 },
	Ears = { Type = "Point", Size = v3(0.3, 0.72, 0.22), Inner = "Skin", X = 0.5 },
	Tail = { Type = "Stub", Size = v3(0.62, 0.7, 0.56), Glow = true },
	Extras = {
		extra("Head", v3(0, 0.95, -0.1), v3(1.12, 0.86, 1.05), "Accent", { Glow = true }), -- fluffy hairdo
		extra("Head", v3(0, -1.5, 0.3), v3(1.25, 0.9, 1.25), "Accent", { Glow = true }),
		extra("Body", v3(0, 0.22, 0.12), v3(1.86, 1.46, 1.0), "Blanket", { Glow = true }),
		extra("Body", v3(0, 0.22, 0.12), v3(1.92, 1.52, 0.36), "Stripe"),
	},
})
PetLooks.red_panda = quad({
	Scale = 0.98, Neon = rgb(0xFF5A3A), Colors = colors({ Body = 0xC4552E, Belly = 0x3B2622, Accent = 0x3B2622, White = 0xFFF6EA, Ring = 0xEFA56A }),
	Body = v3(1.6, 1.4, 2.1), Head = v3(2.05, 1.6, 1.6), Legs = { Length = 0.46, Width = 0.52, Color = "Accent" },
	Face = { Muzzle = v3(0.76, 0.52, 0.5), MuzzleColor = "White", Nose = v3(0.28, 0.2, 0.18), EyeSize = 0.25, EyeX = 0.4 },
	Ears = { Type = "Point", Size = v3(0.72, 0.72, 0.32), Color = "White", Inner = "Accent", Tilt = -34, Glow = true },
	Tail = { Type = "Long", Size = v3(0.92, 0.92, 2.7), Color = "Ring", Tip = "Body", Rings = 1, Angle = 16, Glow = true },
	Extras = {
		extra("Head", v3(0.66, -0.2, -0.56), v3(0.62, 0.72, 0.46), "White", { Pair = true, Rot = v3(0, -30, -20), Glow = true }),
		extra("Head", v3(0.38, 0.48, -0.78), v3(0.42, 0.26, 0.2), "White", { Pair = true, Rot = v3(-18, -20, -14), Glow = true }),
	},
})
PetLooks.stone_golem = {
	Archetype = "Golem", Gait = "waddle", Scale = 1.08, Neon = rgb(0x4AFFC8), Body = v3(1.75, 1.3, 1.2), Head = v3(1.5, 1.15, 1.2),
	Colors = colors({ Body = 0x9A9CA6, Accent = 0x82848F, Dark = 0x6C6E79, Eye = 0x4FD8C0, Moss = 0x7DB356, Flower = 0xFFC2DC, Crystal = 0x5FE6CE, Mouth = 0x4A4B55 }),
	Extras = {
		extra("Head", v3(-0.1, 1.05, 0), v3(1.3, 0.32, 1.1), "Moss"),
		extra("Head", v3(0.5, 1.45, -0.2), v3(0.42, 0.2, 0.42), "Flower"),
		extra("Head", v3(0.5, 1.55, -0.2), v3(0.18, 0.18, 0.18), "Gold"),
		extra("Body", v3(0.95, 0.98, 0.1), v3(0.8, 0.26, 0.86), "Moss"),
		extra("Body", v3(0, -0.05, -1.02), v3(0.46, 0.46, 0.2), "Crystal", { Shape = "Block", Rot = v3(0, 0, 45), Glow = true }), -- heart crystal
		extra("Body", v3(-0.62, 1.1, 0.7), v3(0.28, 0.8, 0.28), "Crystal", { Shape = "Block", Rot = v3(24, 45, 14), Glow = true }),
	},
}

-- Pixel egg: blocks only (Builders/Pet/Voxel) ---------------------------------------------------------------------

local function voxel(look: { [string]: any }): any
	local out: { [string]: any } = {
		Archetype = "Voxel", Gait = "walk", Scale = 1,
		Body = v3(1.4, 1.15, 1.8), Head = v3(1.75, 1.5, 1.4), Belly = "Belly",
		Legs = { Length = 0.5, Width = 0.46 },
	}
	for key, value in look do
		out[key] = value
	end
	return out
end

PetLooks.pixel_brick = voxel({
	Neon = rgb(0xFF7A3C), Body = v3(1.5, 1.2, 1.7),
	Colors = colors({ Body = 0xD9705A, Accent = 0xF3D9C4, Dark = 0x8E4438, Belly = 0xF3D9C4, Iris = 0xFFB46B }),
	Ears = { Size = v3(0.5, 0.36, 0.4), Color = "Dark" },
	Tail = { Size = v3(0.34, 0.34, 0.4), Tip = "Accent", Glow = true },
	Extras = { -- mortar joints
		extra("Body", v3(0, 0.34, 0.1), v3(1.56, 0.1, 1.62), "Accent"),
		extra("Body", v3(0, -0.3, 0.1), v3(1.56, 0.1, 1.62), "Accent"),
		extra("Body", v3(0, 0.02, 0.3), v3(1.56, 0.4, 0.1), "Accent"),
		extra("Head", v3(0, 0.62, 0.05), v3(1.81, 0.1, 1.36), "Accent"),
		extra("Head", v3(0, 0.82, 0), v3(0.1, 0.3, 1.42), "Accent"),
	},
})
PetLooks.pixel_cookie = voxel({
	Neon = rgb(0xFFC24A), Head = v3(1.85, 1.5, 1.3),
	Colors = colors({ Body = 0xE2AE6C, Accent = 0x6B4030, Dark = 0x6B4030, Belly = 0xFFF0D6, Iris = 0xC98A4A, Icing = 0xFFB3CE }),
	Ears = { Size = v3(0.56, 0.56, 0.3), Inner = "Icing" },
	Tail = { Size = v3(0.4, 0.4, 0.34), Tip = "Icing", Angle = 50 },
	Extras = {
		extra("Head", v3(0, 0.98, 0), v3(1.4, 0.2, 1.36), "Icing", { Glow = true }),
		extra("Head", v3(-0.5, 0.72, -0.98), v3(0.3, 0.5, 0.1), "Icing", { Glow = true }), -- dripping icing
		extra("Head", v3(0.98, 0.3, 0.2), v3(0.14, 0.26, 0.26), "Accent", { Pair = true }),
		extra("Head", v3(0.98, -0.45, -0.35), v3(0.14, 0.26, 0.26), "Accent", { Pair = true }),
		extra("Body", v3(0.98, 0.3, 0.45), v3(0.14, 0.28, 0.28), "Accent", { Pair = true }),
		extra("Body", v3(0.3, 0.98, 0.3), v3(0.28, 0.14, 0.28), "Accent"),
		extra("Body", v3(-0.35, 0.98, 0.75), v3(0.28, 0.14, 0.28), "Accent"),
	},
})
PetLooks.pixel_cloud = voxel({
	Neon = rgb(0x7FD6FF), Gait = "hop", Body = v3(1.6, 1.25, 1.8), Belly = false, Legs = { Length = 0.42, Width = 0.42, Color = "Sky", Paw = "Sky" },
	Colors = colors({ Body = 0xF7FBFF, Accent = 0xBFE3FA, Dark = 0x6E8FB5, Sky = 0x9CCBF0, Iris = 0x7FC4F5, Sun = 0xFFD257 }),
	Extras = {
		extra("Body", v3(0.95, 0.25, 0.1), v3(0.5, 0.8, 1.1), "Body", { Pair = true }),
		extra("Body", v3(0, 0.95, 0.35), v3(1.1, 0.5, 1), "Body"),
		extra("Body", v3(0, 0.1, 1.05), v3(0.9, 0.7, 0.4), "Accent"),
		extra("Head", v3(0.75, 0.95, 0.1), v3(0.6, 0.55, 0.9), "Body", { Pair = true }),
		extra("Head", v3(0, 1.1, 0.1), v3(0.8, 0.6, 1), "Accent"),
		extra("Head", v3(0.55, 1.75, 0), v3(0.5, 0.5, 0.3), "Sun", { Glow = true }),
	},
})
PetLooks.pixel_cactus = voxel({
	Neon = rgb(0xFF6FB5), Gait = "waddle", Body = v3(1.35, 1.2, 1.4), Head = v3(1.65, 1.6, 1.35),
	Colors = colors({ Body = 0x3FA98C, Accent = 0x2C8571, Dark = 0x1F5E54, Belly = 0xD8F2C4, Iris = 0xF7D560, Flower = 0xFF8FC0, Pot = 0xD9825A }),
	Legs = { Length = 0.42, Width = 0.46, Color = "Pot", Paw = "Pot" },
	Extras = {
		extra("Body", v3(0, -0.72, 0), v3(1.6, 0.42, 1.62), "Pot"),
		extra("Head", v3(1.2, 0.05, 0.1), v3(0.44, 0.4, 0.4), "Accent", { Pair = true }), -- arms of the cactus
		extra("Head", v3(1.42, 0.5, 0.1), v3(0.36, 0.7, 0.36), "Accent", { Pair = true }),
		extra("Head", v3(0, 1.08, 0), v3(0.95, 0.2, 0.32), "Flower", { Glow = true }),
		extra("Head", v3(0, 1.08, 0), v3(0.32, 0.21, 0.95), "Flower", { Glow = true }),
		extra("Head", v3(0, 1.2, 0), v3(0.3, 0.24, 0.3), "Gold"),
		extra("Body", v3(0, 0.3, 1), v3(0.24, 0.6, 0.12), "Belly"),
	},
})
PetLooks.pixel_honeybear = voxel({
	Neon = rgb(0xFFB21E), Scale = 1.1, Body = v3(1.65, 1.35, 1.9), Head = v3(1.85, 1.5, 1.4),
	Colors = colors({ Body = 0xA8683E, Accent = 0xFFC043, Dark = 0x5B3626, Belly = 0xF0C896, Iris = 0xFFB938 }),
	Legs = { Length = 0.5, Width = 0.56 },
	Ears = { Size = v3(0.52, 0.46, 0.34), Inner = "Belly" },
	Snout = { Size = v3(0.8, 0.52, 0.32) },
	Tail = { Size = v3(0.4, 0.4, 0.2), Tip = "Body" },
	Extras = {
		extra("Body", v3(0, 1, 0.1), v3(1.5, 0.22, 1.7), "Accent", { Glow = true }), -- honey runs down
		extra("Body", v3(1, 0.62, -0.3), v3(0.16, 0.6, 0.36), "Accent", { Pair = true, Glow = true }),
		extra("Body", v3(1, 0.78, 0.5), v3(0.16, 0.4, 0.36), "Accent", { Pair = true, Glow = true }),
		extra("Head", v3(0, 1.04, 0.1), v3(0.9, 0.2, 0.9), "Accent", { Glow = true }),
		extra("Head", v3(0.1, 0.78, -1), v3(0.3, 0.42, 0.12), "Accent", { Glow = true }),
	},
})
PetLooks.pixel_lava_pug = voxel({
	Neon = rgb(0xFF5A1F), Body = v3(1.5, 1.15, 1.6), Head = v3(1.85, 1.45, 1.3),
	Colors = colors({ Body = 0x4C4552, Accent = 0xFF8A2B, Dark = 0x2E2833, Belly = 0x6A6070, Eye = 0x1C1820, Iris = 0xFFA033, Glow = 0xFFC247 }),
	Legs = { Length = 0.42, Width = 0.48, Paw = "Accent" },
	Ears = { Size = v3(0.5, 0.5, 0.24), Color = "Dark", X = 0.9, Y = 0.75, Tilt = -115 },
	Snout = { Size = v3(0.66, 0.42, 0.16), Color = "Dark", Nose = "Belly" },
	Tail = { Size = v3(0.32, 0.32, 0.36), Color = "Accent", Tip = "Glow", Angle = 65, Glow = true },
	Extras = { -- glowing cracks
		extra("Body", v3(0, 0.15, 0.2), v3(1.56, 0.16, 0.8), "Accent", { Glow = true }),
		extra("Body", v3(0, 0.5, 0.6), v3(1.56, 0.5, 0.16), "Glow", { Glow = true }),
		extra("Body", v3(0, 1, 0.1), v3(0.3, 0.12, 1.2), "Accent", { Glow = true }),
		extra("Head", v3(0, 0.72, -1), v3(0.6, 0.14, 0.1), "Accent", { Glow = true }),
		extra("Head", v3(0, 1, 0), v3(0.24, 0.12, 0.9), "Glow", { Glow = true }),
	},
})
PetLooks.pixel_crystal_lynx = voxel({
	Neon = rgb(0x52F0FF), Scale = 1.05, Aura = "Frost", Body = v3(1.3, 1.1, 2),
	Colors = colors({ Body = 0x8FB4EC, Accent = 0xC9A6FF, Dark = 0x5470B4, Belly = 0xF0F6FF, Iris = 0x6CF0F5, Crystal = 0x7DEBF7 }),
	Legs = { Length = 0.68, Width = 0.4 },
	Ears = { Size = v3(0.44, 0.7, 0.28), Tilt = -8 },
	Tail = { Size = v3(0.3, 0.3, 0.6), Tip = "Crystal", Angle = 45, Glow = true },
	Extras = {
		extra("Body", v3(0, 1.3, -0.35), v3(0.34, 0.8, 0.34), "Crystal", { Glow = true, Rot = v3(-12, 45, 0) }),
		extra("Body", v3(0.35, 1.2, 0.2), v3(0.28, 0.6, 0.28), "Accent", { Glow = true, Rot = v3(10, 45, -14) }),
		extra("Body", v3(-0.3, 1.2, 0.6), v3(0.26, 0.5, 0.26), "Crystal", { Glow = true, Rot = v3(18, 45, 12) }),
		extra("Head", v3(0.94, -0.5, -0.4), v3(0.3, 0.55, 0.5), "Belly", { Pair = true }), -- whiskers
		extra("Head", v3(0, 0.58, -1), v3(0.28, 0.28, 0.16), "Crystal", { Glow = true, Rot = v3(0, 0, 45) }),
	},
})
PetLooks.pixel_rainbow_dragon = voxel({
	Neon = rgb(0x4DFFD2), Scale = 1.18, Aura = "Stars", Body = v3(1.4, 1.25, 2),
	Colors = colors({ Body = 0x35C3B4, Accent = 0xFFC54D, Dark = 0x1F7F86, Belly = 0xFFF1C9, Iris = 0xFF9A4D, R1 = 0xFF6B7A, R2 = 0xFFA04D, R3 = 0xFFDC57, R4 = 0x6CB8FF, R5 = 0xB48CFF }),
	Legs = { Length = 0.52, Width = 0.48, Paw = "Accent" },
	Ears = { Size = v3(0.34, 0.64, 0.34), Color = "Accent", Inner = "Belly", X = 0.6, Tilt = -14, Glow = true }, -- horns
	Snout = { Size = v3(0.95, 0.55, 0.42), Color = "Belly" },
	Tail = { Size = v3(0.46, 0.46, 0.85), Tip = "R5", Angle = 18, Glow = true },
	Wings = { Size = v3(0.86, 0.32, 1.4), Color = "R4", Tip = "R5", Glow = true },
	Flight = { Height = 2.4, Beat = 2.3, Glide = 0.5 },
	Extras = { -- rainbow crest from the head to the tail
		extra("Head", v3(0, 1.12, -0.2), v3(0.3, 0.42, 0.42), "R1", { Glow = true }),
		extra("Head", v3(0, 1, 0.6), v3(0.3, 0.42, 0.42), "R2", { Glow = true }),
		extra("Body", v3(0, 1.12, 0.05), v3(0.3, 0.4, 0.4), "R3", { Glow = true }),
		extra("Body", v3(0, 1.12, 0.5), v3(0.3, 0.4, 0.4), "R4", { Glow = true }),
		extra("Body", v3(0, 1.12, 0.92), v3(0.3, 0.36, 0.36), "R5", { Glow = true }),
	},
})

return PetLooks
