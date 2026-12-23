--!strict
--[[
	Furniture models built from parts. The PrimaryPart is an invisible box ("Root") with exactly the size of the
	config entry, so the bounding box always equals the placement footprint. Pivot = centre of that box.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Kit = require(script.Parent.Furniture.Kit)

local recipes: { [string]: (Kit.Builder, any) -> () } = {}
for _, module in script.Parent.Furniture:GetChildren() do
	if module:IsA("ModuleScript") and module.Name ~= "Kit" then
		for id, recipe in (require :: any)(module) do
			assert(recipes[id] == nil, "duplicate furniture recipe " .. id)
			recipes[id] = recipe
		end
	end
end

local FurnitureModelBuilder = {}

FurnitureModelBuilder.Recipes = recipes

function FurnitureModelBuilder.Build(furnitureId: string): Model
	local def = Furniture[furnitureId]
	assert(def, "unknown furniture " .. tostring(furnitureId))
	local builder = Kit.new(furnitureId, CFrame.identity)
	local recipe = recipes[furnitureId]
	if recipe then
		recipe(builder, def)
	else
		builder.Box(def.Size.X, def.Size.Y, def.Size.Z, 0, 0, 0, def.Color)
	end
	if def.Surface ~= "Floor" then
		for _, part in builder.Model:GetChildren() do
			(part :: BasePart).CanCollide = false
		end
	end
	local root = builder.Box(def.Size.X, def.Size.Y, def.Size.Z, 0, 0, 0, def.Color)
	root.Name = "Root"
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CastShadow = false
	builder.Model.PrimaryPart = root
	return builder.Model
end

return FurnitureModelBuilder
