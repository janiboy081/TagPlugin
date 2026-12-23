--!strict
return {
	-- () -> full data snapshot
	Data_Get = { Kind = "Function", Args = {}, Rate = 1 },
	-- (key, subKey?, value?, removed)
	Data_Sync = { Kind = "ToClient" },
	-- (text, kind: "info"|"success"|"error"|"reward")
	Notify = { Kind = "ToClient" },
	-- (menuName, args?)
	Menu_Open = { Kind = "ToClient" },
}
