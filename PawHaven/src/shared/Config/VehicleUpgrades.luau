--!strict
-- Upgrades and paint jobs. Upgrade levels are saved in data.Vehicles[uid].Upgrades[stat], paint ids in .Color.
export type Upgrade = { Name: string, Icon: string, PerLevel: number, Order: number, Color: Color3 }
export type Paint = { Name: string, Color: Color3, Price: number, Currency: "Cash" | "Gems", Order: number }

local rgb = Color3.fromRGB

local VehicleUpgrades = {
	MaxLevel = 5,
	-- price of level 1..5 for a "Common" vehicle
	Prices = { 200, 450, 900, 1700, 3000 },
	RarityFactor = { Common = 1, Uncommon = 1.5, Rare = 2.2, UltraRare = 3.2, Legendary = 4.5 } :: { [string]: number },
	-- PerLevel: relative bonus on the base value per level
	Stats = {
		Speed = { Name = "Tempo", Icon = "⚡", PerLevel = 0.06, Order = 1, Color = rgb(233, 84, 94) },
		Acceleration = { Name = "Beschleunigung", Icon = "🚀", PerLevel = 0.1, Order = 2, Color = rgb(250, 183, 62) },
		Handling = { Name = "Lenkung", Icon = "🎯", PerLevel = 0.08, Order = 3, Color = rgb(64, 178, 191) },
	} :: { [string]: Upgrade },
	StatOrder = { "Speed", "Acceleration", "Handling" },
	-- "factory" is not listed: it is free and removes the paint.
	Paints = {
		coral = { Name = "Koralle", Color = rgb(255, 122, 89), Price = 150, Currency = "Cash", Order = 1 },
		sun = { Name = "Sonnengelb", Color = rgb(255, 205, 70), Price = 150, Currency = "Cash", Order = 2 },
		meadow = { Name = "Wiesengrün", Color = rgb(95, 195, 105), Price = 150, Currency = "Cash", Order = 3 },
		lagoon = { Name = "Lagune", Color = rgb(64, 178, 191), Price = 150, Currency = "Cash", Order = 4 },
		sky = { Name = "Himmelblau", Color = rgb(110, 185, 250), Price = 150, Currency = "Cash", Order = 5 },
		berry = { Name = "Beere", Color = rgb(170, 70, 160), Price = 250, Currency = "Cash", Order = 6 },
		bubblegum = { Name = "Kaugummi", Color = rgb(255, 145, 195), Price = 250, Currency = "Cash", Order = 7 },
		mint = { Name = "Minze", Color = rgb(150, 235, 200), Price = 250, Currency = "Cash", Order = 8 },
		snow = { Name = "Schneeweiß", Color = rgb(245, 245, 248), Price = 400, Currency = "Cash", Order = 9 },
		night = { Name = "Nachtschwarz", Color = rgb(45, 42, 58), Price = 400, Currency = "Cash", Order = 10 },
		royal = { Name = "Königslila", Color = rgb(112, 76, 220), Price = 10, Currency = "Gems", Order = 11 },
		gold = { Name = "Gold", Color = rgb(255, 196, 40), Price = 25, Currency = "Gems", Order = 12 },
	} :: { [string]: Paint },
}

return VehicleUpgrades
