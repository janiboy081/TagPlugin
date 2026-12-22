--!strict
-- House types. Ids are saved. InteriorSize = usable room (studs), origin = centre of the interior floor.
export type House = {
	Name: string,
	Price: number,
	Currency: string,
	Rarity: string,
	InteriorSize: Vector3,
	FurnitureLimit: number,
	Style: string, -- used by HouseBuilder
	Order: number,
	Description: string,
}

local Houses: { [string]: House } = {
	house_starter = { Name = "Gemütliche Hütte", Price = 0, Currency = "Cash", Rarity = "Common", InteriorSize = Vector3.new(40, 14, 32), FurnitureLimit = 60, Style = "Cottage", Order = 1, Description = "Klein, aber dein." },
}

return Houses
