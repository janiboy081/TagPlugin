--!strict
--[[
	Vehicles. Ids are saved. Type: "Car" | "Bike" | "Scooter" | "Special".
	Speed: studs/s at upgrade level 0 (walking = 18). Acceleration: studs/s^2. Handling: 1..10.
	Hover: extra height above the ground; such vehicles also glide over water.
	The model of an id is defined in Builders/Vehicle/{Bikes,Cars,Specials}.
]]
export type Vehicle = {
	Name: string,
	Type: string,
	Rarity: string,
	Price: number,
	Currency: string,
	Speed: number,
	Acceleration: number,
	Handling: number,
	Seats: number,
	Color: Color3,
	Order: number,
	Description: string,
	Icon: string?,
	Hover: number?,
}

local rgb = Color3.fromRGB

local Vehicles: { [string]: Vehicle } = {
	-- Scooters
	veh_scooter = { Name = "Tretroller", Type = "Scooter", Rarity = "Common", Price = 200, Currency = "Cash", Speed = 28, Acceleration = 22, Handling = 6, Seats = 1, Color = rgb(255, 122, 89), Order = 1, Icon = "🛴", Description = "Klein, leicht und immer dabei." },
	veh_escooter = { Name = "E-Flitzer", Type = "Scooter", Rarity = "Uncommon", Price = 1300, Currency = "Cash", Speed = 40, Acceleration = 34, Handling = 7, Seats = 1, Color = rgb(70, 210, 170), Order = 2, Icon = "🛴", Description = "Summt leise und zieht flott los." },
	veh_moped = { Name = "Motorroller", Type = "Scooter", Rarity = "Uncommon", Price = 2600, Currency = "Cash", Speed = 46, Acceleration = 32, Handling = 7, Seats = 2, Color = rgb(120, 200, 235), Order = 3, Icon = "🛵", Description = "Gemütlich zu zweit an den Strand." },
	-- Bikes
	veh_bike = { Name = "Stadtrad", Type = "Bike", Rarity = "Common", Price = 300, Currency = "Cash", Speed = 32, Acceleration = 20, Handling = 5, Seats = 1, Color = rgb(80, 180, 230), Order = 1, Icon = "🚲", Description = "Umweltfreundlich durch die Stadt." },
	veh_bmx = { Name = "Trickrad", Type = "Bike", Rarity = "Uncommon", Price = 750, Currency = "Cash", Speed = 36, Acceleration = 30, Handling = 8, Seats = 1, Color = rgb(255, 200, 60), Order = 2, Icon = "🚲", Description = "Wendig, robust und bereit für Rampen." },
	veh_cargobike = { Name = "Lastenrad", Type = "Bike", Rarity = "Uncommon", Price = 1600, Currency = "Cash", Speed = 34, Acceleration = 20, Handling = 4, Seats = 2, Color = rgb(110, 190, 110), Order = 3, Icon = "🚲", Description = "Vorne in der Kiste ist Platz für einen Freund." },
	-- Cars
	veh_smallcar = { Name = "Knirps", Type = "Car", Rarity = "Common", Price = 3500, Currency = "Cash", Speed = 50, Acceleration = 30, Handling = 6, Seats = 2, Color = rgb(255, 150, 120), Order = 1, Icon = "🚗", Description = "Der kleine Stadtflitzer mit großen Augen." },
	veh_buggy = { Name = "Dünenbuggy", Type = "Car", Rarity = "Uncommon", Price = 5800, Currency = "Cash", Speed = 56, Acceleration = 40, Handling = 7, Seats = 2, Color = rgb(250, 183, 62), Order = 2, Icon = "🚙", Description = "Dicke Reifen, offener Himmel, viel Sand." },
	veh_van = { Name = "Kombibus", Type = "Car", Rarity = "Uncommon", Price = 7500, Currency = "Cash", Speed = 48, Acceleration = 26, Handling = 4, Seats = 4, Color = rgb(90, 190, 200), Order = 3, Icon = "🚐", Description = "Platz für die ganze Clique." },
	veh_pickup = { Name = "Packesel", Type = "Car", Rarity = "Rare", Price = 9500, Currency = "Cash", Speed = 54, Acceleration = 34, Handling = 5, Seats = 4, Color = rgb(214, 84, 74), Order = 4, Icon = "🛻", Description = "Zwei vorne, zwei auf der Ladefläche." },
	veh_convertible = { Name = "Sonnengleiter", Type = "Car", Rarity = "Rare", Price = 14000, Currency = "Cash", Speed = 62, Acceleration = 40, Handling = 7, Seats = 2, Color = rgb(255, 130, 170), Order = 5, Icon = "🏎️", Description = "Verdeck auf und ab in den Sonnenuntergang." },
	veh_camper = { Name = "Wohnmobil", Type = "Car", Rarity = "Rare", Price = 17000, Currency = "Cash", Speed = 46, Acceleration = 22, Handling = 3, Seats = 4, Color = rgb(150, 200, 120), Order = 6, Icon = "🚐", Description = "Das Zuhause auf Rädern." },
	veh_sports = { Name = "Blitzkeil", Type = "Car", Rarity = "UltraRare", Price = 32000, Currency = "Cash", Speed = 78, Acceleration = 56, Handling = 8, Seats = 2, Color = rgb(70, 110, 240), Order = 7, Icon = "🏎️", Description = "Flach, laut und rasend schnell." },
	-- Special
	veh_hoverboard = { Name = "Schwebebrett", Type = "Special", Rarity = "Rare", Price = 8500, Currency = "Cash", Speed = 48, Acceleration = 44, Handling = 9, Seats = 1, Color = rgb(150, 104, 240), Order = 1, Hover = 0.8, Icon = "🛹", Description = "Gleitet lautlos über Stock, Stein und Wasser." },
	veh_snail = { Name = "Turboschnecke", Type = "Special", Rarity = "Rare", Price = 12000, Currency = "Cash", Speed = 44, Acceleration = 60, Handling = 6, Seats = 2, Color = rgb(240, 150, 110), Order = 2, Icon = "🐌", Description = "Wer sagt, dass Schnecken langsam sind?" },
	veh_bubble = { Name = "Blubbermobil", Type = "Special", Rarity = "UltraRare", Price = 21000, Currency = "Cash", Speed = 56, Acceleration = 38, Handling = 7, Seats = 2, Color = rgb(255, 160, 220), Order = 3, Hover = 1, Icon = "🫧", Description = "Eine riesige Seifenblase mit Sitzplätzen." },
	veh_pumpkin = { Name = "Kürbiskutsche", Type = "Special", Rarity = "UltraRare", Price = 26000, Currency = "Cash", Speed = 52, Acceleration = 34, Handling = 5, Seats = 4, Color = rgb(245, 140, 50), Order = 4, Icon = "🎃", Description = "Fährt auch nach Mitternacht noch." },
	veh_carpet = { Name = "Fliegender Teppich", Type = "Special", Rarity = "Legendary", Price = 450, Currency = "Gems", Speed = 66, Acceleration = 46, Handling = 8, Seats = 2, Color = rgb(190, 60, 90), Order = 5, Hover = 3, Icon = "🧞", Description = "Handgeknüpft und windgeprüft." },
	veh_cloud = { Name = "Wolke Sieben", Type = "Special", Rarity = "Legendary", Price = 600, Currency = "Gems", Speed = 64, Acceleration = 50, Handling = 9, Seats = 2, Color = rgb(245, 250, 255), Order = 6, Hover = 3.5, Icon = "☁️", Description = "Der weichste Sitzplatz der Welt." },
	veh_goldkart = { Name = "Goldkart", Type = "Special", Rarity = "Legendary", Price = 850, Currency = "Gems", Speed = 80, Acceleration = 70, Handling = 10, Seats = 1, Color = rgb(255, 200, 60), Order = 7, Icon = "🏆", Description = "Pures Gold, pure Geschwindigkeit." },
}

return Vehicles
