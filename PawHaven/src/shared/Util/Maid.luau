--!strict
-- Collects cleanup work (connections, instances, functions, threads, objects with Destroy/Disconnect).
export type Maid = {
	Add: <T>(self: Maid, item: T) -> T,
	Clean: (self: Maid) -> (),
	Destroy: (self: Maid) -> (),
}

local Maid = {}
Maid.__index = Maid

function Maid.new(): Maid
	return (setmetatable({ _items = {} }, Maid) :: any) :: Maid
end

function Maid:Add(item: any): any
	table.insert(self._items, item)
	return item
end

local function cleanup(item: any)
	local kind = typeof(item)
	if kind == "function" then
		item()
	elseif kind == "thread" then
		pcall(task.cancel, item)
	elseif kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		item:Destroy()
	elseif kind == "table" then
		local object = item :: any
		if object.Disconnect then
			object:Disconnect()
		elseif object.Destroy then
			object:Destroy()
		end
	end
end

function Maid:Clean()
	local items = self._items
	self._items = {}
	for i = #items, 1, -1 do
		local ok, err = pcall(cleanup, items[i])
		if not ok then
			warn("[Maid]", err)
		end
	end
end

Maid.Destroy = Maid.Clean

return Maid
