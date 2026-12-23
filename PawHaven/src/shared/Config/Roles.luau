--!strict
-- Who a player is in the roleplay: the chosen role and the player level (both shown on the name tag).
export type Role = { Name: string, Icon: string, Scale: number, Color: Color3, HasNeeds: boolean, Description: string }

local Roles = {}

Roles.Order = { "Child", "Parent" }
Roles.Default = "Child" -- shown until the player has chosen
Roles.Info = {
	Child = {
		Name = "Kind", Icon = "🧒", Scale = 0.72, Color = Color3.fromRGB(64, 178, 191), HasNeeds = true,
		Description = "Klein, neugierig und immer auf Abenteuer aus.",
	},
	Parent = {
		Name = "Elternteil", Icon = "🧑", Scale = 1, Color = Color3.fromRGB(255, 122, 89), HasNeeds = false, -- only their pets have needs
		Description = "Du hast keine eigenen Bedürfnisse und kümmerst dich um deine Tiere.",
	},
} :: { [string]: Role }

function Roles.Get(id: any): Role
	return (type(id) == "string" and Roles.Info[id]) or Roles.Info[Roles.Default]
end

-- Player level: derived from lifetime progress, so it never has to be saved and never drops.
Roles.MAX_LEVEL = 100

local function stepFor(level: number): number
	return 80 + (level - 1) * 40
end

function Roles.Points(data: any): number
	local stats = data.Stats or {}
	local discovered = 0
	for _, kinds in data.Journal or {} do
		if type(kinds) == "table" then
			for _ in kinds do
				discovered += 1
			end
		end
	end
	local function stat(key: string): number
		local value = stats[key]
		return if type(value) == "number" then value else 0
	end
	return stat("NeedsCompleted") * 12 + stat("TradesCompleted") * 20 + discovered * 50 + math.floor(stat("CashFromPlay") / 40)
end

-- Returns (level, progress 0..1 to the next level).
function Roles.Level(data: any): (number, number)
	local points = Roles.Points(data)
	local level = 1
	while level < Roles.MAX_LEVEL and points >= stepFor(level) do
		points -= stepFor(level)
		level += 1
	end
	return level, if level >= Roles.MAX_LEVEL then 1 else points / stepFor(level)
end

return Roles
