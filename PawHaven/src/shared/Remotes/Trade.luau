--!strict
--[[
	Server side: TradeService. Client side: TradeController.

	State (Trade_State, Trade_Get), built by the server for each side:
	  { Id, Stage = "Negotiating"|"Confirming"|"Committing", Revision,
	    LockLeft, ConfirmLeft, TimeoutLeft  -- seconds from now, so client clocks do not matter
	    Notice: string?                    -- last change that needs attention
	    Log = { TradeRules.LogLine }       -- what happened so far, oldest first
	    You / Partner = { UserId, Name, DisplayName, Offer = { TradeRules.TradeItem }, Value, Accepted, Confirmed } }
	Accept and Confirm carry the revision the player was looking at; an outdated one is refused.
]]
local Check = require(script.Parent.Parent.Util.Check)
local userId = Check.integer(-1e15, 1e15) -- Studio test players have negative ids
local revision = Check.integer(0, 1e9)

return {
	-- () -> ok, { { UserId, Name, DisplayName, Distance?, Status = "Ok"|"Busy"|"Closed"|"New"|"Loading" } }
	Trade_Players = { Kind = "Function", Args = {}, Rate = 1 },
	-- (targetUserId) -> ok, "sent" | "started" | message
	Trade_Request = { Kind = "Function", Args = { userId }, Rate = 2 },
	-- (fromUserId, accept)
	Trade_Respond = { Kind = "Function", Args = { userId, Check.boolean }, Rate = 3 },
	-- () -> ok, state?
	Trade_Get = { Kind = "Function", Args = {}, Rate = 2 },
	-- (petUid, offered)
	Trade_SetPet = { Kind = "Function", Args = { Check.id, Check.boolean }, Rate = 8 },
	-- (itemId, count) 0 takes the item back
	Trade_SetItem = { Kind = "Function", Args = { Check.id, Check.integer(0, 9999) }, Rate = 8 },
	-- (revision, accepted) false on the final screen leads back to the negotiation
	Trade_Accept = { Kind = "Function", Args = { revision, Check.boolean }, Rate = 4 },
	-- (revision)
	Trade_Confirm = { Kind = "Function", Args = { revision }, Rate = 4 },
	-- (phraseId) one of TradeRules.Phrases
	Trade_Say = { Kind = "Function", Args = { Check.id }, Rate = 1 },
	-- (catalogId) "I would like to have that": species or item. Changes nothing in the offers.
	Trade_Wish = { Kind = "Function", Args = { Check.id }, Rate = 1 },
	Trade_Cancel = { Kind = "Function", Args = {}, Rate = 3 },

	-- AlbumService. (page, petUid | petId, on)
	Album_Set = { Kind = "Function", Args = { Check.oneOf({ "Offer", "Maybe", "Want" }), Check.id, Check.boolean }, Rate = 5 },
	-- (userId) -> ok, { UserId, DisplayName, Offer = { TradeItem }, Maybe = { TradeItem }, Want = { petId } } | message
	Album_Get = { Kind = "Function", Args = { userId }, Rate = 3 },

	-- ({ UserId, Name, DisplayName, Lifetime })
	Trade_Incoming = { Kind = "ToClient" },
	-- (fromUserId) the request expired, was withdrawn or answered
	Trade_RequestGone = { Kind = "ToClient" },
	Trade_State = { Kind = "ToClient" },
	-- ({ Result = "Done"|"Cancelled"|"Failed", Message, PartnerName, Given?, Received? })
	Trade_Ended = { Kind = "ToClient" },
}
