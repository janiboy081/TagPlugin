--!strict
-- Live refresh for menus: several data changes in the same frame lead to a single redraw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ClientData = require(script.Parent.Parent.Parent.ClientData)
local Maid = require(ReplicatedStorage.Shared.Util.Maid)

local Live = {}

-- Runs fn once per frame at most after any of the top-level data keys changed, until the maid is cleaned.
-- Returns a function that requests a redraw by hand.
function Live.Watch(maid: Maid.Maid, keys: { string }, fn: () -> ()): () -> ()
	local alive = true
	local pending = false
	local function request()
		if pending or not alive then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			if alive then
				fn()
			end
		end)
	end
	for _, key in keys do
		maid:Add(ClientData.OnChanged(key, request) :: any)
	end
	maid:Add(function()
		alive = false
	end :: any)
	return request
end

return Live
