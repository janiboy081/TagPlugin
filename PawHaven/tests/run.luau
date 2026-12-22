--[[
	Usage (from PawHaven/): lune run tests/run.luau [filter]
	Every tests/*.spec.luau returns { ["test name"] = function(Sim) ... end }. filter matches the file name.
]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local Sim = require("./sim")

-- Building ~10,000 parts per test is slow. These specs never touch the town; all others run with it.
local NO_TOWN = { ["trade.spec.luau"] = true, ["pets.spec.luau"] = true, ["petui.spec.luau"] = true, ["economy.spec.luau"] = true }

local filter = process.args[1]
local passed, failed = 0, 0
local files = fs.readDir("tests")
table.sort(files)
for _, file in files do
	if file:match("%.spec%.luau$") and (not filter or file:find(filter, 1, true)) then
		local spec = require("./" .. file:gsub("%.luau$", "")) :: any
		Sim.NoTown = NO_TOWN[file] == true
		local names = {}
		for name in spec do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do
			local start = os.clock()
			local ok, err = false, "the test yielded outside of Sim:Await / Sim:Call (called a yielding function directly)"
			local thread = coroutine.create(function()
				ok, err = xpcall(spec[name], function(e)
					return tostring(e) .. "\n" .. debug.traceback(nil, 2)
				end, Sim)
			end)
			coroutine.resume(thread)
			if coroutine.status(thread) ~= "dead" then
				err ..= "\n" .. debug.traceback(thread)
			end
			if ok then
				passed += 1
				print(string.format("  ok    %s: %s (%.2fs)", file, name, os.clock() - start))
			else
				failed += 1
				print(`  FAIL  {file}: {name}\n        {err}`)
			end
		end
	end
end
print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
