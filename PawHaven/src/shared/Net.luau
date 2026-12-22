--!strict
--[[
	Net - the only place that touches RemoteEvents / RemoteFunctions.

	Remotes are declared per domain in Shared/Remotes/<Domain>.luau:
		return {
			Pet_Equip  = { Kind = "Function", Args = { Check.id }, Rate = 5 },
			Notify     = { Kind = "ToClient" },
			Vehicle_X  = { Kind = "ToServer", Args = { Check.number } },
		}

	Server handlers only run after the argument count, the validators and the per-player rate limit passed.
	"Function" handlers return (ok: boolean, result: any). On failure `result` is a German message for the player.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

export type Def = {
	Kind: "Function" | "ToServer" | "ToClient",
	Args: { (any) -> boolean }?,
	Rate: number?, -- allowed calls per second and player (default 10), burst = 2x
}

local IS_SERVER = RunService:IsServer()
local FOLDER_NAME = "NetRemotes"
local DEFAULT_RATE = 10

local Net = {}
local defs: { [string]: Def } = {}
local remotes: { [string]: Instance } = {}
local buckets: { [Player]: { [string]: { tokens: number, last: number } } } = {}

for _, module in script.Parent:WaitForChild("Remotes"):GetChildren() do
	if module:IsA("ModuleScript") then
		for name, def in (require :: any)(module) do
			assert(defs[name] == nil, "Duplicate remote: " .. name)
			defs[name] = def
		end
	end
end

if IS_SERVER then
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for name, def in defs do
		local remote: Instance = if def.Kind == "Function"
			then Instance.new("RemoteFunction")
			else Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	folder.Parent = script.Parent
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

local function getDef(name: string, kind: string): Def
	local def = defs[name]
	assert(def, "Unknown remote: " .. tostring(name))
	assert(def.Kind == kind, `Remote {name} is {def.Kind}, not {kind}`)
	return def
end

local function getRemote(name: string): any
	local remote = remotes[name]
	if not remote then
		remote = script.Parent:WaitForChild(FOLDER_NAME):WaitForChild(name)
		remotes[name] = remote
	end
	return remote
end

-- Token bucket per player and remote.
local function takeToken(player: Player, name: string, rate: number): boolean
	local perPlayer = buckets[player]
	if not perPlayer then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local now = os.clock()
	local bucket = perPlayer[name]
	if not bucket then
		bucket = { tokens = math.max(1, rate * 2), last = now }
		perPlayer[name] = bucket
	end
	bucket.tokens = math.min(math.max(1, rate * 2), bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function argsValid(def: Def, count: number, ...: any): boolean
	local checks = def.Args or {}
	if count > #checks then
		return false
	end
	for i, check in checks do
		if not check((select(i, ...))) then
			return false
		end
	end
	return true
end

-- SERVER ------------------------------------------------------------------------------------------

function Net.OnFunction(name: string, handler: (player: Player, ...any) -> (boolean, any?))
	local def = getDef(name, "Function")
	getRemote(name).OnServerInvoke = function(player: Player, ...: any)
		if not takeToken(player, name, def.Rate or DEFAULT_RATE) then
			return false, "Nicht so schnell!"
		end
		if not argsValid(def, select("#", ...), ...) then
			return false, "Ungültige Anfrage."
		end
		local ran, ok, result = pcall(handler, player, ...)
		if not ran then
			warn(`[Net] {name} failed for {player.Name}: {ok}`)
			return false, "Da ist etwas schiefgelaufen."
		end
		return ok, result
	end
end

function Net.OnEvent(name: string, handler: (player: Player, ...any) -> ())
	local def = getDef(name, "ToServer")
	getRemote(name).OnServerEvent:Connect(function(player: Player, ...: any)
		if takeToken(player, name, def.Rate or DEFAULT_RATE) and argsValid(def, select("#", ...), ...) then
			handler(player, ...)
		end
	end)
end

function Net.FireClient(player: Player, name: string, ...: any)
	getDef(name, "ToClient")
	getRemote(name):FireClient(player, ...)
end

function Net.FireAll(name: string, ...: any)
	getDef(name, "ToClient")
	getRemote(name):FireAllClients(...)
end

-- CLIENT ------------------------------------------------------------------------------------------

-- Yields. Returns (ok, result); ok is false with a message if the server is unreachable.
function Net.Call(name: string, ...: any): (boolean, any)
	getDef(name, "Function")
	local ran, ok, result = pcall(function(...)
		return getRemote(name):InvokeServer(...)
	end, ...)
	if not ran then
		return false, "Keine Verbindung zum Server."
	end
	return ok == true, result
end

function Net.Send(name: string, ...: any)
	getDef(name, "ToServer")
	getRemote(name):FireServer(...)
end

function Net.Listen(name: string, handler: (...any) -> ()): RBXScriptConnection
	getDef(name, "ToClient")
	return getRemote(name).OnClientEvent:Connect(handler)
end

return Net
