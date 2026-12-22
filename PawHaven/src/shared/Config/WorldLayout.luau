--!strict
--[[
	Positions shared by the world builder, housing, vehicles and the map UI. Ground surface is Y = 0.
	-Z is north. Areas: Center on the ground, Size = footprint (X, Z). Zone ids equal area ids.
]]
export type Area = { Name: string, Icon: string, Center: Vector3, Size: Vector2 }

local WorldLayout = {}

WorldLayout.MapSize = 1400
WorldLayout.Spawn = CFrame.new(0, 4, 40)

WorldLayout.Areas = {
	plaza = { Name = "Hauptplatz", Icon = "⛲", Center = Vector3.new(0, 0, 0), Size = Vector2.new(180, 180) },
	eggshop = { Name = "Eierladen", Icon = "🥚", Center = Vector3.new(-150, 0, -50), Size = Vector2.new(60, 50) },
	petshop = { Name = "Tierhandlung", Icon = "🐾", Center = Vector3.new(150, 0, -50), Size = Vector2.new(60, 50) },
	furnitureshop = { Name = "Möbelhaus", Icon = "🛋️", Center = Vector3.new(-150, 0, 50), Size = Vector2.new(60, 50) },
	market = { Name = "Supermarkt", Icon = "🛒", Center = Vector3.new(150, 0, 50), Size = Vector2.new(60, 50) },
	school = { Name = "Schule", Icon = "📚", Center = Vector3.new(-150, 0, -210), Size = Vector2.new(110, 80) },
	hospital = { Name = "Krankenhaus", Icon = "🏥", Center = Vector3.new(150, 0, -210), Size = Vector2.new(100, 80) },
	playground = { Name = "Spielplatz", Icon = "🛝", Center = Vector3.new(0, 0, -200), Size = Vector2.new(110, 100) },
	park = { Name = "Park", Icon = "🌳", Center = Vector3.new(0, 0, -350), Size = Vector2.new(220, 140) },
	dealership = { Name = "Fahrzeughändler", Icon = "🚗", Center = Vector3.new(300, 0, 0), Size = Vector2.new(110, 90) },
	camping = { Name = "Campingplatz", Icon = "🏕️", Center = Vector3.new(-430, 0, -330), Size = Vector2.new(180, 160) },
	forest = { Name = "Flüsterwald", Icon = "🌲", Center = Vector3.new(-430, 0, -80), Size = Vector2.new(220, 260) },
	beach = { Name = "Strand", Icon = "🏖️", Center = Vector3.new(0, 0, 500), Size = Vector2.new(600, 160) },
	cave = { Name = "Kristallhöhle", Icon = "💎", Center = Vector3.new(460, 0, -380), Size = Vector2.new(140, 140) },
	residential = { Name = "Wohngebiet", Icon = "🏘️", Center = Vector3.new(0, 0, 250), Size = Vector2.new(720, 220) },
} :: { [string]: Area }

-- House lots (one per player slot, 16 players max). CFrame = lot centre on the ground, LookVector points
-- to the street. Two rows on both sides of the residential street at Z = 250.
WorldLayout.LotSize = Vector2.new(64, 64)
WorldLayout.Lots = {} :: { CFrame }
for i = 0, 7 do
	local x = -308 + i * 88
	table.insert(WorldLayout.Lots, CFrame.lookAt(Vector3.new(x, 0, 198), Vector3.new(x, 0, 250)))
	table.insert(WorldLayout.Lots, CFrame.lookAt(Vector3.new(x, 0, 302), Vector3.new(x, 0, 250)))
end

-- Interiors are built far above the map, one slot per lot: origin = centre of the floor.
function WorldLayout.InteriorOrigin(lotIndex: number): CFrame
	return CFrame.new((lotIndex - 8.5) * 400, 1500, 0)
end

return WorldLayout
