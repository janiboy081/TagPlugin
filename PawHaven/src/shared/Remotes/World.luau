--!strict
return {
	-- () -> ok, message? Teleports a stuck player to the spawn.
	World_Unstuck = { Kind = "Function", Args = {}, Rate = 0.1 },
	-- (secretId) celebration effect for the finder
	World_SecretFound = { Kind = "ToClient" },
}
