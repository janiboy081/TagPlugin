--!strict
--[[
	SoundController - all interface sounds and the background music.
		SoundController.Play("Reward")          -- names: see SOUNDS; unknown names are ignored
		SoundController.Preview("Sfx", 0.4)     -- volume while a slider is moving, before it is saved
	Sounds in SoundService with SoundGroup = PawHavenSfx / PawHavenMusic follow the player's volume as well.
	Only sounds that ship with Roblox are used. Variety comes from the pitch.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Settings = require(ReplicatedStorage.Shared.Config.Settings)
local ClientData = require(script.Parent.Parent.ClientData)
local MenuController = require(script.Parent.Parent.MenuController)
local Toast = require(script.Parent.Parent.Toast)

-- "rbxassetid://..." of a track you own. Empty = no music.
local MUSIC_ID = ""
local MIN_GAP = 0.04 -- the same sound is not started twice within this time

type Note = { At: number, Pitch: number }
type Sfx = { File: string, Volume: number, Notes: { Note } }

local PING, CLICK, SWOOSH, HIT = "electronicpingshort.wav", "clickfast.wav", "swordslash.wav", "snap.mp3"

local SOUNDS: { [string]: Sfx } = {
	Click = { File = CLICK, Volume = 0.5, Notes = { { At = 0, Pitch = 1.1 } } },
	Open = { File = SWOOSH, Volume = 0.18, Notes = { { At = 0, Pitch = 1.5 } } },
	Close = { File = SWOOSH, Volume = 0.14, Notes = { { At = 0, Pitch = 1.1 } } },
	Info = { File = PING, Volume = 0.25, Notes = { { At = 0, Pitch = 0.9 } } },
	Success = { File = PING, Volume = 0.3, Notes = { { At = 0, Pitch = 1 }, { At = 0.1, Pitch = 1.33 } } },
	Reward = { File = PING, Volume = 0.35, Notes = { { At = 0, Pitch = 1 }, { At = 0.09, Pitch = 1.26 }, { At = 0.18, Pitch = 1.5 }, { At = 0.3, Pitch = 2 } } },
	Error = { File = PING, Volume = 0.35, Notes = { { At = 0, Pitch = 0.6 }, { At = 0.12, Pitch = 0.45 } } },
	Bite = { File = HIT, Volume = 0.16, Notes = { { At = 0, Pitch = 1.9 }, { At = 0.12, Pitch = 2.2 } } },
	Slurp = { File = SWOOSH, Volume = 0.07, Notes = { { At = 0, Pitch = 2.4 }, { At = 0.16, Pitch = 2.7 } } },
	Stroke = { File = PING, Volume = 0.16, Notes = { { At = 0, Pitch = 1.5 }, { At = 0.16, Pitch = 1.9 } } },
	Pop = { File = HIT, Volume = 0.35, Notes = { { At = 0, Pitch = 1.4 } } },
}
local TOAST_SOUNDS: { [string]: string } = { info = "Info", success = "Success", error = "Error", reward = "Reward" }

local SoundController = {}

local groups: { [string]: SoundGroup } = {}
local pool: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}

local function group(key: string, name: string): SoundGroup
	local found = Instance.new("SoundGroup")
	found.Name = name
	found.Parent = SoundService
	groups[key] = found
	return found
end

local function newSound(id: string, soundGroup: SoundGroup, volume: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.SoundGroup = soundGroup
	sound.Parent = SoundService
	return sound
end

function SoundController.Preview(key: string, volume: number)
	local target: SoundGroup? = groups[key]
	if target then
		target.Volume = volume
	end
end

function SoundController.Play(name: string)
	local sfx: Sfx? = SOUNDS[name]
	local output: SoundGroup? = groups.Sfx
	local now = os.clock()
	if not sfx or not output or output.Volume <= 0 or now - (lastPlayed[name] or 0) < MIN_GAP then
		return
	end
	lastPlayed[name] = now
	for i, note in sfx.Notes do
		local key = name .. i
		local sound: Sound? = pool[key]
		if not sound then
			local new = newSound("rbxasset://sounds/" .. sfx.File, output, sfx.Volume)
			new.Name = key
			new.PlaybackSpeed = note.Pitch
			pool[key] = new
			sound = new
		end
		task.delay(note.At, function()
			(sound :: Sound):Play()
		end)
	end
end

function SoundController.Init()
	group("Sfx", "PawHavenSfx")
	group("Music", "PawHavenMusic")
	local function refresh()
		local saved = ClientData.Get().Settings
		for key in groups do
			SoundController.Preview(key, Settings.Read(saved, key))
		end
	end
	refresh()
	ClientData.OnChanged("Settings", refresh)

	-- Every message has its sound, no matter whether the server or a menu shows it.
	local show = Toast.Show
	;(Toast :: any).Show = function(text: string, kind: string?)
		show(text, kind)
		SoundController.Play(TOAST_SOUNDS[kind or "info"] or "Info")
	end
end

function SoundController.Start()
	Players.LocalPlayer:GetAttributeChangedSignal("UIClick"):Connect(function()
		SoundController.Play("Click")
	end)
	MenuController.Changed:Connect(function(open: string?)
		SoundController.Play(if open then "Open" else "Close")
	end)
	if MUSIC_ID ~= "" then
		local music = newSound(MUSIC_ID, groups.Music, 0.5)
		music.Name = "Music"
		music.Looped = true
		music:Play()
	end
end

return SoundController
