--!strict
--[[
	WaypointController - guides the player to a place in the world.
		local token = WaypointController.Show(position, "Spielplatz")
		WaypointController.Hide(token)   -- only if that guidance is still the current one; Hide() always

	A short beam and a floating arrow point from the character towards the target, a marker with the distance
	floats above it and a pill at the top of the screen cancels the guidance. Between town and residential area it leads
	to the portal first. Hides itself on arrival.
	The instances are created once per guidance; the frame loop only moves them.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local ARRIVE_RADIUS = 14
local BEAM_LENGTH = 45
local ARROW_DISTANCE = 7
local STUDS_PER_METER = 3
local FLOOR_DIFFERENCE = 300 -- more vertical distance means: player and target are not in the same place (interiors)
local COLOR = Theme.Colors.Warning

local WaypointController = {}
WaypointController.Changed = Signal.new() -- (active: boolean, arrived: boolean?)

local current: { Token: number, Maid: Maid.Maid }? = nil
local lastToken = 0

local function ghostPart(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = COLOR
	part.Material = Enum.Material.Neon
	part.Parent = parent
	return part
end

local function buildMarker(anchor: BasePart, label: string): TextLabel
	local gui = UIKit.New("BillboardGui", {
		Name = "Marker",
		Size = UDim2.fromOffset(170, 64),
		StudsOffsetWorldSpace = Vector3.new(0, 9, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = anchor,
	})
	local card = UIKit.Panel({ Size = UDim2.fromScale(1, 1), Radius = 18, Stroke = COLOR, Parent = gui })
	UIKit.Text({
		Text = "📍 " .. label,
		FontFace = Theme.Fonts.Bold,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 0, 24),
		Parent = card,
	})
	return UIKit.Text({
		Style = "Small",
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 34),
		Size = UDim2.new(1, -16, 0, 20),
		Parent = card,
	})
end

local function buildPill(maid: Maid.Maid): TextLabel
	local gui, root = UIKit.Screen("Waypoint", Theme.Layer.Hud)
	maid:Add(gui)
	local pill = UIKit.Panel({
		Name = "Pill",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if UIKit.IsPhone() then 74 else 62),
		Size = UDim2.fromOffset(330, 44),
		Radius = Theme.Corner.Pill,
		Stroke = COLOR,
		Parent = root,
	})
	local text = UIKit.Text({
		Name = "Info",
		Text = "",
		FontFace = Theme.Fonts.Bold,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(18, 0),
		Size = UDim2.new(1, -72, 1, 0),
		Parent = pill,
	})
	UIKit.CloseButton({
		Name = "Cancel",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(46, 40),
		Parent = pill,
		OnClick = function()
			WaypointController.Hide()
		end,
	})
	return text
end

function WaypointController.IsActive(): boolean
	return current ~= nil
end

local function stop(arrived: boolean)
	local active = current
	if active then
		current = nil
		active.Maid:Clean()
		WaypointController.Changed:Fire(false, arrived)
	end
end

function WaypointController.Hide(token: number?)
	if current and (token == nil or current.Token == token) then
		stop(false)
	end
end

-- arriveRadius: horizontal distance (studs) at which the guidance ends
function WaypointController.Show(position: Vector3, label: string, arriveRadius: number?): number
	if current then
		current.Maid:Clean()
	end
	local maid = Maid.new()
	lastToken += 1
	local token = lastToken
	current = { Token = token, Maid = maid }
	local radius = arriveRadius or ARRIVE_RADIUS

	local folder = maid:Add(Instance.new("Folder"))
	folder.Name = "Waypoint"
	folder.Parent = workspace
	local anchor = ghostPart("Anchor", Vector3.one, folder)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(position)
	local tip = ghostPart("Tip", Vector3.one, folder)
	tip.Transparency = 1
	local left = ghostPart("ArrowL", Vector3.new(0.35, 0.35, 1.9), folder)
	local right = ghostPart("ArrowR", Vector3.new(0.35, 0.35, 1.9), folder)

	local startPoint = maid:Add(Instance.new("Attachment"))
	startPoint.Name = "WaypointStart"
	startPoint.Position = Vector3.new(0, -2.4, 0)
	local endPoint = Instance.new("Attachment")
	endPoint.Parent = tip
	local beam = Instance.new("Beam")
	beam.Attachment0 = startPoint
	beam.Attachment1 = endPoint
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Width0 = 0.4
	beam.Width1 = 1.4
	beam.LightEmission = 0.6
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(COLOR, Theme.Colors.Primary)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Enabled = false
	beam.Parent = folder

	local distanceLabel = buildMarker(anchor, label)
	local pillText = buildPill(maid)
	pillText.Text = "📍 " .. label

	local direction: Vector3? = nil
	local shown = ""
	local clock = 0
	local function update(dt: number)
		clock += dt
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			beam.Enabled = false
			return
		end
		if startPoint.Parent ~= root then
			startPoint.Parent = root -- also after a respawn
		end
		local from = root.Position
		local portal = WorldLayout.PortalBetween(from, position)
		local goal = portal or position
		if anchor.Position ~= goal then
			anchor.CFrame = CFrame.new(goal)
		end
		local flat = Vector3.new(goal.X - from.X, 0, goal.Z - from.Z)
		local distance = flat.Magnitude
		local otherPlace = math.abs(position.Y - from.Y) > FLOOR_DIFFERENCE
		if not otherPlace and not portal and distance <= radius then
			stop(true)
			return
		end

		local text = if otherPlace
			then "Geh zuerst nach draußen"
			else `{if portal then "Portal: " else ""}{math.max(1, math.round(distance / STUDS_PER_METER))} m`
		if text ~= shown then
			shown = text
			distanceLabel.Text = text
			pillText.Text = `📍 {label} · {text}`
		end

		local visible = not otherPlace and distance > 0.1
		beam.Enabled = visible
		left.Transparency = if visible then 0 else 1
		right.Transparency = left.Transparency
		if not visible then
			return
		end
		local wanted = flat.Unit
		local before = direction or wanted
		local mixed = before:Lerp(wanted, 1 - math.exp(-10 * dt))
		-- opposite vectors can cancel each other out
		local dir = if mixed.Magnitude > 0.05 then mixed.Unit else wanted
		direction = dir
		local ground = from - Vector3.new(0, 2.4, 0)
		tip.CFrame = CFrame.new(ground + dir * math.min(distance, BEAM_LENGTH))
		local at = from + dir * (ARROW_DISTANCE + math.sin(clock * 5) * 0.6) + Vector3.new(0, 1.2, 0)
		local facing = CFrame.lookAt(at, at + dir)
		left.CFrame = facing * CFrame.Angles(0, math.rad(-38), 0) * CFrame.new(0, 0, 0.95)
		right.CFrame = facing * CFrame.Angles(0, math.rad(38), 0) * CFrame.new(0, 0, 0.95)
	end
	maid:Add(RunService.RenderStepped:Connect(update))
	WaypointController.Changed:Fire(true)
	update(0)
	return token
end

return WaypointController
