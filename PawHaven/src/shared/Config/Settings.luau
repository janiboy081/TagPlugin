--!strict
-- Everything a player may change in data.Settings, plus the rules for fast travel on the map.
-- Defaults for saved data live in DataTemplate; Default here is the fallback for missing or broken values.
local Roles = require(script.Parent.Roles)

export type Option = { Id: string, Text: string }
export type Def = {
	Category: string, -- Id in Settings.Categories
	Kind: "Number" | "Boolean" | "Choice",
	Name: string,
	Icon: string,
	Hint: string,
	Default: any, -- nil: not chosen yet
	Options: { Option }?, -- only for Choice
}

local Settings = {}

local roleOptions: { Option } = {}
for _, id in Roles.Order do
	table.insert(roleOptions, { Id = id, Text = Roles.Info[id].Name })
end

Settings.Categories = {
	{ Id = "General", Text = "🏡 Allgemein" },
	{ Id = "Game", Text = "🎮 Spiel" },
	{ Id = "Social", Text = "🤝 Handeln" },
	{ Id = "Graphics", Text = "🖼️ Grafik" },
}

-- Numbers are always 0..1.
Settings.Defs = {
	Music = { Category = "General", Kind = "Number", Name = "Musik", Icon = "🎵", Hint = "Lautstärke der Hintergrundmusik", Default = 0.5 },
	Sfx = { Category = "General", Kind = "Number", Name = "Geräusche", Icon = "🔔", Hint = "Klicks, Belohnungen und Effekte", Default = 0.8 },
	ShowOtherPets = { Category = "Graphics", Kind = "Boolean", Name = "Andere Tiere zeigen", Icon = "🐾", Hint = "Tiere anderer Spieler anzeigen", Default = true },
	LowDetail = { Category = "Graphics", Kind = "Boolean", Name = "Einfache Grafik", Icon = "⚡", Hint = "Läuft flüssiger auf älteren Geräten", Default = false },
	AutoDetail = { Category = "Graphics", Kind = "Boolean", Name = "Grafik automatisch", Icon = "📱", Hint = "Schaltet Effekte aus, wenn das Spiel ruckelt", Default = true },
	NameTags = { Category = "Graphics", Kind = "Boolean", Name = "Namen anzeigen", Icon = "🏷️", Hint = "Name und Level über den Spielern", Default = true },
	ItemTips = { Category = "Game", Kind = "Boolean", Name = "Info beim Zeigen", Icon = "💡", Hint = "Karte im Rucksack, wenn die Maus auf etwas zeigt", Default = true },
	NeedRewards = { Category = "Game", Kind = "Boolean", Name = "Belohnung anzeigen", Icon = "💵", Hint = "Zeigt an den Bedürfnissen, was es dafür gibt", Default = true },
	JournalNews = { Category = "Game", Kind = "Boolean", Name = "Sammelbuch-Meldung", Icon = "📖", Hint = "Großes Bild, wenn du eine neue Tierart bekommst", Default = true },
	TradeSuggestions = { Category = "Social", Kind = "Boolean", Name = "Wünsche beim Handeln", Icon = "💬", Hint = "Der andere darf dir sagen, was er gern hätte", Default = true },
	TradeRequests = {
		Category = "Social", Kind = "Choice", Name = "Handelsanfragen", Icon = "🤝", Hint = "Wer darf dir Anfragen schicken?", Default = "Everyone",
		Options = { { Id = "Everyone", Text = "Alle" }, { Id = "Friends", Text = "Freunde" }, { Id = "Nobody", Text = "Niemand" } },
	},
	Role = { Category = "General", Kind = "Choice", Name = "Deine Rolle", Icon = "🎭", Hint = "Nur Kinder haben eigene Bedürfnisse", Default = nil, Options = roleOptions },
} :: { [string]: Def }

Settings.Travel = {
	Cost = 25, -- Cash
	Cooldown = 20, -- seconds
}

-- Cleaned value, or nil if key or value is not allowed.
function Settings.Validate(key: string, value: any): any
	local def = Settings.Defs[key]
	if not def then
		return nil
	end
	if def.Kind == "Number" then
		if type(value) ~= "number" or value ~= value then
			return nil
		end
		return math.floor(math.clamp(value, 0, 1) * 100 + 0.5) / 100
	elseif def.Kind == "Boolean" then
		if type(value) ~= "boolean" then
			return nil
		end
		return value
	end
	for _, option in def.Options or {} do
		if option.Id == value then
			return value
		end
	end
	return nil
end

-- Reads a value from data.Settings and falls back to the default.
function Settings.Read(saved: { [string]: any }?, key: string): any
	local value = Settings.Validate(key, if saved then saved[key] else nil)
	if value == nil then
		return Settings.Defs[key].Default
	end
	return value
end

return Settings
