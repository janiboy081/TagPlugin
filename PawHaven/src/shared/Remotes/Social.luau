--!strict
-- Server side: SettingsService, SocialService. Client side: settings, profile, map, emote wheel.
local Check = require(script.Parent.Parent.Util.Check)

-- The real validation against Config/Settings happens in SettingsService.
local function settingValue(v: any): boolean
	return Check.boolean(v) or Check.number(v) or Check.id(v)
end

return {
	-- (key, value) -> ok, storedValue | message
	Settings_Set = { Kind = "Function", Args = { Check.id, settingValue }, Rate = 4 },
	-- (userId) -> ok, SocialService.Profile | message. Only players on this server, only public fields.
	Profile_Get = { Kind = "Function", Args = { Check.integer(-1e6, 1e15) }, Rate = 3 },
	-- (areaId) -> ok, cooldownSeconds | message
	Map_Travel = { Kind = "Function", Args = { Check.id }, Rate = 1 },
	-- (emojiId) shows an emoji bubble above the own character for everybody nearby
	Emote_Emoji = { Kind = "ToServer", Args = { Check.id }, Rate = 1 },
	-- (userId, emojiId)
	Emote_Bubble = { Kind = "ToClient" },
}
