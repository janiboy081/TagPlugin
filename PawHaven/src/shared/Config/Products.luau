--!strict
--[[
	Robux offers. Create the developer products / game passes on create.roblox.com and enter their ids here.
	ProductId / GamePassId 0 = not set up yet: shown as "Bald verfügbar" and never prompted.
	The Robux price is defined on the website and read by the client at runtime.
	Never reuse a key or change what an existing ProductId grants to something smaller.
]]
local Economy = require(script.Parent.Economy)

export type Product = {
	Name: string,
	Icon: string,
	ProductId: number,
	Order: number,
	Reward: Economy.Reward,
	Badge: string?,
}
export type Pass = {
	Name: string,
	Icon: string,
	GamePassId: number,
	Order: number,
	Description: string,
	PaycheckMultiplier: number?,
	DailyMultiplier: number?, -- Cash and Gems of the daily login reward
}

local Products = {}

Products.Products = {
	gems_pouch = { Name = "Gem-Beutel", Icon = "👝", ProductId = 0, Order = 1, Reward = { Gems = 80 } },
	gems_box = { Name = "Gem-Kiste", Icon = "📦", ProductId = 0, Order = 2, Reward = { Gems = 220 }, Badge = "+10 %" },
	gems_chest = { Name = "Gem-Truhe", Icon = "🧰", ProductId = 0, Order = 3, Reward = { Gems = 600 }, Badge = "+20 %" },
	gems_vault = { Name = "Gem-Tresor", Icon = "🏦", ProductId = 0, Order = 4, Reward = { Gems = 1600 }, Badge = "+30 %" },
} :: { [string]: Product }

Products.Passes = {
	pass_paycheck = {
		Name = "Doppeltes Taschengeld", Icon = "💼", GamePassId = 0, Order = 1, PaycheckMultiplier = 2,
		Description = "Dein regelmäßiges Taschengeld ist dauerhaft doppelt so hoch.",
	},
	pass_daily = {
		Name = "Glückskalender", Icon = "🍀", GamePassId = 0, Order = 2, DailyMultiplier = 1.5,
		Description = "50 % mehr Cash und Gems aus der täglichen Belohnung.",
	},
} :: { [string]: Pass }

return Products
