--!strict
-- Server side: NeedsService, QuestService, AchievementService. Client side: NeedsController, Tasks menu.
local Check = require(script.Parent.Parent.Util.Check)

return {
	-- (ownerKey, needId, cash, petXp) a need was fulfilled (celebration in the HUD)
	Need_Done = { Kind = "ToClient" },
	-- (itemId) the player eats/drinks/uses an item for an own need. Pets use Pet_UseItem.
	Need_UseItem = { Kind = "Function", Args = { Check.id }, Rate = 3 },
	-- (scope, slot) -> ok, { rewardText } | message. slot: "1".."5"; for "Guide" the step number; "Bonus": "1"
	Quest_Claim = {
		Kind = "Function",
		Args = { Check.oneOf({ "Daily", "Weekly", "Guide", "Bonus" }), Check.id },
		Rate = 4,
	},
	-- (achievementId) claims the next reached tier -> ok, { rewardText } | message
	Achievement_Claim = { Kind = "Function", Args = { Check.id }, Rate = 4 },
}
