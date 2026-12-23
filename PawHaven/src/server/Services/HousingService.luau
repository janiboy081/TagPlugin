--!strict
--[[
	HousingService - lots, exteriors, interiors, visitors and furniture.

	* Every loaded player gets a free lot. The exterior of data.ActiveHouse stands there until the owner leaves.
	* Interiors are built on first entry and removed when the owner leaves or switches the house.
	* `inside` is the only truth about who is in which house. All furniture remotes work on the house the player is
	  in and check the right to decorate again on every call.
	* Moving a piece between Inventory and data.Houses[id].Placed happens without a yield, so a piece is always in
	  exactly one of both places, whatever happens to owner, editor or server.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local HouseThemes = require(ReplicatedStorage.Shared.Config.HouseThemes)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Net = require(ReplicatedStorage.Shared.Net)
local PlacementRules = require(ReplicatedStorage.Shared.PlacementRules)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Bus = require(script.Parent.Parent.Bus)
local ExteriorBuilder = require(script.Parent.Parent.Housing.ExteriorBuilder)
local InteriorBuilder = require(script.Parent.Parent.Housing.InteriorBuilder)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local InteractionService = require(script.Parent.InteractionService)
local InventoryService = require(script.Parent.InventoryService)
local NotifyService = require(script.Parent.NotifyService)

type House = {
	Owner: Player,
	Lot: number,
	HouseId: string,
	Exterior: Model,
	Interior: Model?,
	Kicked: { [number]: number }, -- userId -> os.clock() until which entering is refused
}

local STARTER = "house_starter"
-- What stands in the first house. The ids start with "starter_", see Achievements.placedIn.
local STARTER_FURNITURE: { { any } } = {
	-- id, x, y, z, rotation
	{ "furn_bed_basic", -16.5, 0, -11, 0 },
	{ "furn_nightstand", -12, 0, -14, 0 },
	{ "furn_rug_round", -6, 0, -8, 0 },
	{ "furn_pet_basket", 0, 0, -12, 0 },
	{ "furn_lamp_floor", 18, 0, -14, 0 },
	{ "furn_bowl_food", 14, 0, -14, 0 },
	{ "furn_bowl_water", 11, 0, -14, 0 },
	{ "furn_plant_monstera", 17, 0, 13, 0 },
	{ "furn_wall_painting", 0, 6, 0, 180 },
}
local MAX_STACK = 9999 -- limit of InventoryService.Add
local MAX_EDITORS = 20
local KICK_TIME = 300
local FRIEND_CACHE = 60
local STREAM_TIMEOUT = 5
local WATCH_INTERVAL = 1
local CURTAIN_TIME = 0.3 -- until the loading screen of the client is black

local HousingService = {}

local houses: { [number]: House } = {} -- lot -> house
local inside: { [Player]: number } = {} -- player -> lot
local strikes: { [Player]: number } = {} -- watchdog: consecutive checks outside of the room
local busy: { [Player]: boolean } = {} -- teleport in progress
local friendCache: { [string]: { Value: boolean, Until: number } } = {}
local houseFolder: Folder
local showFolder: Folder
local interiorFolder: Folder

-- Helpers -----------------------------------------------------------------------------------------

local function houseOf(player: Player): House?
	for _, house in houses do
		if house.Owner == player then
			return house
		end
	end
	return nil
end

local function isCurrent(house: House): boolean
	return houses[house.Lot] == house and DataService.Get(house.Owner) ~= nil
end

local function mayDecorate(player: Player, house: House): boolean
	if player == house.Owner then
		return true
	end
	local data = DataService.Get(house.Owner)
	return data ~= nil and data.HouseEditors[tostring(player.UserId)] == true
end

local function occupants(house: House): { Player }
	local out: { Player } = {}
	for player, lot in inside do
		if lot == house.Lot then
			table.insert(out, player)
		end
	end
	return out
end

local function setInside(player: Player, house: House?)
	inside[player] = if house then house.Lot else nil
	strikes[player] = nil
	player:SetAttribute("CanDecorate", house ~= nil and mayDecorate(player, house))
	player:SetAttribute("InHouseLot", if house then house.Lot else nil)
end

local function aliveCharacter(player: Player): (Model?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") then
		return character, humanoid
	end
	return nil, nil
end

local function exitCFrame(house: House): CFrame
	return ExteriorBuilder.ExitCFrame(house.Lot, house.Exterior)
end

local function leaveVehicle(player: Player)
	-- lazy: same layer as this service
	local ok, err = pcall(function()
		(require :: any)((script.Parent :: any).VehicleService).Exit(player)
	end)
	if not ok then
		warn(`[Housing] could not leave the vehicle: {err}`)
	end
end

-- The only place that teleports characters. A seated character would drag its vehicle along.
local function moveCharacter(player: Player, target: CFrame)
	local character, humanoid = aliveCharacter(player)
	if character and humanoid then
		leaveVehicle(player)
		humanoid.Sit = false
		character:PivotTo(target)
	end
end

-- Moves somebody out immediately (no yield), e.g. because the room is about to disappear.
local function eject(player: Player, target: CFrame, text: string?)
	setInside(player, nil)
	moveCharacter(player, target)
	if text then
		NotifyService.Send(player, text, "info")
	end
end

local function removeInterior(house: House, text: string?)
	local target = exitCFrame(house)
	for _, player in occupants(house) do
		eject(player, target, text)
	end
	if house.Interior then
		house.Interior:Destroy()
		house.Interior = nil
	end
end

local function ensureInterior(house: House): Model?
	if house.Interior then
		return house.Interior
	end
	local data = DataService.Get(house.Owner)
	local saved = data and data.Houses[house.HouseId]
	if not saved then
		return nil
	end
	local interior = InteriorBuilder.Build(house.Lot, house.HouseId, saved.Wall, saved.Floor)
	interior:SetAttribute("OwnerId", house.Owner.UserId)
	interior:SetAttribute("OwnerName", house.Owner.DisplayName)
	for id, placed in saved.Placed do
		InteriorBuilder.AddFurniture(interior, house.Lot, id, placed)
	end
	interior.Parent = interiorFolder
	house.Interior = interior
	return interior
end

local function buildExterior(house: House)
	local exterior = ExteriorBuilder.Build(house.Lot, house.HouseId, house.Owner.DisplayName)
	exterior:SetAttribute("OwnerId", house.Owner.UserId)
	exterior.Parent = houseFolder
	house.Exterior = exterior
end

-- Lots without an owner show the houses one can buy, so the street never looks deserted.
local function showHouse(lot: number)
	local order: { string } = {}
	for id in Houses do
		if id ~= STARTER then
			table.insert(order, id)
		end
	end
	table.sort(order, function(a, b)
		return Houses[a].Order < Houses[b].Order
	end)
	-- steps of 3: neighbours differ on both sides of the street
	ExteriorBuilder.BuildShow(lot, order[(lot * 3) % #order + 1]).Parent = showFolder
end

local function hideShowHouse(lot: number)
	local model = showFolder:FindFirstChild("Show_" .. lot)
	if model then
		model:Destroy()
	end
end

-- Once per player: a few simple pieces, so that the first home is not empty.
local function furnishStarter(player: Player, data: any)
	if data.Flags.StarterFurniture then
		return
	end
	data.Flags.StarterFurniture = true
	DataService.MarkDirty(player, "Flags", "StarterFurniture")
	local saved = data.Houses[STARTER]
	if not saved or next(saved.Placed) ~= nil or (data.Stats.FurniturePlaced or 0) > 0 then
		return
	end
	for i, piece in STARTER_FURNITURE do
		saved.Placed["starter_" .. i] = PlacementRules.Normalize(STARTER, piece[1], piece[2], piece[3], piece[4], piece[5])
	end
	DataService.MarkDirty(player, "Houses", STARTER)
end

-- Lots --------------------------------------------------------------------------------------------

local function assignLot(player: Player)
	local data = DataService.Get(player)
	if not data or not player.Parent or houseOf(player) then
		return
	end
	furnishStarter(player, data)
	for lot = 1, #WorldLayout.Lots do
		if not houses[lot] then
			local house: House = {
				Owner = player,
				Lot = lot,
				HouseId = data.ActiveHouse,
				Exterior = nil :: any,
				Interior = nil,
				Kicked = {},
			}
			houses[lot] = house
			hideShowHouse(lot)
			buildExterior(house)
			player:SetAttribute("HomeLot", lot)
			return
		end
	end
	NotifyService.Send(player, "Gerade ist kein Grundstück frei. Du bekommst das nächste freie!", "info")
end

local function onPlayerRemoving(player: Player)
	inside[player] = nil
	strikes[player] = nil
	busy[player] = nil
	local house = houseOf(player)
	if not house then
		return
	end
	removeInterior(house, `{player.DisplayName} ist gegangen. Du stehst wieder vor der Tür.`)
	house.Exterior:Destroy()
	houses[house.Lot] = nil
	for _, waiting in Players:GetPlayers() do
		if waiting ~= player and DataService.Get(waiting) and not houseOf(waiting) then
			assignLot(waiting)
			break
		end
	end
	if not houses[house.Lot] then
		showHouse(house.Lot)
	end
end

-- Entering and leaving ----------------------------------------------------------------------------

-- (friends?, known). Yields. The web call can fail.
local function areFriends(player: Player, owner: Player): (boolean, boolean)
	local key = player.UserId .. "_" .. owner.UserId
	local cached = friendCache[key]
	if cached and cached.Until > os.clock() then
		return cached.Value, true
	end
	local ok, result = pcall(function()
		return player:IsFriendsWithAsync(owner.UserId)
	end)
	if not ok then
		return false, false
	end
	friendCache[key] = { Value = result, Until = os.clock() + FRIEND_CACHE }
	return result, true
end

-- Everything that can be decided without asking for friendships.
-- "yes" | "ask" (only friends may enter) | "no" + message
local function accessState(player: Player, house: House): (string, string?)
	if player == house.Owner then
		return "yes", nil
	end
	local data = DataService.Get(house.Owner)
	if not data or houses[house.Lot] ~= house then
		return "no", "Der Besitzer ist gerade gegangen."
	end
	if (house.Kicked[player.UserId] or 0) > os.clock() then
		return "no", "Du darfst dieses Haus gerade nicht betreten."
	end
	if data.HouseAccess == "Nobody" then
		return "no", "Hier möchte gerade niemand Besuch."
	end
	if data.HouseAccess == "Everyone" or data.HouseEditors[tostring(player.UserId)] then
		return "yes", nil
	end
	return "ask", nil
end

local function mayEnter(player: Player, house: House): (boolean, string?)
	local state, message = accessState(player, house)
	if state ~= "ask" then
		return state == "yes", message
	end
	local friends, known = areFriends(player, house.Owner)
	if not known then
		return false, "Die Freundesliste antwortet nicht. Versuch es gleich nochmal."
	end
	if not friends then
		return false, "Hier dürfen nur Freunde rein."
	end
	-- the setting may have changed while we were waiting
	local later, laterMessage = accessState(player, house)
	return later ~= "no", laterMessage
end

-- Leaves vehicles and loads the target area. Yields. False if the character died or changed meanwhile.
local function prepareTeleport(player: Player, target: Vector3): boolean
	local character, humanoid = aliveCharacter(player)
	if not character or not humanoid then
		return false
	end
	if humanoid.SeatPart then
		leaveVehicle(player)
		humanoid.Sit = false
		task.wait(0.2)
	end
	pcall(function()
		player:RequestStreamAroundAsync(target, STREAM_TIMEOUT)
	end)
	return player.Parent ~= nil and (aliveCharacter(player)) == character
end

-- Shows the black loading screen (HouseController) until the running teleport is over. Yields.
-- houseId: its model is shown, nil = back to town
local function curtain(player: Player, text: string, houseId: string?)
	player:SetAttribute("HouseTravelTo", houseId)
	player:SetAttribute("HouseTravel", text)
	task.wait(CURTAIN_TIME)
end

-- One teleport per player at a time.
local function exclusive(player: Player, fn: () -> (boolean, string?)): (boolean, string?)
	if busy[player] then
		return false, "Einen kleinen Moment ..."
	end
	busy[player] = true
	local ran, ok, message = pcall(fn)
	busy[player] = nil
	player:SetAttribute("HouseTravel", nil)
	if not ran then
		warn(`[Housing] teleport of {player.Name} failed: {ok}`)
		return false, "Das hat nicht geklappt. Versuch es nochmal."
	end
	return ok, message
end

function HousingService.Enter(player: Player, house: House): (boolean, string?)
	if inside[player] == house.Lot then
		return false, "Du bist schon hier."
	end
	return exclusive(player, function()
		local allowed, message = mayEnter(player, house)
		if not allowed then
			return false, message
		end
		if not ensureInterior(house) then
			return false, "Dieses Haus ist gerade nicht erreichbar."
		end
		curtain(player, if player == house.Owner then "Willkommen zu Hause!" else `Zu Besuch bei {house.Owner.DisplayName}`, house.HouseId)
		if not prepareTeleport(player, InteriorBuilder.EntryCFrame(house.Lot, house.HouseId).Position) then
			return false, "Das geht gerade nicht."
		end
		-- the owner may have left, switched houses or closed the door while the area was loading
		local state, reason = accessState(player, house)
		if state == "no" then
			return false, reason
		end
		if not isCurrent(house) or not ensureInterior(house) then
			return false, "Dieses Haus ist gerade nicht erreichbar."
		end
		moveCharacter(player, InteriorBuilder.EntryCFrame(house.Lot, house.HouseId))
		setInside(player, house)
		if player ~= house.Owner then
			Bus.Fire("HouseVisited", player, { OwnerId = house.Owner.UserId })
			NotifyService.Send(house.Owner, `{player.DisplayName} besucht dein Haus!`, "info")
		end
		return true, nil
	end)
end

function HousingService.Leave(player: Player): (boolean, string?)
	local lot = inside[player]
	local house = lot and houses[lot]
	if not house then
		return false, "Du bist in keinem Haus."
	end
	return exclusive(player, function()
		curtain(player, "Zurück ins Wohngebiet")
		if inside[player] ~= house.Lot then
			return true, nil
		end
		local target = exitCFrame(house)
		local ready = prepareTeleport(player, target.Position)
		if inside[player] ~= house.Lot then
			return true, nil -- somebody else (owner left, respawn) was faster
		end
		if not ready then
			return false, "Das geht gerade nicht."
		end
		eject(player, target)
		return true, nil
	end)
end

-- Moves a player who is outdoors to another place in the world behind the loading screen. Yields.
function HousingService.Teleport(player: Player, text: string, target: CFrame): (boolean, string?)
	if inside[player] then
		return false, "Geh zuerst nach draußen."
	end
	return exclusive(player, function()
		curtain(player, text)
		if not prepareTeleport(player, target.Position) or inside[player] then
			return false, "Das geht gerade nicht."
		end
		moveCharacter(player, target)
		return true, nil
	end)
end

-- Lot number of the house the player is in, or nil.
function HousingService.GetLot(player: Player): number?
	return inside[player]
end

-- Watchdog: clears players that left the room in another way, catches players that fell through the floor.
function HousingService._watch()
	for player, lot in table.clone(inside) do
		local house = houses[lot]
		local character = aliveCharacter(player)
		if house and character and not busy[player] then
			local position = character:GetPivot().Position
			if InteriorBuilder.Contains(lot, house.HouseId, position) then
				strikes[player] = nil
			else
				local entry = InteriorBuilder.EntryCFrame(lot, house.HouseId)
				local offset = entry:PointToObjectSpace(position)
				strikes[player] = (strikes[player] or 0) + 1
				if offset.Y < -6 and offset.Y > -400 and Vector2.new(offset.X, offset.Z).Magnitude < 150 then
					moveCharacter(player, entry)
				elseif strikes[player] >= 2 then
					setInside(player, nil)
				end
			end
		end
	end
end

-- Furniture ---------------------------------------------------------------------------------------

-- The house a player may decorate right now, with the owner's data.
local function editContext(player: Player): (House?, Types.PlayerData?, string?)
	local lot = inside[player]
	local house = lot and houses[lot]
	if not house then
		return nil, nil, "Dafür musst du im Haus sein."
	end
	local data = DataService.Get(house.Owner)
	if not data or not data.Houses[house.HouseId] or not house.Interior then
		return nil, nil, "Dieses Haus ist gerade nicht erreichbar."
	end
	if not mayDecorate(player, house) then
		return nil, nil, "Du darfst hier nichts verändern."
	end
	return house, data, nil
end

local function stockChanged(house: House, furnitureId: string)
	for _, player in occupants(house) do
		if player ~= house.Owner and mayDecorate(player, house) then
			Net.FireClient(player, "Housing_StockChanged", furnitureId, InventoryService.Count(house.Owner, furnitureId))
		end
	end
end

function HousingService.Place(player: Player, furnitureId: string, x: number, y: number, z: number, r: number): (boolean, any)
	local house, data, message = editContext(player)
	if not house or not data then
		return false, message
	end
	if not Furniture[furnitureId] then
		return false, "Dieses Möbelstück gibt es nicht."
	end
	local saved = data.Houses[house.HouseId]
	local placed = PlacementRules.Normalize(house.HouseId, furnitureId, x, y, z, r)
	local ok, reason = PlacementRules.Check(house.HouseId, saved.Placed, placed)
	if not ok then
		return false, reason
	end
	if not InventoryService.TryRemove(house.Owner, furnitureId, 1) then
		return false, "Davon ist nichts mehr übrig."
	end
	local id = DataService.NewUid()
	saved.Placed[id] = placed
	DataService.MarkDirty(house.Owner, "Houses", house.HouseId)
	InteriorBuilder.AddFurniture(house.Interior :: Model, house.Lot, id, placed)
	stockChanged(house, furnitureId)
	Bus.Fire("FurniturePlaced", player, { Id = furnitureId })
	return true, id
end

function HousingService.Move(player: Player, placementId: string, x: number, y: number, z: number, r: number): (boolean, any)
	local house, data, message = editContext(player)
	if not house or not data then
		return false, message
	end
	local saved = data.Houses[house.HouseId]
	local current = saved.Placed[placementId]
	if not current or not Furniture[current.Id] then
		return false, "Dieses Möbelstück steht hier nicht mehr."
	end
	local placed = PlacementRules.Normalize(house.HouseId, current.Id, x, y, z, r)
	local ok, reason = PlacementRules.Check(house.HouseId, saved.Placed, placed, placementId)
	if not ok then
		return false, reason
	end
	saved.Placed[placementId] = placed
	DataService.MarkDirty(house.Owner, "Houses", house.HouseId)
	local model = (house.Interior :: any).Furniture:FindFirstChild(placementId)
	if model then
		InteriorBuilder.Position(model, house.Lot, placed)
	end
	return true, placementId
end

function HousingService.Pickup(player: Player, placementId: string): (boolean, any)
	local house, data, message = editContext(player)
	if not house or not data then
		return false, message
	end
	local saved = data.Houses[house.HouseId]
	local current = saved.Placed[placementId]
	if not current or not Furniture[current.Id] then
		return false, "Dieses Möbelstück steht hier nicht mehr."
	end
	if InventoryService.Count(house.Owner, current.Id) >= MAX_STACK then
		return false, "Davon passt nichts mehr ins Lager."
	end
	saved.Placed[placementId] = nil
	InventoryService.Add(house.Owner, current.Id, 1)
	DataService.MarkDirty(house.Owner, "Houses", house.HouseId)
	local model = (house.Interior :: any).Furniture:FindFirstChild(placementId)
	if model then
		model:Destroy()
	end
	stockChanged(house, current.Id)
	return true, current.Id
end

-- Owner only, works for every owned house, also from outside.
function HousingService.PickupAll(player: Player, houseId: string): (boolean, any)
	local data = DataService.Get(player)
	local saved = data and data.Houses[houseId]
	if not saved then
		return false, "Dieses Haus gehört dir nicht."
	end
	local totals: { [string]: number } = {}
	local ids: { string } = {}
	for id, placed in saved.Placed do
		if Furniture[placed.Id] then
			totals[placed.Id] = (totals[placed.Id] or 0) + 1
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		return false, "Hier steht nichts zum Einpacken."
	end
	for furnitureId, count in totals do
		if InventoryService.Count(player, furnitureId) + count > MAX_STACK then
			return false, "So viel passt nicht mehr ins Lager."
		end
	end
	local house = houseOf(player)
	local folder = house and house.HouseId == houseId and house.Interior and (house.Interior :: any).Furniture
	for _, id in ids do
		saved.Placed[id] = nil
		local model = folder and folder:FindFirstChild(id)
		if model then
			model:Destroy()
		end
	end
	for furnitureId, count in totals do
		InventoryService.Add(player, furnitureId, count)
		if house then
			stockChanged(house, furnitureId)
		end
	end
	DataService.MarkDirty(player, "Houses", houseId)
	return true, #ids
end

function HousingService.Stock(player: Player): (boolean, any)
	local house, data, message = editContext(player)
	if not house or not data then
		return false, message
	end
	local stock: { [string]: number } = {}
	for id, count in data.Inventory do
		if Furniture[id] then
			stock[id] = count
		end
	end
	return true, stock
end

-- Own houses --------------------------------------------------------------------------------------

function HousingService.GrantHouse(player: Player, houseId: string): boolean
	local data = DataService.Get(player)
	if not data or not Houses[houseId] or data.Houses[houseId] then
		return false
	end
	data.Houses[houseId] = { Placed = {} }
	DataService.MarkDirty(player, "Houses", houseId)
	return true
end

function HousingService.SetActive(player: Player, houseId: string): (boolean, any)
	local data = DataService.Get(player)
	if not data or not Houses[houseId] or not data.Houses[houseId] then
		return false, "Dieses Haus gehört dir nicht."
	end
	if data.ActiveHouse == houseId then
		return false, "Hier wohnst du schon."
	end
	data.ActiveHouse = houseId
	DataService.MarkDirty(player, "ActiveHouse")
	local house = houseOf(player)
	if house then
		removeInterior(house, "Der Umzug läuft! Schau dir das neue Haus an.")
		house.Exterior:Destroy()
		house.HouseId = houseId
		buildExterior(house)
	end
	return true, nil
end

function HousingService.OwnsTheme(player: Player, themeId: string, houseId: string): boolean
	local data = DataService.Get(player)
	local theme = HouseThemes.Themes[themeId]
	if not data or not theme then
		return false
	end
	local house = Houses[houseId]
	return theme.Price == 0
		or data.Flags[HouseThemes.FlagKey(themeId)] == true
		or house.DefaultWall == themeId
		or house.DefaultFloor == themeId
end

function HousingService.BuyTheme(player: Player, themeId: string): (boolean, any)
	local data = DataService.Get(player)
	local theme = HouseThemes.Themes[themeId]
	if not data or not theme then
		return false, "Das gibt es nicht."
	end
	local key = HouseThemes.FlagKey(themeId)
	if theme.Price == 0 or data.Flags[key] then
		return false, "Das gehört dir schon."
	end
	if not EconomyService.TrySpend(player, theme.Currency :: EconomyService.Currency, theme.Price, "house_theme") then
		return false, if theme.Currency == "Gems" then "Dafür hast du nicht genug Edelsteine." else "Dafür hast du nicht genug Geld."
	end
	data.Flags[key] = true
	DataService.MarkDirty(player, "Flags", key)
	return true, nil
end

function HousingService.SetTheme(player: Player, themeId: string): (boolean, any)
	local data = DataService.Get(player)
	local theme = HouseThemes.Themes[themeId]
	if not data or not theme then
		return false, "Das gibt es nicht."
	end
	local houseId = data.ActiveHouse
	if not HousingService.OwnsTheme(player, themeId, houseId) then
		return false, "Das musst du erst kaufen."
	end
	local saved = data.Houses[houseId]
	if theme.Kind == "Wall" then
		saved.Wall = themeId
	else
		saved.Floor = themeId
	end
	DataService.MarkDirty(player, "Houses", houseId)
	local house = houseOf(player)
	if house and house.Interior and house.HouseId == houseId then
		InteriorBuilder.ApplyTheme(house.Interior :: Model, houseId, theme.Kind, themeId)
	end
	return true, nil
end

function HousingService.SetAccess(player: Player, access: string): (boolean, any)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	data.HouseAccess = access
	DataService.MarkDirty(player, "HouseAccess")
	local house = houseOf(player)
	if house and access == "Nobody" then
		for _, guest in occupants(house) do
			if guest ~= player then
				eject(guest, exitCFrame(house), "Die Besuchszeit ist vorbei.")
			end
		end
	end
	return true, nil
end

function HousingService.SetEditor(player: Player, userId: number, allowed: boolean): (boolean, any)
	local data = DataService.Get(player)
	if not data or userId == player.UserId then
		return false, "Das geht nicht."
	end
	local key = string.format("%d", userId)
	local target = Players:GetPlayerByUserId(userId)
	if allowed then
		if not target then
			return false, "Dieser Spieler ist nicht mehr hier."
		end
		if TableUtil.Count(data.HouseEditors) >= MAX_EDITORS and not data.HouseEditors[key] then
			return false, `Mehr als {MAX_EDITORS} Helfer gehen nicht.`
		end
		data.HouseEditors[key] = true
	else
		data.HouseEditors[key] = nil
	end
	DataService.MarkDirty(player, "HouseEditors", key)
	local house = houseOf(player)
	if target and house and inside[target] == house.Lot then
		target:SetAttribute("CanDecorate", allowed)
	end
	if target and allowed then
		NotifyService.Send(target, `Du darfst jetzt bei {player.DisplayName} einrichten!`, "success")
	end
	return true, nil
end

-- Visits ------------------------------------------------------------------------------------------

function HousingService.List(player: Player): (boolean, any)
	local list = {}
	for lot = 1, #WorldLayout.Lots do
		local house = houses[lot]
		local data = house and DataService.Get(house.Owner)
		if house and data then
			table.insert(list, {
				OwnerId = house.Owner.UserId,
				OwnerName = house.Owner.DisplayName,
				HouseId = house.HouseId,
				Access = data.HouseAccess,
				Guests = #occupants(house),
				IsEditor = data.HouseEditors[tostring(player.UserId)] == true,
			})
		end
	end
	return true, list
end

function HousingService.Visit(player: Player, ownerId: number): (boolean, any)
	local owner = Players:GetPlayerByUserId(ownerId)
	local house = owner and houseOf(owner)
	if not house then
		return false, if owner == player
			then "Du hast gerade kein Grundstück."
			else "Dieser Spieler hat gerade kein Haus hier."
	end
	return HousingService.Enter(player, house)
end

function HousingService.Kick(player: Player, userId: number): (boolean, any)
	local house = houseOf(player)
	local guest = Players:GetPlayerByUserId(userId)
	if not house or not guest or guest == player or inside[guest] ~= house.Lot then
		return false, "Dieser Spieler ist nicht bei dir zu Hause."
	end
	house.Kicked[userId] = os.clock() + KICK_TIME
	eject(guest, exitCFrame(house), `{player.DisplayName} möchte gerade keinen Besuch.`)
	return true, nil
end

-- Lifecycle ---------------------------------------------------------------------------------------

local function watchCharacter(player: Player)
	-- a new character spawns on the map, never inside a house
	player.CharacterAdded:Connect(function()
		if inside[player] then
			setInside(player, nil)
		end
	end)
end

function HousingService.Init()
	houseFolder = Instance.new("Folder")
	houseFolder.Name = "Houses"
	houseFolder.Parent = workspace
	showFolder = Instance.new("Folder")
	showFolder.Name = "ShowHouses"
	showFolder.Parent = workspace
	for lot = 1, #WorldLayout.Lots do
		showHouse(lot)
	end
	interiorFolder = Instance.new("Folder")
	interiorFolder.Name = "Interiors"
	interiorFolder.Parent = workspace

	DataService.AddLoadHook(function(_, data)
		if not Houses[data.ActiveHouse] or not data.Houses[data.ActiveHouse] then
			data.ActiveHouse = STARTER
		end
	end)

	local function report(player: Player, ok: boolean, message: string?)
		if not ok and message then
			NotifyService.Send(player, message, "error")
		end
	end
	InteractionService.Register("HouseDoor", function(player, _, id)
		local lot = tonumber(id)
		local house = lot and houses[lot]
		if house then
			report(player, HousingService.Enter(player, house))
		end
	end)
	InteractionService.Register("Mailbox", function(player, _, id)
		local house = houses[tonumber(id) or 0]
		if house then
			-- your own mailbox: choose and buy houses; somebody else's: visit the neighbours
			NotifyService.OpenMenu(player, "Housing", { Tab = if house.Owner == player then "Houses" else "Visit" })
		end
	end)
	InteractionService.Register("HouseExit", function(player)
		report(player, HousingService.Leave(player))
	end)

	Net.OnFunction("Housing_Place", HousingService.Place)
	Net.OnFunction("Housing_Move", HousingService.Move)
	Net.OnFunction("Housing_Pickup", HousingService.Pickup)
	Net.OnFunction("Housing_PickupAll", HousingService.PickupAll)
	Net.OnFunction("Housing_Stock", HousingService.Stock)
	Net.OnFunction("Housing_SetActive", HousingService.SetActive)
	Net.OnFunction("Housing_BuyTheme", HousingService.BuyTheme)
	Net.OnFunction("Housing_SetTheme", HousingService.SetTheme)
	Net.OnFunction("Housing_SetAccess", HousingService.SetAccess)
	Net.OnFunction("Housing_SetEditor", HousingService.SetEditor)
	Net.OnFunction("Housing_List", HousingService.List)
	Net.OnFunction("Housing_Visit", HousingService.Visit)
	Net.OnFunction("Housing_Leave", HousingService.Leave)
	Net.OnFunction("Housing_Kick", HousingService.Kick)
end

function HousingService.Start()
	DataService.PlayerLoaded:Connect(assignLot)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Players.PlayerAdded:Connect(watchCharacter)
	for _, player in Players:GetPlayers() do
		watchCharacter(player)
	end
	task.spawn(function()
		while true do
			task.wait(WATCH_INTERVAL)
			HousingService._watch()
			for key, entry in friendCache do
				if entry.Until < os.clock() then
					friendCache[key] = nil
				end
			end
		end
	end)
end

return HousingService
