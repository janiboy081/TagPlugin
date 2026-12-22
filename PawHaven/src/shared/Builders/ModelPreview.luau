--!strict
-- Builds a display model for any catalog id. Returns nil for items that only have an icon.
local Catalog = require(script.Parent.Parent.Config.Catalog)
local EggModelBuilder = require(script.Parent.EggModelBuilder)
local FurnitureModelBuilder = require(script.Parent.FurnitureModelBuilder)
local HouseModelBuilder = require(script.Parent.HouseModelBuilder)
local PetModelBuilder = require(script.Parent.PetModelBuilder)
local VehicleModelBuilder = require(script.Parent.VehicleModelBuilder)

local ModelPreview = {}

-- opts: { Kind: PetKind?, Age: number? } for pets
function ModelPreview.For(id: string, opts: { Kind: string?, Age: number? }?): Model?
	local entry = Catalog.Get(id)
	if not entry then
		return nil
	end
	local ok, model = pcall(function(): Model?
		if entry.Category == "Pet" then
			return PetModelBuilder.Build(id, opts and opts.Kind, opts and opts.Age)
		elseif entry.Category == "Egg" then
			return EggModelBuilder.Build(id)
		elseif entry.Category == "Furniture" then
			return FurnitureModelBuilder.Build(id)
		elseif entry.Category == "Vehicle" then
			return VehicleModelBuilder.Build(id)
		elseif entry.Category == "House" then
			return HouseModelBuilder.Build(id)
		end
		return nil
	end)
	if not ok then
		warn("[ModelPreview]", id, model)
		return nil
	end
	return model :: Model?
end

return ModelPreview
