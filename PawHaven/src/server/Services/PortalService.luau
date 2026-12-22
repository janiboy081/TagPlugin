--!strict
-- Whoever walks into the light of a portal (WorldLayout.Portals) comes out on the other side.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local HousingService = require(script.Parent.HousingService)

local TICK = 0.15
local HALF_WIDTH, HALF_DEPTH, HEIGHT = 6, 3.5, 14 -- even the fastest walk needs several ticks to cross it

local PortalService = {}

-- The portal in whose light this position is.
function PortalService.At(position: Vector3): WorldLayout.Portal?
	for _, portal in WorldLayout.Portals do
		local d = position - portal.Position
		if math.abs(d.X) <= HALF_WIDTH and math.abs(d.Z) <= HALF_DEPTH and d.Y > -2 and d.Y < HEIGHT then
			return portal
		end
	end
	return nil
end

function PortalService.Start()
	task.spawn(function()
		while true do
			task.wait(TICK)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local portal = if root and root:IsA("BasePart") then PortalService.At(root.Position) else nil
				if portal then
					task.spawn(HousingService.Teleport, player, portal.Text, portal.Arrival)
				end
			end
		end
	end)
end

return PortalService
