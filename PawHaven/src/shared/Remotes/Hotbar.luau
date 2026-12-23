--!strict
-- Server side: HotbarService. Client side: Hud/Hotbar and the backpack.
local Check = require(script.Parent.Parent.Util.Check)
local slot = Check.integer(1, 5)

return {
	-- (slot, kind, id) id: petUid, vehicleUid or itemId. Something that is already on the bar moves to the new slot.
	Hotbar_Set = { Kind = "Function", Args = { slot, Check.oneOf({ "Pet", "Vehicle", "Item" }), Check.id }, Rate = 5 },
	-- (slot)
	Hotbar_Clear = { Kind = "Function", Args = { slot }, Rate = 5 },
}
