--!strict
local TableUtil = {}

function TableUtil.DeepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value :: any
	end
	local out: any = {}
	for k, v in value :: any do
		out[k] = TableUtil.DeepCopy(v)
	end
	return out
end

-- Fills in keys that are missing in `target` from `template` (recursively). Never overwrites, but
-- replaces values whose type no longer matches a table in the template.
function TableUtil.Reconcile(target: any, template: any)
	for k, v in template do
		if target[k] == nil then
			target[k] = TableUtil.DeepCopy(v)
		elseif type(v) == "table" then
			if type(target[k]) ~= "table" then
				target[k] = TableUtil.DeepCopy(v)
			else
				TableUtil.Reconcile(target[k], v)
			end
		end
	end
end

function TableUtil.Count(t: any): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

function TableUtil.Keys(t: any): { any }
	local out = {}
	for k in t do
		table.insert(out, k)
	end
	return out
end

return TableUtil
