--!strict
-- Shared data types. This is the saved player data: change it only together with DataTemplate.
export type PetKind = "Normal" | "Neon" | "Mega"

export type PetData = {
	Uid: string,
	Id: string, -- key in Config/Pets
	Kind: PetKind,
	Xp: number, -- level and age are derived with PetMath
	Name: string?, -- filtered custom name
	Favorite: boolean?,
	ObtainedAt: number,
	Origin: string, -- "egg_basic", "shop", "trade", "fusion", ...
}

export type NeedState = { StartedAt: number, Progress: number } -- Progress 0..1

export type PlacedFurniture = { Id: string, X: number, Y: number, Z: number, R: number }

export type HouseData = {
	Placed: { [string]: PlacedFurniture }, -- placementId -> position relative to the interior origin
	Wall: string?,
	Floor: string?,
}

export type VehicleData = { Uid: string, Id: string, Upgrades: { [string]: number }, Color: string? }

export type HotbarSlot = { Kind: string, Id: string } -- "Pet" (uid) | "Vehicle" (uid) | "Item" (catalog id)

export type PlayerData = {
	Version: number,
	Cash: number,
	Gems: number,
	Pets: { [string]: PetData },
	EquippedPets: { [string]: boolean },
	Inventory: { [string]: number }, -- Catalog id -> count (eggs, food, toys, furniture not placed, gifts)
	Incubator: { EggId: string, Progress: number }?,
	Needs: { [string]: { [string]: NeedState } }, -- "player" | petUid -> needId -> state
	Houses: { [string]: HouseData },
	ActiveHouse: string,
	HouseAccess: string, -- "Everyone" | "Friends" | "Nobody"
	HouseEditors: { [string]: boolean }, -- userId strings that may decorate
	Vehicles: { [string]: VehicleData },
	Journal: { [string]: { [string]: boolean } }, -- petId -> kind -> true
	Quests: any,
	Daily: any,
	Achievements: { [string]: any },
	Stats: { [string]: number },
	Settings: { [string]: any },
	Hotbar: { [string]: HotbarSlot }, -- "1".."5"
	Album: { [string]: { [string]: boolean } }, -- page id in TradeRules.AlbumPages -> petUid | petId -> true
	TradeHistory: { any },
	Receipts: { [string]: number }, -- processed developer product purchases
	Flags: { [string]: any }, -- one-off flags (tutorial done, redeemed codes, found secrets)
	PendingTrade: any?,
}

return nil
