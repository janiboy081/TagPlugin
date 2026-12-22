--!strict
-- Server side: PetService, FusionService, EggService. Client side: pet menus, hatch controller.
local Check = require(script.Parent.Parent.Util.Check)

return {
	-- (petUid) -> ok, message?
	Pet_Equip = { Kind = "Function", Args = { Check.id }, Rate = 5 },
	Pet_Unequip = { Kind = "Function", Args = { Check.id }, Rate = 5 },
	-- (petUid, name) -> ok, filteredName | message. Empty name resets to the species name.
	Pet_Rename = { Kind = "Function", Args = { Check.id, Check.string(60) }, Rate = 0.5 },
	-- (petUid, favorite)
	Pet_Favorite = { Kind = "Function", Args = { Check.id, Check.boolean }, Rate = 5 },
	-- (petUid) releases (deletes) a pet; favorites are refused
	Pet_Release = { Kind = "Function", Args = { Check.id }, Rate = 3 },
	-- (petUid, itemId) feed / give a toy from the inventory
	Pet_UseItem = { Kind = "Function", Args = { Check.id, Check.id }, Rate = 4 },
	-- (petUid, trickId) plays a trick, visible for everyone
	Pet_Trick = { Kind = "Function", Args = { Check.id, Check.id }, Rate = 1 },
	-- (petUid) strokes a pet that is with its owner nearby, own or not; visible for everyone
	Pet_Stroke = { Kind = "Function", Args = { Check.id }, Rate = 2 },
	-- ({4 petUids}) -> ok, newPet | message. 4x full grown Normal -> Neon, 4x full grown Neon -> Mega
	Pet_Fuse = { Kind = "Function", Args = { Check.array(Check.id, 4) }, Rate = 1 },

	-- (eggItemId) puts an egg from the inventory into the incubator
	Egg_Incubate = { Kind = "Function", Args = { Check.id }, Rate = 2 },
	-- () takes the unfinished egg back to the inventory (progress is lost)
	Egg_Cancel = { Kind = "Function", Args = {}, Rate = 2 },
	-- () -> ok, { EggId: string, Pet: PetData, IsNew: boolean } | message. Requires full progress.
	Egg_Hatch = { Kind = "Function", Args = {}, Rate = 1 },
}
