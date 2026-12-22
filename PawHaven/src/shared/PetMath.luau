--!strict
--[[
	Level and age are both derived from pet.Xp, so they can never contradict each other.
	Levels 1..30, six age stages. A pet is full grown at MAX_LEVEL (needed for fusion).
]]
local PetMath = {}

PetMath.MAX_LEVEL = 30
PetMath.Ages = {
	{ Name = "Baby", Level = 1, Scale = 0.55 },
	{ Name = "Kleinkind", Level = 5, Scale = 0.65 },
	{ Name = "Jungtier", Level = 10, Scale = 0.75 },
	{ Name = "Teenager", Level = 16, Scale = 0.85 },
	{ Name = "Fast erwachsen", Level = 23, Scale = 0.93 },
	{ Name = "Ausgewachsen", Level = 30, Scale = 1 },
}

-- XP needed to get from `level` to `level + 1`
function PetMath.XpForLevel(level: number): number
	return 30 + (level - 1) * 6
end

local thresholds: { number } = { 0 }
for level = 1, PetMath.MAX_LEVEL - 1 do
	thresholds[level + 1] = thresholds[level] + PetMath.XpForLevel(level)
end
PetMath.MAX_XP = thresholds[PetMath.MAX_LEVEL]

function PetMath.Level(xp: number): number
	for level = PetMath.MAX_LEVEL, 1, -1 do
		if xp >= thresholds[level] then
			return level
		end
	end
	return 1
end

-- Progress to the next level (0..1); 1 at the maximum level.
function PetMath.LevelProgress(xp: number): number
	local level = PetMath.Level(xp)
	if level >= PetMath.MAX_LEVEL then
		return 1
	end
	return (xp - thresholds[level]) / PetMath.XpForLevel(level)
end

-- Age stage 1..6
function PetMath.Age(xp: number): number
	local level = PetMath.Level(xp)
	for age = #PetMath.Ages, 1, -1 do
		if level >= PetMath.Ages[age].Level then
			return age
		end
	end
	return 1
end

function PetMath.IsFullGrown(xp: number): boolean
	return xp >= PetMath.MAX_XP
end

return PetMath
