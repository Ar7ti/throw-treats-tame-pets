--!strict
-- Logic/LuckyHour + Config/Events.LuckyHour: one hour a day at a rotating UTC hour, x2 luck that
-- multiplies with Server Luck while the pet odds stay bounded (Pets.RankCap + CommonShare).
local T = require("./T")
local Events = require("../src/shared/Config/Events")
local LuckyHour = require("../src/shared/Logic/LuckyHour")
local Pets = require("../src/shared/Config/Pets")
local ServerLuck = require("../src/shared/Logic/ServerLuck")
local ThrowMath = require("../src/shared/Logic/ThrowMath")

local config = Events.LuckyHour
local DAY = 86400

T.test("LuckyHour: one hour a day, the UTC hour rotates by day, every hour of the day is covered in a cycle", function()
	local day = 20000
	for d = day, day + #config.Hours - 1 do
		local startsAt, endsAt = LuckyHour.Window(d)
		T.eq(endsAt - startsAt, config.Seconds, "one hour")
		T.eq((startsAt - d * DAY) / 3600, config.Hours[d % #config.Hours + 1], "the day's UTC hour")
		local mid = startsAt + config.Seconds / 2
		T.ok(LuckyHour.At(mid).Active and LuckyHour.Multiplier(mid) == config.Multiplier, "x2 while it runs")
		T.eq(LuckyHour.Multiplier(startsAt - 1), 1, "x1 a second before")
		T.eq(LuckyHour.Multiplier(endsAt), 1, "x1 when it ends")
	end
	-- active seconds in 3 days = 3 hours exactly
	local active = 0
	for t = day * DAY, (day + 3) * DAY - 1, 60 do
		if LuckyHour.At(t).Active then
			active += 60
		end
	end
	T.eq(active, 3 * config.Seconds, "exactly one hour per day")
	T.eq(config.Multiplier, 2, "x2")
end)

T.test("LuckyHour: the tray always has an honest next start / end", function()
	local day = 20001
	local startsAt, endsAt = LuckyHour.Window(day)
	local before = LuckyHour.At(startsAt - 600)
	T.ok(not before.Active and before.StartsAt == startsAt and before.EndsAt == endsAt, "counts down to today's")
	local after = LuckyHour.At(endsAt + 5)
	local nextStart = LuckyHour.Window(day + 1)
	T.ok(not after.Active and after.StartsAt == nextStart, "after it: tomorrow's")
	T.ok(after.StartsAt > endsAt + 5, "never in the past")
	T.eq(LuckyHour.Clock(3725), "1:02:05", "h:mm:ss from an hour")
	T.eq(LuckyHour.Clock(59.2), "1:00", "rounded up, m:ss")
	T.eq(LuckyHour.Clock(-3), "0:00", "never negative")
end)

T.test(
	"LuckyHour x Server Luck: x2 on top of x128 still keeps every rank under Pets.RankCap and commons >= Floor",
	function()
		local luck = ServerLuck.Max() * config.Multiplier
		for zone = 1, 12 do
			local odds = ThrowMath.Odds(zone, luck)
			local sum, commons = 0, 0
			for rank, entry in odds do
				sum += entry.Weight
				local cap = Pets.RankCap[rank]
				if cap then
					T.ok(entry.Weight <= cap + 1e-9, `zone {zone} rank {rank}: {entry.Weight} <= cap {cap}`)
				end
				if rank < Pets.LuckFromRank then
					commons += entry.Weight
				end
			end
			T.near(sum, 1, 1e-9, `zone {zone}: odds sum to 1`)
			T.ok(commons >= Pets.CommonShare.Floor - 1e-9, `zone {zone}: commons {commons} >= floor`)
		end
		-- and the hour really helps at x1: the rarest rank is more likely than without it
		local base, lucky = ThrowMath.Odds(7, 1), ThrowMath.Odds(7, config.Multiplier)
		T.ok(lucky[8].Weight > base[8].Weight, "x2 raises the rarest pet's chance")
		-- the shop's ODDS list shows the real odds with the hour on
		local rows = ServerLuck.OddsRows(4, config.Multiplier)
		T.near(rows[8].Now, ThrowMath.Odds(1, 8)[8].Weight, 1e-12, "ODDS now = x4 x Lucky Hour")
		T.near(rows[8].After :: number, ThrowMath.Odds(1, 16)[8].Weight, 1e-12, "after = x8 x Lucky Hour")
	end
)
