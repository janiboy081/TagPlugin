--!strict
-- Server side: ShopService, DailyRewardService, GiftService, CodeService, MonetizationService.
local Check = require(script.Parent.Parent.Util.Check)

return {
	-- (catalogId, count) -> ok, { Id, Count, Price, Currency } | message. The only way to buy with Cash or Gems.
	Shop_Buy = { Kind = "Function", Args = { Check.id, Check.integer(1, 99) }, Rate = 4 },
	-- () -> ok, { Day, Streak, Rewards: {string} } | message
	Daily_Claim = { Kind = "Function", Args = {}, Rate = 1 },
	-- (index in Economy.PlaytimeRewards) -> ok, { Rewards: {string} } | message
	Daily_Playtime = { Kind = "Function", Args = { Check.integer(1, 20) }, Rate = 3 },
	-- (giftItemId) -> ok, {string} (plain-text list of the content) | message
	Gift_Open = { Kind = "Function", Args = { Check.id }, Rate = 3 },
	-- (code) -> ok, { Rewards: {string} } | message
	Code_Redeem = { Kind = "Function", Args = { Check.string(40) }, Rate = 1 },
	-- (exchangeId) -> ok, { Gems, Cash } | message
	Gems_Exchange = { Kind = "Function", Args = { Check.id }, Rate = 2 },
	-- (key in Products.Products or Products.Passes): opens the Robux prompt -> ok, message?
	Premium_Prompt = { Kind = "Function", Args = { Check.id }, Rate = 1 },
}
