--!strict
-- Requires all ModuleScripts in the folders, then runs Init, Start and LateStart on each of them.
-- Init: register handlers, no yielding. Start: may use other modules, spawn loops. One broken module
-- does not stop the others.
local Loader = {}

function Loader.Run(folders: { Instance }): { [string]: any }
	local modules: { [string]: any } = {}
	local order: { string } = {}
	for _, folder in folders do
		for _, child in folder:GetChildren() do
			if child:IsA("ModuleScript") then
				local ok, result = xpcall(function()
					return (require :: any)(child)
				end, debug.traceback)
				if ok then
					modules[child.Name] = result
					table.insert(order, child.Name)
				else
					warn(`[Loader] require {child:GetFullName()} failed:\n{result}`)
				end
			end
		end
	end
	table.sort(order)
	for _, phase in { "Init", "Start", "LateStart" } do
		for _, name in order do
			local module = modules[name]
			local fn = if type(module) == "table" then module[phase] else nil
			if type(fn) == "function" then
				local ok, err = xpcall(fn, debug.traceback)
				if not ok then
					warn(`[Loader] {name}.{phase} failed:\n{err}`)
				end
			end
		end
	end
	return modules
end

return Loader
