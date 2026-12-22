--!strict
-- House on a lot: exterior model, entrance and name sign.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HouseModelBuilder = require(ReplicatedStorage.Shared.Builders.HouseModelBuilder)
local Kit = require(ReplicatedStorage.Shared.Builders.Furniture.Kit)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local SIGN_OFFSET = CFrame.new(13, 0, -26)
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
