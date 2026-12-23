--!strict
--[[
	Decides whether the simple graphics are used: chosen by the player ("Einfache Grafik"), or switched on by itself when
	the game stutters for a while ("Grafik automatisch"). The automatic choice lasts for this visit and is never saved.
	Everything that costs graphics power asks IsLow() and listens to Changed.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Client = script.Parent.Parent
local ClientData = require(Client.ClientData)
local Toast = require(Client.Toast)

local WINDOW = 5 -- seconds of one measurement
local SLOW_FPS = 25
local SLOW_WINDOWS = 3 -- this many slow measurements in a row
local GRACE = 2 -- measurements ignored after the title screen, while the town is still loading
local PAUSE = 0.5 -- longer frames are loading or an app in the background

local DetailController = {}
DetailController.Changed = Signal.new() -- (low)

local localPlayer = Players.LocalPlayer
local slow = false
local time, frames = 0, 0
local grace, slowWindows = GRACE, 0
local focused = true
local last = false

function DetailController.IsLow(): boolean
	local saved = ClientData.Get().Settings
	return Settings.Read(saved, "LowDetail") or (slow and Settings.Read(saved, "AutoDetail"))
end

local function update()
	local low = DetailController.IsLow()
	if low ~= last then
		last = low
		DetailController.Changed:Fire(low)
	end
end

local function measure(dt: number)
	if slow or last or not focused or dt > PAUSE or localPlayer:GetAttribute("TitleScreen") == true then
		return
	end
	time += dt
	frames += 1
	if time < WINDOW then
		return
	end
	local fps = frames / time
	time, frames = 0, 0
	if grace > 0 then
		grace -= 1
		return
	end
	slowWindows = if fps < SLOW_FPS then slowWindows + 1 else 0
	if slowWindows >= SLOW_WINDOWS then
		slow = true
		update()
		if last then
			Toast.Show("Einfache Grafik ist an, damit alles flüssiger läuft.", "info")
		end
	end
end

function DetailController.Init()
	last = DetailController.IsLow()
end

function DetailController.Start()
	ClientData.OnChanged("Settings", update)
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
	end)
	RunService.Heartbeat:Connect(measure)
end

return DetailController
