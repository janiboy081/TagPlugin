--!strict
-- House types. Ids are saved. InteriorSize = usable room (studs), origin = centre of the interior floor.
-- Never shrink InteriorSize of a released house: saved furniture could end up outside the walls.
export type House = {
	Name: string,
	Price: number,
	Currency: string,
	Rarity: string,
	InteriorSize: Vector3,
	FurnitureLimit: number,
	Style: string, -- used by HouseModelBuilder
	Order: number,
	Description: string,
	DefaultWall: string?,
	DefaultFloor: string?,
}

local Houses: { [string]: House } = {
	house_starter = { Name = "Gemütliche Hütte", Price = 0, Currency = "Cash", Rarity = "Common", InteriorSize = Vector3.new(40, 14, 32), FurnitureLimit = 60, Style = "Cottage", Order = 1, Description = "Klein, aber dein." },
	house_family = { Name = "Familienhaus", Price = 2500, Currency = "Cash", Rarity = "Uncommon", InteriorSize = Vector3.new(52, 14, 42), FurnitureLimit = 100, Style = "Family", Order = 2, Description = "Zwei Stockwerke, Veranda und viel Platz für alle." },
	house_beach = { Name = "Strandhaus", Price = 6000, Currency = "Cash", Rarity = "Rare", InteriorSize = Vector3.new(56, 14, 44), FurnitureLimit = 115, Style = "Beach", Order = 3, Description = "Luftig, hell und mit eigener Sonnenterrasse.", DefaultWall = "wall_sky", DefaultFloor = "floor_birch" },
	house_tree = { Name = "Baumhaus", Price = 10000, Currency = "Cash", Rarity = "Rare", InteriorSize = Vector3.new(48, 16, 48), FurnitureLimit = 125, Style = "Tree", Order = 4, Description = "Hoch oben zwischen den Blättern. Der Eingang ist im Stamm.", DefaultWall = "wall_wood", DefaultFloor = "floor_oak" },
	house_lighthouse = { Name = "Leuchtturm", Price = 18000, Currency = "Cash", Rarity = "UltraRare", InteriorSize = Vector3.new(52, 22, 52), FurnitureLimit = 150, Style = "Lighthouse", Order = 5, Description = "Zeigt nachts allen Freunden den Weg.", DefaultWall = "wall_sky", DefaultFloor = "floor_tiles" },
	house_villa = { Name = "Moderne Villa", Price = 35000, Currency = "Cash", Rarity = "UltraRare", InteriorSize = Vector3.new(72, 16, 56), FurnitureLimit = 200, Style = "Villa", Order = 6, Description = "Große Fenster, Flachdach und ein Pool im Garten.", DefaultWall = "wall_cream", DefaultFloor = "floor_tiles" },
	house_mushroom = { Name = "Pilzhaus", Price = 180, Currency = "Gems", Rarity = "UltraRare", InteriorSize = Vector3.new(50, 18, 50), FurnitureLimit = 150, Style = "Mushroom", Order = 7, Description = "Ein Riesenpilz mit runder Tür, direkt aus dem Flüsterwald.", DefaultWall = "wall_rose", DefaultFloor = "floor_grass" },
	house_castle = { Name = "Kleines Schloss", Price = 450, Currency = "Gems", Rarity = "Legendary", InteriorSize = Vector3.new(84, 22, 64), FurnitureLimit = 250, Style = "Castle", Order = 8, Description = "Vier Türme, ein Tor und genug Platz für einen Ball.", DefaultWall = "wall_stone", DefaultFloor = "floor_stone" },
}

return Houses
