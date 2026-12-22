--!strict
--[[
	Uniform view on owned things (pets, vehicles, stackable items) for the backpack and the hotbar:
	facts, compact tile, info card and the action behind a tap.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent

local Catalog = require(Shared.Config.Catalog)
local ClientData = require(Client.ClientData)
local EconomyController = require(Client.Controllers.EconomyController)
local Items = require(Shared.Config.Items)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local Needs = require(Shared.Config.Needs)
local PetActions = require(Client.UI.Pet.PetActions)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetMath = require(Shared.PetMath)
local PetRules = require(Shared.PetRules)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)
local VehicleController = require(Client.Controllers.VehicleController)

export type Info = {
	Kind: string, -- "Pet" | "Vehicle" | "Item"
	Id: string, -- uid of pets and vehicles, catalog id of items
	CatalogId: string,
	Category: string,
	Name: string,
	Rarity: string,
	Count: number,
	Active: boolean, -- pet is with you, vehicle is outside
	Favorite: boolean,
	PetKind: string?,
	Level: number?,
	Age: number?,
}
type Props = { [string]: any }

local WHITE = Color3.new(1, 1, 1)
local CARD_WIDTH = 236

local ItemInfo = {}
ItemInfo.CardWidth = CARD_WIDTH

-- nil if the player does not own it (used-up items have Count 0).
function ItemInfo.Get(data: Types.PlayerData, kind: string, id: string): Info?
	if kind == "Pet" then
		local pet = data.Pets[id]
		local def = pet and Pets[pet.Id]
		if not pet or not def then
			return nil
		end
		return {
			Kind = kind, Id = id, CatalogId = pet.Id, Category = "Pet", Name = PetInfo.DisplayName(pet), Rarity = def.Rarity, Count = 1,
			Active = data.EquippedPets[id] == true, Favorite = pet.Favorite == true, PetKind = pet.Kind, Level = PetMath.Level(pet.Xp),
			Age = PetMath.Age(pet.Xp),
		}
	end
	local vehicle = if kind == "Vehicle" then data.Vehicles[id] else nil
	local catalogId = if vehicle then vehicle.Id else id
	local entry = Catalog.Get(catalogId)
	if not entry or (kind == "Vehicle" and not vehicle) then
		return nil
	end
	return {
		Kind = kind, Id = id, CatalogId = catalogId, Category = entry.Category, Name = entry.Name, Rarity = entry.Rarity,
		Count = if vehicle then 1 else data.Inventory[id] or 0,
		Active = vehicle ~= nil and VehicleController.SpawnedUid() == id,
		Favorite = vehicle ~= nil and data.Settings.FavoriteVehicle == id,
	}
end

function ItemInfo.Signature(info: Info): string
	return `{info.CatalogId}|{info.Name}|{info.Count}|{info.Active}|{info.Favorite}|{info.PetKind}|{info.Level}`
end

local function picture(parent: Instance, info: Info, size: number)
	local model = ModelPreview.For(info.CatalogId, { Kind = info.PetKind, Age = info.Age })
	if model then
		UIKit.ModelView({ Parent = parent }, model)
	else
		local entry = Catalog.Get(info.CatalogId)
		UIKit.Text({
			Name = "Icon", Text = if entry then entry.Icon else "❔", TextSize = size, TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1), Parent = parent,
		})
	end
end

local function mark(parent: Instance, name: string, text: string, color: Color3, props: Props)
	local all: Props = {
		Name = name, Text = text, FontFace = Theme.Fonts.Title, TextSize = 12, TextColor3 = Theme.Colors.TextOnColor, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(18, 18),
		ZIndex = 3, Parent = parent,
	}
	for k, v in props do
		all[k] = v
	end
	UIKit.Corner(Theme.Corner.Pill).Parent = UIKit.Text(all)
end

-- Square tile: picture, count and small corner marks. withName adds a line with the name below the picture.
function ItemInfo.Tile(info: Info, props: Props, withName: boolean, onClick: () -> ()): TextButton
	local rarity = Rarities.Info[info.Rarity] or Rarities.Info.Common
	local all: Props = {
		Name = "Tile_" .. info.Id, Text = "", AutoButtonColor = false, BackgroundColor3 = rarity.Color:Lerp(WHITE, 0.78),
		Size = UDim2.fromOffset(96, 96),
	}
	for k, v in props do
		all[k] = v
	end
	local tile = UIKit.New("TextButton", all, { UIKit.Corner(14), UIKit.Stroke(if info.Active then Theme.Colors.Success else rarity.Color, if info.Active then 4 else 2) }) :: TextButton
	local art = UIKit.New("Frame", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, if withName then -26 else -8), Parent = tile,
	})
	picture(art, info, if withName then 38 else 32)
	if withName then
		UIKit.Text({
			Name = "ItemName", Text = info.Name, FontFace = Theme.Fonts.Bold, TextSize = 13, TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.new(0, 4, 1, -22), Size = UDim2.new(1, -8, 0, 18), Parent = tile,
		})
	end
	if info.Kind == "Item" then
		mark(tile, "Count", "x" .. (if info.Count > 99 then "99+" else tostring(info.Count)), Theme.Colors.Text, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(if info.Count > 9 then 34 else 24, 18),
		})
	end
	if info.PetKind == "Neon" or info.PetKind == "Mega" then
		mark(tile, "Kind", if info.PetKind == "Neon" then "N" else "M", PetInfo.KindColors[info.PetKind], {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4),
		})
	end
	if info.Favorite then
		mark(tile, "Favorite", "⭐", Theme.Colors.Surface, { Position = UDim2.fromOffset(4, 4) })
	end
	UIKit.Interactive(tile)
	tile.Activated:Connect(function()
		onClick()
	end)
	return tile
end

local RARITY_ORDER = { "Legendary", "UltraRare", "Rare", "Uncommon", "Common" }

-- Lines of the info card below name and rarity.
function ItemInfo.Facts(info: Info): { string }
	local lines: { string } = {}
	if info.Kind == "Pet" then
		local def = Pets[info.CatalogId]
		local level = info.Level or 1
		-- the species is always shown: a custom name must not hide what the pet is
		table.insert(lines, PetRules.SpeciesName(info.CatalogId, info.PetKind or "Normal"))
		table.insert(lines, `{PetMath.Ages[info.Age or 1].Name} · Level {level}`)
		local food = Items[def.FavoriteFood]
		if food then
			table.insert(lines, `💛 mag {food.Icon} {food.Name}`)
		end
	elseif info.Category == "Egg" then
		local _, chances = PetInfo.EggChances(info.CatalogId)
		for _, rarity in RARITY_ORDER do
			if chances[rarity] then
				table.insert(lines, `{Rarities.Info[rarity].Name}: {PetInfo.Percent(chances[rarity])}`)
			end
		end
	else
		local item = Items[info.CatalogId]
		local need = if item and item.Restores then Needs[item.Restores] else nil
		if need then
			table.insert(lines, `Hilft gegen {need.Icon} {need.Name}`)
		end
		if item and item.PetXp > 0 then
			table.insert(lines, `+{item.PetXp} Erfahrung für dein Tier`)
		end
		local entry = Catalog.Get(info.CatalogId)
		if entry and entry.Description ~= "" then
			table.insert(lines, entry.Description)
		end
	end
	return lines
end

-- Card with picture, name, rarity and facts. extra: free height at the bottom for buttons. Returns (card, height).
function ItemInfo.Card(info: Info, extra: number, props: Props): (Frame, number)
	local rarity = Rarities.Info[info.Rarity] or Rarities.Info.Common
	local facts = ItemInfo.Facts(info)
	local textHeight = 0
	for _, line in facts do
		textHeight += 19 * math.max(1, math.ceil((utf8.len(line) or #line) / 27))
	end
	local height = 88 + textHeight + 12 + extra
	local all: Props = {
		Name = "InfoCard", Active = true, BackgroundColor3 = Theme.Colors.Background, Stroke = rarity.Color,
		Size = UDim2.fromOffset(CARD_WIDTH, height),
	}
	for k, v in props do
		all[k] = v
	end
	local card = UIKit.Panel(all)
	local art = UIKit.Panel({
		BackgroundColor3 = rarity.Color:Lerp(WHITE, 0.72), Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(68, 68), Radius = 12, Parent = card,
	})
	picture(art, info, 36)
	UIKit.Text({
		Name = "CardName", Text = info.Name, FontFace = Theme.Fonts.Title, TextSize = 17, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd,
		TextYAlignment = Enum.TextYAlignment.Bottom, Position = UDim2.fromOffset(88, 8), Size = UDim2.new(1, -98, 0, 40), Parent = card,
	})
	UIKit.Text({
		Name = "Rarity", Text = rarity.Name, FontFace = Theme.Fonts.Bold, TextSize = 14, TextColor3 = rarity.Color:Lerp(Theme.Colors.Text, 0.25),
		TextWrapped = false, Position = UDim2.fromOffset(88, 52), Size = UDim2.new(1, -98, 0, 20), Parent = card,
	})
	UIKit.Text({
		Name = "Facts", Text = table.concat(facts, "\n"), TextSize = 15, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(12, 88), Size = UDim2.new(1, -24, 0, textHeight + 6), Parent = card,
	})
	return card, height
end

-- What a tap on the hotbar or the green button of the backpack does.
function ItemInfo.ActionText(info: Info): string
	if info.Kind == "Pet" then
		return if info.Active then "Ausruhen lassen" else "🐾 Mitnehmen"
	elseif info.Kind == "Vehicle" then
		return if info.Active then "Einparken" else "🚗 Losfahren"
	elseif info.Category == "Egg" then
		return "🔥 In den Brutkasten"
	elseif info.Category == "Gift" then
		return "🎁 Öffnen"
	elseif info.Category == "Furniture" then
		return "🏠 Aufstellen"
	end
	return "Benutzen"
end

-- Who gets the food or toy: whoever needs it right now (pets first), otherwise the first pet. nil = nobody.
function ItemInfo.Target(data: Types.PlayerData, itemId: string): string?
	local item = Items[itemId]
	local need = item and item.Restores
	local equipped = PetInfo.Equipped(data)
	if need then
		for _, pet in equipped do
			if data.Needs[pet.Uid] and data.Needs[pet.Uid][need] then
				return pet.Uid
			end
		end
		if data.Needs.player and data.Needs.player[need] then
			return "player"
		end
	end
	return if equipped[1] then equipped[1].Uid else nil
end

-- Yields.
function ItemInfo.Use(info: Info)
	if info.Kind == "Pet" then
		if info.Active then
			PetActions.Unequip(info.Id)
		else
			PetActions.Equip(info.Id)
		end
	elseif info.Kind == "Vehicle" then
		if VehicleController.SpawnedUid() == info.Id then
			VehicleController.Despawn()
		elseif VehicleController.Spawn(info.Id) and MenuController.Current() == "Backpack" then
			MenuController.Close()
		end
	elseif info.Count <= 0 then
		Toast.Show(`{info.Name} ist aufgebraucht.`, "info")
	elseif info.Category == "Egg" then
		if ClientData.Get().Incubator then
			Toast.Show("Es kann immer nur ein Ei im Brutkasten liegen.", "info")
		elseif Toast.Call("Egg_Incubate", info.Id) then
			Toast.Show("Dein Ei liegt warm. Erfülle Bedürfnisse, damit es schlüpft!", "success")
		end
	elseif info.Category == "Gift" then
		EconomyController.OpenGift(info.Id)
	elseif info.Category == "Furniture" then
		MenuController.Open("Housing")
	else
		local target = ItemInfo.Target(ClientData.Get(), info.Id)
		if target == nil then
			Toast.Show("Nimm zuerst ein Haustier mit.", "info")
		elseif target == "player" then
			Toast.Call("Need_UseItem", info.Id)
		else
			local ok, message = Toast.Call("Pet_UseItem", target, info.Id)
			if ok and type(message) == "string" then
				Toast.Show(message, "success")
			end
		end
	end
end

return ItemInfo
