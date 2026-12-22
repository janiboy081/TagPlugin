--!strict
--[[
	Decorate mode. Two states:
	  browse  - furniture bar at the bottom; clicking a placed piece selects it
	  ghost   - a translucent copy shows where the piece will stand (green = allowed, red = not)
	The ghost follows the mouse (touch: the screen centre) until it is pinned. Touch: a tap pins it at the tapped
	spot, the ✔ button confirms. Mouse: a click places it directly. Placed pieces start pinned at their position.
	Everything is computed with PlacementRules on the replicated room; the server checks again.
]]
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureModelBuilder = require(ReplicatedStorage.Shared.Builders.FurnitureModelBuilder)
local HouseThemes = require(ReplicatedStorage.Shared.Config.HouseThemes)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Net = require(ReplicatedStorage.Shared.Net)
local PlacementRules = require(ReplicatedStorage.Shared.PlacementRules)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local MenuController = require(Client.MenuController)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local UIKit = require(Client.UI.UIKit)

type Placed = PlacementRules.Placed
type Room = { Lot: number, HouseId: string, Origin: CFrame, Interior: Instance, IsOwner: boolean }
type Ghost = {
	Id: string, -- furniture id
	PlacementId: string?, -- set when an existing piece is edited
	Model: Model,
	Highlight: Highlight,
	Placed: Placed,
	Rotation: number,
	Pinned: boolean,
	Valid: boolean,
	Reason: string?,
}

local KEY_REPEAT = 0.16
local GHOST_TRANSPARENCY = 0.35
local GREEN, RED = Theme.Colors.Success, Theme.Colors.Danger

local player = Players.LocalPlayer

local DecorateController = {}
DecorateController.Changed = Signal.new() -- (active: boolean)

local maid: Maid.Maid? = nil
local room: Room? = nil
local ghost: Ghost? = nil
local guestStock: { [string]: number } = {} -- stock of the owner while decorating as a helper
local group = ""
local overUi = false
local sending = false
local refreshBrowse: (() -> ())? = nil
local refreshAction: (() -> ())? = nil

-- Room data ---------------------------------------------------------------------------------------

local function currentRoom(): Room?
	local lot = player:GetAttribute("InHouseLot") :: number?
	local folder = workspace:FindFirstChild("Interiors")
	local interior = if lot and folder then folder:FindFirstChild("Interior_" .. lot) else nil
	local houseId = interior and interior:GetAttribute("HouseId") :: string?
	if not lot or not interior or not houseId or not Houses[houseId] then
		return nil
	end
	return {
		Lot = lot,
		HouseId = houseId,
		Origin = WorldLayout.InteriorOrigin(lot),
		Interior = interior,
		IsOwner = interior:GetAttribute("OwnerId") == player.UserId,
	}
end

local function placedPieces(): { [string]: Placed }
	local out: { [string]: Placed } = {}
	local folder = room and room.Interior:FindFirstChild("Furniture")
	if folder then
		for _, model in folder:GetChildren() do
			local id = model:GetAttribute("FurnitureId") :: string?
			if id and Furniture[id] then
				out[model.Name] = {
					Id = id,
					X = model:GetAttribute("PX") :: number,
					Y = model:GetAttribute("PY") :: number,
					Z = model:GetAttribute("PZ") :: number,
					R = model:GetAttribute("PR") :: number,
				}
			end
		end
	end
	return out
end

local function stock(): { [string]: number }
	if not room or not room.IsOwner then
		return guestStock
	end
	local out: { [string]: number } = {}
	for id, count in ClientData.Get().Inventory do
		if Furniture[id] and count > 0 then
			out[id] = count
		end
	end
	return out
end

-- Ghost -------------------------------------------------------------------------------------------

local function setHidden(placementId: string, hidden: boolean)
	local folder = room and room.Interior:FindFirstChild("Furniture")
	local model = folder and folder:FindFirstChild(placementId)
	if model then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
end

local function clearGhost()
	local old = ghost
	if not old then
		return
	end
	ghost = nil
	if old.PlacementId then
		setHidden(old.PlacementId, false)
	end
	old.Model:Destroy()
end

local function showState()
	if refreshBrowse then
		refreshBrowse()
	end
	if refreshAction then
		refreshAction()
	end
end

local function setPlaced(g: Ghost, placed: Placed)
	local here = room
	if not here then
		return
	end
	g.Placed = placed
	g.Model:PivotTo(PlacementRules.ToWorld(here.Origin, placed))
	local valid, reason = PlacementRules.Check(here.HouseId, placedPieces(), placed, g.PlacementId)
	g.Valid, g.Reason = valid, reason
	g.Highlight.FillColor = if valid then GREEN else RED
	g.Highlight.OutlineColor = g.Highlight.FillColor
	if refreshAction then
		refreshAction()
	end
end

-- Placement below a ray in world space.
local function aim(g: Ghost, ray: Ray): Placed?
	local here = room
	if not here then
		return nil
	end
	return PlacementRules.FromRay(
		here.HouseId,
		g.Id,
		here.Origin:PointToObjectSpace(ray.Origin),
		here.Origin:VectorToObjectSpace(ray.Direction),
		g.Rotation
	)
end

local function pointerRay(): Ray?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local at = if UIKit.IsTouch() then camera.ViewportSize * Vector2.new(0.5, 0.48) else UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(at.X, at.Y)
end

local function startGhost(furnitureId: string, placementId: string?, from: Placed?, rotation: number?)
	clearGhost()
	local here = room
	if not here then
		return
	end
	local model = FurnitureModelBuilder.Build(furnitureId)
	model.Name = "DecorateGhost"
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide = false
			item.CanQuery = false
			item.CastShadow = false
			item.Transparency = math.max(item.Transparency, GHOST_TRANSPARENCY)
		elseif item:IsA("Light") then
			item.Enabled = false
		end
	end
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.6
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
	local g: Ghost = {
		Id = furnitureId,
		PlacementId = placementId,
		Model = model,
		Highlight = highlight,
		Placed = from or PlacementRules.Clamp(here.HouseId, PlacementRules.Normalize(here.HouseId, furnitureId, 0, 3, 0, 0)),
		Rotation = if from then from.R else rotation or 0,
		Pinned = from ~= nil,
		Valid = false,
	}
	ghost = g
	if placementId then
		setHidden(placementId, true)
	end
	local ray = if g.Pinned then nil else pointerRay()
	setPlaced(g, (ray and aim(g, ray)) or g.Placed)
	model.Parent = workspace
	showState()
end

local function cancelGhost()
	clearGhost()
	showState()
end

local function rotate(degrees: number)
	local g, here = ghost, room
	if not g or not here or Furniture[g.Id].Surface == "Wall" then
		return -- wall pieces turn with the wall they hang on
	end
	g.Rotation = (g.Rotation + degrees) % 360
	local p = g.Placed
	setPlaced(g, PlacementRules.Clamp(here.HouseId, PlacementRules.Normalize(here.HouseId, g.Id, p.X, p.Y, p.Z, g.Rotation)))
end

local function confirm()
	local g = ghost
	if not g or sending then
		return
	end
	if not g.Valid then
		Toast.Show(g.Reason or "Hier passt es nicht.", "error")
		return
	end
	sending = true
	local p = g.Placed
	local left = (stock()[g.Id] or 0) - 1
	local ok
	if g.PlacementId then
		ok = Toast.Call("Housing_Move", g.PlacementId, p.X, p.Y, p.Z, p.R)
	else
		ok = Toast.Call("Housing_Place", g.Id, p.X, p.Y, p.Z, p.R)
	end
	sending = false
	if not ok or ghost ~= g then
		return
	end
	if not g.PlacementId and left > 0 then
		startGhost(g.Id, nil, nil, g.Rotation) -- next one of the same kind
	else
		cancelGhost()
	end
end

local function pickup()
	local g = ghost
	if not g or not g.PlacementId or sending then
		return
	end
	sending = true
	local ok = Toast.Call("Housing_Pickup", g.PlacementId)
	sending = false
	if ok and ghost == g then
		cancelGhost()
	end
end

-- Click or tap into the world.
local function onWorldClick(ray: Ray)
	local g, here = ghost, room
	if not here or sending then
		return
	end
	if g then
		local placed = aim(g, ray)
		if placed then
			setPlaced(g, placed)
		end
		if g.Pinned or UIKit.IsTouch() then
			g.Pinned = true
			showState()
		else
			confirm()
		end
		return
	end
	local pieces = placedPieces()
	local id = PlacementRules.Pick(
		pieces,
		here.Origin:PointToObjectSpace(ray.Origin),
		here.Origin:VectorToObjectSpace(ray.Direction)
	)
	if id then
		startGhost(pieces[id].Id, id, pieces[id])
	end
end
DecorateController._click = onWorldClick -- used by tests

-- Interface ---------------------------------------------------------------------------------------

local function trackPointer(bar: GuiObject)
	bar.Active = true -- clicks on the bar must not reach the world
	bar.MouseEnter:Connect(function()
		overUi = true
	end)
	bar.MouseLeave:Connect(function()
		overUi = false
	end)
end

local function buildBrowse(root: Frame, m: Maid.Maid)
	local bar = UIKit.Panel({
		Name = "Browse",
		BackgroundColor3 = Theme.Colors.Background,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -24, 0, 236),
		Radius = Theme.Corner.Window,
		Parent = root,
	})
	UIKit.New("UISizeConstraint", { MaxSize = Vector2.new(1080, 236), Parent = bar })
	trackPointer(bar)
	local counter = UIKit.Text({ Style = "Heading", Text = "", Position = UDim2.fromOffset(20, 13), Size = UDim2.new(1, -420, 0, 28), Parent = bar })
	UIKit.Button({
		Name = "Finish",
		Text = "Fertig ✔",
		Color = Theme.Colors.Success,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 8),
		Size = UDim2.fromOffset(140, 42),
		Parent = bar,
		OnClick = function()
			DecorateController.Exit()
		end,
	})
	UIKit.Button({
		Name = "Shop",
		Text = "🛋️ Möbel kaufen",
		Color = Theme.Colors.Secondary,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -164, 0, 8),
		Size = UDim2.fromOffset(190, 42),
		Visible = room ~= nil and room.IsOwner,
		Parent = bar,
		OnClick = function()
			MenuController.Open("FurnitureShop")
		end,
	})
	local tabs = UIKit.New("ScrollingFrame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 56),
		Size = UDim2.new(1, -32, 0, 42),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		Parent = bar,
	}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }) })
	local list = UIKit.New("ScrollingFrame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 100),
		Size = UDim2.new(1, -24, 1, -104),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Theme.Colors.TextSoft,
		Parent = bar,
	}, {
		UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) }),
		UIKit.Padding(5),
	})
	local empty = UIKit.Text({
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(20, 110),
		Size = UDim2.new(1, -40, 0, 90),
		Parent = bar,
	})

	local shown = "" -- signature of the visible cards, avoids rebuilding the 3D previews without need
	local function render()
		bar.Visible = ghost == nil
		if ghost then
			overUi = false
			return
		end
		local items = stock()
		local perGroup: { [string]: number } = {}
		for id, count in items do
			perGroup[Furniture[id].Group] = (perGroup[Furniture[id].Group] or 0) + count
		end
		if not perGroup[group] then
			group = ""
			for _, name in HouseThemes.FurnitureGroups do
				if perGroup[name] then
					group = name
					break
				end
			end
		end
		local count = 0
		for _ in placedPieces() do
			count += 1
		end
		if room then
			counter.Text = `Einrichten   {count} / {Houses[room.HouseId].FurnitureLimit} Möbel`
		end
		local ids: { string } = {}
		for id in items do
			if Furniture[id].Group == group then
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			return Furniture[a].Name < Furniture[b].Name
		end)
		local parts = { group }
		for _, name in HouseThemes.FurnitureGroups do
			table.insert(parts, tostring(perGroup[name] or 0))
		end
		for _, id in ids do
			table.insert(parts, id .. items[id])
		end
		local signature = table.concat(parts, "|")
		if signature == shown then
			return
		end
		shown = signature
		for _, holder in { tabs, list } do
			for _, child in holder:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
		end
		empty.Text = if #ids > 0
			then ""
			elseif room and room.IsOwner then "Dein Lager ist leer. Im Möbelhaus gibt es alles für dein Zuhause!\nTippe ein Möbelstück im Raum an, um es zu verschieben."
			else "Das Lager ist leer. Tippe ein Möbelstück im Raum an, um es zu verschieben."
		for order, name in HouseThemes.FurnitureGroups do
			local amount = perGroup[name]
			if amount then
				local active = name == group
				local tab = UIKit.Button({
					Name = "Tab_" .. name,
					Text = `{HouseThemes.GroupIcons[name]} {name} ({amount})`,
					TextSize = 15,
					Color = if active then Theme.Colors.Secondary else Theme.Colors.SurfaceAlt,
					TextColor3 = if active then Theme.Colors.TextOnColor else Theme.Colors.Text,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(40, 40),
					LayoutOrder = order,
					Parent = tabs,
					OnClick = function()
						group = name
						if refreshBrowse then
							refreshBrowse()
						end
					end,
				})
				UIKit.Padding(0, 12).Parent = tab
			end
		end
		for order, id in ids do
			UIKit.ItemCard({
				Id = id,
				Count = items[id],
				Subtitle = if items[id] == 1 then "1 Stück" else items[id] .. " Stück",
				Props = { Name = "Card_" .. id, Size = UDim2.fromOffset(112, 118), LayoutOrder = order, Parent = list },
				OnClick = function()
					startGhost(id, nil)
				end,
			})
		end
	end
	refreshBrowse = render
	render()
	m:Add(ClientData.OnChanged("Inventory", function()
		if room and room.IsOwner then
			render()
		end
	end))
end

local function buildAction(root: Frame)
	local bar = UIKit.Panel({
		Name = "Action",
		BackgroundColor3 = Theme.Colors.Background,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(860, 112),
		Radius = Theme.Corner.Window,
		Visible = false,
		Parent = root,
	})
	trackPointer(bar)
	local title = UIKit.Text({ Style = "Heading", Text = "", Position = UDim2.fromOffset(20, 10), Size = UDim2.new(0.5, -20, 0, 26), Parent = bar })
	local status = UIKit.Text({
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 15,
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.new(0.5, -20, 0, 24),
		Parent = bar,
	})
	local row = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 46),
		Size = UDim2.new(1, -32, 0, 54),
		Parent = bar,
	}, {
		UIKit.List({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
		}),
	})
	local order = 0
	local function button(name: string, text: string, width: number, color: Color3, onClick: () -> ()): TextButton
		order += 1
		return UIKit.Button({
			Name = name,
			Text = text,
			Color = color,
			Size = UDim2.fromOffset(width, 50),
			LayoutOrder = order,
			Parent = row,
			OnClick = onClick,
		})
	end
	local left = button("RotateLeft", "⟲", 60, Theme.Colors.Secondary, function()
		rotate(15)
	end)
	local right = button("RotateRight", "⟳", 60, Theme.Colors.Secondary, function()
		rotate(-15)
	end)
	local quarter = button("Rotate90", "90°", 70, Theme.Colors.Secondary, function()
		rotate(90)
	end)
	local move = button("Move", "Verschieben", 150, Theme.Colors.Secondary, function()
		if ghost then
			ghost.Pinned = false
			showState()
		end
	end)
	local pack = button("Pack", "Einpacken", 130, Theme.Colors.Warning, pickup)
	local ok = button("Confirm", "Hinstellen ✔", 160, Theme.Colors.Success, confirm)
	button("Cancel", "Abbrechen", 130, Theme.Colors.Danger, cancelGhost)

	refreshAction = function()
		local g = ghost
		bar.Visible = g ~= nil
		if not g then
			return
		end
		local turns = Furniture[g.Id].Surface ~= "Wall"
		left.Visible, right.Visible, quarter.Visible = turns, turns, turns
		move.Visible = g.Pinned and not UIKit.IsTouch()
		pack.Visible = g.PlacementId ~= nil
		title.Text = Furniture[g.Id].Name
		UIKit.SetEnabled(ok, g.Valid, Theme.Colors.Success)
		status.TextColor3 = if g.Valid then Theme.Colors.TextSoft else Theme.Colors.Danger
		status.Text = if not g.Valid
			then g.Reason or ""
			elseif UIKit.IsTouch() then "Tippe auf die Stelle, wo es stehen soll."
			elseif g.Pinned then "Klicke auf eine neue Stelle oder drehe es."
			elseif turns then "Klicken = hinstellen, R = drehen, X = abbrechen"
			else "Klicken = aufhängen, X = abbrechen"
	end
end

-- Mode --------------------------------------------------------------------------------------------

function DecorateController.IsActive(): boolean
	return maid ~= nil
end

function DecorateController.Exit()
	local m = maid
	if not m then
		return
	end
	maid = nil
	clearGhost()
	refreshBrowse, refreshAction = nil, nil
	m:Clean()
	room = nil
	overUi, sending = false, false
	player:SetAttribute("Decorating", nil)
	DecorateController.Changed:Fire(false)
end

-- Yields for helpers (their stock comes from the server).
function DecorateController.Enter()
	if maid then
		return
	end
	local here = currentRoom()
	if not here or not player:GetAttribute("CanDecorate") then
		Toast.Show("Einrichten kannst du nur in deinem Haus oder bei Freunden, die es dir erlauben.", "info")
		return
	end
	if not here.IsOwner then
		local ok, result = Toast.Call("Housing_Stock")
		if not ok or maid or player:GetAttribute("InHouseLot") ~= here.Lot then
			return
		end
		guestStock = result
	end
	local m = Maid.new()
	maid, room = m, here
	MenuController.Close()
	-- prompts of the furniture would cover the room; local setting, does not affect other players
	ProximityPromptService.Enabled = false
	m:Add(function()
		ProximityPromptService.Enabled = true
	end)
	player:SetAttribute("Decorating", true) -- lets the HUD step aside

	local gui, root = UIKit.Screen("Decorate", Theme.Layer.Hud + 5)
	m:Add(gui)
	buildAction(root)
	buildBrowse(root, m)

	local function world(processed: boolean): boolean
		return not processed and not overUi and MenuController.Current() == nil
	end
	m:Add(UserInputService.InputBegan:Connect(function(input, processed)
		if not world(processed) then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local ray = pointerRay()
			if ray then
				onWorldClick(ray)
			end
		elseif input.KeyCode == Enum.KeyCode.R then
			rotate(15)
		elseif input.KeyCode == Enum.KeyCode.X then
			cancelGhost()
		end
	end))
	m:Add(UserInputService.TouchTapInWorld:Connect(function(position, processed)
		local camera = workspace.CurrentCamera
		if world(processed) and camera then
			onWorldClick(camera:ScreenPointToRay(position.X, position.Y))
		end
	end))
	local held = 0
	m:Add(RunService.RenderStepped:Connect(function(dt)
		local g = ghost
		if not g or sending then
			return
		end
		held = if UserInputService:IsKeyDown(Enum.KeyCode.R) then held + dt else 0
		if held > KEY_REPEAT * 2 then
			held -= KEY_REPEAT
			rotate(15)
		end
		if g.Pinned or overUi or MenuController.Current() then
			return
		end
		local ray = pointerRay()
		local placed = ray and aim(g, ray)
		if placed then
			local p = g.Placed
			if placed.X ~= p.X or placed.Y ~= p.Y or placed.Z ~= p.Z or placed.R ~= p.R then
				setPlaced(g, placed)
			end
		end
	end))
	-- pieces may be changed by others while we decorate
	local folder = here.Interior:FindFirstChild("Furniture")
	if folder then
		m:Add(folder.ChildAdded:Connect(showState))
		m:Add(folder.ChildRemoved:Connect(function(child)
			if ghost and ghost.PlacementId == child.Name then
				clearGhost()
			end
			showState()
		end))
	end
	DecorateController.Changed:Fire(true)
end

function DecorateController.Init()
	Net.Listen("Housing_StockChanged", function(id, count)
		guestStock[id] = if count > 0 then count else nil :: any
		if room and not room.IsOwner and refreshBrowse then
			refreshBrowse()
		end
	end)
	player:GetAttributeChangedSignal("InHouseLot"):Connect(DecorateController.Exit)
	player:GetAttributeChangedSignal("CanDecorate"):Connect(function()
		if not player:GetAttribute("CanDecorate") then
			DecorateController.Exit()
		end
	end)
end

return DecorateController
