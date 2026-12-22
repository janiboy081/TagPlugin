--[[
	All pets (or the given pets and eggs) side by side, for tools/scene.html. From PawHaven/: lune run tools/PetGallery.luau <folder> [kind] [age] [ids...]
	Writes gallery1.json .. galleryN.json (18 pets each); view: scene=gallery1&cam=0,9,-46&look=0,-1.2,0&fov=22
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Sim = require("../tests/sim")
local CF = roblox.CFrame
local out, kind, age = process.args[1] or ".", process.args[2] or "Normal", tonumber(process.args[3] or "6")

local sim = Sim.new()
local Builder = sim:Require("Shared.Builders.PetModelBuilder")
local EggBuilder = sim:Require("Shared.Builders.EggModelBuilder")
local Pets, Eggs = sim:Require("Shared.Config.Pets"), sim:Require("Shared.Config.Eggs")
local ids = {}
for i = 4, #process.args do
	table.insert(ids, process.args[i])
end
if #ids == 0 then
	for id in Pets do
		table.insert(ids, id)
	end
	table.sort(ids)
end
local COLUMNS, PER_PAGE = 6, 18
local function hex(c)
	return string.format("#%02x%02x%02x", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end
for page = 1, math.ceil(#ids / PER_PAGE) do
	local parts, labels = {}, {}
	for i = 1, PER_PAGE do
		local id = ids[(page - 1) * PER_PAGE + i]
		if not id then
			break
		end
		local column, row = (i - 1) % COLUMNS, (i - 1) // COLUMNS
		local origin = CF.new((2.5 - column) * 5, (1 - row) * 6.2 - 1.6, 0)
		local place = origin * CF.Angles(0, math.rad(28), 0)
		local model = if Eggs[id] then EggBuilder.Build(id) else Builder.Build(id, kind, age)
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local cf = place * p.CFrame
				local mesh = p:FindFirstChildOfClass("SpecialMesh")
				table.insert(parts, { s = if mesh then "Sphere" elseif p.Shape.Name == "Block" then "Block" else p.Shape.Name, cf = { cf:GetComponents() }, z = { p.Size.X, p.Size.Y, p.Size.Z },
					c = hex(p.Color), t = p.Transparency, m = p.Material.Name })
			end
		end
		table.insert(labels, { text = (Eggs[id] or Pets[id]).Name, at = { origin.X, origin.Y - 0.35, -1 } })
	end
	fs.writeFile(`{out}/gallery{page}.json`, serde.encode("json", { labels = labels, actors = { pets = { parts = parts, signs = {} }, characters = { { 0, 0, 0 } } }, gui = {} }))
end
