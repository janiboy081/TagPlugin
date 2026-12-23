--!strict
-- Argument validators for remotes. Every validator returns true only for safe values.
export type Check = (any) -> boolean

local Check = {}

function Check.boolean(v: any): boolean
	return type(v) == "boolean"
end

-- finite number (rejects NaN and +-inf)
function Check.number(v: any): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function Check.integer(min: number, max: number): Check
	return function(v)
		return Check.number(v) and v % 1 == 0 and v >= min and v <= max
	end
end

function Check.range(min: number, max: number): Check
	return function(v)
		return Check.number(v) and v >= min and v <= max
	end
end

-- short identifiers (config ids, uids)
function Check.id(v: any): boolean
	return type(v) == "string" and #v >= 1 and #v <= 64 and string.match(v, "^[%w_%-]+$") ~= nil
end

function Check.string(maxLen: number): Check
	return function(v)
		return type(v) == "string" and #v <= maxLen and utf8.len(v) ~= nil
	end
end

function Check.optional(check: Check): Check
	return function(v)
		return v == nil or check(v)
	end
end

function Check.oneOf(values: { any }): Check
	return function(v)
		return v ~= nil and table.find(values, v) ~= nil
	end
end

function Check.array(check: Check, maxLen: number): Check
	return function(v)
		if type(v) ~= "table" then
			return false
		end
		local n = 0
		for k, item in v do
			n += 1
			if n > maxLen or type(k) ~= "number" or not check(item) then
				return false
			end
		end
		return n == #v
	end
end

function Check.instance(className: string): Check
	return function(v)
		return typeof(v) == "Instance" and (v :: any):IsA(className)
	end
end

return Check
