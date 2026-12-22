--!strict
-- Server side: VehicleService. Client side: VehicleController and the menus Vehicles / VehicleShop.
local Check = require(script.Parent.Parent.Util.Check)

local stat = Check.oneOf({ "Speed", "Acceleration", "Handling" })

return {
	-- (vehicleUid) -> ok, message?  Replaces the currently spawned vehicle and seats the owner.
	Vehicle_Spawn = { Kind = "Function", Args = { Check.id }, Rate = 1 },
	-- () puts the spawned vehicle back into the garage
	Vehicle_Despawn = { Kind = "Function", Args = {}, Rate = 2 },
	-- (vehicleUid, stat, targetLevel) targetLevel must be the next level, so a double click never pays twice
	Vehicle_Upgrade = { Kind = "Function", Args = { Check.id, stat, Check.integer(1, 5) }, Rate = 4 },
	-- (vehicleUid, paintId | "factory")
	Vehicle_Paint = { Kind = "Function", Args = { Check.id, Check.id }, Rate = 3 },
	-- (vehicleUid) vehicle for the quick spawn key
	Vehicle_Favorite = { Kind = "Function", Args = { Check.id }, Rate = 4 },
	-- (who may ride along)
	Vehicle_Access = { Kind = "Function", Args = { Check.oneOf({ "Everyone", "Friends", "Nobody" }) }, Rate = 3 },
	Vehicle_Horn = { Kind = "ToServer", Args = {}, Rate = 1 },
}
