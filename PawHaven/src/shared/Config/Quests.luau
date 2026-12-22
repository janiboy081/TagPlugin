--!strict
--[[
	Daily and weekly quest templates and the beginner guide.

	Templates: progress counts the Bus event `Event` whose info contains every entry of `Match`.
	  Sum       name of an info field that is added instead of 1 (Amount, Count)
	  Distinct  every value of that info field counts only once (different places, players, ...)
	  Requires  "Pet" | "Vehicle": only offered to players who own one; "OwnNeeds": only for roles with needs
	  Group     a player never gets two daily quests of the same group
	Guide steps use a Metric of Config/Achievements, so earlier progress always counts.
	Template ids are saved: never rename.
]]
local Achievements = require(script.Parent.Achievements)

export type Template = {
	Text: string, -- %s = goal
	Icon: string,
	Group: string,
	Event: string,
	Match: { [string]: any }?,
	Sum: string?,
	Distinct: string?,
	Requires: string?,
	Goal: number,
	Area: string?, -- place to guide the player to
	Reward: Achievements.Reward,
}
export type Step = {
	Title: string,
	Text: string,
	Icon: string,
	Metric: string,
	Goal: number,
	Area: string?,
	Menu: string?, -- client menu that helps with this step
	Reward: Achievements.Reward,
}

local Daily: { [string]: Template } = {
	needs_any = { Text = "Erfülle %s Bedürfnisse", Icon = "💖", Group = "care", Event = "NeedCompleted", Goal = 8, Reward = { Cash = 150 } },
	needs_many = { Text = "Erfülle %s Bedürfnisse", Icon = "💖", Group = "care", Event = "NeedCompleted", Goal = 15, Reward = { Cash = 260, Items = { food_honey = 1 } } },
	needs_self = { Text = "Denk an dich: Erfülle %s eigene Bedürfnisse", Icon = "🙂", Group = "care", Event = "NeedCompleted", Match = { OwnerKey = "player" }, Requires = "OwnNeeds", Goal = 4, Reward = { Cash = 140 } },
	feed = { Text = "Stille %s-mal Hunger", Icon = "🍎", Group = "basic", Event = "NeedCompleted", Match = { NeedId = "hungry" }, Goal = 3, Reward = { Cash = 100, Items = { food_carrot = 2 } } },
	drink = { Text = "Stille %s-mal Durst", Icon = "💧", Group = "basic", Event = "NeedCompleted", Match = { NeedId = "thirsty" }, Goal = 3, Reward = { Cash = 100, Items = { food_juice = 1 } } },
	wash = { Text = "Dusche oder bade %s-mal", Icon = "🚿", Group = "basic", Event = "NeedCompleted", Match = { NeedId = "shower" }, Goal = 2, Reward = { Cash = 130 } },
	nap = { Text = "Schlaft euch %s-mal aus", Icon = "😴", Group = "basic", Event = "NeedCompleted", Match = { NeedId = "sleep" }, Goal = 2, Reward = { Cash = 130 } },
	playtime = { Text = "Spiele %s-mal mit deinem Tier", Icon = "🎾", Group = "basic", Event = "NeedCompleted", Match = { NeedId = "play" }, Requires = "Pet", Goal = 2, Reward = { Cash = 130, Items = { toy_ball = 1 } } },
	school = { Text = "Erfülle %s-mal das Schul-Bedürfnis", Icon = "📚", Group = "trip", Event = "NeedCompleted", Match = { NeedId = "school" }, Area = "school", Goal = 1, Reward = { Cash = 160 } },
	camping = { Text = "Erfülle %s-mal das Camping-Bedürfnis", Icon = "🏕️", Group = "trip", Event = "NeedCompleted", Match = { NeedId = "camping" }, Area = "camping", Goal = 1, Reward = { Cash = 160, Items = { food_berries = 1 } } },
	beach = { Text = "Erfülle %s-mal das Strand-Bedürfnis", Icon = "🏖️", Group = "trip", Event = "NeedCompleted", Match = { NeedId = "beach" }, Area = "beach", Goal = 1, Reward = { Cash = 160, Items = { food_fish = 1 } } },
	playground = { Text = "Erfülle %s-mal das Spielplatz-Bedürfnis", Icon = "🛝", Group = "trip", Event = "NeedCompleted", Match = { NeedId = "playground" }, Area = "playground", Goal = 1, Reward = { Cash = 150 } },
	walk = { Text = "Mache %s Spaziergang im Park, wenn dein Tier es möchte", Icon = "🌳", Group = "trip", Event = "NeedCompleted", Match = { NeedId = "park" }, Requires = "Pet", Area = "park", Goal = 1, Reward = { Cash = 150 } },
	hatch = { Text = "Brüte %s Ei aus", Icon = "🥚", Group = "pets", Event = "EggHatched", Goal = 1, Area = "eggshop", Reward = { Cash = 200, Gems = 1 } },
	level_up = { Text = "Lass deine Tiere %s Level aufsteigen", Icon = "📈", Group = "pets", Event = "PetLevelUp", Requires = "Pet", Goal = 3, Reward = { Cash = 180 } },
	new_pet = { Text = "Bekomme %s neues Tier", Icon = "🐾", Group = "pets", Event = "PetObtained", Goal = 1, Area = "eggshop", Reward = { Cash = 180, Items = { food_pizza = 1 } } },
	trade = { Text = "Schließe %s Handel ab", Icon = "🤝", Group = "social", Event = "TradeCompleted", Distinct = "PartnerId", Goal = 1, Reward = { Cash = 150, Gems = 1 } },
	visit = { Text = "Besuche %s Haus von jemand anderem", Icon = "🚪", Group = "social", Event = "HouseVisited", Distinct = "OwnerId", Area = "residential", Goal = 1, Reward = { Cash = 150 } },
	place = { Text = "Stelle %s Möbelstücke auf", Icon = "🛋️", Group = "home", Event = "FurniturePlaced", Goal = 3, Reward = { Cash = 140 } },
	buy_furniture = { Text = "Kaufe %s neues Möbelstück", Icon = "🪑", Group = "home", Event = "Purchased", Match = { Category = "Furniture" }, Sum = "Count", Area = "furnitureshop", Goal = 1, Reward = { Cash = 120 } },
	drive = { Text = "Fahre %s-mal mit einem Fahrzeug los", Icon = "🚗", Group = "world", Event = "VehicleSpawned", Requires = "Vehicle", Goal = 1, Reward = { Cash = 100 } },
	explore = { Text = "Besuche %s verschiedene Orte", Icon = "🧭", Group = "world", Event = "ZoneEntered", Distinct = "ZoneId", Goal = 6, Reward = { Cash = 150 } },
	forest_trip = { Text = "Wandere in den Flüsterwald", Icon = "🌲", Group = "world", Event = "ZoneEntered", Match = { ZoneId = "forest" }, Area = "forest", Goal = 1, Reward = { Cash = 110, Items = { food_berries = 1 } } },
	cave_trip = { Text = "Wage dich in die Kristallhöhle", Icon = "💎", Group = "world", Event = "ZoneEntered", Match = { ZoneId = "cave" }, Area = "cave", Goal = 1, Reward = { Cash = 130 } },
	spend = { Text = "Gib %s 💵 aus", Icon = "🛍️", Group = "money", Event = "CashSpent", Sum = "Amount", Goal = 300, Reward = { Cash = 120, Items = { gift_small = 1 } } },
	earn = { Text = "Verdiene %s 💵", Icon = "💵", Group = "money", Event = "CashEarned", Sum = "Amount", Goal = 500, Reward = { Cash = 150 } },
	groceries = { Text = "Kaufe %s Snacks oder Getränke", Icon = "🛒", Group = "money", Event = "Purchased", Match = { Category = "Food" }, Sum = "Count", Area = "market", Goal = 5, Reward = { Cash = 90 } },
	buy_toy = { Text = "Kaufe %s Spielzeug", Icon = "🧸", Group = "money", Event = "Purchased", Match = { Category = "Toy" }, Sum = "Count", Area = "market", Goal = 1, Reward = { Cash = 100 } },
}

local Weekly: { [string]: Template } = {
	w_needs = { Text = "Erfülle %s Bedürfnisse", Icon = "💖", Group = "care", Event = "NeedCompleted", Goal = 60, Reward = { Cash = 900, Gems = 6 } },
	w_trips = { Text = "Besuche %s verschiedene Orte", Icon = "🧭", Group = "world", Event = "ZoneEntered", Distinct = "ZoneId", Goal = 13, Reward = { Cash = 700, Gems = 5 } },
	w_hatch = { Text = "Brüte %s Eier aus", Icon = "🥚", Group = "pets", Event = "EggHatched", Goal = 4, Area = "eggshop", Reward = { Cash = 600, Items = { egg_basic = 1 } } },
	w_levels = { Text = "Lass deine Tiere %s Level aufsteigen", Icon = "📈", Group = "pets", Event = "PetLevelUp", Goal = 20, Reward = { Cash = 900, Gems = 6 } },
	w_earn = { Text = "Verdiene %s 💵", Icon = "💵", Group = "money", Event = "CashEarned", Sum = "Amount", Goal = 4000, Reward = { Gems = 10 } },
	w_spend = { Text = "Gib %s 💵 aus", Icon = "🛍️", Group = "money", Event = "CashSpent", Sum = "Amount", Goal = 3000, Reward = { Items = { gift_big = 1 }, Gems = 4 } },
	w_visit = { Text = "Besuche %s verschiedene Häuser", Icon = "🚪", Group = "social", Event = "HouseVisited", Distinct = "OwnerId", Area = "residential", Goal = 6, Reward = { Cash = 700, Gems = 5 } },
	w_home = { Text = "Stelle %s Möbelstücke auf", Icon = "🛋️", Group = "home", Event = "FurniturePlaced", Goal = 15, Reward = { Cash = 700, Gems = 5 } },
	w_school = { Text = "Erfülle %s-mal das Schul-Bedürfnis", Icon = "📚", Group = "trip", Event = "NeedCompleted", Match = { NeedId = "school" }, Area = "school", Goal = 6, Reward = { Cash = 900, Gems = 5 } },
}

local Guide: { Step } = {
	{ Title = "Erfülle ein Bedürfnis", Text = "Oben siehst du, was du als Kind brauchst oder was dein Tier braucht. Tippe das Symbol an!", Icon = "💖", Metric = "NeedsCompleted", Goal = 1, Reward = { Cash = 50 } },
	{ Title = "Dein erstes Ei", Text = "Dein Starter-Ei wird im Inkubator ausgebrütet. Weitere Eier legst du im Inventar hinein.", Icon = "🥚", Metric = "Incubated", Goal = 1, Menu = "Inventory", Reward = { Cash = 50 } },
	{ Title = "Halte das Ei warm", Text = "Jedes erfüllte Bedürfnis hilft deinem Ei beim Schlüpfen. Mach weiter!", Icon = "🔥", Metric = "NeedsCompleted", Goal = 4, Reward = { Cash = 75, Items = { food_apple = 2, food_water = 2 } } },
	{ Title = "Lerne deinen ersten Freund kennen", Text = "Lass dein Ei schlüpfen, sobald es bereit ist.", Icon = "🐣", Metric = "HasPet", Goal = 1, Menu = "Inventory", Reward = { Cash = 75 } },
	{ Title = "Nimm dein Tier mit", Text = "Wähle dein Tier im Inventar aus, damit es dir folgt.", Icon = "🐾", Metric = "Equipped", Goal = 1, Menu = "Inventory", Reward = { Items = { food_carrot = 2, food_bone = 2 } } },
	{ Title = "Umsorge dein Tier", Text = "Auch Tiere haben Bedürfnisse. Erfülle zwei davon: So wächst es und du verdienst 💵.", Icon = "🧡", Metric = "PetNeedsCompleted", Goal = 2, Reward = { Cash = 100 } },
	{ Title = "Kaufe im Supermarkt ein", Text = "Hol dir frisches Futter, damit niemand hungern muss.", Icon = "🛒", Metric = "FoodBought", Goal = 1, Area = "market", Reward = { Cash = 75, Items = { toy_ball = 1 } } },
	{ Title = "Such dir ein Möbelstück aus", Text = "Im Möbelhaus findest du alles für dein Zuhause, zum Beispiel eine Dusche.", Icon = "🪑", Metric = "OwnsFurniture", Goal = 1, Area = "furnitureshop", Reward = { Cash = 100 } },
	{ Title = "Richte dein Zuhause ein", Text = "Geh in dein Haus im Wohngebiet und stelle dein erstes eigenes Möbelstück auf.", Icon = "🏠", Metric = "Decorated", Goal = 1, Area = "residential", Reward = { Cash = 300, Gems = 5, Items = { egg_basic = 1 } } },
}

return {
	Daily = Daily,
	Weekly = Weekly,
	Guide = Guide,
	DailyCount = 5,
	WeeklyCount = 3,
	-- extra reward for claiming this many daily quests of a day; one may stay open, because trading and visiting need
	-- other players (both are in the group "social", so there is never more than one of them)
	DailyBonusGoal = 4,
	DailyBonus = { Cash = 250, Gems = 2 } :: Achievements.Reward,

	-- UTC day number / week number (weeks start on Monday; 1970-01-01 was a Thursday)
	Day = function(now: number): number
		return now // 86400
	end,
	Week = function(now: number): number
		return (now // 86400 + 3) // 7
	end,
	SecondsToDailyReset = function(now: number): number
		return 86400 - now % 86400
	end,
	SecondsToWeeklyReset = function(now: number): number
		return 7 * 86400 - (now + 3 * 86400) % (7 * 86400)
	end,
}
