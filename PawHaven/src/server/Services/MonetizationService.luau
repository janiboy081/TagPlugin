--!strict
--[[
	Robux purchases (Config/Products) and the Gems -> Cash exchange.

	Receipts: the reward and data.Receipts[PurchaseId] are written in the same step, and PurchaseGranted is only
	returned after both are stored. If saving fails, Roblox calls ProcessReceipt again: the receipt is found, nothing
	is granted twice, only the save is repeated.
]]
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Net = require(ReplicatedStorage.Shared.Net)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local NotifyService = require(script.Parent.NotifyService)
local RewardService = require(script.Parent.RewardService)

local MAX_RECEIPTS = 200
-- Roblox may repeat an unanswered receipt weeks later, so young receipts are always kept.
local RECEIPT_MIN_AGE = 90 * 86400

local MonetizationService = {}
local passes: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- Game passes -------------------------------------------------------------------------------------

function MonetizationService.HasPass(player: Player, key: string): boolean
	local owned = passes[player]
	return owned ~= nil and owned[key] == true
end

-- Product of one numeric field over all owned passes (1 without passes).
function MonetizationService.Multiplier(player: Player, field: "PaycheckMultiplier" | "DailyMultiplier"): number
	local result = 1
	for key, pass in Products.Passes do
		local value = (pass :: any)[field]
		if value and MonetizationService.HasPass(player, key) then
			result *= value
		end
	end
	return result
end

local function setPass(player: Player, key: string)
	local owned = passes[player] or {}
	passes[player] = owned
	owned[key] = true
	player:SetAttribute("Pass_" .. key, true) -- read by the Premium menu
end

local function loadPasses(player: Player)
	for key, pass in Products.Passes do
		if pass.GamePassId ~= 0 then
			for attempt = 1, 3 do
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.GamePassId)
				end)
				if ok then
					if owns then
						setPass(player, key)
					end
					break
				elseif attempt == 3 then
					warn(`[Monetization] pass check {key} for {player.UserId} failed: {owns}`)
				end
				if attempt < 3 then
					task.wait(2 * attempt)
				end
			end
		end
	end
end

-- Developer products ------------------------------------------------------------------------------

local function pruneReceipts(receipts: { [string]: number })
	local ids: { string } = {}
	for id in receipts do
		table.insert(ids, id)
	end
	if #ids <= MAX_RECEIPTS then
		return
	end
	table.sort(ids, function(a, b)
		return receipts[a] < receipts[b]
	end)
	for i = 1, #ids - MAX_RECEIPTS do
		if os.time() - receipts[ids[i]] > RECEIPT_MIN_AGE then
			receipts[ids[i]] = nil
		end
	end
end

local function findProduct(productId: number): Products.Product?
	for _, product in Products.Products do
		if product.ProductId ~= 0 and product.ProductId == productId then
			return product
		end
	end
	return nil
end

function MonetizationService._processReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local NotYet = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return NotYet
	end
	local product = findProduct(info.ProductId)
	if not product then
		warn(`[Monetization] unknown product {info.ProductId} bought by {info.PlayerId}`)
		return NotYet
	end
	local data = DataService.WaitFor(player)
	if not data then
		return NotYet
	end
	local purchaseId = tostring(info.PurchaseId)
	-- No yield from here until the receipt and the reward are both in the data.
	if not data.Receipts[purchaseId] then
		data.Receipts[purchaseId] = os.time()
		pruneReceipts(data.Receipts)
		local list = RewardService.Grant(player, product.Reward, "robux")
		NotifyService.Send(player, `Danke für deinen Kauf! Du erhältst {table.concat(list, ", ")}.`, "reward")
	end
	if not DataService.SaveNow(player) then
		return NotYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Gems buy eggs and gifts with random content. Where paid random items are restricted, Gems are not sold for Robux.
local function mayBuyCurrency(player: Player): (boolean, string?)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if not ok then
		return false, "Der Robux-Shop ist gerade nicht erreichbar. Versuche es gleich nochmal."
	elseif info.ArePaidRandomItemsRestricted then
		return false, "Dieses Angebot ist in deiner Region leider nicht verfügbar."
	end
	return true, nil
end

local function prompt(player: Player, key: string): (boolean, any)
	local product, pass = Products.Products[key], Products.Passes[key]
	if not product and not pass then
		return false, "Dieses Angebot gibt es nicht."
	end
	if (if product then product.ProductId else pass.GamePassId) == 0 then
		return false, "Bald verfügbar!"
	end
	if product then
		local allowed, message = mayBuyCurrency(player)
		if not allowed then
			return false, message
		end
		MarketplaceService:PromptProductPurchase(player, product.ProductId)
	else
		if MonetizationService.HasPass(player, key) then
			return false, "Das besitzt du schon."
		end
		MarketplaceService:PromptGamePassPurchase(player, pass.GamePassId)
	end
	return true
end

-- Gem exchange ------------------------------------------------------------------------------------

local function exchange(player: Player, id: string): (boolean, any)
	for _, package in Economy.Exchange do
		if package.Id == id then
			if not EconomyService.TrySpend(player, "Gems", package.Gems, "exchange") then
				return false, "Dafür hast du nicht genug Gems."
			end
			EconomyService.Add(player, "Cash", package.Cash, "exchange")
			return true, { Gems = package.Gems, Cash = package.Cash }
		end
	end
	return false, "Dieses Angebot gibt es nicht."
end

function MonetizationService.Init()
	Net.OnFunction("Premium_Prompt", prompt)
	Net.OnFunction("Gems_Exchange", exchange)
	MarketplaceService.ProcessReceipt = MonetizationService._processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		for key, pass in Products.Passes do
			if bought and pass.GamePassId ~= 0 and pass.GamePassId == passId then
				setPass(player, key)
				NotifyService.Send(player, `{pass.Name} ist jetzt aktiv. Danke!`, "reward")
			end
		end
	end)
	DataService.PlayerLoaded:Connect(function(player: Player)
		task.spawn(loadPasses, player)
	end)
end

return MonetizationService
