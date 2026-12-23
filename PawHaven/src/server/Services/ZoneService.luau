--!strict
-- Zones are parts tagged "Zone" with the attribute ZoneId. Membership is computed on the server from the
-- character position, so clients cannot claim to be somewhere.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Bus = require(script.Parent.Parent.Bus)

local TICK = 0.5

local ZoneService = {}
local current: { [Player]: { [string]: boolean } } = {}

local function contains(part: BasePart, position: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

function ZoneService.IsIn(player: Player, zoneId: string): boolean
	local zones = current[player]
	return zones ~= nil and zones[zoneId] == true
end

function ZoneService.GetZones(player: Player): { [string]: boolean }
	return current[player] or {}
end

function ZoneService._update()
	local parts = CollectionService:GetTagged("Zone")
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local now: { [string]: boolean } = {}
		if root then
			for _, part in parts do
				local id = part:GetAttribute("ZoneId")
				if type(id) == "string" and not now[id] and contains(part :: BasePart, root.Position) then
					now[id] = true
				end
			end
		end
		local before = current[player] or {}
		current[player] = now
		for id in now do
			if not before[id] then
				Bus.Fire("ZoneEntered", player, { ZoneId = id })
			end
		end
	end
end

function ZoneService.Start()
	Players.PlayerRemoving:Connect(function(player)
		current[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			ZoneService._update()
		end
	end)
end

return ZoneService
