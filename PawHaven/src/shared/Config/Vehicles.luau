--!strict
-- Vehicles. Ids are saved. Type: "Car" | "Bike" | "Scooter" | "Special".
export type Vehicle = {
	Name: string,
	Type: string,
	Rarity: string,
	Price: number,
	Currency: string,
	Speed: number, -- studs/s at upgrade level 0
	Acceleration: number,
	Handling: number,
	Seats: number,
	Color: Color3,
	Order: number,
	Description: string,
}

local Vehicles: { [string]: Vehicle } = {
	veh_bike = { Name = "Stadtrad", Type = "Bike", Rarity = "Common", Price = 300, Currency = "Cash", Speed = 32, Acceleration = 20, Handling = 3, Seats = 1, Color = Color3.fromRGB(80, 180, 230), Order = 1, Description = "Umweltfreundlich durch die Stadt." },
}

return Vehicles
