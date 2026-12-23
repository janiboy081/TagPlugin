--[[
	Exports a running game (town, pets, house, interface) from the simulator as JSON for tools/scene.html.
	From PawHaven/: lune run tools/SceneExport.luau <folder> [844x390]   (with a size: a phone with touch, add &view=844x390 to the query)
	Then: copy scene.html into the folder, `npm i three@0.170 @fontsource/fredoka-one @fontsource/figtree` there,
	and node tools/scene.js <folder> out.png 'scene=plaza&cam=-13,12,70&look=-1,5,24' (needs Playwright; also home, Inventory, EggShop, Housing, splash, start, loading)
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Sim = require("../tests/sim")
local V3, CF = roblox.Vector3, roblox.CFrame
local out = process.args[1] or "."

local sim = Sim.new()
sim:StartServer()
local Kit = sim:Require("World.Kit")

local function hex(c)
	return string.format("#%02x%02x%02x", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end
local function r3(n)
	return math.round(n * 1000) / 1000
end
local function cframe(cf)
	local t = { cf:GetComponents() }
	for i, v in t do
		t[i] = r3(v)
	end
	return t
end

-- ground height for the pets
local solids = {}
for _, p in sim.workspace.Map:GetDescendants() do
	if p:IsA("BasePart") and p.CanCollide and p.Transparency < 1 and p.Size.Y < 6 then
		table.insert(solids, { p.Position, p.Size / 2 })
	end
end
sim.Raycast = function(origin, direction)
	if direction.Y > -1 then
		return nil
	end
	local top = 0
	for _, s in solids do
		local c, h = s[1], s[2]
		if math.abs(origin.X - c.X) < h.X and math.abs(origin.Z - c.Z) < h.Z and c.Y + h.Y < origin.Y and c.Y + h.Y > top and c.Y + h.Y < 2 then
			top = c.Y + h.Y
		end
	end
	return { Position = V3.new(origin.X, top, origin.Z), Material = roblox.Enum.Material.Grass, Instance = nil, Normal = V3.new(0, 1, 0) }
end

local function exportPart(part)
	local shape = "Block"
	if part:IsA("WedgePart") then
		shape = "Wedge"
	elseif part:IsA("CornerWedgePart") then
		shape = "Wedge"
	elseif part:IsA("Part") then
		shape = part.Shape.Name
	end
	local size = part.Size
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		if mesh.MeshType == roblox.Enum.MeshType.Sphere then
			shape = "Sphere"
		elseif mesh.MeshType == roblox.Enum.MeshType.Cylinder then
			shape = "Cylinder"
		end
		size *= mesh.Scale
	end
	return { s = shape, cf = cframe(part.CFrame), z = { r3(size.X), r3(size.Y), r3(size.Z) }, c = hex(part.Color), t = part.Transparency, m = part.Material.Name, st = if part.TopSurface == roblox.Enum.SurfaceType.Studs then 1 else nil }
end

local function exportParts(root)
	local parts, signs = {}, {}
	if not root then
		return { parts = parts, signs = signs }
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.98 then
			table.insert(parts, exportPart(d))
		elseif d:IsA("SurfaceGui") and d.Parent and d.Parent:IsA("BasePart") then
			local label
			for _, l in d:GetDescendants() do
				if l:IsA("TextLabel") and l.Text ~= "" and (not label or l.TextSize > label.TextSize) then
					label = l
				end
			end
			if label then
				table.insert(signs, { text = label.Text, color = hex(label.TextColor3), face = d.Face.Name, cf = cframe(d.Parent.CFrame), z = { d.Parent.Size.X, d.Parent.Size.Y, d.Parent.Size.Z } })
			end
		end
	end
	return { parts = parts, signs = signs }
end

-- GUI ---------------------------------------------------------------------------------------------
local function ud(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function exportGui(node)
	local g = {
		cls = node.ClassName, name = node.Name, pos = ud(node.Position), size = ud(node.Size), a = { node.AnchorPoint.X, node.AnchorPoint.Y },
		bg = hex(node.BackgroundColor3), bt = node.BackgroundTransparency, z = node.ZIndex, o = node.LayoutOrder, rot = node.Rotation,
		clip = node.ClipsDescendants or node:IsA("ScrollingFrame"), auto = node.AutomaticSize.Name, kids = {},
	}
	if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
		g.text = node.Text
		if node:IsA("TextBox") and g.text == "" then
			g.text = node.PlaceholderText
		end
		g.tc, g.tt, g.ts = hex(node.TextColor3), node.TextTransparency, node.TextSize
		g.tx, g.ty, g.wrap = node.TextXAlignment.Name, node.TextYAlignment.Name, node.TextWrapped
		local font = tostring(node.FontFace)
		g.title = font:find("Fredoka") ~= nil
		g.bold = font:find("Bold") ~= nil
	end
	if node:IsA("ViewportFrame") then
		g.model = exportParts(node).parts
		local camera = node.CurrentCamera
		if camera then
			g.cam, g.fov = cframe(camera.CFrame), camera.FieldOfView
		end
	end
	for _, c in node:GetChildren() do
		local k = c.ClassName
		if c:IsA("GuiObject") then
			if c.Visible then
				table.insert(g.kids, exportGui(c))
			end
		elseif k == "UICorner" then
			g.corner = { c.CornerRadius.Scale, c.CornerRadius.Offset }
		elseif k == "UIStroke" then
			if c.Enabled then
				g.stroke = { hex(c.Color), c.Thickness, c.Transparency, g.text ~= nil and c.ApplyStrokeMode.Name == "Contextual" }
			end
		elseif k == "UIScale" then
			g.scale = c.Scale
		elseif k == "UIPadding" then
			g.pad = { c.PaddingTop.Offset, c.PaddingRight.Offset, c.PaddingBottom.Offset, c.PaddingLeft.Offset }
		elseif k == "UIListLayout" then
			g.list = { c.FillDirection.Name, c.Padding.Offset, c.HorizontalAlignment.Name, c.VerticalAlignment.Name }
		elseif k == "UIGridLayout" then
			g.grid = { cell = ud(c.CellSize), gap = { c.CellPadding.X.Offset, c.CellPadding.Y.Offset }, h = c.HorizontalAlignment.Name }
		elseif k == "UIAspectRatioConstraint" then
			g.ratio = c.AspectRatio
		elseif k == "UIGradient" then
			g.grad = { hex(c.Color.Keypoints[1].Value), hex(c.Color.Keypoints[#c.Color.Keypoints].Value), c.Rotation, {} }
			for _, key in c.Color.Keypoints do
				table.insert(g.grad[4], `{hex(key.Value)} {key.Time * 100}%`)
			end
		end
	end
	return g
end
local function exportScreens(player)
	local screens = {}
	for _, gui in player.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			local s = { name = gui.Name, order = gui.DisplayOrder, inset = gui.IgnoreGuiInset, kids = {} }
			for _, c in gui:GetChildren() do
				if c:IsA("GuiObject") and c.Visible then
					table.insert(s.kids, exportGui(c))
				end
			end
			table.insert(screens, s)
		end
	end
	return screens
end

local function save(name, value)
	fs.writeFile(out .. "/" .. name .. ".json", serde.encode("json", value))
end

-- Scenes ------------------------------------------------------------------------------------------
local player, friend = sim:AddPlayer("Anna", 11), sim:AddPlayer("Ben", 12)
local Data, Pets = sim:Require("Services.DataService"), sim:Require("Services.PetService")
sim:Require("Services.EconomyService").Add(player, "Cash", 12350, "test")
sim:Require("Services.EconomyService").Add(player, "Gems", 240, "test")
local MAX = sim:Require("Shared.PetMath").MAX_XP
local function pet(who, id, kind, xp, equip)
	local p = Pets.Create(who, id, { Kind = kind, Xp = xp, Origin = "test" })
	if equip then
		Pets.Equip(who, p.Uid)
	end
end
pet(player, "fox", "Normal", MAX, true)
pet(player, "moss_dragon", "Neon", MAX, true)
for i, id in { "puppy", "panda", "pegasus", "otter", "phoenix", "crystal_dragon", "owl", "penguin", "lion", "bunny", "kitten", "griffin" } do
	pet(player, id, if i % 5 == 0 then "Mega" elseif i % 4 == 0 then "Neon" else "Normal", MAX * (i % 4) / 3, false)
end
pet(friend, "red_panda", "Normal", MAX, true)
pet(friend, "starlight_pony", "Mega", MAX, true)

sim.task.delay(1.2, function() -- StartClient runs for two seconds
	save("start", { actors = { characters = { cframe(CF.new()), cframe(CF.new()) } }, gui = exportScreens(player) })
end)
local phoneX, phoneY = (process.args[2] or ""):match("^(%d+)x(%d+)$")
if phoneX then
	local camera = sim._create("Camera")
	camera.Parent = sim.workspace
	rawget(camera, "_raw").overrides = { ViewportSize = roblox.Vector2.new(tonumber(phoneX), tonumber(phoneY)) }
	sim.workspace.CurrentCamera = camera
	local input = rawget(sim._services.UserInputService, "_raw").overrides
	rawget(sim._services.GuiService, "_raw").overrides.TopbarInset = roblox.Rect.new(164, 0, tonumber(phoneX), 58) -- menu, chat, voice
	input.TouchEnabled, input.KeyboardEnabled, input.MouseEnabled = true, false, false
end
local client = sim:StartClient(player)
-- first picture after joining (src/first), normally shown before the client starts
sim.Methods.RemoveDefaultLoadingScreen = function() end
require("@lune/luau").load(fs.readFile("src/first/Splash.client.luau"), { debugName = "Splash", environment = client.Env })()
sim:Advance(0.5)
save("splash", { actors = { characters = { cframe(CF.new()), cframe(CF.new()) } }, gui = exportScreens(player) })
player.PlayerGui.Splash:Destroy()
sim:Advance(2)
save("title", { actors = { characters = { cframe(CF.new()), cframe(CF.new()) } }, gui = exportScreens(player) })
sim:Click(player, "Spielen")
sim:Advance(2)
sim:Click(player, "Kind")
sim:Advance(1)
pcall(sim.Click, sim, player, "Los")
sim:Advance(8)
local Menus = client.Require("MenuController")
Menus.Close()
sim:Advance(5) -- toasts fade
do -- all symbols on one sheet
	local Icons, UIKit = client.Require("UI.Icons"), client.Require("UI.UIKit")
	local gui, root = UIKit.Screen("IconSheet", 90)
	UIKit.New("Frame", { Name = "Back", BackgroundColor3 = client.Require("UI.Theme").Colors.Background, Size = roblox.UDim2.fromOffset(1280, 720), Parent = root })
	for i, name in Icons.Names() do
		local x, y = (i - 1) % 10 * 122 + 40, (i - 1) // 10 * 128 + 14
		Icons.Create(name, { Position = roblox.UDim2.fromOffset(x, y), Size = roblox.UDim2.fromOffset(88, 88), Parent = root })
		UIKit.Text({ Text = name, Style = "Small", Position = roblox.UDim2.fromOffset(x, y + 92), Size = roblox.UDim2.fromOffset(110, 20), Parent = root })
	end
	save("icons", { actors = { characters = { cframe(CF.new()), cframe(CF.new()) } }, gui = exportScreens(player) })
	gui:Destroy()
end
save("world", exportParts(sim.workspace.Map))
save("boards", exportParts(sim.workspace:FindFirstChild("Leaderboards")))
-- every plant and prop in one row each, high above the town (camera: lot=1)
do
	local folder = (client.Env :: any).Instance.new("Folder")
	local K = sim:Require("World.Kit")
	local base = CF.new(0, 3000, 0)
	local k = K.new(folder, base)
	k:Box(0, -1, 0, 130, 1, 90, K.C.Dark:Lerp(K.C.Metal, 0.3))
	local B = sim:Require("World.Blocky")
	local T = K.Tints
	for i, tree in { { 0 }, { 0, T.Cherry }, { -1 }, { 1, T.Autumn }, { 3 }, { 5 }, { 2, T.Lilac }, { 1 } } do
		local at = k:At(-49 + (i - 1) * 14, 0, -24, 8)
		if tree[1] == -1 then B.Pine(at, 1, 0) else B.Tree(at, 1, tree[1], tree[2]) end
	end
	k:Mushroom(-50, -4, 4.4, K.C.Red) k:Mushroom(-44, -4, 2.4, K.C.Red) k:Mushroom(-39, -4, 2.6, K.C.Purple)
	k:Grass(-34, -4, 2.6) k:Bush(-28, -4, 4) k:Bush(-22, -4, 4, nil, nil, K.C.Pink) k:Bush(-16, -4, 4, nil, nil, K.C.Purple)
	for i = 1, 5 do k:Flower(-14 + i * 3, -4, 3, i) end
	k:Rock(10, -4, 6, false) k:Rock(20, -4, 4, true) k:Ruin(31, -4, 11, 0)
	k:Stump(-50, 8, 4) k:Stump(-44, 8, 2.4) k:Log(-35, 8, 7, 20) k:Fence(-28, 8, -16, 8, K.C.DarkWood) k:Fence(-12, 8, 0, 8, K.C.White)
	k:Barrel(6, 8) k:Crate(11, 8, 3, 25) k:LanternPost(17, 8) k:StreetLamp(25, 8) k:Bench(32, 8, 0) k:FlowerBed(42, 8, 8, 4, (client.Env :: any).Random.new(3)) k:Signpost(51, 8, { { Text = "Stadtpark", To = V3.new(500, 3000, 0) } })
	folder.Parent = sim.workspace
	player.Character:PivotTo(CF.new(0, 3004, -6))
	sim:Advance(5)
	save("props", { lot = cframe(base), actors = { characters = { cframe(CF.new()), cframe(CF.new()) }, houses = exportParts(folder), knobs = exportParts(sim.workspace:FindFirstChild("Knobs")) } })
	folder:Destroy()
end
local fills = {}
for _, f in Kit.Fills do
	table.insert(fills, { k = f.Kind, m = f.Material.Name, cf = cframe(f.CFrame), z = { f.Size.X, f.Size.Y, f.Size.Z } })
end
save("fills", fills)

local function actors()
	local characters = {}
	for _, p in { player, friend } do
		table.insert(characters, cframe(p.Character.HumanoidRootPart.CFrame))
	end
	return { pets = exportParts(sim.workspace:FindFirstChild("LocalPets")), vehicles = exportParts(sim.workspace:FindFirstChild("Vehicles")), houses = exportParts(sim.workspace:FindFirstChild("Houses")), show = exportParts(sim.workspace:FindFirstChild("ShowHouses")), knobs = exportParts(sim.workspace:FindFirstChild("Knobs")), rooms = exportParts(sim.workspace:FindFirstChild("Interiors")), characters = characters }
end
local function place(who, position, look)
	who.Character:PivotTo(CF.lookAt(position, look))
end

place(player, V3.new(-4, 4, 52), V3.new(-4, 4, 0))
place(friend, V3.new(12, 4, 40), V3.new(8, 4, 0))
sim:Advance(4)
do -- both ends of the portal
	local Layout = sim:Require("Shared.Config.WorldLayout")
	place(player, Layout.HomeSpawn.Position, Layout.HomeSpawn.Position - V3.zAxis)
	sim:Advance(4)
	save("portal", { actors = actors(), gui = exportScreens(player) })
	place(player, V3.new(-4, 4, 52), V3.new(-4, 4, 0))
	sim:Advance(4)
end
save("plaza", { actors = actors(), gui = exportScreens(player) })
for name, at in { park = V3.new(-10, 4, -314), forest = V3.new(-346, 4, -89) } do
	place(player, at, at + V3.new(-10, 0, -8))
	sim:Advance(6)
	save(name, { actors = actors(), gui = exportScreens(player) })
end

sim:Call(player, "Housing_Visit", player.UserId)
sim:Advance(3)
save("room", { lot = cframe(sim:Require("Shared.Config.WorldLayout").InteriorOrigin(player:GetAttribute("HomeLot"))), actors = actors(), gui = exportScreens(player) })
local lot = player:GetAttribute("HomeLot")
local lotCf = sim:Require("Shared.Config.WorldLayout").Lots[lot]
sim:Await(function()
	return sim:Require("Services.HousingService").GrantHouse(player, "house_family")
end)
sim:Call(player, "Housing_SetActive", "house_family")
place(player, (lotCf * CF.new(-14, 4, -50)).Position, (lotCf * CF.new(20, 4, -50)).Position)
sim:Advance(6)
place(player, (lotCf * CF.new(-9, 4, -40)).Position, (lotCf * CF.new(-2, 4, 0)).Position)
sim:Advance(4)
save("home", { lot = cframe(lotCf), actors = actors(), gui = exportScreens(player) })

place(player, V3.new(-4, 4, 52), V3.new(-4, 4, 0))
sim:Advance(4)
for _, menu in { "Inventory", "EggShop", "Housing", "Map" } do
	sim.task.spawn(Menus.Open, menu)
	sim:Advance(2)
	save(menu, { actors = actors(), gui = exportScreens(player) })
end
Menus.Close()
do -- everything around backpack, shop and trading
	local Data = sim:Require("Services.DataService")
	local data = Data.Get(player)
	sim:Require("Services.VehicleService").Grant(player, "veh_scooter")
	for id, count in { toy_ball = 120, toy_plush = 3, food_pizza = 12, food_cake = 2, gift_small = 2, egg_basic = 3, egg_royal = 1 } do
		sim:Require("Services.InventoryService").Add(player, id, count)
	end
	local slot = 2
	for uid in data.EquippedPets do
		slot += 1
		sim:Call(player, "Hotbar_Set", slot, "Pet", uid)
	end
	sim:Call(player, "Hotbar_Set", 5, "Item", "toy_ball")
	sim:Advance(1)
	local function shot(name: string, menu: string?, args: any?, wait: number?)
		if menu then
			sim.task.spawn(Menus.Open, menu, args)
		end
		sim:Advance(wait or 1)
		save(name, { actors = actors(), gui = exportScreens(player) })
	end
	shot("Backpack", "Backpack", { Category = "Pets" })
	sim.task.spawn(Menus.Open, "Backpack", { Category = "Eggs" })
	sim:Advance(1)
	sim:Click(player, "Ei", player.PlayerGui.Menu_Backpack.Root.Window.Content.Grid)
	shot("BackpackCard")
	Menus.Close()
	player.PlayerGui.Hud.Root.Hotbar.Edit.Activated:Fire()
	shot("HotbarEdit")
	player.PlayerGui.Hud.Root.Hotbar.Edit.Activated:Fire()
	shot("ShopStart", "Premium")
	shot("ShopAnimals", "Premium", { Tab = "animals" })
	shot("Settings", "Settings")
	local n = 0
	for uid, pet in data.Pets do
		n += 1
		pet.Favorite = nil
		if n <= 7 then
			sim:Call(player, "Album_Set", if n <= 4 then "Offer" else "Maybe", uid, true)
			sim:Advance(0.5)
		end
	end
	for _, id in { "crystal_dragon", "owl", "griffin" } do
		sim:Call(player, "Album_Set", "Want", id, true)
		sim:Advance(0.5)
	end
	shot("Album", "Album")
	for _, who in { player, friend } do
		Data.Get(who).Flags.TradePlaytime = 1e5
	end
	sim:Call(friend, "Trade_Request", player.UserId)
	sim:Call(player, "Trade_Respond", friend.UserId, true)
	sim:Advance(1)
	n = 0
	for uid in data.Pets do
		n += 1
		if n <= 3 then
			sim:Call(player, "Trade_SetPet", uid, true)
			sim:Advance(0.5)
		end
	end
	for uid in Data.Get(friend).Pets do
		sim:Call(friend, "Trade_SetPet", uid, true)
		sim:Advance(0.5)
	end
	sim:Call(player, "Trade_Say", "hello")
	sim:Call(friend, "Trade_Wish", "toy_ball")
	shot("Trade")
	sim:Call(player, "Trade_Cancel")
	Menus.Close()
	sim:Advance(6)
	for _, id in { "koala", "red_panda", "starlight_pony" } do
		pcall(pet, player, id, "Normal", 0, false)
	end
	shot("JournalNews", nil, nil, 3)
	local news = player.PlayerGui:FindFirstChild("JournalNews")
	if news then
		sim:Click(player, "Fertig", news)
	end
end
player:SetAttribute("HouseTravelTo", "house_family")
player:SetAttribute("HouseTravel", "Willkommen zu Hause!")
sim:Advance(0.6)
save("loading", { actors = actors(), gui = exportScreens(player) })
player:SetAttribute("HouseTravel", nil)
sim:Advance(2)
sim.task.spawn(Menus.Open, "EggShop", { Egg = "egg_pixel" })
sim:Advance(2)
save("PixelEgg", { actors = actors(), gui = exportScreens(player) })
for _, w in sim.Warnings do
	print("warn", w:sub(1, 200))
end
