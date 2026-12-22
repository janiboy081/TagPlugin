--!strict
-- Wall paints and floors. Ids are saved: never rename. A bought theme is owned forever
-- (data.Flags["theme_" .. id]) and can be used in every house. Price 0 = everybody has it.
export type Theme = {
	Name: string,
	Kind: string, -- "Wall" | "Floor"
	Price: number,
	Currency: string,
	Color: Color3,
	Material: Enum.Material,
	Accent: Color3?, -- lower wall panel
	Order: number,
}

local Themes: { [string]: Theme } = {}
local order = 0

local function add(kind: string, id: string, name: string, price: number, rgb: { number }, material: Enum.Material, accent: { number }?, gems: boolean?)
	order += 1
	Themes[id] = {
		Name = name,
		Kind = kind,
		Price = price,
		Currency = if gems then "Gems" else "Cash",
		Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3]),
		Material = material,
		Accent = if accent then Color3.fromRGB(accent[1], accent[2], accent[3]) else nil,
		Order = order,
	}
end

local M = Enum.Material
add("Wall", "wall_cream", "Vanille", 0, { 255, 244, 222 }, M.SmoothPlastic)
add("Wall", "wall_mint", "Minze", 100, { 200, 238, 222 }, M.SmoothPlastic, { 250, 252, 250 })
add("Wall", "wall_sky", "Himmelblau", 100, { 190, 224, 248 }, M.SmoothPlastic, { 250, 252, 255 })
add("Wall", "wall_rose", "Rosenblüte", 100, { 252, 208, 214 }, M.SmoothPlastic, { 255, 250, 248 })
add("Wall", "wall_lavender", "Lavendel", 150, { 220, 208, 246 }, M.SmoothPlastic, { 176, 156, 220 })
add("Wall", "wall_sunny", "Sonnengelb", 150, { 255, 224, 140 }, M.SmoothPlastic, { 255, 250, 235 })
add("Wall", "wall_wood", "Holzhütte", 250, { 206, 158, 108 }, M.WoodPlanks)
add("Wall", "wall_brick", "Backstein", 300, { 196, 116, 94 }, M.Brick)
add("Wall", "wall_stone", "Schlossmauer", 450, { 176, 176, 188 }, M.Cobblestone)
add("Wall", "wall_night", "Mitternacht", 600, { 62, 60, 110 }, M.SmoothPlastic, { 98, 92, 170 })
add("Wall", "wall_marble", "Marmor", 25, { 240, 240, 246 }, M.Marble, { 240, 196, 96 }, true)

add("Floor", "floor_oak", "Eichendielen", 0, { 212, 164, 112 }, M.WoodPlanks)
add("Floor", "floor_birch", "Helle Birke", 100, { 236, 212, 174 }, M.WoodPlanks)
add("Floor", "floor_walnut", "Dunkler Nussbaum", 120, { 122, 82, 58 }, M.WoodPlanks)
add("Floor", "floor_tiles", "Weiße Fliesen", 150, { 236, 240, 244 }, M.CeramicTiles)
add("Floor", "floor_terracotta", "Terrakotta", 180, { 214, 128, 92 }, M.CeramicTiles)
add("Floor", "floor_carpet_grey", "Kuschelteppich Grau", 200, { 176, 176, 190 }, M.Fabric)
add("Floor", "floor_carpet_pink", "Kuschelteppich Rosa", 200, { 246, 178, 196 }, M.Fabric)
add("Floor", "floor_grass", "Wiese", 350, { 116, 196, 96 }, M.Grass)
add("Floor", "floor_stone", "Steinplatten", 350, { 150, 150, 164 }, M.Slate)
add("Floor", "floor_sand", "Strandsand", 400, { 240, 218, 164 }, M.Sand)
add("Floor", "floor_marble", "Marmor", 25, { 244, 240, 236 }, M.Marble, nil, true)

local HouseThemes = {
	Themes = Themes,
	Default = { Wall = "wall_cream", Floor = "floor_oak" } :: { [string]: string },
	FurnitureGroups = { "Schlafen", "Bad", "Küche", "Wohnen", "Haustiere", "Deko", "Pflanzen", "Licht", "Wand", "Teppiche", "Spielzimmer" },
	GroupIcons = {
		Schlafen = "🛏️",
		Bad = "🛁",
		["Küche"] = "🍳",
		Wohnen = "🛋️",
		Haustiere = "🐾",
		Deko = "🏺",
		Pflanzen = "🪴",
		Licht = "💡",
		Wand = "🖼️",
		Teppiche = "🟣",
		Spielzimmer = "🎠",
	} :: { [string]: string },
}

function HouseThemes.FlagKey(themeId: string): string
	return "theme_" .. themeId
end

function HouseThemes.List(kind: string): { string }
	local out: { string } = {}
	for id, theme in Themes do
		if theme.Kind == kind then
			table.insert(out, id)
		end
	end
	table.sort(out, function(a, b)
		return Themes[a].Order < Themes[b].Order
	end)
	return out
end

return HouseThemes
