--!strict
-- Logic/Mutation: the shared drop roll (throw landing + eggs), normal vs golden-snowflake table (ECONOMY.md §6).
local T = require("./T")
local Mutation = require("../src/shared/Logic/Mutation")
local Mutations = require("../src/shared/Config/Mutations")

local function constant(value: number): () -> number
	return function()
		return value
	end
end

T.test("Mutation.Roll: low roll = first listed mutation, high roll = None, luck lowers None", function()
	T.eq(Mutation.Roll(constant(0)), "Golden", "0 -> first non-None")
	T.eq(Mutation.Roll(constant(0.9999)), "None", "top -> None")
	-- 0.21 is None at x1 (non-None total 0.205) but a mutation at x2 luck (0.41).
	T.eq(Mutation.Roll(constant(0.21)), "None", "x1")
	T.ok(Mutation.Roll(constant(0.21), 2) ~= "None", "x2 luck")
	T.ok(Mutation.Roll(constant(0.9999), 1000) ~= "None", "huge luck clamps None to 0")
end)

T.test("Mutation.Odds: normal and snowflake tables are exactly Config, each sums to 1", function()
	for _, snowflake in { false, true } do
		local total = 0
		for _, entry in Mutation.Odds(1, snowflake) do
			local m = Mutations.ById[entry.Value]
			if entry.Value ~= "None" then
				T.near(entry.Weight, if snowflake then m.SnowflakeChance else m.Chance, 1e-12, entry.Value)
			end
			total += entry.Weight
		end
		T.near(total, 1, 1e-9, `sum (snowflake {snowflake})`)
	end
	-- Through a golden snowflake there is (almost) always a mutation: 0.9999 is still Rainbow, not None.
	T.eq(Mutation.Roll(constant(0.9999), 1, true), "Rainbow", "snowflake top roll")
end)

T.test("Mutation.Roll: seeded rates follow each table (20000 rolls)", function()
	for _, snowflake in { false, true } do
		local state = 99
		local rng = function()
			state = (state * 1103515245 + 12345) % 2147483648
			return state / 2147483648
		end
		local counts: { [string]: number } = {}
		local n = 20000
		for _ = 1, n do
			local id = Mutation.Roll(rng, 1, snowflake)
			counts[id] = (counts[id] or 0) + 1
		end
		for _, m in Mutations.List do
			local chance = if snowflake then m.SnowflakeChance else m.Chance
			T.near((counts[m.Id] or 0) / n, chance, 0.012, `{m.Id} (snowflake {snowflake})`)
		end
	end
end)
