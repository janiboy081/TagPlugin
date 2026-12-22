--!strict
-- Furniture. Ids are saved: never rename. Size is the bounding box in studs (used for placement checks).
-- Need: need id that this piece satisfies as a station. Surface: "Floor" | "Wall" | "Rug".
-- Every id needs a model recipe in Builders/Furniture.
export type Furniture = {
	Name: string,
	Group: string, -- shop tab, see HouseThemes.FurnitureGroups for the order
	Rarity: string,
	Price: number,
	Currency: string,
	Size: Vector3,
	Surface: string,
	Need: string?,
	Color: Color3,
	Description: string,
}

local Furniture: { [string]: Furniture } = {}

type Opts = { Need: string?, Gems: boolean? }

local function group(name: string, surface: string)
	return function(
		id: string,
		title: string,
		rarity: string,
		price: number,
		size: { number },
		color: { number },
		description: string,
		opts: Opts?
	)
		assert(Furniture[id] == nil, "duplicate furniture " .. id)
		Furniture[id] = {
			Name = title,
			Group = name,
			Rarity = rarity,
			Price = price,
			Currency = if opts and opts.Gems then "Gems" else "Cash",
			Size = Vector3.new(size[1], size[2], size[3]),
			Surface = surface,
			Need = if opts then opts.Need else nil,
			Color = Color3.fromRGB(color[1], color[2], color[3]),
			Description = description,
		}
	end
end

local SLEEP: Opts = { Need = "sleep" }
local SHOWER: Opts = { Need = "shower" }
local HUNGRY: Opts = { Need = "hungry" }
local THIRSTY: Opts = { Need = "thirsty" }
local PLAY: Opts = { Need = "play" }

local bed = group("Schlafen", "Floor")
bed("furn_bed_basic", "Einfaches Bett", "Common", 120, { 5, 3, 8 }, { 120, 170, 240 }, "Bequem genug für süße Träume.", SLEEP)
bed("furn_nightstand", "Nachttisch", "Common", 70, { 2, 2.5, 2 }, { 196, 140, 90 }, "Platz für Buch und Brille.")
bed("furn_dresser", "Kommode", "Common", 140, { 5, 4, 2 }, { 240, 200, 160 }, "Drei Schubladen voller Socken.")
bed("furn_wardrobe", "Kleiderschrank", "Uncommon", 260, { 5, 8, 2.5 }, { 186, 128, 84 }, "Führt leider nicht in eine andere Welt.")
bed("furn_bed_double", "Doppelbett", "Uncommon", 340, { 8, 4, 8 }, { 240, 130, 130 }, "Genug Platz für dich und dein Tier.", SLEEP)
bed("furn_bed_bunk", "Etagenbett", "Rare", 520, { 5, 9, 8 }, { 90, 190, 150 }, "Wer schläft oben?", SLEEP)
bed("furn_bed_canopy", "Himmelbett", "UltraRare", 1400, { 8, 9, 9 }, { 180, 130, 230 }, "Schlafen wie im Schloss.", SLEEP)
bed("furn_bed_cloud", "Wolkenbett", "Legendary", 60, { 8, 5, 9 }, { 235, 244, 255 }, "So weich, dass man fast schwebt.", { Need = "sleep", Gems = true })

local bath = group("Bad", "Floor")
bath("furn_shower", "Dusche", "Common", 180, { 4, 8, 4 }, { 190, 230, 240 }, "Macht jedes Fell wieder sauber.", SHOWER)
bath("furn_towel_rack", "Handtuchhalter", "Common", 60, { 3, 4, 1 }, { 255, 150, 140 }, "Flauschige Handtücher, griffbereit.")
bath("furn_toilet", "Toilette", "Common", 110, { 2.5, 4, 3.5 }, { 245, 248, 250 }, "Bitte spülen!")
bath("furn_sink", "Waschbecken", "Common", 120, { 3, 4, 2 }, { 240, 246, 250 }, "Hände und Pfoten waschen.")
bath("furn_washer", "Waschmaschine", "Uncommon", 240, { 3, 4, 3 }, { 236, 240, 245 }, "Findet garantiert nur eine Socke wieder.")
bath("furn_bathtub", "Badewanne", "Uncommon", 320, { 4, 3, 7 }, { 250, 250, 252 }, "Mit extra viel Schaum.", SHOWER)
bath("furn_bathtub_royal", "Königliche Wanne", "UltraRare", 1250, { 5, 4.5, 8 }, { 250, 200, 90 }, "Goldene Füße, goldener Hahn.", SHOWER)

local kitchen = group("Küche", "Floor")
kitchen("furn_bar_stool", "Barhocker", "Common", 50, { 1.5, 3, 1.5 }, { 255, 122, 89 }, "Dreht sich. Natürlich dreht er sich.")
kitchen("furn_chair", "Stuhl", "Common", 45, { 2, 4, 2 }, { 206, 150, 96 }, "Vier Beine, eine Lehne, fertig.")
kitchen("furn_table_dining", "Esstisch", "Common", 160, { 7, 3.5, 4 }, { 206, 150, 96 }, "Hier trifft sich die ganze Familie.")
kitchen("furn_counter", "Küchenzeile", "Common", 130, { 4, 3.5, 3 }, { 120, 200, 190 }, "Arbeitsplatte mit viel Stauraum.")
kitchen("furn_stove", "Herd", "Uncommon", 230, { 3.5, 4, 3 }, { 228, 232, 238 }, "Vier Platten und ein Backofen.")
kitchen("furn_kitchen_sink", "Spüle", "Uncommon", 210, { 4, 4.5, 3 }, { 120, 200, 190 }, "Frisches Wasser direkt aus dem Hahn.", THIRSTY)
kitchen("furn_fridge", "Kühlschrank", "Uncommon", 380, { 3.5, 7.5, 3 }, { 120, 200, 230 }, "Immer für einen Mitternachtssnack gut.", HUNGRY)
kitchen("furn_smoothie_bar", "Smoothie-Bar", "Rare", 640, { 4, 5, 3 }, { 255, 160, 90 }, "Erdbeere, Mango oder beides?", THIRSTY)

local living = group("Wohnen", "Floor")
living("furn_coffee_table", "Couchtisch", "Common", 90, { 5, 1.5, 3 }, { 186, 128, 84 }, "Füße runter!")
living("furn_beanbag", "Sitzsack", "Common", 85, { 3.5, 2.5, 3.5 }, { 255, 183, 62 }, "Rein kommt man leicht.")
living("furn_armchair", "Sessel", "Common", 150, { 4, 3.5, 3.5 }, { 64, 178, 191 }, "Der beste Platz zum Lesen.")
living("furn_sofa", "Sofa", "Uncommon", 280, { 8, 3.5, 3.5 }, { 255, 122, 89 }, "Drei Kissen, null Sorgen.")
living("furn_bookshelf", "Bücherregal", "Uncommon", 220, { 5, 8, 1.5 }, { 160, 108, 70 }, "Voller Abenteuer.")
living("furn_desk", "Schreibtisch", "Uncommon", 260, { 6, 4.5, 3 }, { 240, 220, 190 }, "Mit Computer für die Hausaufgaben.")
living("furn_tv", "Fernseher", "Rare", 560, { 7, 5, 2 }, { 70, 60, 84 }, "Heute läuft die große Tiershow.")
living("furn_fireplace", "Kamin", "Rare", 780, { 7, 8, 2.5 }, { 190, 110, 90 }, "Knistert und leuchtet gemütlich.")
living("furn_piano", "Klavier", "UltraRare", 1600, { 7, 5, 3 }, { 60, 44, 60 }, "Für große und kleine Konzerte.")

local pets = group("Haustiere", "Floor")
pets("furn_bowl_food", "Futternapf", "Common", 60, { 2, 1, 2 }, { 240, 120, 100 }, "Immer gut gefüllt.", HUNGRY)
pets("furn_bowl_water", "Wassernapf", "Common", 60, { 2, 1, 2 }, { 90, 170, 240 }, "Frisches Wasser.", THIRSTY)
pets("furn_pet_basket", "Tierkörbchen", "Common", 100, { 4, 1.5, 4 }, { 214, 160, 110 }, "Weich gepolstert für kleine Pfoten.", SLEEP)
pets("furn_feeder", "Futterautomat", "Uncommon", 240, { 2, 4, 2 }, { 255, 183, 62 }, "Vergisst keine Mahlzeit.", HUNGRY)
pets("furn_pet_fountain", "Trinkbrunnen", "Uncommon", 230, { 2.5, 2.5, 2.5 }, { 190, 210, 225 }, "Plätschert den ganzen Tag.", THIRSTY)
pets("furn_pet_tunnel", "Spieltunnel", "Uncommon", 290, { 4, 4, 8 }, { 255, 130, 170 }, "Vorne rein, hinten raus.", PLAY)
pets("furn_pet_house", "Tierhütte", "Rare", 460, { 5, 5, 5 }, { 230, 90, 90 }, "Ein Haus im Haus.", SLEEP)
pets("furn_cat_tree", "Kletterbaum", "Rare", 540, { 4, 8, 4 }, { 226, 196, 160 }, "Klettern, kratzen, Aussicht genießen.", PLAY)
pets("furn_pet_spa", "Pflegestation", "Rare", 620, { 3.5, 5, 3.5 }, { 150, 220, 215 }, "Waschen, föhnen, glänzen.", SHOWER)

local decor = group("Deko", "Floor")
decor("furn_vase", "Blumenvase", "Common", 55, { 1.5, 3.5, 1.5 }, { 90, 150, 220 }, "Mit frischen Blumen.")
decor("furn_globe", "Globus", "Uncommon", 170, { 2.5, 4, 2.5 }, { 80, 170, 230 }, "Einmal um die ganze Welt.")
decor("furn_folding_screen", "Raumteiler", "Uncommon", 190, { 6, 7, 1 }, { 255, 200, 170 }, "Macht aus einem Zimmer zwei.")
decor("furn_trophy", "Pokal", "Rare", 450, { 2, 3.5, 2 }, { 255, 200, 70 }, "Für besondere Leistungen auf dem Sofa.")
decor("furn_snowglobe", "Riesen-Schneekugel", "Rare", 580, { 3, 3.5, 3 }, { 200, 230, 255 }, "Winter auf Knopfdruck.")
decor("furn_aquarium", "Aquarium", "UltraRare", 1100, { 6, 5.5, 2.5 }, { 60, 170, 230 }, "Bunte Fische, sanftes Licht.")
decor("furn_statue", "Goldene Pfote", "Legendary", 80, { 3, 7, 3 }, { 255, 200, 70 }, "Zeigt allen, wer Tiere liebt.", { Gems = true })

local plants = group("Pflanzen", "Floor")
plants("furn_cactus", "Kaktus", "Common", 45, { 2, 4, 2 }, { 90, 180, 110 }, "Nicht streicheln!")
plants("furn_flowerbox", "Blumenkasten", "Common", 60, { 4, 2.5, 1.5 }, { 196, 120, 80 }, "Tulpen in allen Farben.")
plants("furn_plant_monstera", "Monstera", "Common", 80, { 3, 5, 3 }, { 70, 160, 90 }, "Große Blätter, großer Auftritt.")
plants("furn_sunflower", "Sonnenblume", "Uncommon", 110, { 2, 6, 2 }, { 255, 200, 60 }, "Dreht sich immer zum Licht.")
plants("furn_bonsai", "Bonsai", "Uncommon", 180, { 3, 3.5, 2 }, { 110, 180, 90 }, "Kleiner Baum, viel Geduld.")
plants("furn_tree_lemon", "Zitronenbaum", "Rare", 360, { 4, 8, 4 }, { 255, 224, 70 }, "Für Limonade aus eigenem Anbau.")
plants("furn_palm", "Zimmerpalme", "Rare", 390, { 6, 9, 6 }, { 80, 180, 100 }, "Urlaub für zu Hause.")

local light = group("Licht", "Floor")
light("furn_lamp_lantern", "Laterne", "Common", 65, { 2, 3, 2 }, { 255, 190, 100 }, "Warmes Kerzenlicht.")
light("furn_lamp_floor", "Stehlampe", "Common", 95, { 2, 7, 2 }, { 255, 226, 170 }, "Macht jede Ecke gemütlich.")
light("furn_lamp_mushroom", "Pilzlampe", "Uncommon", 210, { 3, 4, 3 }, { 255, 110, 110 }, "Leuchtet wie im Zauberwald.")
light("furn_lamp_lava", "Lavalampe", "Uncommon", 230, { 1.5, 4, 1.5 }, { 255, 90, 190 }, "Blubb.")
light("furn_lamp_arc", "Bogenlampe", "Rare", 420, { 5, 8, 2 }, { 255, 240, 210 }, "Schwungvoll beleuchtet.")
light("furn_lamp_candelabra", "Kerzenleuchter", "Rare", 480, { 3, 6, 1.5 }, { 250, 200, 90 }, "Fünf Flammen, viel Stimmung.")
light("furn_lamp_moon", "Mondlampe", "UltraRare", 980, { 3.5, 5, 3.5 }, { 240, 240, 255 }, "Ein Stück Nachthimmel im Zimmer.")

local wall = group("Wand", "Wall")
wall("furn_wall_clock", "Wanduhr", "Common", 60, { 2.5, 2.5, 0.5 }, { 255, 122, 89 }, "Tick, tack.")
wall("furn_wall_painting", "Landschaftsbild", "Common", 75, { 4, 3, 0.5 }, { 120, 200, 240 }, "Hügel, Sonne, blauer Himmel.")
wall("furn_wall_shelf", "Wandregal", "Common", 80, { 4, 2.5, 1.5 }, { 196, 140, 90 }, "Für kleine Schätze.")
wall("furn_wall_board", "Pinnwand", "Common", 90, { 5, 4, 0.5 }, { 220, 175, 120 }, "Zettel, Fotos, Ideen.")
wall("furn_wall_window", "Fenster", "Uncommon", 150, { 5, 5, 0.5 }, { 170, 220, 250 }, "Immer schönes Wetter.")
wall("furn_wall_lamp", "Wandlampe", "Uncommon", 140, { 1.5, 2.5, 1.5 }, { 255, 214, 140 }, "Sanftes Licht an der Wand.")
wall("furn_wall_garland", "Wimpelkette", "Uncommon", 120, { 7, 2, 0.5 }, { 255, 122, 89 }, "Jeden Tag ein kleines Fest.")
wall("furn_wall_mirror", "Spiegel", "Uncommon", 180, { 3, 5, 0.5 }, { 250, 200, 90 }, "Wer ist das süßeste Tier im Land?")
wall("furn_wall_neon", "Neon-Pfote", "UltraRare", 900, { 4, 4, 0.5 }, { 90, 235, 255 }, "Leuchtet die ganze Nacht.")

local rug = group("Teppiche", "Rug")
rug("furn_rug_runner", "Läufer", "Common", 70, { 4, 0.2, 12 }, { 190, 90, 90 }, "Für den großen Auftritt im Flur.")
rug("furn_rug_round", "Runder Teppich", "Common", 90, { 8, 0.2, 8 }, { 64, 178, 191 }, "Rund und bunt.")
rug("furn_rug_stripes", "Streifenteppich", "Common", 95, { 9, 0.2, 6 }, { 255, 183, 62 }, "Streifen gehen immer.")
rug("furn_rug_fluffy", "Flauschteppich", "Uncommon", 190, { 7, 0.4, 7 }, { 250, 245, 238 }, "Barfuß noch schöner.")
rug("furn_rug_paw", "Pfotenteppich", "Rare", 350, { 8, 0.2, 8 }, { 255, 150, 170 }, "Der Liebling aller Tierfreunde.")
rug("furn_rug_rainbow", "Regenbogenteppich", "Rare", 420, { 10, 0.2, 6 }, { 150, 110, 240 }, "Alle Farben auf einmal.")

local play = group("Spielzimmer", "Floor")
play("furn_toy_chest", "Spielzeugkiste", "Common", 110, { 4, 3, 2.5 }, { 90, 150, 230 }, "Aufräumen leicht gemacht.")
play("furn_train", "Spielzeugeisenbahn", "Uncommon", 320, { 6, 1.5, 6 }, { 230, 80, 80 }, "Nächster Halt: Sofa.", PLAY)
play("furn_tent", "Spielzelt", "Uncommon", 340, { 6, 8, 6 }, { 255, 236, 206 }, "Dein geheimes Lager.", PLAY)
play("furn_trampoline", "Trampolin", "Rare", 590, { 7, 3, 7 }, { 70, 130, 240 }, "Hoch, höher, am höchsten.", PLAY)
play("furn_ball_pit", "Bällebad", "Rare", 720, { 7, 3, 7 }, { 255, 122, 89 }, "Wer findet den goldenen Ball?", PLAY)
play("furn_slide", "Rutsche", "Rare", 760, { 4, 7, 9 }, { 255, 200, 60 }, "Wusch! Und gleich nochmal.", PLAY)
play("furn_arcade", "Spielautomat", "UltraRare", 1350, { 3, 7, 3 }, { 150, 90, 240 }, "Schlag den Highscore!", PLAY)

return Furniture
