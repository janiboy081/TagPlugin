--!strict
--[[
	TradeGoods - reads offers from live player data and moves goods in and out of it.
	Nothing in here yields, so callers can combine calls into one atomic step.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Parent.Services

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local PetMath = require(ReplicatedStorage.Shared.PetMath)
local PetRules = require(ReplicatedStorage.Shared.PetRules)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local TradeRules = require(ReplicatedStorage.Shared.Config.TradeRules)
local Types = require(ReplicatedStorage.Shared.Types)
local DataService = require(Services.DataService)

export type Slot = { Type: "Pet" | "Item", Id: string, Count: number } -- Id: pet uid or catalog id
-- Storable copy of real goods
export type Goods = { Pets: { [string]: Types.PetData }, Items: { [string]: number } }
type PlayerData = Types.PlayerData

local TradeGoods = {}

-- Lazy: PetService sits below us but may itself look at trades some day.
local function petService(): any
	local module = Services:FindFirstChild("PetService")
	if not module then
		return nil
	end
	local ok, service = pcall(function(): any
		return (require :: any)(module)
	end)
	return if ok then service else nil -- the direct changes below keep trades correct without it
end

-- Locked pets cannot be released, fused, equipped, renamed or marked as favourite.
function TradeGoods.SetLocked(player: Player, uid: string, locked: boolean)
	local service = petService()
	if service then
		service.SetLocked(player, uid, locked)
	end
end

function TradeGoods.IsLocked(player: Player, uid: string): boolean
	local service = petService()
	return service ~= nil and service.IsLocked(player, uid) == true
end

-- nil if the pet can be given away, otherwise the reason. Ignores the lock, which is our own while it is offered.
function TradeGoods.PetProblem(data: PlayerData, uid: string): string?
	local pet = data.Pets[uid]
	if not pet or not Catalog.Get(pet.Id) then
		return "Dieses Haustier gehört dir nicht."
	elseif pet.Favorite then
		return "Favoriten sind vor dem Tauschen geschützt."
	end
	return nil
end

function TradeGoods.Describe(data: PlayerData, slot: Slot): TradeRules.TradeItem
	if slot.Type == "Pet" then
		local pet = data.Pets[slot.Id]
		return {
			Type = "Pet",
			Uid = pet.Uid,
			Id = pet.Id,
			Kind = pet.Kind,
			Level = PetMath.Level(pet.Xp),
			Age = PetMath.Age(pet.Xp),
			Name = pet.Name,
			Rarity = (Catalog.Get(pet.Id) :: Catalog.Entry).Rarity,
			Count = 1,
		}
	end
	return { Type = "Item", Id = slot.Id, Rarity = (Catalog.Get(slot.Id) :: Catalog.Entry).Rarity, Count = slot.Count }
end

-- Exact copies of the offered goods, or nil if anything is no longer available.
function TradeGoods.Collect(data: PlayerData, offer: { Slot }): Goods?
	local goods: Goods = { Pets = {}, Items = {} }
	for _, slot in offer do
		if slot.Type == "Pet" then
			if goods.Pets[slot.Id] or TradeGoods.PetProblem(data, slot.Id) then
				return nil
			end
			goods.Pets[slot.Id] = TableUtil.DeepCopy(data.Pets[slot.Id])
		else
			if goods.Items[slot.Id] or not TradeRules.IsTradeableItem(slot.Id) then
				return nil
			elseif slot.Count < 1 or slot.Count % 1 ~= 0 or (data.Inventory[slot.Id] or 0) < slot.Count then
				return nil
			end
			goods.Items[slot.Id] = slot.Count
		end
	end
	return goods
end

-- Can `data` hold `receive` after `give` has left?
function TradeGoods.HasRoom(data: PlayerData, give: Goods, receive: Goods): boolean
	for id, count in receive.Items do
		if (data.Inventory[id] or 0) - (give.Items[id] or 0) + count > TradeRules.MaxStack then
			return false
		end
	end
	for uid in receive.Pets do
		if data.Pets[uid] then
			return false -- the same uid on both sides can only be a duplicate from somewhere else
		end
	end
	local extra = TableUtil.Count(receive.Pets) - TableUtil.Count(give.Pets)
	return extra <= 0 or TableUtil.Count(data.Pets) + extra <= PetRules.InventoryLimit
end

-- What the new owner gets: same pet, but no old favourite flag.
function TradeGoods.ForReceiver(goods: Goods): Goods
	local copy = TableUtil.DeepCopy(goods)
	for _, pet in copy.Pets do
		pet.Favorite = nil
		pet.Origin = "trade"
		pet.ObtainedAt = os.time()
	end
	return copy
end

-- Takes the goods out of the live data. The caller made sure with Collect that they are there.
function TradeGoods.Take(player: Player, data: PlayerData, goods: Goods)
	local service = petService()
	for uid in goods.Pets do
		if service then
			service.Remove(player, uid) -- also unequips
		end
		-- Independent of what PetService did: a pet in escrow must not stay in the inventory.
		if data.Pets[uid] then
			data.Pets[uid] = nil
			DataService.MarkDirty(player, "Pets", uid)
		end
		if data.EquippedPets[uid] then
			data.EquippedPets[uid] = nil
			DataService.MarkDirty(player, "EquippedPets")
		end
	end
	for id, count in goods.Items do
		local left = (data.Inventory[id] or 0) - count
		data.Inventory[id] = if left > 0 then left else nil :: any
		DataService.MarkDirty(player, "Inventory", id)
	end
end

--[[
	Puts goods into player data. `player` is nil while the data is still loading (no PetService yet).
	Items are added directly instead of through InventoryService.Add, because Add cuts off at the stack limit
	and goods in escrow must never get lost, even if the stack grew in the meantime.
]]
function TradeGoods.Give(player: Player?, data: PlayerData, goods: Goods)
	for uid, pet in goods.Pets do
		local copy = TableUtil.DeepCopy(pet)
		if player and not data.Pets[uid] then
			local service = petService()
			if service then
				local ok, err = pcall(function()
					service.Insert(player, copy)
				end)
				if not ok then
					warn(`[Trade] PetService.Insert failed: {err}`)
				end
			end
		end
		if not data.Pets[uid] then
			data.Pets[uid] = copy
			if player then
				DataService.MarkDirty(player, "Pets", uid)
			end
		end
		local kinds: { [string]: boolean } = data.Journal[pet.Id] or {}
		if not kinds[pet.Kind] then
			kinds[pet.Kind] = true
			data.Journal[pet.Id] = kinds
			if player then
				DataService.MarkDirty(player, "Journal", pet.Id)
			end
		end
	end
	for id, count in goods.Items do
		data.Inventory[id] = (data.Inventory[id] or 0) + count
		if player then
			DataService.MarkDirty(player, "Inventory", id)
		end
	end
end

return TradeGoods
