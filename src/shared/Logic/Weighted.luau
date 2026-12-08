--!strict
-- Weighted random picks shared by every roll (zone rarity, mutation, egg). Pure and seedable: callers pass
-- `rng: -> number` uniform in [0, 1) (server: Random.new():NextNumber; tests: a fixed sequence).

local Weighted = {}

export type Entry<T> = { Value: T, Weight: number }

function Weighted.Total<T>(entries: { Entry<T> }): number
	local total = 0
	for _, entry in entries do
		total += math.max(0, entry.Weight)
	end
	return total
end

-- Weights scaled to sum to 1 (same order). Errors on an empty or all-zero table.
function Weighted.Normalize<T>(entries: { Entry<T> }): { Entry<T> }
	local total = Weighted.Total(entries)
	assert(total > 0, "Weighted.Normalize: total weight must be > 0")
	local out = table.create(#entries)
	for _, entry in entries do
		table.insert(out, { Value = entry.Value, Weight = math.max(0, entry.Weight) / total })
	end
	return out
end

function Weighted.Pick<T>(entries: { Entry<T> }, rng: () -> number): T
	local total = Weighted.Total(entries)
	assert(total > 0, "Weighted.Pick: total weight must be > 0")
	local roll = rng() * total
	local last: T? = nil
	for _, entry in entries do
		if entry.Weight > 0 then
			last = entry.Value
			roll -= entry.Weight
			if roll < 0 then
				return entry.Value
			end
		end
	end
	return last :: T -- float rounding at the very top
end

return Weighted
