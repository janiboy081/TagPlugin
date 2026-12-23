--!strict
--[[
	Needs of pets and players. A need is satisfied by
	  Mode "Station": using an interactable (InteractType "Need", InteractId = need id) - world or furniture
	  Mode "Zone":    staying in ANY zone listed in Zones for Duration seconds
	  Mode "Item":    using an item with Restores = need id
	Several modes may be possible at once. Duration is in seconds.
]]
export type Need = {
	Name: string,
	Icon: string,
	Color: Color3,
	Hint: string,
	PlayerHint: string?, -- instead of Hint when the player has the need
	For: { string }, -- "Pet", "Player"
	Zones: { string },
	Station: boolean,
	Item: boolean,
	Duration: number,
	Cash: number,
	PetXp: number,
}

local Needs: { [string]: Need } = {
	hungry = { Name = "Hunger", Icon = "🍎", Color = Color3.fromRGB(255, 120, 90), Hint = "Füttere dein Tier oder nutze einen Napf.", PlayerHint = "Iss etwas aus deinem Rucksack oder bediene dich am Kühlschrank.", For = { "Pet", "Player" }, Zones = {}, Station = true, Item = true, Duration = 6, Cash = 18, PetXp = 20 },
	thirsty = { Name = "Durst", Icon = "💧", Color = Color3.fromRGB(80, 180, 255), Hint = "Gib ihm Wasser oder nutze einen Wassernapf.", PlayerHint = "Trink etwas aus deinem Rucksack oder geh zu einem Wasserspender.", For = { "Pet", "Player" }, Zones = {}, Station = true, Item = true, Duration = 6, Cash = 18, PetXp = 20 },
	sleep = { Name = "Müde", Icon = "😴", Color = Color3.fromRGB(130, 120, 230), Hint = "Ab ins Bett - zu Hause oder auf dem Campingplatz.", For = { "Pet", "Player" }, Zones = {}, Station = true, Item = false, Duration = 15, Cash = 28, PetXp = 32 },
	shower = { Name = "Schmutzig", Icon = "🚿", Color = Color3.fromRGB(90, 210, 220), Hint = "Benutze eine Dusche oder Badewanne.", For = { "Pet", "Player" }, Zones = {}, Station = true, Item = false, Duration = 12, Cash = 26, PetXp = 30 },
	play = { Name = "Gelangweilt", Icon = "🎾", Color = Color3.fromRGB(255, 200, 70), Hint = "Gib deinem Tier ein Spielzeug.", For = { "Pet" }, Zones = {}, Station = true, Item = true, Duration = 8, Cash = 22, PetXp = 26 },
	school = { Name = "Schule", Icon = "📚", Color = Color3.fromRGB(240, 170, 60), Hint = "Geh in die Schule.", For = { "Pet", "Player" }, Zones = { "school" }, Station = false, Item = false, Duration = 25, Cash = 45, PetXp = 48 },
	camping = { Name = "Camping", Icon = "🏕️", Color = Color3.fromRGB(110, 180, 90), Hint = "Mach es dir am Campingplatz gemütlich.", For = { "Pet", "Player" }, Zones = { "camping" }, Station = false, Item = false, Duration = 25, Cash = 45, PetXp = 48 },
	sick = { Name = "Krank", Icon = "🤒", Color = Color3.fromRGB(240, 90, 110), Hint = "Lass dich im Krankenhaus behandeln.", For = { "Pet", "Player" }, Zones = { "hospital" }, Station = false, Item = true, Duration = 15, Cash = 50, PetXp = 50 },
	playground = { Name = "Spielplatz", Icon = "🛝", Color = Color3.fromRGB(255, 150, 200), Hint = "Tob dich auf dem Spielplatz aus.", For = { "Pet", "Player" }, Zones = { "playground" }, Station = false, Item = false, Duration = 25, Cash = 42, PetXp = 46 },
	beach = { Name = "Strandtag", Icon = "🏖️", Color = Color3.fromRGB(255, 210, 120), Hint = "Ab an den Strand!", For = { "Pet", "Player" }, Zones = { "beach" }, Station = false, Item = false, Duration = 25, Cash = 45, PetXp = 48 },
	park = { Name = "Spaziergang", Icon = "🌳", Color = Color3.fromRGB(120, 200, 110), Hint = "Dreh eine Runde im Park.", For = { "Pet" }, Zones = { "park" }, Station = false, Item = false, Duration = 20, Cash = 36, PetXp = 40 },
}

return Needs
