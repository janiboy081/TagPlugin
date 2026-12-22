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
		XpRate = 1.2, Speed = 1.0, Lazy = false,
		Description = "Treu, tapsig und immer für ein Spiel zu haben.",
	},
	kitten = {
		Name = "Kätzchen", Rarity = "Common", Origin = "starter",
		FavoriteFood = "food_fish", FavoriteNeed = "sleep",
		XpRate = 1.15, Speed = 1.05, Lazy = true,
		Description = "Schläft gern und schnurrt noch lieber.",
	},
	bunny = {
		Name = "Häschen", Rarity = "Common", Origin = "starter",
		FavoriteFood = "food_carrot", FavoriteNeed = "park",
		XpRate = 1.25, Speed = 1.2, Lazy = false,
		Description = "Hüpft dir überallhin nach.",
	},
	hamster = {
		Name = "Hamster", Rarity = "Common", Origin = "basic",
		FavoriteFood = "food_seeds", FavoriteNeed = "play",
		XpRate = 1.3, Speed = 0.85, Lazy = false,
		Description = "Hat immer noch Platz in den Backen.",
	},
	duckling = {
		Name = "Entlein", Rarity = "Common", Origin = "basic",
		FavoriteFood = "food_seeds", FavoriteNeed = "shower",
		XpRate = 1.25, Speed = 0.85, Lazy = false,
		Description = "Watschelt quakend durch jede Pfütze.",
	},
	piglet = {
		Name = "Ferkel", Rarity = "Common", Origin = "basic",
		FavoriteFood = "food_apple", FavoriteNeed = "shower",
		XpRate = 1.2, Speed = 0.9, Lazy = false,
		Description = "Badet am liebsten zweimal am Tag.",
	},
	hedgehog = {
		Name = "Igel", Rarity = "Uncommon", Origin = "basic",
		FavoriteFood = "food_berries", FavoriteNeed = "camping",
		XpRate = 1.1, Speed = 0.8, Lazy = true,
		Description = "Außen stachelig, innen butterweich.",
	},
	lamb = {
		Name = "Lamm", Rarity = "Uncommon", Origin = "basic",
		FavoriteFood = "food_hay", FavoriteNeed = "park",
		XpRate = 1.15, Speed = 0.95, Lazy = false,
		Description = "Flauschig wie eine kleine Wolke.",
	},
	foal = {
		Name = "Fohlen", Rarity = "Rare", Origin = "basic",
		FavoriteFood = "food_hay", FavoriteNeed = "park",
		XpRate = 1.0, Speed = 1.2, Lazy = false,
		Description = "Noch wacklig auf den Beinen, aber schon flott.",
	},
	goose = {
		Name = "Gans", Rarity = "Rare", Origin = "basic",
		FavoriteFood = "food_seeds", FavoriteNeed = "beach",
		XpRate = 1.05, Speed = 0.95, Lazy = false,
		Description = "Hat das Sagen im Park. Frag nicht nach.",
	},
	panda = {
		Name = "Panda", Rarity = "UltraRare", Origin = "basic",
		FavoriteFood = "food_bamboo", FavoriteNeed = "hungry",
		XpRate = 0.95, Speed = 0.8, Lazy = true,
		Description = "Macht zwischen zwei Mahlzeiten gern eine Mahlzeit.",
	},
	starlight_pony = {
		Name = "Sternenpony", Rarity = "Legendary", Origin = "basic",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "sleep",
		XpRate = 0.8, Speed = 1.2, Lazy = false,
		Description = "Seine Mähne funkelt wie der Nachthimmel.",
	},
	squirrel = {
		Name = "Eichhörnchen", Rarity = "Common", Origin = "forest",
		FavoriteFood = "food_seeds", FavoriteNeed = "park",
		XpRate = 1.25, Speed = 1.2, Lazy = false,
		Description = "Vergisst ständig, wo die Nüsse liegen.",
	},
	frog = {
		Name = "Frosch", Rarity = "Common", Origin = "forest",
		FavoriteFood = "food_berries", FavoriteNeed = "thirsty",
		XpRate = 1.2, Speed = 1.05, Lazy = false,
		Description = "Gibt abends am Teich ein Konzert.",
	},
	raccoon = {
		Name = "Waschbär", Rarity = "Uncommon", Origin = "forest",
		FavoriteFood = "food_pizza", FavoriteNeed = "hungry",
		XpRate = 1.1, Speed = 1.0, Lazy = false,
		Description = "Wer hat die letzte Pizza genommen? Er.",
	},
	badger = {
		Name = "Dachs", Rarity = "Uncommon", Origin = "forest",
		FavoriteFood = "food_berries", FavoriteNeed = "sleep",
		XpRate = 1.1, Speed = 0.85, Lazy = true,
		Description = "Gräbt sich ein, sobald es gemütlich wird.",
	},
	deer = {
		Name = "Reh", Rarity = "Rare", Origin = "forest",
		FavoriteFood = "food_hay", FavoriteNeed = "camping",
		XpRate = 1.0, Speed = 1.2, Lazy = false,
		Description = "Leise Schritte, große Augen.",
	},
	owl = {
		Name = "Eule", Rarity = "Rare", Origin = "forest",
		FavoriteFood = "food_fish", FavoriteNeed = "school",
		XpRate = 1.05, Speed = 1.1, Lazy = true,
		Description = "Weiß alles und sagt es auch.",
	},
	fox = {
		Name = "Fuchs", Rarity = "UltraRare", Origin = "forest",
		FavoriteFood = "food_berries", FavoriteNeed = "camping",
		XpRate = 0.95, Speed = 1.15, Lazy = false,
		Description = "Schlau, flink und ein bisschen frech.",
	},
	wolf = {
		Name = "Wolf", Rarity = "UltraRare", Origin = "forest",
		FavoriteFood = "food_steak", FavoriteNeed = "camping",
		XpRate = 0.9, Speed = 1.2, Lazy = false,
		Description = "Heult den Mond an und bleibt seinem Rudel treu.",
	},
	moss_dragon = {
		Name = "Moosdrache", Rarity = "Legendary", Origin = "forest",
		FavoriteFood = "food_berries", FavoriteNeed = "park",
		XpRate = 0.8, Speed = 0.9, Lazy = true,
		Description = "Auf seinem Rücken wachsen kleine Blumen.",
	},
	forest_spirit = {
		Name = "Waldgeist", Rarity = "Legendary", Origin = "forest",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "sleep",
		XpRate = 0.75, Speed = 1.05, Lazy = false,
		Description = "Leuchtet sanft zwischen den Bäumen.",
	},
	crab = {
		Name = "Krabbe", Rarity = "Common", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "beach",
		XpRate = 1.2, Speed = 0.85, Lazy = false,
		Description = "Läuft seitwärts, kommt aber immer an.",
	},
	goldfish = {
		Name = "Goldfisch", Rarity = "Common", Origin = "ocean",
		FavoriteFood = "food_seeds", FavoriteNeed = "thirsty",
		XpRate = 1.3, Speed = 0.9, Lazy = false,
		Description = "Freut sich jeden Tag neu über dich.",
	},
	turtle = {
		Name = "Schildkröte", Rarity = "Uncommon", Origin = "ocean",
		FavoriteFood = "food_carrot", FavoriteNeed = "beach",
		XpRate = 1.1, Speed = 0.7, Lazy = true,
		Description = "Hat alle Zeit der Welt.",
	},
	seahorse = {
		Name = "Seepferdchen", Rarity = "Uncommon", Origin = "ocean",
		FavoriteFood = "food_seeds", FavoriteNeed = "thirsty",
		XpRate = 1.1, Speed = 0.85, Lazy = false,
		Description = "Schwebt elegant durch jede Strömung.",
	},
	penguin = {
		Name = "Pinguin", Rarity = "Rare", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "shower",
		XpRate = 1.0, Speed = 0.85, Lazy = false,
		Description = "Immer schick gekleidet, immer gut gekühlt.",
	},
	otter = {
		Name = "Otter", Rarity = "Rare", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "play",
		XpRate = 1.05, Speed = 1.1, Lazy = false,
		Description = "Hält beim Schlafen gern Pfötchen.",
	},
	dolphin = {
		Name = "Delfin", Rarity = "UltraRare", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "play",
		XpRate = 0.95, Speed = 1.2, Lazy = false,
		Description = "Springt vor Freude aus dem Wasser.",
	},
	shark = {
		Name = "Hai", Rarity = "UltraRare", Origin = "ocean",
		FavoriteFood = "food_steak", FavoriteNeed = "hungry",
		XpRate = 0.9, Speed = 1.15, Lazy = false,
		Description = "Lächelt viel. Wirklich sehr viel.",
	},
	coral_serpent = {
		Name = "Korallenschlange", Rarity = "Legendary", Origin = "ocean",
		FavoriteFood = "food_fish", FavoriteNeed = "beach",
		XpRate = 0.8, Speed = 1.05, Lazy = false,
		Description = "Trägt ein ganzes Riff auf dem Rücken.",
	},
	kraken_kid = {
		Name = "Krakenkind", Rarity = "Legendary", Origin = "ocean",
		FavoriteFood = "food_pizza", FavoriteNeed = "play",
		XpRate = 0.75, Speed = 0.95, Lazy = false,
		Description = "Acht Arme, acht Ideen für Unfug.",
	},
	royal_poodle = {
		Name = "Hofpudel", Rarity = "Uncommon", Origin = "royal",
		FavoriteFood = "food_cake", FavoriteNeed = "shower",
		XpRate = 1.1, Speed = 1.0, Lazy = false,
		Description = "Verlässt das Schloss nie ohne Frisur.",
	},
	peacock = {
		Name = "Pfau", Rarity = "Uncommon", Origin = "royal",
		FavoriteFood = "food_seeds", FavoriteNeed = "park",
		XpRate = 1.1, Speed = 0.9, Lazy = false,
		Description = "Weiß genau, wie gut er aussieht.",
	},
	corgi_knight = {
		Name = "Corgi-Ritter", Rarity = "Rare", Origin = "royal",
		FavoriteFood = "food_bone", FavoriteNeed = "school",
		XpRate = 1.0, Speed = 0.95, Lazy = false,
		Description = "Kurze Beine, großer Mut.",
	},
	swan = {
		Name = "Schwan", Rarity = "Rare", Origin = "royal",
		FavoriteFood = "food_seeds", FavoriteNeed = "thirsty",
		XpRate = 1.0, Speed = 0.95, Lazy = false,
		Description = "Gleitet durchs Leben, als wäre es ein See.",
	},
	lion = {
		Name = "Löwe", Rarity = "UltraRare", Origin = "royal",
		FavoriteFood = "food_steak", FavoriteNeed = "sleep",
		XpRate = 0.9, Speed = 1.1, Lazy = true,
		Description = "Der König hält am liebsten Mittagsschlaf.",
	},
	snow_leopard = {
		Name = "Schneeleopard", Rarity = "UltraRare", Origin = "royal",
		FavoriteFood = "food_steak", FavoriteNeed = "camping",
		XpRate = 0.9, Speed = 1.2, Lazy = false,
		Description = "Hinterlässt kaum Spuren im Schnee.",
	},
	griffin = {
		Name = "Greif", Rarity = "Legendary", Origin = "royal",
		FavoriteFood = "food_steak", FavoriteNeed = "park",
		XpRate = 0.8, Speed = 1.15, Lazy = false,
		Description = "Bewacht seit Jahrhunderten die Krone.",
	},
	phoenix = {
		Name = "Phönix", Rarity = "Legendary", Origin = "royal",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "sleep",
		XpRate = 0.75, Speed = 1.2, Lazy = false,
		Description = "Steht nach jedem Nickerchen strahlend wieder auf.",
	},
	moon_moth = {
		Name = "Mondfalter", Rarity = "UltraRare", Origin = "legendary",
		FavoriteFood = "food_honey", FavoriteNeed = "sleep",
		XpRate = 0.95, Speed = 0.95, Lazy = false,
		Description = "Folgt dem Mondlicht und deiner Taschenlampe.",
	},
	ember_lizard = {
		Name = "Glutechse", Rarity = "UltraRare", Origin = "legendary",
		FavoriteFood = "food_steak", FavoriteNeed = "beach",
		XpRate = 0.95, Speed = 1.05, Lazy = true,
		Description = "Unter seinen Schuppen glimmt es warm.",
	},
	pegasus = {
		Name = "Pegasus", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_hay", FavoriteNeed = "park",
		XpRate = 0.8, Speed = 1.25, Lazy = false,
		Description = "Mit einem Flügelschlag über den Wolken.",
	},
	crystal_dragon = {
		Name = "Kristalldrache", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "school",
		XpRate = 0.75, Speed = 1.0, Lazy = false,
		Description = "Jede Schuppe ist ein eigener Edelstein.",
	},
	shadow_panther = {
		Name = "Schattenpanther", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_steak", FavoriteNeed = "sleep",
		XpRate = 0.8, Speed = 1.25, Lazy = false,
		Description = "Du siehst ihn erst, wenn er es möchte.",
	},
	celestial_fox = {
		Name = "Himmelsfuchs", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "camping",
		XpRate = 0.75, Speed = 1.15, Lazy = false,
		Description = "In seinem Fell wandern die Sternbilder.",
	},
	thunderbird = {
		Name = "Donnervogel", Rarity = "Legendary", Origin = "legendary",
		FavoriteFood = "food_honey", FavoriteNeed = "shower",
		XpRate = 0.8, Speed = 1.25, Lazy = false,
		Description = "Wo er landet, riecht es nach Sommergewitter.",
	},
	parrot = {
		Name = "Papagei", Rarity = "Rare", Origin = "shop", Price = 2500, Currency = "Cash",
		FavoriteFood = "food_seeds", FavoriteNeed = "school",
		XpRate = 1.05, Speed = 1.1, Lazy = false,
		Description = "Merkt sich jedes Wort. Auch die geheimen.",
	},
	alpaca = {
		Name = "Alpaka", Rarity = "Rare", Origin = "shop", Price = 3500, Currency = "Cash",
		FavoriteFood = "food_hay", FavoriteNeed = "shower",
		XpRate = 1.0, Speed = 0.95, Lazy = false,
		Description = "Trägt den weichsten Pullover der Stadt.",
	},
	red_panda = {
		Name = "Roter Panda", Rarity = "UltraRare", Origin = "shop", Price = 250, Currency = "Gems",
		FavoriteFood = "food_bamboo", FavoriteNeed = "playground",
		XpRate = 0.95, Speed = 1.0, Lazy = true,
		Description = "Klettert hoch hinauf und schläft dort ein.",
	},
	stone_golem = {
		Name = "Steingolem", Rarity = "Legendary", Origin = "shop", Price = 600, Currency = "Gems",
		FavoriteFood = "food_cake", FavoriteNeed = "playground",
		XpRate = 0.8, Speed = 0.75, Lazy = true,
		Description = "Hartes Äußeres, Herz aus Kuchen.",
	},
	pixel_brick = {
		Name = "Ziegelchen", Rarity = "Common", Origin = "pixel",
		FavoriteFood = "food_apple", FavoriteNeed = "playground",
		XpRate = 1.25, Speed = 0.9, Lazy = false,
		Description = "Stein auf Stein, und jeder davon hat dich lieb.",
	},
	pixel_cookie = {
		Name = "Keksling", Rarity = "Common", Origin = "pixel",
		FavoriteFood = "food_milk", FavoriteNeed = "hungry",
		XpRate = 1.25, Speed = 1.0, Lazy = false,
		Description = "Krümelt ein bisschen, wenn es sich freut.",
	},
	pixel_cloud = {
		Name = "Wölkling", Rarity = "Uncommon", Origin = "pixel",
		FavoriteFood = "food_water", FavoriteNeed = "sleep",
		XpRate = 1.15, Speed = 1.1, Lazy = true,
		Description = "Weich wie Watte, obwohl es lauter Ecken hat.",
	},
	pixel_cactus = {
		Name = "Kaktinchen", Rarity = "Uncommon", Origin = "pixel",
		FavoriteFood = "food_lemonade", FavoriteNeed = "beach",
		XpRate = 1.1, Speed = 0.85, Lazy = true,
		Description = "Umarmt gern. Bitte vorsichtig.",
	},
	pixel_honeybear = {
		Name = "Honigbär", Rarity = "Rare", Origin = "pixel",
		FavoriteFood = "food_honey", FavoriteNeed = "camping",
		XpRate = 1.05, Speed = 0.9, Lazy = true,
		Description = "Hat immer ein Glas Honig zu viel erwischt.",
	},
	pixel_lava_pug = {
		Name = "Glutmops", Rarity = "Rare", Origin = "pixel",
		FavoriteFood = "food_steak", FavoriteNeed = "play",
		XpRate = 1.05, Speed = 1.0, Lazy = false,
		Description = "Im Winter der beliebteste Mops der Stadt.",
	},
	pixel_crystal_lynx = {
		Name = "Kristallluchs", Rarity = "UltraRare", Origin = "pixel",
		FavoriteFood = "food_fish", FavoriteNeed = "park",
		XpRate = 0.95, Speed = 1.2, Lazy = false,
		Description = "Auf seinem Rücken wachsen klingende Kristalle.",
	},
	pixel_rainbow_dragon = {
		Name = "Pixeldrache", Rarity = "Legendary", Origin = "pixel",
		FavoriteFood = "food_star_cookie", FavoriteNeed = "play",
		XpRate = 0.8, Speed = 1.2, Lazy = false,
		Description = "Jeder Pixel seiner Mähne hat eine eigene Farbe.",
	},
}

return Pets
