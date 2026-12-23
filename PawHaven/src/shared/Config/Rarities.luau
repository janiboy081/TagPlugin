--!strict
local Rarities = {
	Order = { "Common", "Uncommon", "Rare", "UltraRare", "Legendary" },
	Info = {
		Common = { Name = "Gewöhnlich", Color = Color3.fromRGB(150, 164, 180), Rank = 1 },
		Uncommon = { Name = "Ungewöhnlich", Color = Color3.fromRGB(84, 196, 118), Rank = 2 },
		Rare = { Name = "Selten", Color = Color3.fromRGB(66, 150, 245), Rank = 3 },
		UltraRare = { Name = "Ultra-Selten", Color = Color3.fromRGB(168, 92, 240), Rank = 4 },
		Legendary = { Name = "Legendär", Color = Color3.fromRGB(255, 170, 40), Rank = 5 },
	} :: { [string]: { Name: string, Color: Color3, Rank: number } },
}

return Rarities
