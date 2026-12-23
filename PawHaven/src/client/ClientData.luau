--!strict
-- Read-only mirror of the player's own server data. Changing it here has no effect on the game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local ClientData = {}

local data: any = nil
local queued: { { any } } = {}
local signals: { [string]: Signal.Signal } = {}

local function apply(key: string, subKey: string?, value: any, removed: boolean)
	if removed then
		value = nil
	end
	if subKey == nil then
		data[key] = value
	else
		if data[key] == nil then
			data[key] = {}
		end
		data[key][subKey] = value
	end
	local signal = signals[key]
	if signal then
		signal:Fire(data[key], subKey)
	end
end

-- Yields until the snapshot arrived. Called once by Main.
function ClientData.Load()
	Net.Listen("Data_Sync", function(key, subKey, value, removed)
		if data then
			apply(key, subKey, value, removed)
		else
			table.insert(queued, { key, subKey, value, removed })
		end
	end)
	while not data do
		local ok, result = Net.Call("Data_Get")
		if ok then
			data = result
		else
			task.wait(2)
		end
	end
	for _, q in queued do
		apply(q[1], q[2], q[3], q[4])
	end
	table.clear(queued)
end

function ClientData.Get(): Types.PlayerData
	assert(data, "ClientData not loaded")
	return data
end

-- fn(value, subKey?) runs on every change of the top-level key. Not called initially.
function ClientData.OnChanged(key: string, fn: (value: any, subKey: string?) -> ()): Signal.Connection
	local signal = signals[key]
	if not signal then
		signal = Signal.new()
		signals[key] = signal
	end
	return signal:Connect(fn)
end

return ClientData
