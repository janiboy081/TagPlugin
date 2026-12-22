--!strict
-- Opens gifts from the inventory. The server rolls; the client only learns the result.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net)
local Weighted = require(ReplicatedStorage.Shared.Util.Weighted)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local RewardService = require(script.Parent.RewardService)

local rng = Random.new()

local GiftService = {}

function GiftService.Open(player: Player, giftId: string): (boolean, any)
	local loot = Economy.Gifts[giftId]
	if not loot then
		return false, "Das kann man nicht öffnen."
	end
	if not InventoryService.TryRemove(player, giftId, 1) then
		return false, "Du hast kein solches Geschenk."
	end
	local pick = Weighted.Pick(loot :: any, rng)
	for _, entry in loot do
		if entry.Id == pick then
			DataService.AddStat(player, "GiftsOpened", 1)
			return true,
				{
					Rewards = RewardService.Grant(player, entry.Reward, "gift"),
					Chance = entry.Weight / Weighted.Total(loot :: any),
				}
		end
	end
	error("unreachable")
end

function GiftService.Init()
	Net.OnFunction("Gift_Open", GiftService.Open)
end

return GiftService
