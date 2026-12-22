--!strict
--[[
	Room of a house: shell (walls, floor, ceiling, lights, exit door) and the furniture models in it.
	Coordinates: see Shared/PlacementRules. The entrance is in the middle of the +Z wall.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureModelBuilder = require(ReplicatedStorage.Shared.Builders.FurnitureModelBuilder)
local HouseThemes = require(ReplicatedStorage.Shared.Config.HouseThemes)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Kit = require(ReplicatedStorage.Shared.Builders.Furniture.Kit)
local PlacementRules = require(ReplicatedStorage.Shared.PlacementRules)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local THICKNESS = 2
local PANEL_HEIGHT = 3.5
local LIGHT_SPACING = 26

local NEED_PROMPTS = {
	hungry = "Fressen lassen",
	thirsty = "Trinken lassen",
	sleep = "Schlafen",
	shower = "Waschen",
	play = "Spielen",
} :: { [string]: string }

local InteriorBuilder = {}

function InteriorBuilder.ThemeId(houseId: string, kind: string, chosen: string?): string
	local house = Houses[houseId]
	local id = chosen or (if kind == "Wall" then house.DefaultWall else house.DefaultFloor) or HouseThemes.Default[kind]
	return if HouseThemes.Themes[id] then id else HouseThemes.Default[kind]
end

function InteriorBuilder.ApplyTheme(interior: Model, houseId: string, kind: string, chosen: string?)
	local theme = HouseThemes.Themes[InteriorBuilder.ThemeId(houseId, kind, chosen)]
	for _, part: any in (interior :: any).Shell:GetChildren() do
		if part.Name == kind then
			part.Color = theme.Color
			part.Material = theme.Material
		elseif kind == "Wall" and part.Name == "Panel" then
			part.Transparency = if theme.Accent then 0 else 1
			part.Color = theme.Accent or theme.Color
		end
	end
end

function InteriorBuilder.Build(lot: number, houseId: string, wall: string?, floor: string?): Model
	local origin = WorldLayout.InteriorOrigin(lot)
	local size = Houses[houseId].InteriorSize
	local hx, hz, h, t = size.X / 2, size.Z / 2, size.Y, THICKNESS
	local C, wood = Kit.C, Enum.Material.Wood
	local white = C.White

	local interior = Instance.new("Model")
	interior.Name = "Interior_" .. lot
	local b = Kit.new("Shell", origin)
	local function add(name: string, w: number, height: number, d: number, x: number, y: number, z: number, color: Color3): Part
		local part = b.Box(w, height, d, x, y, z, color)
		part.Name = name
		return part
	end
	add("Floor", size.X + t * 2, t, size.Z + t * 2, 0, -t, 0, white)
	local ceiling = add("Ceiling", size.X + t * 2, t, size.Z + t * 2, 0, h, 0, C.White)
	ceiling.CanCollide = true
	add("Wall", size.X + t * 2, h, t, 0, 0, -hz - t / 2, white)
	add("Wall", size.X + t * 2, h, t, 0, 0, hz + t / 2, white)
	add("Wall", t, h, size.Z, -hx - t / 2, 0, 0, white)
	add("Wall", t, h, size.Z, hx + t / 2, 0, 0, white)
	-- thin wall panels, baseboard and crown moulding; never in the way of players or furniture
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local alongX = side[1] == 0
		local length = if alongX then size.X else size.Z
		for _, strip in { { "Panel", PANEL_HEIGHT, 0, 0.1 }, { "Trim", 0.5, 0, 0.2 }, { "Trim", 0.5, h - 0.5, 0.3 } } do
			local height, y, depth = strip[2] :: number, strip[3] :: number, strip[4] :: number
			local part = add(
				strip[1] :: string,
				if alongX then length else depth,
				height,
				if alongX then depth else length,
				side[1] * (hx - depth / 2),
				y,
				side[2] * (hz - depth / 2),
				white
			)
			part.CanCollide = false
			part.CastShadow = false
		end
	end

	-- exit
	local frame = b.Box(PlacementRules.DOOR_WIDTH, 8.4, 0.5, 0, 0, hz - 0.2, C.White, wood)
	frame.CanCollide = false
	local door = b.Box(4, 7.6, 0.6, 0, 0, hz - 0.35, Color3.fromRGB(255, 122, 89), wood)
	door.Name = "ExitDoor"
	door.CanCollide = false
	b.Ball(0.5, 0.5, 0.5, -1.4, 3.4, hz - 0.85, C.Gold, Enum.Material.Metal)
	b.Box(5, 0.06, 2.6, 0, 0.01, hz - 1.8, C.Clay, Enum.Material.Fabric).CanCollide = false
	door:SetAttribute("InteractType", "HouseExit")
	door:SetAttribute("InteractId", tostring(lot))
	door:SetAttribute("PromptText", "Verlassen")
	door:SetAttribute("ObjectText", "Haustür")
	door:AddTag("Interact")
	-- windows beside the door
	for _, side in { -1, 1 } do
		local x = side * (hx / 2 + 2)
		b.Box(6, 5, 0.3, x, 4, hz - 0.1, C.White, wood).CanCollide = false
		local glass = b.Box(5.2, 4.2, 0.4, x, 4.4, hz - 0.15, Color3.fromRGB(196, 230, 255), Enum.Material.Neon)
		glass.CanCollide = false
	end
	-- ceiling lamps
	local nx, nz = math.max(1, math.round(size.X / LIGHT_SPACING)), math.max(1, math.round(size.Z / LIGHT_SPACING))
	for ix = 1, nx do
		for iz = 1, nz do
			local x, z = -hx + (ix - 0.5) * size.X / nx, -hz + (iz - 0.5) * size.Z / nz
			local lamp = b.Cyl(4, 0.3, x, h - 0.35, z, Color3.fromRGB(255, 244, 220), Enum.Material.Neon)
			lamp.CanCollide = false
			b.Light(lamp, math.min(60, h + LIGHT_SPACING), 0.75, Color3.fromRGB(255, 240, 214))
		end
	end
	b.Model.PrimaryPart = b.Model:FindFirstChild("Floor") :: BasePart
	b.Model.Parent = interior
	local folder = Instance.new("Folder")
	folder.Name = "Furniture"
	folder.Parent = interior
	interior:SetAttribute("HouseId", houseId)
	interior:SetAttribute("Lot", lot)
	InteriorBuilder.ApplyTheme(interior, houseId, "Wall", wall)
	InteriorBuilder.ApplyTheme(interior, houseId, "Floor", floor)
	return interior
end

-- The position is replicated as attributes, so that every client can run PlacementRules on the room.
function InteriorBuilder.Position(model: Model, lot: number, placed: PlacementRules.Placed)
	model:PivotTo(PlacementRules.ToWorld(WorldLayout.InteriorOrigin(lot), placed))
	model:SetAttribute("PX", placed.X)
	model:SetAttribute("PY", placed.Y)
	model:SetAttribute("PZ", placed.Z)
	model:SetAttribute("PR", placed.R)
end

-- nil for furniture that no longer exists in the config (the data is kept)
function InteriorBuilder.AddFurniture(interior: Model, lot: number, placementId: string, placed: PlacementRules.Placed): Model?
	local def = Furniture[placed.Id]
	if not def then
		return nil
	end
	local model = FurnitureModelBuilder.Build(placed.Id)
	model.Name = placementId
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("FurnitureId", placed.Id)
	InteriorBuilder.Position(model, lot, placed)
	if def.Need then
		local root = model.PrimaryPart :: BasePart
		root:SetAttribute("InteractType", "Need")
		root:SetAttribute("InteractId", def.Need)
		root:SetAttribute("PromptText", NEED_PROMPTS[def.Need] or "Benutzen")
		root:SetAttribute("ObjectText", def.Name)
		root:AddTag("Interact")
	end
	model.Parent = (interior :: any).Furniture
	return model
end

function InteriorBuilder.EntryCFrame(lot: number, houseId: string): CFrame
	local size = Houses[houseId].InteriorSize
	return WorldLayout.InteriorOrigin(lot) * CFrame.new(0, 3.2, size.Z / 2 - 5)
end

function InteriorBuilder.Contains(lot: number, houseId: string, position: Vector3): boolean
	local p = WorldLayout.InteriorOrigin(lot):PointToObjectSpace(position)
	local size = Houses[houseId].InteriorSize
	return math.abs(p.X) < size.X / 2 + 4 and math.abs(p.Z) < size.Z / 2 + 4 and p.Y > -6 and p.Y < size.Y + 8
end

return InteriorBuilder
