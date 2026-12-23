--!strict
--[[
	Client side of vehicles: notices when the local player sits in a driver seat, runs the physics (Vehicle/Drive),
	HUD and camera, and animates all vehicles in sight. LocalPlayer attribute "Driving" tells other UI to make room.
	V = quick spawn / put away, H = horn, R = upright, Space (jump) = leave.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local MenuController = require(Client.MenuController)
local Toast = require(Client.Toast)
local Animator = require(Client.Vehicle.Animator)
local Drive = require(Client.Vehicle.Drive)
local DriveHud = require(Client.Vehicle.DriveHud)
local DriveInput = require(Client.Vehicle.DriveInput)

local BASE_FOV, EXTRA_FOV, FOV_SPEED = 70, 20, 100

local VehicleController = {}
local player = Players.LocalPlayer
local current: { Model: Model, Drive: Drive.Drive, Hud: DriveHud.Hud }? = nil
local busy = false

function VehicleController.IsDriving(): boolean
	return current ~= nil
end

function VehicleController.SpawnedUid(): string?
	return player:GetAttribute("SpawnedVehicle") :: string?
end

-- Vehicle for the quick key: the favourite, otherwise the most expensive one.
function VehicleController.FavoriteUid(): string?
	local data = ClientData.Get()
	local favorite = data.Settings.FavoriteVehicle
	if favorite and data.Vehicles[favorite] then
		return favorite
	end
	local best: string?, bestPrice = nil, -1
	for uid, vehicle in data.Vehicles do
		local def = Vehicles[vehicle.Id]
		local price = if def then def.Price * (if def.Currency == "Gems" then 100 else 1) else -1
		if price > bestPrice then
			best, bestPrice = uid, price
		end
	end
	return best
end

function VehicleController.Spawn(uid: string): boolean -- yields
	if busy then
		return false
	end
	busy = true
	local ok = Toast.Call("Vehicle_Spawn", uid)
	busy = false
	return ok
end

function VehicleController.Despawn(): boolean -- yields
	if busy then
		return false
	end
	busy = true
	local ok = Toast.Call("Vehicle_Despawn")
	busy = false
	return ok
end

function VehicleController.QuickSpawn() -- yields
	if VehicleController.SpawnedUid() then
		VehicleController.Despawn()
		return
	end
	local uid = VehicleController.FavoriteUid()
	if uid then
		VehicleController.Spawn(uid)
	else
		Toast.Show("Du hast noch kein Fahrzeug. Schau beim Fahrzeughändler vorbei!", "info")
	end
end

local function humanoid(): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function exit()
	local h = humanoid()
	if h then
		h.Sit = false
		h.Jump = true
	end
end

local function horn()
	Net.Send("Vehicle_Horn")
end

local function setPrompt(model: Model, enabled: boolean)
	local prompt = model.PrimaryPart and model.PrimaryPart:FindFirstChild("InteractPrompt") :: ProximityPrompt?
	if prompt and prompt.Enabled ~= enabled then
		prompt.Enabled = enabled
	end
end

local function stop()
	local old = current
	if not old then
		return
	end
	current = nil
	old.Drive:Destroy()
	old.Hud.Destroy()
	DriveInput.Stop()
	GuiService.TouchControlsEnabled = true
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = BASE_FOV
	end
	player:SetAttribute("Driving", false)
end

local function start(model: Model)
	stop()
	local def = Vehicles[model:GetAttribute("VehicleId") :: string]
	local drive = Drive.new(model)
	DriveInput.Start()
	GuiService.TouchControlsEnabled = false -- the HUD brings its own pedals
	current = {
		Model = model,
		Drive = drive,
		Hud = DriveHud.Show(if def then `{def.Icon or "🚗"} {def.Name}` else "Fahrzeug", {
			Exit = exit,
			Horn = horn,
			Recover = function()
				drive:Recover()
			end,
		}),
	}
	player:SetAttribute("Driving", true)
	if MenuController.Current() == "Vehicles" or MenuController.Current() == "VehicleShop" then
		MenuController.Close()
	end
end

local function step(folder: Instance, dt: number)
	local me = humanoid()
	local models = folder:GetChildren()
	if #models == 0 and not current then
		return
	end
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local now = workspace:GetServerTimeNow()

	-- who sits where
	local driving: Model? = nil
	for _, model in models do
		local entry = if model:IsA("Model") then Animator.Get(model) else nil
		if entry then
			local mine = me ~= nil and entry.Driver.Occupant == me
			if mine and model:GetAttribute("OwnerId") == player.UserId then
				driving = entry.Model
			end
			local seat = me and me.SeatPart
			setPrompt(entry.Model, not mine and not (seat and seat:IsDescendantOf(entry.Model)))
		end
	end
	if driving ~= (current and current.Model) then
		stop()
		if driving then
			start(driving)
		end
	end

	local input = DriveInput.Read()
	local active = current
	if active then
		active.Drive:Step(input, dt)
		active.Hud.Update(active.Drive.Speed, (active.Model:GetAttribute("Speed") :: number?) or 50)
		if camera then
			local fraction = math.clamp(math.abs(active.Drive.Speed) / FOV_SPEED, 0, 1)
			local wanted = BASE_FOV + EXTRA_FOV * fraction * fraction
			camera.FieldOfView += (wanted - camera.FieldOfView) * math.min(1, dt * 4)
		end
	end
	for _, model in models do
		local entry = if model:IsA("Model") then Animator.Get(model) else nil
		if entry then
			Animator.Step(entry, dt, now, eye, if active and active.Model == model then active.Drive.State.Steer else nil)
		end
	end
end

function VehicleController.Start()
	player:SetAttribute("Driving", false)
	task.spawn(function()
		local folder = workspace:WaitForChild("Vehicles")
		folder.ChildRemoved:Connect(function(model)
			Animator.Forget(model :: Model)
		end)
		RunService.PreSimulation:Connect(function(dt)
			step(folder, dt)
		end)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or UserInputService:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == Enum.KeyCode.V then
			VehicleController.QuickSpawn()
		elseif current then
			if input.KeyCode == Enum.KeyCode.H or input.KeyCode == Enum.KeyCode.ButtonL3 then
				horn()
			elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonY then
				current.Drive:Recover()
			end
		end
	end)
end

return VehicleController
