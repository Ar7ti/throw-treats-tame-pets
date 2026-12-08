--!strict
-- Mutation roll on drop (throw landing and eggs share it). Config/Mutations has two tables: Chance (a normal throw,
-- eggs) and SnowflakeChance (a throw through a golden snowflake). Luck multiplies every non-None chance; None takes
-- the rest (never below 0). During a weather event its event mutation (Config/Events.Mutations) takes its chance out
-- of None's share (never out of another mutation's): it is a pure bonus, and 0 when None has no share left.
local Events = require("../Config/Events")
local Mutations = require("../Config/Mutations")
local Weighted = require("./Weighted")

local Mutation = {}

-- The odds used for one roll (Value = mutation id, Weight = chance), None last. The ODDS text shows these.
-- The event mutation of event `eventId`, or nil (no event, a special without one, an unknown id).
function Mutation.EventMutation(eventId: string?): Events.EventMutation?
	local event = if eventId then Events.ById[eventId] else nil
	return if event and event.EventMutation then Events.MutationById[event.EventMutation] else nil
end

function Mutation.Odds(luck: number?, snowflake: boolean?, eventId: string?): { Weighted.Entry<string> }
	local boost = math.max(1, luck or 1)
	local entries: { Weighted.Entry<string> } = {}
	local rest = 1
	for _, mutation in Mutations.List do
		if mutation.Id ~= "None" then
			local chance = (if snowflake then mutation.SnowflakeChance else mutation.Chance) * boost
			rest -= chance
			table.insert(entries, { Value = mutation.Id, Weight = chance })
		end
	end
	rest = math.max(0, rest)
	local special = Mutation.EventMutation(eventId)
	if special then
		local chance = math.min(special.Chance, rest)
		rest -= chance
		table.insert(entries, { Value = special.Id, Weight = chance })
	end
	table.insert(entries, { Value = "None", Weight = rest })
	return entries
end

function Mutation.Roll(rng: () -> number, luck: number?, snowflake: boolean?, eventId: string?): string
	return Weighted.Pick(Mutation.Odds(luck, snowflake, eventId), rng)
end

return Mutation
