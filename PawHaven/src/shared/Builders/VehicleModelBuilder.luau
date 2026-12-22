--!strict
--[[
	Original vehicle models made of parts. Build returns an anchored model: PrimaryPart = "Chassis" (invisible
	collision box), front = -Z, wheels stand on the bottom. See Vehicle/Kit for the attributes and names;
	seats are called "DriverSeat" and "PassengerSeat".
]]
local Vehicles = require(script.Parent.Parent.Config.Vehicles)
local Kit = require(script.Parent.Vehicle.Kit)
local Rig = require(script.Parent.Vehicle.Rig)

local designs: { [string]: (Kit.Kit) -> () } = {}
for _, set in
	{ require(script.Parent.Vehicle.Bikes), require(script.Parent.Vehicle.Cars), require(script.Parent.Vehicle.Specials) } :: { any }
do
	for id, design in set do
		assert(designs[id] == nil, "duplicate vehicle design " .. id)
		designs[id] = design
	end
end

local VehicleModelBuilder = {}

function VehicleModelBuilder.HasDesign(vehicleId: string): boolean
	return designs[vehicleId] ~= nil
end

function VehicleModelBuilder.Build(vehicleId: string, color: Color3?): Model
	local def, design = Vehicles[vehicleId], designs[vehicleId]
	assert(def and design, "unknown vehicle " .. tostring(vehicleId))
	local kit = Kit.new(vehicleId, color or def.Color)
	design(kit)
	kit.Model:SetAttribute("VehicleId", vehicleId)
	kit.Model:SetAttribute("Pose", kit.Pose)
	return kit.Model
end

-- Recolours the painted parts of a built (or spawned) model.
function VehicleModelBuilder.Paint(model: Model, color: Color3)
	for _, part in model:GetChildren() do
		local shade = part:GetAttribute("Paint")
		if type(shade) == "number" and part:IsA("BasePart") then
			part.Color = Kit.Shade(color, shade)
		end
	end
end

-- Physical version for the world; still anchored through the chassis.
function VehicleModelBuilder.BuildPhysical(vehicleId: string, color: Color3?, at: CFrame): Model
	local model = VehicleModelBuilder.Build(vehicleId, color)
	model:PivotTo(at)
	Rig.Assemble(model)
	return model
end

return VehicleModelBuilder
