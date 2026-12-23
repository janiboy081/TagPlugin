--!strict
-- Shop_Buy(id, count) is the only purchase path for everything in the Catalog. Price, currency and category come
-- from the config on the server; the client only names what it wants.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net)
local Bus = require(script.Parent.Parent.Bus)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)

local ShopService = {}

local function grant(player: Player, entry: Catalog.Entry, count: number): boolean
	if Catalog.IsStackable(entry.Id) then
		return InventoryService.Add(player, entry.Id, count)
	elseif entry.Category == "Pet" then
		return (require :: any)((script.Parent :: any).PetService).Create(player, entry.Id, { Origin = "shop" }) ~= nil
	elseif entry.Category == "Vehicle" then
		return (require :: any)((script.Parent :: any).VehicleService).Grant(player, entry.Id) ~= nil
	elseif entry.Category == "House" then
		return (require :: any)((script.Parent :: any).HousingService).GrantHouse(player, entry.Id) == true
	end
	return false
end

function ShopService.Buy(player: Player, id: string, count: number): (boolean, any)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	local entry = Catalog.Get(id)
	if not entry or not entry.Price then
		return false, "Das ist nicht zu verkaufen."
	end
	if count < 1 or count > Economy.MAX_BUY or count % 1 ~= 0 then
		return false, "Diese Menge geht leider nicht."
	end
	if Catalog.IsStackable(id) then
		if InventoryService.Count(player, id) + count > Economy.MAX_STACK then
			return false, "Davon passt nichts mehr in deinen Rucksack."
		end
	elseif count ~= 1 then
		return false, "Davon kannst du nur eins auf einmal kaufen."
	end
	if entry.Category == "House" and data.Houses[id] then
		return false, "Dieses Haus gehört dir schon."
	end

	local currency = entry.Currency :: EconomyService.Currency
	local total = entry.Price * count
	if not EconomyService.TrySpend(player, currency, total, "shop") then
		return false, `Dafür hast du nicht genug {currency}.`
	end
	local ok, granted = pcall(grant, player, entry, count)
	if not ok or not granted then
		if not ok then
			warn(`[Shop] granting {id} failed: {granted}`)
		end
		if EconomyService.Add(player, currency, total, "refund") and currency == "Cash" then
			DataService.AddStat(player, "CashEarned", -total) -- a refund is not income
		end
		return false, "Der Kauf hat nicht geklappt. Du hast dein Geld zurück."
	end
	Bus.Fire("Purchased", player, {
		Id = id,
		Category = entry.Category,
		Count = count,
		Price = total,
		Currency = currency,
	})
	return true, { Id = id, Count = count, Price = total, Currency = currency }
end

function ShopService.Init()
	Net.OnFunction("Shop_Buy", ShopService.Buy)
end

return ShopService
