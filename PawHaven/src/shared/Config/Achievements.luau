--!strict
--[[
	Achievements with tiers. Progress is never stored: Value(data, metric) derives it from the player data, on
	the server and on the client alike. data.Achievements[id] = number of claimed tiers. Ids are saved: never rename.

	Metric: a function in `metrics` below, otherwise the name of a counter in data.Stats (AchievementService
	counts them from Bus events).
]]
local Pets = require(script.Parent.Pets)

export type Reward = { Cash: number?, Gems: number?, Items: { [string]: number }?, Pet: string?, Vehicle: string? }
export type Tier = { Goal: number, Reward: Reward }
export type Achievement = {
	Name: string,
	Icon: string,
	Description: string, -- %s = goal of the current tier
	Metric: string,
	Order: number,
	Tiers: { Tier },
}

local function count(t: any): number
	local n = 0
	for _ in t or {} do
		n += 1
	end
	return n
end

local function journalWhere(data: any, test: (petId: string, kinds: any) -> boolean): number
	local n = 0
	for petId, kinds in data.Journal or {} do
		if test(petId, kinds) then
			n += 1
		end
	end
	return n
end

-- Pieces that came with the house (HousingService) do not count as decorated.
local function placedIn(house: any): number
	local n = 0
	for id in house.Placed do
		n += if string.sub(id, 1, 8) == "starter_" then 0 else 1
	end
	return n
end

local metrics: { [string]: (data: any) -> number } = {
	Species = function(data)
		return count(data.Journal)
	end,
	RareSpecies = function(data)
		return journalWhere(data, function(petId)
			local pet = Pets[petId]
			return pet ~= nil and (pet.Rarity == "Rare" or pet.Rarity == "UltraRare" or pet.Rarity == "Legendary")
		end)
	end,
	LegendarySpecies = function(data)
		return journalWhere(data, function(petId)
			local pet = Pets[petId]
			return pet ~= nil and pet.Rarity == "Legendary"
		end)
	end,
	NeonSpecies = function(data)
		return journalWhere(data, function(_, kinds)
			return kinds.Neon == true
		end)
	end,
	MegaSpecies = function(data)
		return journalWhere(data, function(_, kinds)
			return kinds.Mega == true
		end)
	end,
	PetsOwned = function(data)
		return count(data.Pets)
	end,
	Equipped = function(data)
		return count(data.EquippedPets)
	end,
	Houses = function(data)
		return count(data.Houses)
	end,
	Vehicles = function(data)
		return count(data.Vehicles)
	end,
	-- most furniture in a single house
	BestHouse = function(data)
		local best = 0
		for _, house in data.Houses or {} do
			best = math.max(best, placedIn(house))
		end
		return best
	end,
	-- Guide: incubator used at least once (an owned pet also proves it)
	Incubated = function(data)
		return if data.Incubator or count(data.Pets) > 0 or (data.Stats.EggsHatched or 0) > 0 then 1 else 0
	end,
	HasPet = function(data)
		return if count(data.Pets) > 0 or (data.Stats.EggsHatched or 0) > 0 then 1 else 0
	end,
	-- Guide: furniture bought or already standing in a house
	Decorated = function(data)
		local best = data.Stats.FurniturePlaced or 0
		for _, house in data.Houses or {} do
			best = math.max(best, placedIn(house))
		end
		return best
	end,
	OwnsFurniture = function(data)
		for id in data.Inventory do
			if string.sub(id, 1, 5) == "furn_" then
				return 1
			end
		end
		return math.max(data.Stats.FurnitureBought or 0, data.Stats.FurniturePlaced or 0)
	end,
}

local function tiers(goals: { number }, rewards: { Reward }): { Tier }
	local out: { Tier } = {}
	for i, goal in goals do
		out[i] = { Goal = goal, Reward = rewards[i] }
	end
	return out
end

local List: { [string]: Achievement } = {
	caretaker = { Order = 1, Name = "Fürsorglich", Icon = "💖", Description = "Erfülle %s Bedürfnisse.", Metric = "NeedsCompleted",
		Tiers = tiers({ 10, 100, 500, 2000 }, { { Cash = 150 }, { Cash = 600, Gems = 5 }, { Cash = 2000, Gems = 15 }, { Cash = 6000, Gems = 50 } }) },
	pet_friend = { Order = 2, Name = "Tierversteher", Icon = "🐾", Description = "Erfülle %s Bedürfnisse deiner Tiere.", Metric = "PetNeedsCompleted",
		Tiers = tiers({ 10, 150, 1000 }, { { Cash = 150, Items = { food_cake = 1 } }, { Cash = 800, Gems = 8 }, { Cash = 4000, Gems = 30 } }) },
	chef = { Order = 3, Name = "Satt und zufrieden", Icon = "🍽️", Description = "Stille %s-mal Hunger.", Metric = "Need_hungry",
		Tiers = tiers({ 10, 75, 300 }, { { Items = { food_pizza = 2 } }, { Cash = 500, Items = { food_steak = 2 } }, { Cash = 2000, Gems = 12 } }) },
	clean = { Order = 4, Name = "Blitzeblank", Icon = "🫧", Description = "Dusche oder bade %s-mal.", Metric = "Need_shower",
		Tiers = tiers({ 5, 50, 200 }, { { Cash = 100 }, { Cash = 500, Gems = 4 }, { Cash = 1800, Gems = 12 } }) },
	sleeper = { Order = 5, Name = "Schlafmütze", Icon = "🌙", Description = "Schlafe dich %s-mal aus.", Metric = "Need_sleep",
		Tiers = tiers({ 5, 50, 200 }, { { Cash = 100 }, { Cash = 500, Gems = 4 }, { Cash = 1800, Gems = 12 } }) },
	scholar = { Order = 6, Name = "Musterschüler", Icon = "🎓", Description = "Beende %s Schulstunden.", Metric = "Need_school",
		Tiers = tiers({ 5, 40, 150 }, { { Cash = 150 }, { Cash = 700, Gems = 5 }, { Cash = 2500, Gems = 15 } }) },
	camper = { Order = 7, Name = "Am Lagerfeuer", Icon = "🔥", Description = "Genieße %s Campingausflüge.", Metric = "Need_camping",
		Tiers = tiers({ 5, 40, 150 }, { { Cash = 150 }, { Cash = 700, Gems = 5 }, { Cash = 2500, Gems = 15 } }) },
	beachgoer = { Order = 8, Name = "Sonnenkind", Icon = "🏖️", Description = "Erlebe %s Strandtage.", Metric = "Need_beach",
		Tiers = tiers({ 5, 40, 150 }, { { Cash = 150 }, { Cash = 700, Gems = 5 }, { Cash = 2500, Gems = 15 } }) },
	healer = { Order = 9, Name = "Gute Besserung", Icon = "🩺", Description = "Mache %s-mal jemanden gesund.", Metric = "Need_sick",
		Tiers = tiers({ 1, 10, 50 }, { { Items = { med_bandage = 1 } }, { Cash = 400, Items = { med_bandage = 2 } }, { Cash = 1500, Gems = 10 } }) },
	hatcher = { Order = 10, Name = "Brutmeister", Icon = "🥚", Description = "Brüte %s Eier aus.", Metric = "EggsHatched",
		Tiers = tiers({ 1, 10, 50, 200 }, { { Cash = 100 }, { Items = { egg_basic = 1 } }, { Items = { egg_forest = 1 }, Gems = 15 }, { Items = { egg_royal = 1 }, Gems = 50 } }) },
	collector = { Order = 11, Name = "Sammelbuch", Icon = "📖", Description = "Entdecke %s verschiedene Tierarten.", Metric = "Species",
		Tiers = tiers({ 3, 10, 20, 35 }, { { Cash = 200 }, { Cash = 800, Gems = 8 }, { Cash = 2500, Gems = 25 }, { Cash = 8000, Gems = 75 } }) },
	rare_finds = { Order = 12, Name = "Seltene Freunde", Icon = "💠", Description = "Entdecke %s Arten ab Stufe Selten.", Metric = "RareSpecies",
		Tiers = tiers({ 1, 5, 15 }, { { Cash = 300 }, { Cash = 1200, Gems = 12 }, { Cash = 5000, Gems = 40 } }) },
	legends = { Order = 13, Name = "Lebende Legenden", Icon = "👑", Description = "Entdecke %s legendäre Arten.", Metric = "LegendarySpecies",
		Tiers = tiers({ 1, 3, 6 }, { { Cash = 2000, Gems = 20 }, { Cash = 5000, Gems = 40 }, { Cash = 12000, Gems = 100 } }) },
	pet_level = { Order = 14, Name = "Ganz schön groß", Icon = "📈", Description = "Bringe ein Tier auf Level %s.", Metric = "BestPetLevel",
		Tiers = tiers({ 5, 15, 30 }, { { Cash = 150 }, { Cash = 600, Gems = 5 }, { Cash = 1500, Gems = 15 } }) },
	grown_ups = { Order = 15, Name = "Aufzuchtprofi", Icon = "🌟", Description = "Ziehe %s Tiere groß.", Metric = "PetsGrown",
		Tiers = tiers({ 1, 5, 25 }, { { Cash = 500, Gems = 5 }, { Cash = 2500, Gems = 20 }, { Cash = 10000, Gems = 80 } }) },
	neon = { Order = 16, Name = "Leuchtstoff", Icon = "✨", Description = "Sammle %s verschiedene Neon-Tiere.", Metric = "NeonSpecies",
		Tiers = tiers({ 1, 5, 15 }, { { Cash = 1500, Gems = 15 }, { Cash = 6000, Gems = 40 }, { Cash = 15000, Gems = 100 } }) },
	mega = { Order = 17, Name = "Farbenrausch", Icon = "🌈", Description = "Sammle %s verschiedene Mega-Neon-Tiere.", Metric = "MegaSpecies",
		Tiers = tiers({ 1, 3, 10 }, { { Cash = 5000, Gems = 50 }, { Cash = 12000, Gems = 100 }, { Cash = 30000, Gems = 250 } }) },
	zoo = { Order = 18, Name = "Volles Körbchen", Icon = "🧺", Description = "Besitze %s Tiere gleichzeitig.", Metric = "PetsOwned",
		Tiers = tiers({ 5, 20, 50 }, { { Cash = 200 }, { Cash = 1000, Gems = 8 }, { Cash = 3000, Gems = 25 } }) },
	earner = { Order = 19, Name = "Sparschwein", Icon = "💰", Description = "Verdiene insgesamt %s 💵 beim Spielen.", Metric = "CashFromPlay",
		Tiers = tiers({ 1000, 10000, 100000, 1000000 }, { { Gems = 3 }, { Gems = 10 }, { Gems = 30 }, { Gems = 120 } }) },
	spender = { Order = 20, Name = "Einkaufsbummel", Icon = "🛍️", Description = "Gib insgesamt %s 💵 aus.", Metric = "CashSpent",
		Tiers = tiers({ 1000, 10000, 100000 }, { { Items = { gift_small = 1 } }, { Items = { gift_big = 1 } }, { Items = { gift_big = 3 }, Gems = 20 } }) },
	trader = { Order = 21, Name = "Handschlag", Icon = "🤝", Description = "Handle mit %s Spielern.", Metric = "TradePartners",
		Tiers = tiers({ 1, 10, 50 }, { { Cash = 150 }, { Cash = 800, Gems = 6 }, { Cash = 3000, Gems = 25 } }) },
	decorator = { Order = 22, Name = "Innenarchitekt", Icon = "🛋️", Description = "Stelle %s Möbel in einem Haus auf.", Metric = "BestHouse",
		Tiers = tiers({ 3, 15, 50 }, { { Cash = 150 }, { Cash = 800, Gems = 6 }, { Cash = 3000, Gems = 25 } }) },
	landlord = { Order = 23, Name = "Immobilienprofi", Icon = "🏘️", Description = "Besitze %s Häuser.", Metric = "Houses",
		Tiers = tiers({ 2, 3, 5 }, { { Cash = 500 }, { Cash = 1500, Gems = 10 }, { Cash = 5000, Gems = 40 } }) },
	visitor = { Order = 24, Name = "Klingelstreich", Icon = "🚪", Description = "Besuche %s Häuser anderer Spieler.", Metric = "HousesVisited",
		Tiers = tiers({ 1, 10, 50 }, { { Cash = 100 }, { Cash = 500, Gems = 5 }, { Cash = 2000, Gems = 15 } }) },
	garage = { Order = 25, Name = "Volle Garage", Icon = "🚗", Description = "Besitze %s Fahrzeuge.", Metric = "Vehicles",
		Tiers = tiers({ 1, 4, 8 }, { { Cash = 200 }, { Cash = 1500, Gems = 10 }, { Cash = 5000, Gems = 40 } }) },
	explorer = { Order = 26, Name = "Weltenbummler", Icon = "🧭", Description = "Entdecke %s Orte.", Metric = "PlacesDiscovered",
		Tiers = tiers({ 5, 10, 15 }, { { Cash = 150 }, { Cash = 400, Gems = 4 }, { Cash = 1000, Gems = 12 } }) },
	secrets = { Order = 27, Name = "Geheimnisjäger", Icon = "🔮", Description = "Finde %s Geheimnisse.", Metric = "SecretsFound",
		Tiers = tiers({ 1, 3, 5 }, { { Cash = 250 }, { Cash = 800, Gems = 8 }, { Cash = 2000, Gems = 20 } }) },
	loyal = { Order = 28, Name = "Treue Seele", Icon = "📅", Description = "Hole %s-mal deine Tagesbelohnung ab.", Metric = "DailyClaims",
		Tiers = tiers({ 3, 14, 60 }, { { Cash = 200 }, { Cash = 1000, Gems = 10 }, { Cash = 5000, Gems = 50 } }) },
	questmaster = { Order = 29, Name = "Auf Zack", Icon = "📋", Description = "Schließe %s Aufgaben ab.", Metric = "QuestsClaimed",
		Tiers = tiers({ 5, 50, 250 }, { { Cash = 200 }, { Cash = 1500, Gems = 12 }, { Cash = 6000, Gems = 50 } }) },
}

local Achievements = { List = List }

function Achievements.Value(data: any, metric: string): number
	local fn = metrics[metric]
	if fn then
		return fn(data)
	end
	return data.Stats[metric] or 0
end

-- Number of tiers whose goal is reached.
function Achievements.Reached(data: any, achievement: Achievement): number
	local value = Achievements.Value(data, achievement.Metric)
	local reached = 0
	for i, tier in achievement.Tiers do
		if value >= tier.Goal then
			reached = i
		end
	end
	return reached
end

return Achievements
