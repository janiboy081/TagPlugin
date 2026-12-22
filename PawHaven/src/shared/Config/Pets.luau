--!strict
--[[
	Pet species. Ids are saved in player data: never rename or remove one.
	The appearance lives in PetLooks. Traits are gameplay values:
	  FavoriteFood  item id that gives double XP
	  FavoriteNeed  need id that gives +50 % reward
	  Lazy          false/true: chooses the idle animation style
	  XpRate        multiplier for XP gains
	  Speed         follow speed multiplier (visual)
]]
export type Pet = {
	Name: string,
	Rarity: string,
	Origin: string, -- egg group or "shop"
	Price: number?,
	Currency: string?,
	FavoriteFood: string,
	FavoriteNeed: string,
	XpRate: number,
	Speed: number,
	Lazy: boolean,
	Description: string,
}

local Pets: { [string]: Pet } = {
	puppy = {
		Name = "Welpe", Rarity = "Common", Origin = "starter",
		FavoriteFood = "food_bone", FavoriteNeed = "play",
		XpRate = 1.2, Speed = 0.9, Lazy = false,
		Description = "Treu, tapsig und immer für ein Spiel zu haben.",
	},
	kitten = {
		Name = "Kätzchen", Rarity = "Common", Origin = "starter",
		FavoriteFood = "food_fish", FavoriteNeed = "sleep",
		XpRate = 1.2, Speed = 1.04, Lazy = true,
		Description = "Schläft gern und schnurrt noch lieber.",
	},
	bunny = {
		Name = "Häschen", Rarity = "Common", Origin = "starter",
		FavoriteFood = "food_carrot", FavoriteNeed = "shower",
		XpRate = 1.2, Speed = 1.18, Lazy = false,
		Description = "Hüpft dir überallhin nach.",
	},
	hamster = {
		Name = "Hamster", Rarity = "Common", Origin = "basic",
		FavoriteFood = "food_seeds", FavoriteNeed = "playground",
		XpRate = 1.2, Speed = 0.97, Lazy = false,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	duckling = {
		Name = "Entlein", Rarity = "Common", Origin = "basic",
		FavoriteFood = "food_seeds", FavoriteNeed = "hungry",
		XpRate = 1.2, Speed = 1.11, Lazy = false,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	piglet = {
		Name = "Ferkel", Rarity = "Common", Origin = "basic",
		FavoriteFood = "food_apple", FavoriteNeed = "shower",
		XpRate = 1.2, Speed = 0.9, Lazy = false,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	hedgehog = {
		Name = "Igel", Rarity = "Uncommon", Origin = "basic",
		FavoriteFood = "food_berries", FavoriteNeed = "camping",
		XpRate = 1.1, Speed = 1.04, Lazy = true,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	lamb = {
		Name = "Lamm", Rarity = "Uncommon", Origin = "basic",
		FavoriteFood = "food_hay", FavoriteNeed = "school",
		XpRate = 1.1, Speed = 1.18, Lazy = false,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	foal = {
		Name = "Fohlen", Rarity = "Rare", Origin = "basic",
		FavoriteFood = "food_hay", FavoriteNeed = "park",
		XpRate = 1.0, Speed = 0.97, Lazy = false,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	goose = {
		Name = "Gans", Rarity = "Rare", Origin = "basic",
		FavoriteFood = "food_seeds", FavoriteNeed = "park",
		XpRate = 1.0, Speed = 1.11, Lazy = false,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	panda = {
		Name = "Panda", Rarity = "UltraRare", Origin = "basic",
		FavoriteFood = "food_bamboo", FavoriteNeed = "hungry",
		XpRate = 0.9, Speed = 0.9, Lazy = true,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	starlight_pony = {
		Name = "Sternenpony", Rarity = "Legendary", Origin = "basic",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "sleep",
		XpRate = 0.8, Speed = 1.04, Lazy = false,
		Description = "Fühlt sich in der Stadt pudelwohl.",
	},
	squirrel = {
		Name = "Eichhörnchen", Rarity = "Common", Origin = "forest",
		FavoriteFood = "food_seeds", FavoriteNeed = "shower",
		XpRate = 1.2, Speed = 1.18, Lazy = false,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	frog = {
		Name = "Frosch", Rarity = "Common", Origin = "forest",
		FavoriteFood = "food_berries", FavoriteNeed = "shower",
		XpRate = 1.2, Speed = 0.97, Lazy = false,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	raccoon = {
		Name = "Waschbär", Rarity = "Uncommon", Origin = "forest",
		FavoriteFood = "food_pizza", FavoriteNeed = "camping",
		XpRate = 1.1, Speed = 1.11, Lazy = false,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	badger = {
		Name = "Dachs", Rarity = "Uncommon", Origin = "forest",
		FavoriteFood = "food_berries", FavoriteNeed = "camping",
		XpRate = 1.1, Speed = 0.9, Lazy = true,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	deer = {
		Name = "Reh", Rarity = "Rare", Origin = "forest",
		FavoriteFood = "food_hay", FavoriteNeed = "camping",
		XpRate = 1.0, Speed = 1.04, Lazy = false,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	owl = {
		Name = "Eule", Rarity = "Rare", Origin = "forest",
		FavoriteFood = "food_fish", FavoriteNeed = "school",
		XpRate = 1.0, Speed = 1.18, Lazy = true,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	fox = {
		Name = "Fuchs", Rarity = "UltraRare", Origin = "forest",
		FavoriteFood = "food_berries", FavoriteNeed = "beach",
		XpRate = 0.9, Speed = 0.97, Lazy = false,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	wolf = {
		Name = "Wolf", Rarity = "UltraRare", Origin = "forest",
		FavoriteFood = "food_steak", FavoriteNeed = "camping",
		XpRate = 0.9, Speed = 1.11, Lazy = false,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	moss_dragon = {
		Name = "Moosdrache", Rarity = "Legendary", Origin = "forest",
		FavoriteFood = "food_berries", FavoriteNeed = "play",
		XpRate = 0.8, Speed = 0.9, Lazy = false,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	forest_spirit = {
		Name = "Waldgeist", Rarity = "Legendary", Origin = "forest",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "sleep",
		XpRate = 0.8, Speed = 1.04, Lazy = false,
		Description = "Kommt aus den Tiefen des Flüsterwalds.",
	},
	crab = {
		Name = "Krabbe", Rarity = "Common", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "beach",
		XpRate = 1.2, Speed = 1.18, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	goldfish = {
		Name = "Goldfisch", Rarity = "Common", Origin = "ocean",
		FavoriteFood = "food_seeds", FavoriteNeed = "playground",
		XpRate = 1.2, Speed = 0.97, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	turtle = {
		Name = "Schildkröte", Rarity = "Uncommon", Origin = "ocean",
		FavoriteFood = "food_carrot", FavoriteNeed = "beach",
		XpRate = 1.1, Speed = 1.11, Lazy = true,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	seahorse = {
		Name = "Seepferdchen", Rarity = "Uncommon", Origin = "ocean",
		FavoriteFood = "food_seeds", FavoriteNeed = "thirsty",
		XpRate = 1.1, Speed = 0.9, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	penguin = {
		Name = "Pinguin", Rarity = "Rare", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "shower",
		XpRate = 1.0, Speed = 1.04, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	otter = {
		Name = "Otter", Rarity = "Rare", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "beach",
		XpRate = 1.0, Speed = 1.18, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	dolphin = {
		Name = "Delfin", Rarity = "UltraRare", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "beach",
		XpRate = 0.9, Speed = 0.97, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	shark = {
		Name = "Hai", Rarity = "UltraRare", Origin = "ocean",
		FavoriteFood = "food_steak", FavoriteNeed = "park",
		XpRate = 0.9, Speed = 1.11, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	coral_serpent = {
		Name = "Korallenschlange", Rarity = "Legendary", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "play",
		XpRate = 0.8, Speed = 0.9, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	kraken_kid = {
		Name = "Krakenkind", Rarity = "Legendary", Origin = "ocean",
		FavoriteFood = "food_pizza", FavoriteNeed = "sleep",
		XpRate = 0.8, Speed = 1.04, Lazy = false,
		Description = "Liebt das Meer rund um Pawhaven.",
	},
	royal_poodle = {
		Name = "Hofpudel", Rarity = "Uncommon", Origin = "royal",
		FavoriteFood = "food_cake", FavoriteNeed = "shower",
		XpRate = 1.1, Speed = 1.18, Lazy = false,
		Description = "Von königlichem Blut und stolz darauf.",
	},
	peacock = {
		Name = "Pfau", Rarity = "Uncommon", Origin = "royal",
		FavoriteFood = "food_seeds", FavoriteNeed = "playground",
		XpRate = 1.1, Speed = 0.97, Lazy = false,
		Description = "Von königlichem Blut und stolz darauf.",
	},
	corgi_knight = {
		Name = "Corgi-Ritter", Rarity = "Rare", Origin = "royal",
		FavoriteFood = "food_bone", FavoriteNeed = "hungry",
		XpRate = 1.0, Speed = 1.11, Lazy = false,
		Description = "Von königlichem Blut und stolz darauf.",
	},
	swan = {
		Name = "Schwan", Rarity = "Rare", Origin = "royal",
		FavoriteFood = "food_seeds", FavoriteNeed = "thirsty",
		XpRate = 1.0, Speed = 0.9, Lazy = false,
		Description = "Von königlichem Blut und stolz darauf.",
	},
	lion = {
		Name = "Löwe", Rarity = "UltraRare", Origin = "royal",
		FavoriteFood = "food_steak", FavoriteNeed = "sleep",
		XpRate = 0.9, Speed = 1.04, Lazy = true,
		Description = "Von königlichem Blut und stolz darauf.",
	},
	snow_leopard = {
		Name = "Schneeleopard", Rarity = "UltraRare", Origin = "royal",
		FavoriteFood = "food_steak", FavoriteNeed = "school",
		XpRate = 0.9, Speed = 1.18, Lazy = false,
		Description = "Von königlichem Blut und stolz darauf.",
	},
	griffin = {
		Name = "Greif", Rarity = "Legendary", Origin = "royal",
		FavoriteFood = "food_steak", FavoriteNeed = "beach",
		XpRate = 0.8, Speed = 0.97, Lazy = false,
		Description = "Von königlichem Blut und stolz darauf.",
	},
	phoenix = {
		Name = "Phönix", Rarity = "Legendary", Origin = "royal",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "park",
		XpRate = 0.8, Speed = 1.11, Lazy = false,
		Description = "Von königlichem Blut und stolz darauf.",
	},
	moon_moth = {
		Name = "Mondfalter", Rarity = "UltraRare", Origin = "legendary",
		FavoriteFood = "food_honey", FavoriteNeed = "play",
		XpRate = 0.9, Speed = 0.9, Lazy = false,
		Description = "Nur wenige haben je eines gesehen.",
	},
	ember_lizard = {
		Name = "Glutechse", Rarity = "UltraRare", Origin = "legendary",
		FavoriteFood = "food_steak", FavoriteNeed = "sleep",
		XpRate = 0.9, Speed = 1.04, Lazy = false,
		Description = "Nur wenige haben je eines gesehen.",
	},
	pegasus = {
		Name = "Pegasus", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_hay", FavoriteNeed = "shower",
		XpRate = 0.8, Speed = 1.18, Lazy = false,
		Description = "Nur wenige haben je eines gesehen.",
	},
	crystal_dragon = {
		Name = "Kristalldrache", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "playground",
		XpRate = 0.8, Speed = 0.97, Lazy = false,
		Description = "Nur wenige haben je eines gesehen.",
	},
	shadow_panther = {
		Name = "Schattenpanther", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_steak", FavoriteNeed = "hungry",
		XpRate = 0.8, Speed = 1.11, Lazy = false,
		Description = "Nur wenige haben je eines gesehen.",
	},
	celestial_fox = {
		Name = "Himmelsfuchs", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "thirsty",
		XpRate = 0.8, Speed = 0.9, Lazy = false,
		Description = "Nur wenige haben je eines gesehen.",
	},
	thunderbird = {
		Name = "Donnervogel", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_honey", FavoriteNeed = "camping",
		XpRate = 0.8, Speed = 1.04, Lazy = false,
		Description = "Nur wenige haben je eines gesehen.",
	},
	parrot = {
		Name = "Papagei", Rarity = "Rare", Origin = "shop", Price = 2500, Currency = "Cash",
		FavoriteFood = "food_seeds", FavoriteNeed = "school",
		XpRate = 1.0, Speed = 1.18, Lazy = false,
		Description = "Direkt aus der Tierhandlung am Hauptplatz.",
	},
	alpaca = {
		Name = "Alpaka", Rarity = "Rare", Origin = "shop", Price = 3500, Currency = "Cash",
		FavoriteFood = "food_hay", FavoriteNeed = "park",
		XpRate = 1.0, Speed = 0.97, Lazy = false,
		Description = "Direkt aus der Tierhandlung am Hauptplatz.",
	},
	red_panda = {
		Name = "Roter Panda", Rarity = "UltraRare", Origin = "shop", Price = 250, Currency = "Gems",
		FavoriteFood = "food_bamboo", FavoriteNeed = "park",
		XpRate = 0.9, Speed = 1.11, Lazy = false,
		Description = "Direkt aus der Tierhandlung am Hauptplatz.",
	},
	stone_golem = {
		Name = "Steingolem", Rarity = "Legendary", Origin = "shop", Price = 600, Currency = "Gems",
		FavoriteFood = "food_cake", FavoriteNeed = "play",
		XpRate = 0.8, Speed = 0.9, Lazy = true,
		Description = "Direkt aus der Tierhandlung am Hauptplatz.",
	},
}

return Pets
