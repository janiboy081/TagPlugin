--!strict
--[[
	TradeLedger - the single place that decides whether a trade happened.

	Decide(txId, wanted) writes "committed" or "aborted" if the trade has no verdict yet and returns the verdict
	that is stored afterwards. The first writer wins, for every server and forever. Entries are never deleted:
	a missing entry means "not committed", so deleting one could turn a finished trade into a rollback.
]]
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

export type Verdict = "committed" | "aborted"

local STORE_NAME = "TradeLedger"

local TradeLedger = {}

local memory: { [string]: any } = {}
local memoryStore = {
	UpdateAsync = function(_: any, key: string, transform: (any) -> any): any
		local new = transform(memory[key])
		if new ~= nil then
			memory[key] = new
		end
		return new
	end,
}
local store: any = nil

local function getStore(): any
	if not store then
		local ok, result = pcall(function()
			local dataStore = DataStoreService:GetDataStore(STORE_NAME)
			if RunService:IsStudio() then
				dataStore:GetAsync("__probe") -- errors when API access is disabled
			end
			return dataStore
		end)
		if ok then
			store = result
		elseif RunService:IsStudio() then
			store = memoryStore -- like DataService: Studio without API access keeps everything in memory
		else
			error(result)
		end
	end
	return store
end

-- Yields. nil = the store did not answer. The verdict is then UNKNOWN: a failed call may still have been written.
function TradeLedger.Decide(txId: string, wanted: Verdict, attempts: number): Verdict?
	for attempt = 1, attempts do
		local verdict: Verdict? = nil
		local ok, err = pcall(function()
			getStore():UpdateAsync(txId, function(entry: any): any
				if type(entry) == "table" and entry.Verdict then
					verdict = entry.Verdict
				else
					entry = { Verdict = wanted, Time = os.time() }
					verdict = wanted
				end
				return entry
			end)
		end)
		if ok and verdict then
			return verdict
		end
		warn(`[Trade] ledger {txId} attempt {attempt}/{attempts} failed: {err}`)
		if attempt < attempts then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return nil
end

return TradeLedger
