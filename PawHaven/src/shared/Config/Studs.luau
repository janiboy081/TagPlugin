--!strict
--[[
	Studded look of town and landscape.
	"Surface" = Roblox draws the studs on every face (material Plastic), costs no extra parts.
	"Model"   = round 3D studs on trees, hedges and stones near the player (KnobController). Use it if a Roblox version
	            does not show the surface studs.
]]
return { Style = "Surface" } :: { Style: "Surface" | "Model" }
