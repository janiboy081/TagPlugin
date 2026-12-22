--!strict
-- Rules of the trading system plus the value estimate behind the "uneven trade" warning.
-- The estimate is only a hint for the players; it never blocks a trade.
local Catalog = require(script.Parent.Catalog)
local PetMath = require(script.Parent.Parent.PetMath)

export type TradeItem = {
	Type: string, -- "Pet" | "Item"
	Id: string,
	Uid: string?, -- pets only
	Kind: string?,
	Level: number?,
	Age: number?,
	Name: string?, -- custom pet name
	Rarity: string,
	Count: number, -- always 1 for pets
}

-- One line of the conversation. Id: catalog id (Add, Remove, Wish) or phrase id (Say).
export type LogLine = { Number: number, Mine: boolean, Kind: string, Id: string?, Count: number? }

local TradeRules = {
	MaxSlots = 18, -- per side; one slot = one pet or one item stack
	MaxStack = 9999, -- same limit as InventoryService
	RequestLifetime = 20,
	RequestCooldown = 15, -- per target, counted from the last request
	MaxIncoming = 5, -- open requests a player can have at the same time
	MinPlaytime = 300, -- seconds in the game before a new account may trade
	ChangeLock = 3, -- after every change nobody can accept for this long
	ConfirmDelay = 5, -- reading time on the final screen
	InactivityTimeout = 120,
	HistoryLimit = 50,
	NearbyDistance = 60, -- studs; only used to group the player list

	UnevenRatio = 2,
	VeryUnevenRatio = 4,
	UnevenMinimum = 250, -- do not warn about small change

	LogLimit = 30, -- lines of the conversation that both players see during a trade
	AlbumLimit = 12, -- entries per page of the trade album
	-- Pages of the album: own pets (uids) that may be offered, and species the player is looking for
	AlbumPages = {
		{ Id = "Offer", Name = "Biete ich an", Icon = "🤝", Species = false },
		{ Id = "Maybe", Name = "Vielleicht", Icon = "🤔", Species = false },
		{ Id = "Want", Name = "Suche ich", Icon = "🔍", Species = true },
	},
	-- Only fixed sentences: safe for children and understood without a text filter.
	Phrases = {
		{ Id = "hello", Text = "Hallo! 👋" },
		{ Id = "more", Text = "Kannst du noch etwas dazulegen?" },
		{ Id = "less", Text = "Das ist mir zu viel." },
		{ Id = "think", Text = "Moment, ich überlege." },
		{ Id = "fair", Text = "Das finde ich fair! 👍" },
		{ Id = "no", Text = "Nein, danke." },
	},

	-- Items that stay with their owner. The starter egg would make throw-away accounts profitable.
	Untradeable = { egg_starter = true } :: { [string]: boolean },
}

local RARITY_VALUE: { [string]: number } = { Common = 100, Uncommon = 300, Rare = 900, UltraRare = 2700, Legendary = 9000 }
-- four pets go into a Neon, sixteen into a Mega, and somebody had to raise all of them
local KIND_FACTOR: { [string]: number } = { Normal = 1, Neon = 5.5, Mega = 26 }
local GEM_VALUE = 40

function TradeRules.IsTradeableItem(id: string): boolean
	return Catalog.IsStackable(id) and not TradeRules.Untradeable[id]
end

function TradeRules.Phrase(id: string): string?
	for _, phrase in TradeRules.Phrases do
		if phrase.Id == id then
			return phrase.Text
		end
	end
	return nil
end

-- Things a player may wish for: species of pets and tradeable items.
function TradeRules.CanWish(id: string): boolean
	local entry = Catalog.Get(id)
	return entry ~= nil and (entry.Category == "Pet" or TradeRules.IsTradeableItem(id))
end

function TradeRules.Value(item: TradeItem): number
	local rarity = RARITY_VALUE[item.Rarity] or RARITY_VALUE.Common
	if item.Type == "Pet" then
		local grown = ((item.Level or 1) - 1) / (PetMath.MAX_LEVEL - 1)
		return math.floor(rarity * (KIND_FACTOR[item.Kind or "Normal"] or 1) * (1 + 0.35 * grown))
	end
	local entry = Catalog.Get(item.Id)
	local each = if entry and entry.Price
		then entry.Price * (if entry.Currency == "Gems" then GEM_VALUE else 1)
		else rarity / 2
	return math.floor(each * item.Count)
end

function TradeRules.TotalValue(items: { TradeItem }): number
	local total = 0
	for _, item in items do
		total += TradeRules.Value(item)
	end
	return total
end

-- 0 = fine, 1 = uneven, 2 = very uneven, seen from the side that gives `give` and gets `receive`.
-- Only the side that loses value is warned.
function TradeRules.UnevenLevel(give: number, receive: number): number
	if give - receive < TradeRules.UnevenMinimum then
		return 0
	elseif give >= receive * TradeRules.VeryUnevenRatio then
		return 2
	elseif give >= receive * TradeRules.UnevenRatio then
		return 1
	end
	return 0
end

return TradeRules
