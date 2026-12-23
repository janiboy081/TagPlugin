--[[
	The map as a file: map/Map.rbxm goes into the place as Workspace.Map, so it can be edited in Studio.
	From PawHaven/:
		lune run tools/Map.luau import <place.rbxl>   take over a map that was edited and saved in Studio
		lune run tools/Map.luau bake --overwrite      build it anew from src/server/World - ALL EDITS FROM STUDIO ARE LOST
	Afterwards: rojo build default.project.json -o build/PawHaven.rbxl
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local FILE = "map/Map.rbxm"
local mode, option = process.args[1], process.args[2]

local function count(root)
	return #root:GetDescendants()
end

local function save(map)
	fs.writeFile(FILE, roblox.serializeModel({ map }))
	print(`{FILE}: {count(map)} objects`)
end

-- Saved explicitly, because Studio fills in its own values for missing ones.
local PART = {
	"Anchored", "CanCollide", "CanQuery", "CanTouch", "CastShadow", "Transparency", "Reflectance", "Color", "Material", "Size", "CFrame",
	"TopSurface", "BottomSurface", "LeftSurface", "RightSurface", "FrontSurface", "BackSurface",
}

local copies, references = {}, {} -- properties that point to other objects are set at the end

local function copy(sim, source)
	local raw = rawget(source, "_raw")
	local new = roblox.Instance.new(raw.ClassName)
	new.Name = raw.Name
	copies[source] = new
	for key, value in raw.props do
		if sim.IsInstance(value) then
			table.insert(references, { new, key, value })
		elseif key == "Font" then
			new.FontFace = roblox.Font.fromEnum(value) -- files only know the newer property
		elseif not key:find("^__") then
			new[key] = value
		end
	end
	if new:IsA("BasePart") then
		for _, key in PART do
			new[key] = source[key]
		end
		-- a click in Studio goes through invisible helpers (zones, borders) to what is behind them
		new.Locked = source.Transparency >= 1
		if new.Name == "Ground" then
			new.Locked = true -- dragging a selection over the meadow must not take the ground along
		end
	end
	for key, value in raw.attributes do
		new:SetAttribute(key, value)
	end
	for tag in raw.tags do
		new:AddTag(tag)
	end
	for _, child in source:GetChildren() do
		copy(sim, child).Parent = new
	end
	return new
end

if mode == "import" and option then
	local place = roblox.deserializePlace(fs.readFile(option))
	local map = place:GetService("Workspace"):FindFirstChild("Map")
	assert(map, "no Workspace.Map in " .. option)
	assert(map:FindFirstChild("Zones"), "Workspace.Map has no Zones: needs would not work")
	save(map)
elseif mode == "bake" and (option == "--overwrite" or not fs.isFile(FILE)) then
	local sim = require("../tests/sim").new()
	-- only the builders: running services would add prompts and other things of their own
	sim:Require("Services.WorldService").Init()
	assert(#sim.Warnings == 0, sim.Warnings[1])
	local map = copy(sim, sim.workspace.Map)
	for _, reference in references do
		reference[1][reference[2]] = assert(copies[reference[3]], reference[2] .. " points outside of the map")
	end
	save(map)
else
	print("lune run tools/Map.luau import <place.rbxl> | bake --overwrite")
	process.exit(1)
end
