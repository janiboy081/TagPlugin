--!strict
-- Server side: HousingService. Client side: HouseController, DecorateController, Housing menu.
-- Player attributes set by the server: InHouseLot (number, nil outside), CanDecorate (boolean),
-- HouseTravel (text of the black loading screen during a teleport, else nil), HouseTravelTo (house id
-- shown there, nil on the way to other places).
local Check = require(script.Parent.Parent.Util.Check)

local coord = Check.range(-250, 250)
local userId = Check.integer(-1e15, 1e15)

return {
	-- (furnitureId, x, y, z, rotation) places a piece from the owner's inventory -> ok, placementId | message
	Housing_Place = { Kind = "Function", Args = { Check.id, coord, coord, coord, Check.range(-720, 720) }, Rate = 5 },
	-- (placementId, x, y, z, rotation)
	Housing_Move = { Kind = "Function", Args = { Check.id, coord, coord, coord, Check.range(-720, 720) }, Rate = 5 },
	-- (placementId) back to the owner's inventory
	Housing_Pickup = { Kind = "Function", Args = { Check.id }, Rate = 6 },
	-- (houseId) owner only: packs everything of one owned house -> ok, count
	Housing_PickupAll = { Kind = "Function", Args = { Check.id }, Rate = 0.5 },
	-- () -> ok, { [furnitureId] = count } furniture stock of the owner of the house I am in (needs the right to decorate)
	Housing_Stock = { Kind = "Function", Args = {}, Rate = 2 },
	-- (furnitureId, count) the stock of the house I am decorating changed
	Housing_StockChanged = { Kind = "ToClient" },

	-- (houseId) makes an owned house the active one
	Housing_SetActive = { Kind = "Function", Args = { Check.id }, Rate = 0.5 },
	-- (themeId) buys a wall paint or floor
	Housing_BuyTheme = { Kind = "Function", Args = { Check.id }, Rate = 2 },
	-- (themeId) uses an owned theme in the active house
	Housing_SetTheme = { Kind = "Function", Args = { Check.id }, Rate = 3 },
	Housing_SetAccess = { Kind = "Function", Args = { Check.oneOf({ "Everyone", "Friends", "Nobody" }) }, Rate = 2 },
	-- (userId, allowed) right to decorate
	Housing_SetEditor = { Kind = "Function", Args = { userId, Check.boolean }, Rate = 3 },

	-- () -> ok, { { OwnerId, OwnerName, HouseId, Access, Guests, IsEditor } }
	Housing_List = { Kind = "Function", Args = {}, Rate = 1 },
	-- (ownerUserId) teleports into a house (own id = go home)
	Housing_Visit = { Kind = "Function", Args = { userId }, Rate = 1 },
	Housing_Leave = { Kind = "Function", Args = {}, Rate = 1 },
	-- (userId) owner only
	Housing_Kick = { Kind = "Function", Args = { userId }, Rate = 3 },
}
