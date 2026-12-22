--!strict
--[[
	Eggs. Drops is a weight table; the server rolls it (EggService), the client only displays the chances.
	HatchTasks = needs that have to be fulfilled while the egg is in the incubator (Incubator.Progress counts them).
	Guaranteed Legendary (pity counter): PetRules.Pity.
	The look (colors, pattern, HatchEffect) is used by EggModelBuilder and the hatch animation.
]]
export type Egg = {
	Name: string,
	Rarity: string,
	Description: string,
	Price: number?,
	Currency: string?,
	HatchTasks: number,
	Drops: { { Id: string, Weight: number } },
	Order: number,
	Look: { Base: Color3, Accent: Color3, Pattern: string, HatchEffect: string },
}

local Eggs: { [string]: Egg } = {
	egg_starter = {
		Name = "Starter-Ei", Rarity = "Common", Order = 1, HatchTasks = 3,
		Description = "Dein erstes Ei. Hier schlüpft garantiert ein treuer Freund.",
		Look = { Base = Color3.fromRGB(255, 244, 220), Accent = Color3.fromRGB(255, 170, 120), Pattern = "Dots", HatchEffect = "Confetti" },
		Drops = {
			{ Id = "puppy", Weight = 33.333 },
			{ Id = "kitten", Weight = 33.333 },
			{ Id = "bunny", Weight = 33.333 },
		},
	},
	egg_basic = {
		Name = "Basis-Ei", Rarity = "Common", Order = 2, HatchTasks = 6,
		Price = 350, Currency = "Cash",
		Description = "Ein solides Ei mit einer kleinen Chance auf etwas Großes.",
		Look = { Base = Color3.fromRGB(235, 238, 245), Accent = Color3.fromRGB(110, 180, 255), Pattern = "Stripes", HatchEffect = "Pop" },
		Drops = {
			{ Id = "hamster", Weight = 16.0 },
			{ Id = "duckling", Weight = 16.0 },
			{ Id = "piglet", Weight = 16.0 },
			{ Id = "hedgehog", Weight = 14.0 },
			{ Id = "lamb", Weight = 14.0 },
			{ Id = "foal", Weight = 8.0 },
			{ Id = "goose", Weight = 8.0 },
			{ Id = "panda", Weight = 6.0 },
			{ Id = "starlight_pony", Weight = 2.0 },
		},
	},
	egg_forest = {
		Name = "Wald-Ei", Rarity = "Uncommon", Order = 3, HatchTasks = 9,
		Price = 900, Currency = "Cash",
		Description = "Mit Moos bewachsen. Es raschelt darin.",
		Look = { Base = Color3.fromRGB(120, 170, 90), Accent = Color3.fromRGB(84, 56, 36), Pattern = "Moss", HatchEffect = "Leaves" },
		Drops = {
			{ Id = "squirrel", Weight = 19.0 },
			{ Id = "frog", Weight = 19.0 },
			{ Id = "raccoon", Weight = 15.0 },
			{ Id = "badger", Weight = 15.0 },
			{ Id = "deer", Weight = 10.0 },
			{ Id = "owl", Weight = 10.0 },
			{ Id = "fox", Weight = 4.5 },
			{ Id = "wolf", Weight = 4.5 },
			{ Id = "moss_dragon", Weight = 1.5 },
			{ Id = "forest_spirit", Weight = 1.5 },
		},
	},
	egg_pixel = {
		Name = "Pixel-Ei", Rarity = "Uncommon", Order = 4, HatchTasks = 9,
		Price = 1200, Currency = "Cash",
		Description = "Lauter Ecken und Kanten. Was wohl darin steckt?",
		Look = { Base = Color3.fromRGB(150, 226, 205), Accent = Color3.fromRGB(255, 138, 101), Pattern = "Pixels", HatchEffect = "Blocks" },
		Drops = {
			{ Id = "pixel_brick", Weight = 22.0 },
			{ Id = "pixel_cookie", Weight = 22.0 },
			{ Id = "pixel_cloud", Weight = 17.0 },
			{ Id = "pixel_cactus", Weight = 17.0 },
			{ Id = "pixel_honeybear", Weight = 8.0 },
			{ Id = "pixel_lava_pug", Weight = 8.0 },
			{ Id = "pixel_crystal_lynx", Weight = 4.0 },
			{ Id = "pixel_rainbow_dragon", Weight = 2.0 },
		},
	},
	egg_ocean = {
		Name = "Ozean-Ei", Rarity = "Rare", Order = 5, HatchTasks = 10,
		Price = 1400, Currency = "Cash",
		Description = "Halte es ans Ohr und du hörst das Meer.",
		Look = { Base = Color3.fromRGB(70, 170, 215), Accent = Color3.fromRGB(220, 250, 255), Pattern = "Waves", HatchEffect = "Bubbles" },
		Drops = {
			{ Id = "crab", Weight = 17.0 },
			{ Id = "goldfish", Weight = 17.0 },
			{ Id = "turtle", Weight = 15.0 },
			{ Id = "seahorse", Weight = 15.0 },
			{ Id = "penguin", Weight = 11.0 },
			{ Id = "otter", Weight = 11.0 },
			{ Id = "dolphin", Weight = 5.0 },
			{ Id = "shark", Weight = 5.0 },
			{ Id = "coral_serpent", Weight = 2.0 },
			{ Id = "kraken_kid", Weight = 2.0 },
		},
	},
	egg_royal = {
		Name = "Königliches Ei", Rarity = "UltraRare", Order = 6, HatchTasks = 12,
		Price = 3200, Currency = "Cash",
		Description = "Verziert mit echtem Blattgold. Nichts Gewöhnliches darin.",
		Look = { Base = Color3.fromRGB(120, 50, 150), Accent = Color3.fromRGB(255, 205, 80), Pattern = "Crown", HatchEffect = "GoldBurst" },
		Drops = {
			{ Id = "royal_poodle", Weight = 21.0 },
			{ Id = "peacock", Weight = 21.0 },
			{ Id = "corgi_knight", Weight = 16.5 },
			{ Id = "swan", Weight = 16.5 },
			{ Id = "lion", Weight = 9.0 },
			{ Id = "snow_leopard", Weight = 9.0 },
			{ Id = "griffin", Weight = 3.5 },
			{ Id = "phoenix", Weight = 3.5 },
		},
	},
	egg_legendary = {
		Name = "Legendäres Ei", Rarity = "Legendary", Order = 7, HatchTasks = 15,
		Price = 400, Currency = "Gems",
		Description = "Es pulsiert leise vor Energie.",
		Look = { Base = Color3.fromRGB(40, 30, 70), Accent = Color3.fromRGB(120, 255, 230), Pattern = "Stars", HatchEffect = "Lightning" },
		Drops = {
			{ Id = "moon_moth", Weight = 32.5 },
			{ Id = "ember_lizard", Weight = 32.5 },
			{ Id = "pegasus", Weight = 7.0 },
			{ Id = "crystal_dragon", Weight = 7.0 },
			{ Id = "shadow_panther", Weight = 7.0 },
			{ Id = "celestial_fox", Weight = 7.0 },
			{ Id = "thunderbird", Weight = 7.0 },
		},
	},
}

return Eggs
