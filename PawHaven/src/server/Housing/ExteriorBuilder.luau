--!strict
-- House on a lot: exterior model, entrance, name sign and mailbox (opens the house selection).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HouseModelBuilder = require(ReplicatedStorage.Shared.Builders.HouseModelBuilder)
local Kit = require(ReplicatedStorage.Shared.Builders.Furniture.Kit)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local SIGN_OFFSET = CFrame.new(13, 0, -26)
local MAILBOX_OFFSET = CFrame.new(-8, 0, -26)
local EXIT_DISTANCE = 7

local ExteriorBuilder = {}

local function buildSign(cf: CFrame, text: string): Model
	local b = Kit.new("Sign", cf)
	b.Box(0.5, 4.6, 0.5, -4.2, 0, 0, Kit.C.DarkWood, Enum.Material.Wood)
	b.Box(0.5, 4.6, 0.5, 4.2, 0, 0, Kit.C.DarkWood, Enum.Material.Wood)
	-- the posts stand beside the board, in front of it they would cover the name
	local board = b.Box(8, 2.6, 0.4, 0, 2.2, 0, Kit.C.Cream, Enum.Material.Wood)
	b.Box(9.4, 0.4, 0.8, 0, 4.7, 0, Color3.fromRGB(255, 122, 89), Enum.Material.Wood)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.MaxDistance = 120
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.TextScaled = true
		label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		label.TextColor3 = Color3.fromRGB(62, 48, 74)
		label.Text = text
		label.Parent = gui
		local padding = Instance.new("UIPadding")
		padding.PaddingTop, padding.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.1, 0)
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
		padding.Parent = label
		gui.Parent = board
	end
	return b.Model
end

local function buildMailbox(cf: CFrame, lot: number, ownerName: string): Model
	local b = Kit.new("Mailbox", cf)
	local coral, wood, metal = Color3.fromRGB(255, 122, 89), Enum.Material.Wood, Enum.Material.Metal
	b.Cyl(2.6, 0.3, 0, 0, 0, Kit.C.Stone, Enum.Material.Slate)
	b.Box(0.6, 3.2, 0.6, 0, 0, 0, Kit.C.DarkWood, wood)
	b.Box(1.7, 0.3, 2.5, 0, 3.1, 0, Kit.C.DarkWood, wood)
	-- box with a round top; the flap faces the street
	local box = b.Box(1.6, 1, 2.4, 0, 3.4, 0, coral, metal)
	box.Name = "Box"
	b.Cyl(1.6, 2.4, 0, 3.2, 0, coral, metal, 90)
	b.Box(1.3, 0.9, 0.12, 0, 3.55, -1.22, Kit.C.Cream, metal)
	b.Ball(0.25, 0.25, 0.25, 0, 4.1, -1.32, Kit.C.Gold, metal)
	-- raised flag and a letter that peeks out
	b.Box(0.12, 1.5, 0.2, 0.9, 4, 0.5, Kit.C.Yellow, metal)
	b.Box(0.14, 0.55, 0.8, 0.9, 5, 0.2, Kit.C.Yellow, metal)
	b.Box(0.9, 0.6, 0.1, -0.1, 3.95, -1.32, Kit.C.White, nil, 0, 0, 12)
	box:SetAttribute("InteractType", "Mailbox")
	box:SetAttribute("InteractId", tostring(lot))
	box:SetAttribute("PromptText", "Haus auswählen")
	box:SetAttribute("ObjectText", "Briefkasten von " .. ownerName)
	box:AddTag("Interact")
	return b.Model
end

function ExteriorBuilder.Build(lot: number, houseId: string, ownerName: string): Model
	local cf = WorldLayout.Lots[lot]
	local model = HouseModelBuilder.BuildAt(houseId, cf)
	model.Name = "House_" .. lot
	local door = model:FindFirstChild("Door") :: BasePart
	door:SetAttribute("InteractType", "HouseDoor")
	door:SetAttribute("InteractId", tostring(lot))
	door:SetAttribute("PromptText", "Eintreten")
	door:SetAttribute("ObjectText", "Haus von " .. ownerName)
	door:AddTag("Interact")
	buildSign(cf * SIGN_OFFSET, "Haus von " .. ownerName).Parent = model
	buildMailbox(cf * MAILBOX_OFFSET, lot, ownerName).Parent = model
	return model
end

-- Show house for a lot without owner: only to look at, no entrance and no mailbox.
function ExteriorBuilder.BuildShow(lot: number, houseId: string): Model
	local cf = WorldLayout.Lots[lot]
	local model = HouseModelBuilder.BuildAt(houseId, cf)
	model.Name = "Show_" .. lot
	buildSign(cf * SIGN_OFFSET, "Noch frei: " .. Houses[houseId].Name).Parent = model
	return model
end

-- Where somebody stands after leaving the house: in front of the door, looking at the street.
function ExteriorBuilder.ExitCFrame(lot: number, exterior: Model?): CFrame
	local cf = WorldLayout.Lots[lot]
	local door = exterior and exterior:FindFirstChild("Door") :: BasePart?
	local spot = if door then cf:PointToObjectSpace(door.Position) else Vector3.new(0, 0, -20)
	return cf * CFrame.new(spot.X, 3.6, spot.Z - EXIT_DISTANCE)
end

return ExteriorBuilder
