--!strict
--[[
	Small raised squares on leaves and stones (parts tagged "Knobs"), like building bricks.
	Only decoration, so the server knows nothing about them: every client puts them on the nearest parts and reuses them
	while the player walks. Off with "Einfache Grafik".
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ClientData = require(script.Parent.Parent.ClientData)

local TICK = 0.5
local RANGE = 80
local STEP = 10 -- choose again after walking this far
local MAX_KNOBS = 1500
local MAX_PER_PART = 48
local PER_TICK = 300 -- new knobs per tick, spreads the work
local CELL = 1.5 -- studs between two knobs
local SIZE, RAISED = 0.5, 0.2
local AWAY = CFrame.new(0, -800, 0)

local KnobController = {}

type Near = { Part: BasePart, Distance: number }

local parts: { [BasePart]: boolean } = {}
local shown: { [BasePart]: { Part } } = {}
local pool: { Part } = {}
local created = 0
local folder: Folder
local lastFocus: Vector3? = nil
local dirty = true
local enabled = true

local function focus(): Vector3
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

-- Positions on the four sides and the top, relative to the part. The same part always gets the same pattern.
function KnobController._layout(size: Vector3, seed: number): { CFrame }
	local out: { CFrame } = {}
	local rng = Random.new(seed)
	local area = 2 * (size.X + size.Z) * size.Y + size.X * size.Z
	local cell = math.max(CELL, math.sqrt(area / MAX_PER_PART))
	-- normal, first axis, second axis
	for _, face in {
		{ Vector3.xAxis, Vector3.zAxis, Vector3.yAxis }, { -Vector3.xAxis, Vector3.zAxis, Vector3.yAxis },
		{ Vector3.zAxis, Vector3.xAxis, Vector3.yAxis }, { -Vector3.zAxis, Vector3.xAxis, Vector3.yAxis },
		{ Vector3.yAxis, Vector3.xAxis, Vector3.zAxis },
	} do
		local normal, u, v = face[1], face[2], face[3]
		local w, h = math.abs(size:Dot(u)), math.abs(size:Dot(v))
		local nu, nv = math.max(1, math.floor(w / cell)), math.max(1, math.floor(h / cell))
		for i = 1, nu do
			for j = 1, nv do
				if math.min(w, h) > SIZE * 1.4 and rng:NextNumber() < 0.75 and #out < MAX_PER_PART then
					local freeU, freeV = math.max(0, w / nu - SIZE * 1.3) / 2, math.max(0, h / nv - SIZE * 1.3) / 2
					local a = ((i - 0.5) / nu - 0.5) * w + rng:NextNumber(-freeU, freeU)
					local b = ((j - 0.5) / nv - 0.5) * h + rng:NextNumber(-freeV, freeV)
					table.insert(out, CFrame.new(normal * math.abs(size:Dot(normal)) / 2 + u * a + v * b))
				end
			end
		end
	end
	return out
end

local function release(part: BasePart)
	local list = shown[part]
	if list then
		shown[part] = nil
		for _, knob in list do
			knob.CFrame = AWAY
			table.insert(pool, knob)
		end
	end
end

local function take(): Part?
	local knob = table.remove(pool)
	if knob or created >= MAX_KNOBS then
		return knob
	end
	created += 1
	local new = Instance.new("Part")
	new.Name = "Knob"
	new.Anchored = true
	new.CanCollide, new.CanTouch, new.CanQuery, new.CastShadow = false, false, false, false
	new.Material = Enum.Material.SmoothPlastic
	new.Size = Vector3.new(SIZE, SIZE, SIZE)
	new.Parent = folder
	return new
end

local function decorate(part: BasePart): number
	local list: { Part } = {}
	shown[part] = list
	local at = part.Position
	-- half of the cube stays inside the block, RAISED looks out
	for i, cf in KnobController._layout(part.Size, math.floor(at.X * 31 + at.Y * 17 + at.Z * 13)) do
		local knob = take()
		if not knob then
			break
		end
		local normal = cf.Position
		local size = part.Size / 2
		local inset = SIZE / 2 - RAISED
		local x = if math.abs(normal.X) >= size.X - 0.001 then normal.X - math.sign(normal.X) * inset else normal.X
		local y = if normal.Y >= size.Y - 0.001 then normal.Y - inset else normal.Y
		local z = if math.abs(normal.Z) >= size.Z - 0.001 then normal.Z - math.sign(normal.Z) * inset else normal.Z
		knob.Color = part.Color:Lerp(if i % 3 == 0 then Color3.new(0, 0, 0) else Color3.new(1, 1, 1), 0.09)
		knob.CFrame = part.CFrame * CFrame.new(x, y, z)
		table.insert(list, knob)
	end
	return #list
end

function KnobController._update()
	local here = focus()
	if not enabled then
		for part in table.clone(shown) do
			release(part)
		end
		dirty = true
		return
	end
	if not dirty and lastFocus and (here - lastFocus).Magnitude < STEP then
		return
	end
	local near: { Near } = {}
	for part in parts do
		local distance = (part.Position - here).Magnitude - part.Size.Magnitude / 2
		if distance < RANGE then
			table.insert(near, { Part = part, Distance = distance })
		elseif shown[part] and distance > RANGE + STEP then
			release(part)
		end
	end
	table.sort(near, function(a: Near, b: Near)
		return a.Distance < b.Distance
	end)
	-- the farthest ones give their knobs back when the nearest need them
	local last = #near
	local work = 0
	dirty = false
	for i, entry in near do
		if not shown[entry.Part] then
			while #pool < MAX_PER_PART and created >= MAX_KNOBS - MAX_PER_PART and last > i do
				release(near[last].Part)
				last -= 1
			end
			if last <= i then
				break
			end
			work += decorate(entry.Part)
			if work >= PER_TICK then
				dirty = true -- go on in the next tick
				return
			end
		elseif last <= i then
			break
		end
	end
	lastFocus = here
end

function KnobController.Count(): number
	return created - #pool
end

function KnobController.Init()
	folder = Instance.new("Folder")
	folder.Name = "Knobs"
	folder.Parent = workspace
end

function KnobController.Start()
	local function add(part: Instance)
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
			parts[part] = true
			dirty = true
		end
	end
	CollectionService:GetInstanceAddedSignal("Knobs"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Knobs"):Connect(function(part)
		parts[part :: BasePart] = nil
		release(part :: BasePart)
	end)
	for _, part in CollectionService:GetTagged("Knobs") do
		add(part)
	end
	task.spawn(function()
		while true do
			enabled = not Settings.Read(ClientData.Get().Settings, "LowDetail")
			KnobController._update()
			task.wait(TICK)
		end
	end)
end

return KnobController
