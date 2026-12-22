--!strict
-- Weighted random selection. `rng` is injectable, so drop tables are testable.
export type Entry = { Id: string, Weight: number }

local Weighted = {}

function Weighted.Total(entries: { Entry }): number
	local total = 0
	for _, e in entries do
		total += e.Weight
	end
	return total
end

function Weighted.Pick(entries: { Entry }, rng: Random): string
	assert(#entries > 0, "Weighted.Pick: empty table")
	local roll = rng:NextNumber() * Weighted.Total(entries)
	for _, e in entries do
		roll -= e.Weight
		if roll < 0 then
			return e.Id
		end
	end
	return entries[#entries].Id
end

return Weighted
