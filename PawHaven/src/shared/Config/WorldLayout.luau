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
	lab = { Name = "Neon-Labor", Icon = "🧪", Center = Vector3.new(-150, 0, 0), Size = Vector2.new(60, 42) },
	sports = { Name = "Sportplatz", Icon = "⚽", Center = Vector3.new(305, 0, -195), Size = Vector2.new(110, 72) },
	farm = { Name = "Sonnenhof", Icon = "🌻", Center = Vector3.new(470, 0, -120), Size = Vector2.new(140, 130) },
} :: { [string]: Area }

-- House lots (one per player slot, 16 players max). CFrame = lot centre on the ground, LookVector points
-- to the street. Two rows on both sides of the residential street at Z = 250.
WorldLayout.LotSize = Vector2.new(64, 64)
WorldLayout.Lots = {} :: { CFrame }
for _, i in { 3, 4, 2, 5, 1, 6, 0, 7 } do -- the first lots lie in the middle, so few players still are neighbours
	local x = -308 + i * 88
	table.insert(WorldLayout.Lots, CFrame.lookAt(Vector3.new(x, 0, 198), Vector3.new(x, 0, 250)))
	table.insert(WorldLayout.Lots, CFrame.lookAt(Vector3.new(x, 0, 302), Vector3.new(x, 0, 250)))
end

-- Interiors are built far above the map, one slot per lot: origin = centre of the floor.
function WorldLayout.InteriorOrigin(lotIndex: number): CFrame
	return CFrame.new((lotIndex - 8.5) * 400, 1500, 0)
end

-- Roads are axis aligned: Axis "X" runs west-east at Z = At, Axis "Z" runs north-south at X = At.
-- Width = asphalt, Walk = sidewalk on each side. Z roads end at the centre line of the X road they join.
export type Road = { Name: string, Axis: "X" | "Z", At: number, From: number, To: number, Width: number, Walk: number }

WorldLayout.Roads = {
	{ Name = "Nordallee", Axis = "X", At = -265, From = -335, To = 470, Width = 20, Walk = 5 },
	{ Name = "Schulstraße", Axis = "X", At = -120, From = -272, To = 398, Width = 24, Walk = 6 },
	{ Name = "Marktstraße", Axis = "X", At = 115, From = -272, To = 272, Width = 24, Walk = 6 },
	{ Name = "Blumenweg", Axis = "X", At = 250, From = -350, To = 350, Width = 24, Walk = 6 },
	{ Name = "Strandpromenade", Axis = "X", At = 385, From = -272, To = 272, Width = 22, Walk = 5 },
	{ Name = "Autoallee", Axis = "X", At = 0, From = 95, To = 245, Width = 18, Walk = 5 },
	{ Name = "Waldstraße", Axis = "Z", At = -264, From = -265, To = 385, Width = 16, Walk = 3.5 },
	{ Name = "Westring", Axis = "Z", At = -105, From = -120, To = 115, Width = 20, Walk = 5 },
	{ Name = "Ostring", Axis = "Z", At = 105, From = -120, To = 115, Width = 20, Walk = 5 },
	{ Name = "Ahornweg", Axis = "Z", At = -76, From = -265, To = -120, Width = 18, Walk = 5 },
	{ Name = "Lindenweg", Axis = "Z", At = 76, From = -265, To = -120, Width = 18, Walk = 5 },
	{ Name = "Strandstraße", Axis = "Z", At = 0, From = 115, To = 385, Width = 16, Walk = 3.5 },
	{ Name = "Sportstraße", Axis = "Z", At = 215, From = -265, To = 115, Width = 20, Walk = 5 },
	{ Name = "Dünenweg", Axis = "Z", At = 264, From = 115, To = 385, Width = 16, Walk = 3.5 },
} :: { Road }
WorldLayout.RoadHeight = 0.2
WorldLayout.WalkHeight = 0.4

-- Free places on the asphalt where a vehicle can appear (LookVector = driving direction, right-hand traffic).
WorldLayout.VehicleSpawns = {
	CFrame.lookAlong(Vector3.new(-100, 1, 60), Vector3.zAxis * -1),
	CFrame.lookAlong(Vector3.new(110, 1, 60), Vector3.zAxis * -1),
	CFrame.lookAlong(Vector3.new(225, 1, -5), Vector3.xAxis * -1),
	CFrame.lookAlong(Vector3.new(-40, 1, -126), Vector3.xAxis * -1),
	CFrame.lookAlong(Vector3.new(40, 1, 121), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(-264 + 4, 1, -60), Vector3.zAxis * -1),
	CFrame.lookAlong(Vector3.new(-300, 1, -260), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(420, 1, -260), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(340, 1, -114), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(-176, 1, 256), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(176, 1, 244), Vector3.xAxis * -1),
	CFrame.lookAlong(Vector3.new(-120, 1, 390), Vector3.xAxis),
	CFrame.lookAlong(Vector3.new(120, 1, 390), Vector3.xAxis),
} :: { CFrame }

-- Walks of the townspeople (NpcController). Loop = closed round, otherwise back and forth.
export type NpcPath = { Loop: boolean, Points: { Vector3 } }

WorldLayout.NpcPaths = {
	plaza = { Loop = true, Points = { Vector3.new(93.4, 0.4, -106), Vector3.new(93.4, 0.4, 101), Vector3.new(-93.4, 0.4, 101), Vector3.new(-93.4, 0.4, -106) } },
	fountain = { Loop = true, Points = { Vector3.new(23, 0.4, 0), Vector3.new(16, 0.4, 16), Vector3.new(0, 0.4, 23), Vector3.new(-16, 0.4, 16), Vector3.new(-23, 0.4, 0), Vector3.new(-16, 0.4, -16), Vector3.new(0, 0.4, -23), Vector3.new(16, 0.4, -16) } },
	homes_north = { Loop = false, Points = { Vector3.new(14, 0.4, 236), Vector3.new(250, 0.4, 236) } },
	homes_south = { Loop = false, Points = { Vector3.new(-14, 0.4, 264), Vector3.new(-250, 0.4, 264) } },
	school = { Loop = false, Points = { Vector3.new(-250, 0.4, -134), Vector3.new(-92, 0.4, -134) } },
	hospital = { Loop = false, Points = { Vector3.new(92, 0.4, -134), Vector3.new(200, 0.4, -134) } },
	park = { Loop = true, Points = {
		Vector3.new(0, 0.2, -308), Vector3.new(-24, 0.2, -318), Vector3.new(-62, 0.2, -318), Vector3.new(-92, 0.2, -346), Vector3.new(-74, 0.2, -388),
		Vector3.new(-22, 0.2, -398), Vector3.new(30, 0.2, -400), Vector3.new(80, 0.2, -390), Vector3.new(94, 0.2, -350), Vector3.new(72, 0.2, -316), Vector3.new(24, 0.2, -316),
	} },
	promenade = { Loop = false, Points = { Vector3.new(-250, 0.5, 412), Vector3.new(250, 0.5, 412) } },
} :: { [string]: NpcPath }

-- Water surface of the sea and Z where the beach starts to slope into it.
WorldLayout.SeaLevel = -2
WorldLayout.ShoreZ = 500
-- Pond of the park: round water inside a square hole of the meadow (Hole = side length).
WorldLayout.Pond = { Center = Vector3.new(38, 0, -358), Radius = 26, Hole = 56 }

-- One in-game day lasts 16 minutes. Everybody computes the same clock from workspace:GetServerTimeNow().
-- 11 minutes belong to the day (6-20 h), 5 to the night.
WorldLayout.DayLength = 16 * 60
local DAY_SHARE = 11 / 16

function WorldLayout.ClockTime(serverTime: number): number
	local phase = (serverTime % WorldLayout.DayLength) / WorldLayout.DayLength
	if phase < DAY_SHARE then
		return 6 + 14 * phase / DAY_SHARE
	end
	return (20 + 10 * (phase - DAY_SHARE) / (1 - DAY_SHARE)) % 24
end

function WorldLayout.IsNight(clock: number): boolean
	return clock >= 18.6 or clock < 6.4
end

-- Id of the area at a position (the smallest one if areas overlap), nil in the open or inside houses.
function WorldLayout.AreaAt(position: Vector3): string?
	local best: string?, bestSize = nil, math.huge
	if position.Y > 200 then
		return nil
	end
	for id, area in WorldLayout.Areas do
		local size = area.Size.X * area.Size.Y
		if
			size < bestSize
			and math.abs(position.X - area.Center.X) <= area.Size.X / 2
			and math.abs(position.Z - area.Center.Z) <= area.Size.Y / 2
		then
			best, bestSize = id, size
		end
	end
	return best
end

return WorldLayout
