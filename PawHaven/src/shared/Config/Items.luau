--!strict
-- Food, drinks, toys and gifts. All stackable. Restores: need id that a pet item fulfils directly.
-- Ids are saved in player data: never rename or remove one. PetXp per Cash falls with the price: cheap food is
-- efficient, expensive food is fast. Drinks are Category "Food" with Restores = "thirsty", medicine "sick".
export type Item = {
	Name: string,
	Category: string, -- "Food" | "Toy" | "Gift"
	Rarity: string,
	Icon: string,
	Price: number?,
	Currency: string?,
	Restores: string?,
	PetXp: number,
	Description: string,
}

local Items: { [string]: Item } = {
	food_apple = { Name = "Apfel", Category = "Food", Rarity = "Common", Icon = "🍎", Price = 5, Restores = "hungry", PetXp = 4, Description = "Knackig und frisch." },
	food_water = { Name = "Wasser", Category = "Food", Rarity = "Common", Icon = "💧", Price = 5, Restores = "thirsty", PetXp = 4, Description = "Kühles Quellwasser." },
	food_juice = { Name = "Beerensaft", Category = "Food", Rarity = "Uncommon", Icon = "🧃", Price = 18, Restores = "thirsty", PetXp = 10, Description = "Süß und fruchtig." },
	food_carrot = { Name = "Karotte", Category = "Food", Rarity = "Common", Icon = "🥕", Price = 8, Restores = "hungry", PetXp = 5, Description = "Gut für die Augen." },
	food_bone = { Name = "Kauknochen", Category = "Food", Rarity = "Common", Icon = "🦴", Price = 10, Restores = "hungry", PetXp = 6, Description = "Stundenlanger Spaß." },
	food_fish = { Name = "Fisch", Category = "Food", Rarity = "Common", Icon = "🐟", Price = 12, Restores = "hungry", PetXp = 7, Description = "Fangfrisch vom Strand." },
	food_seeds = { Name = "Körnermix", Category = "Food", Rarity = "Common", Icon = "🌻", Price = 8, Restores = "hungry", PetXp = 5, Description = "Knusprige Kerne." },
	food_hay = { Name = "Heu", Category = "Food", Rarity = "Common", Icon = "🌾", Price = 8, Restores = "hungry", PetXp = 5, Description = "Duftet nach Sommer." },
	food_berries = { Name = "Waldbeeren", Category = "Food", Rarity = "Uncommon", Icon = "🫐", Price = 16, Restores = "hungry", PetXp = 9, Description = "Im Flüsterwald gepflückt." },
	food_bamboo = { Name = "Bambus", Category = "Food", Rarity = "Uncommon", Icon = "🎋", Price = 18, Restores = "hungry", PetXp = 10, Description = "Für echte Genießer." },
	food_honey = { Name = "Honig", Category = "Food", Rarity = "Uncommon", Icon = "🍯", Price = 22, Restores = "hungry", PetXp = 12, Description = "Goldgelb und klebrig." },
	food_pizza = { Name = "Pizza", Category = "Food", Rarity = "Uncommon", Icon = "🍕", Price = 25, Restores = "hungry", PetXp = 13, Description = "Mit extra viel Käse." },
	food_steak = { Name = "Steak", Category = "Food", Rarity = "Rare", Icon = "🥩", Price = 40, Restores = "hungry", PetXp = 18, Description = "Für große Raubtiere." },
	food_cake = { Name = "Törtchen", Category = "Food", Rarity = "Rare", Icon = "🧁", Price = 45, Restores = "hungry", PetXp = 20, Description = "Mit Zuckerguss." },
	food_star_cookie = { Name = "Sternenkeks", Category = "Food", Rarity = "UltraRare", Icon = "⭐", Price = 120, Restores = "hungry", PetXp = 45, Description = "Schmeckt nach Nachthimmel." },
	toy_ball = { Name = "Ball", Category = "Toy", Rarity = "Common", Icon = "⚽", Price = 20, Restores = "play", PetXp = 8, Description = "Wirf ihn, so weit du kannst." },
	toy_frisbee = { Name = "Frisbee", Category = "Toy", Rarity = "Uncommon", Icon = "🥏", Price = 45, Restores = "play", PetXp = 14, Description = "Fliegt bis zum Strand." },
	toy_plush = { Name = "Plüschbär", Category = "Toy", Rarity = "Rare", Icon = "🧸", Price = 90, Restores = "play", PetXp = 24, Description = "Zum Kuscheln und Kämpfen." },
	med_bandage = { Name = "Verband", Category = "Food", Rarity = "Uncommon", Icon = "🩹", Price = 60, Restores = "sick", PetXp = 10, Description = "Heilt kleine Wehwehchen unterwegs." },
	food_sandwich = { Name = "Käsebrot", Category = "Food", Rarity = "Common", Icon = "🥪", Price = 14, Restores = "hungry", PetXp = 8, Description = "Der Klassiker für unterwegs." },
	food_pancakes = { Name = "Pfannkuchen", Category = "Food", Rarity = "Uncommon", Icon = "🥞", Price = 28, Restores = "hungry", PetXp = 14, Description = "Ein ganzer Stapel mit Sirup." },
	food_watermelon = { Name = "Wassermelone", Category = "Food", Rarity = "Uncommon", Icon = "🍉", Price = 20, Restores = "hungry", PetXp = 11, Description = "Der perfekte Snack für den Strand." },
	food_icecream = { Name = "Eisbecher", Category = "Food", Rarity = "Rare", Icon = "🍨", Price = 50, Restores = "hungry", PetXp = 22, Description = "Drei Kugeln pures Glück." },
	food_milk = { Name = "Milch", Category = "Food", Rarity = "Common", Icon = "🥛", Price = 10, Restores = "thirsty", PetXp = 6, Description = "Macht kleine Pfoten stark." },
	food_lemonade = { Name = "Limonade", Category = "Food", Rarity = "Uncommon", Icon = "🍋", Price = 24, Restores = "thirsty", PetXp = 12, Description = "Spritzig und selbst gemacht." },
	food_cocoa = { Name = "Heißer Kakao", Category = "Food", Rarity = "Rare", Icon = "☕", Price = 38, Restores = "thirsty", PetXp = 17, Description = "Wärmt nach einem langen Tag." },
	food_smoothie = { Name = "Regenbogen-Smoothie", Category = "Food", Rarity = "UltraRare", Icon = "🍹", Price = 110, Restores = "thirsty", PetXp = 42, Description = "Sieben Früchte, sieben Farben." },
	toy_yarn = { Name = "Wollknäuel", Category = "Toy", Rarity = "Common", Icon = "🧶", Price = 28, Restores = "play", PetXp = 10, Description = "Rollt immer genau unters Sofa." },
	toy_drum = { Name = "Trommel", Category = "Toy", Rarity = "Rare", Icon = "🥁", Price = 75, Restores = "play", PetXp = 21, Description = "Für kleine Musiker mit großem Rhythmus." },
	toy_kite = { Name = "Flugdrache", Category = "Toy", Rarity = "UltraRare", Icon = "🪁", Price = 160, Restores = "play", PetXp = 38, Description = "Steigt bis über die Wolken." },
	med_syrup = { Name = "Kräutersirup", Category = "Food", Rarity = "Rare", Icon = "🧪", Price = 95, Restores = "sick", PetXp = 18, Description = "Schmeckt besser, als er riecht." },
	gift_small = { Name = "Kleines Geschenk", Category = "Gift", Rarity = "Common", Icon = "🎁", Price = 70, PetXp = 0, Description = "Was da wohl drin ist?" },
	gift_big = { Name = "Großes Geschenk", Category = "Gift", Rarity = "Rare", Icon = "🎀", Price = 220, PetXp = 0, Description = "Schwer und geheimnisvoll." },
}

return Items
