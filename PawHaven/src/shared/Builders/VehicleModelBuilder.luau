--!strict
-- STUB: replaced by the owning module author. Build returns an anchored model with a PrimaryPart.
local VehicleModelBuilder = {}

function VehicleModelBuilder.Build(vehicleId: string, color: Color3?): Model
	local model = Instance.new("Model")
	local part = Instance.new("Part")
	part.Size = Vector3.new(2, 2, 2)
	part.Anchored = true
	part.Parent = model
	model.PrimaryPart = part
	return model
end

return VehicleModelBuilder
