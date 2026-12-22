--!strict
-- Furniture. Ids are saved: never rename. Size is the bounding box in studs (used for placement checks).
-- Need: need id that this piece satisfies as a station. Surface: "Floor" | "Wall" | "Rug".
export type Furniture = {
	Name: string,
	Group: string, -- shop tab
	Rarity: string,
	Price: number,
	Currency: string,
	Size: Vector3,
	Surface: string,
	Need: string?,
	Color: Color3,
	Description: string,
}

local Furniture: { [string]: Furniture } = {
	furn_bed_basic = { Name = "Einfaches Bett", Group = "Schlafen", Rarity = "Common", Price = 120, Currency = "Cash", Size = Vector3.new(5, 3, 8), Surface = "Floor", Need = "sleep", Color = Color3.fromRGB(120, 170, 240), Description = "Bequem genug für süße Träume." },
	furn_shower = { Name = "Dusche", Group = "Bad", Rarity = "Common", Price = 180, Currency = "Cash", Size = Vector3.new(4, 8, 4), Surface = "Floor", Need = "shower", Color = Color3.fromRGB(190, 230, 240), Description = "Macht jedes Fell wieder sauber." },
	furn_bowl_food = { Name = "Futternapf", Group = "Haustiere", Rarity = "Common", Price = 60, Currency = "Cash", Size = Vector3.new(2, 1, 2), Surface = "Floor", Need = "hungry", Color = Color3.fromRGB(240, 120, 100), Description = "Immer gut gefüllt." },
	furn_bowl_water = { Name = "Wassernapf", Group = "Haustiere", Rarity = "Common", Price = 60, Currency = "Cash", Size = Vector3.new(2, 1, 2), Surface = "Floor", Need = "thirsty", Color = Color3.fromRGB(90, 170, 240), Description = "Frisches Wasser." },
}

return Furniture
