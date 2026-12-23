--!strict
-- Default data of a new player. Missing keys are filled in for existing players on load.
return {
	Version = 1,
	Cash = 100,
	Gems = 10,
	Pets = {},
	EquippedPets = {},
	Inventory = { egg_starter = 1, food_apple = 5, food_water = 5 },
	-- Incubator is nil while empty
	Needs = {},
	Houses = { house_starter = { Placed = {} } },
	ActiveHouse = "house_starter",
	HouseAccess = "Friends",
	HouseEditors = {},
	Vehicles = {},
	Journal = {},
	Quests = {},
	Daily = {},
	Achievements = {},
	Stats = {},
	Settings = { Music = 0.5, Sfx = 0.8, ShowOtherPets = true, TradeRequests = "Everyone", LowDetail = false },
	Hotbar = { ["1"] = { Kind = "Item", Id = "food_apple" }, ["2"] = { Kind = "Item", Id = "food_water" } },
	Album = { Offer = {}, Maybe = {}, Want = {} },
	TradeHistory = {},
	Receipts = {},
	Flags = {},
}
