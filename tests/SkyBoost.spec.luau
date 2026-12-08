--!strict
-- Logic/SkyBoost (Config/SkyBoosters, 2026-11-27): rings decided before the launch, one path for the server's pickups
-- and every client's treat, landing exactly on the final (boosted) distance.
local T = require("./T")
local SkyBoost = require("../src/shared/Logic/SkyBoost")
local ThrowMath = require("../src/shared/Logic/ThrowMath")
local SkyBoosters = require("../src/shared/Config/SkyBoosters")
local Throw = require("../src/shared/Config/Throw")

local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function counting(values: { number }): (() -> number, () -> number)
	local i = 0
	return function()
		i += 1
		return values[(i - 1) % #values + 1]
	end, function()
		return i
	end
end

-- Rolls until a throw gets `rings` rings (bounded).
local function rollWith(rings: number, base: number, apex: number): SkyBoost.Boost
	local rng = seeded(7)
	for _ = 1, 5000 do
		local boost = SkyBoost.Roll(rng, base, apex, Throw.Distance.MaxDistance, 1)
		if boost and #boost.Rings == rings then
			return boost
		end
	end
	error("no throw with " .. rings .. " rings")
end

T.test("SkyBoost.Point: no boost = ThrowMath.Arc exactly", function()
	for _, s in { 0, 0.1, 0.37, 0.5, 0.9, 1 } do
		local a1, h1 = SkyBoost.Point(s, 420, 29, nil)
		local a2, h2 = ThrowMath.Arc(s, 420, 29)
		T.eq(a1, a2, "along at " .. s)
		T.eq(h1, h2, "height at " .. s)
	end
end)

T.test("SkyBoost.Roll: same draws whatever happens; chance 0 = nothing; short throws and the lane end", function()
	local rng, count = counting({ 0.99, 0.5, 0.1, 0.9 })
	T.eq(SkyBoost.Roll(rng, 400, 28, math.huge, 0), nil, "chance 0")
	T.eq(count(), 2 * SkyBoosters.MaxPerThrow, "fixed number of draws (missed)")
	local rng2, count2 = counting({ 0, 0.5, 0, 0.9 })
	T.ok(SkyBoost.Roll(rng2, 400, 28, math.huge, 1) ~= nil, "chance 1")
	T.eq(count2(), 2 * SkyBoosters.MaxPerThrow, "fixed number of draws (hit)")
	T.eq(SkyBoost.Roll(seeded(1), SkyBoosters.MinBaseStuds - 1, 3, math.huge, 1), nil, "too short to see")
	local max = Throw.Distance.MaxDistance
	T.eq(SkyBoost.Roll(seeded(1), max, 40, max, 1), nil, "no ring at the end of the lane")
end)

T.test("SkyBoost.Roll: rings in the window, apart, each pushing the landing farther; capped by the lane", function()
	local rng = seeded(42)
	local seen = { 0, 0, 0 }
	for _ = 1, 3000 do
		local base = 60 + rng() * 2400
		local _, apex = ThrowMath.Flight(base)
		local boost = SkyBoost.Roll(rng, base, apex, Throw.Distance.MaxDistance, 1)
		if boost then
			T.ok(#boost.Rings <= SkyBoosters.MaxPerThrow, "at most MaxPerThrow")
			seen[#boost.Rings] += 1
			local aim, last = base, -math.huge
			for _, ring in boost.Rings do
				T.ok(ring.S >= SkyBoosters.Window.From and ring.S <= SkyBoosters.Window.To, "in the window")
				T.ok(ring.S - last >= SkyBoosters.MinGap - 1e-9, "apart")
				T.ok(ring.Aim > aim, "each ring pushes farther")
				T.ok(ring.Aim - aim <= SkyBoosters.MaxStuds + 1e-9, "at most MaxStuds per ring")
				aim, last = ring.Aim, ring.S
			end
			T.eq(boost.Distance, aim, "Distance = the last ring's aim")
			T.ok(boost.Distance <= Throw.Distance.MaxDistance, "inside the lane")
			T.ok(boost.Distance - base <= SkyBoosters.MaxPerThrow * SkyBoosters.MaxStuds + 1e-9, "bounded extra")
		end
	end
	T.ok(seen[1] > 0 and seen[2] > 0, string.format("one ring %d, two rings %d", seen[1], seen[2]))
end)

T.test("SkyBoost.Point: starts at the launch, continuous through every ring, lands on Distance", function()
	for _, rings in { 1, 2 } do
		local base = 500
		local seconds, apex = ThrowMath.Flight(base)
		local boost = rollWith(rings, base, apex)
		local a0, h0 = SkyBoost.Point(0, base, apex, boost)
		T.eq(a0, 0, "starts at 0")
		T.eq(h0, 0, "starts on the line")
		local a1, h1 = SkyBoost.Point(1, base, apex, boost)
		T.near(a1, boost.Distance, 1e-9, "lands on the final distance")
		T.near(h1, 0, 1e-9, "lands on the ground line")
		for _, ring in boost.Rings do
			local before, hb = SkyBoost.Point(ring.S - 1e-7, base, apex, boost)
			local at, ha = SkyBoost.Point(ring.S, base, apex, boost)
			T.near(before, at, 1e-3, "along continuous at the ring")
			T.near(hb, ha, 1e-3, "height continuous at the ring")
			T.near(at, ring.Along, 1e-9, "the treat is at the ring when it passes")
			T.near(ha, ring.Height, 1e-9, "at the ring's height")
		end
		-- faster after the first ring, and never going backwards
		local first = boost.Rings[1]
		local d = 0.01
		local x1 = SkyBoost.Point(first.S - d, base, apex, boost)
		local x2 = SkyBoost.Point(first.S, base, apex, boost)
		local x3 = SkyBoost.Point(first.S + d, base, apex, boost)
		T.ok(x3 - x2 > x2 - x1, "the treat speeds up through a ring")
		local lastAlong = -1
		for i = 0, 200 do
			local along = SkyBoost.Point(i / 200, base, apex, boost)
			T.ok(along >= lastAlong, "never backwards")
			lastAlong = along
		end
		T.ok(seconds == ThrowMath.Flight(base), "the flight keeps its time")
	end
end)

T.test("SkyBoost: pickups hang on the boosted path (server Pickups = the client treat's path)", function()
	local base = 600
	local seconds, apex = ThrowMath.Flight(base)
	local boost = rollWith(1, base, apex)
	local pickups = ThrowMath.Pickups(seeded(3), boost.Distance, apex, seconds, { Boost = boost, GiftChance = 1 })
	T.ok(#pickups > 0, "a pickup to check")
	for _, pickup in pickups do
		local along, height = SkyBoost.Point(pickup.S, boost.Distance, apex, boost)
		T.near(pickup.Along, along, 1e-9, "along")
		T.near(pickup.Height, height, 1e-9, "height")
	end
end)

T.test("SkyBoost.Read: a payload round-trips, junk is refused", function()
	local boost = rollWith(2, 700, 40)
	local back = SkyBoost.Read(boost) :: SkyBoost.Boost
	T.ok(back ~= nil, "round trip")
	T.eq(back.Distance, boost.Distance)
	T.eq(#back.Rings, 2)
	T.eq(SkyBoost.Read(nil), nil, "nil")
	T.eq(SkyBoost.Read({ Base = 1, Distance = 2, Lift = 1, Rings = {} }), nil, "no rings")
	T.eq(
		SkyBoost.Read({ Base = 1, Distance = 2, Lift = 1, Rings = { { S = 2, Along = 1, Height = 1, Aim = 3 } } }),
		nil,
		"S out of range"
	)
	T.eq(
		SkyBoost.Read({ Base = 0 / 0, Distance = 2, Lift = 1, Rings = { { S = 0.5, Along = 1, Height = 1, Aim = 3 } } }),
		nil,
		"NaN"
	)
end)

T.test("SkyBoosters: sane numbers (a lucky bonus, not a skipped zone)", function()
	T.ok(SkyBoosters.Chance > 0 and SkyBoosters.Chance <= 0.35, "chance")
	T.ok(SkyBoosters.MaxStuds < 170, "a ring never pushes more than the narrowest zone")
	T.ok(SkyBoosters.Window.From > 0 and SkyBoosters.Window.To < 1, "rings inside the flight")
	T.ok(SkyBoosters.Window.To - SkyBoosters.Window.From >= SkyBoosters.MinGap, "two rings fit")
	T.ok(SkyBoosters.Look.MagnetSeconds > 0, "rings drift onto the treat")
end)

T.test("Bonus distance (SUPER + rings) never leaves the zone the plain throw reaches (Config/Throw.Bonus)", function()
	local SuperThrow = require("../src/shared/Logic/SuperThrow")
	T.eq(Throw.Bonus.StayInZone, true, "pacing stays earned by power")
	local rng = seeded(11)
	local pushed = 0
	for i = 0, 2600, 7 do
		local plain = math.min(i, Throw.Distance.MaxDistance)
		local limit = ThrowMath.BonusLimit(plain)
		T.ok(limit >= plain and limit <= Throw.Distance.MaxDistance, "limit sane at " .. plain)
		local zone = ThrowMath.ZoneAt(plain).Index
		local thrown = SuperThrow.Distance(plain, true, limit)
		T.eq(ThrowMath.ZoneAt(thrown).Index, zone, "SUPER stays in the zone at " .. plain)
		local _, apex = ThrowMath.Flight(thrown)
		local boost = SkyBoost.Roll(rng, thrown, apex, limit, 1)
		if boost then
			T.eq(ThrowMath.ZoneAt(boost.Distance).Index, zone, "rings stay in the zone at " .. plain)
			for _, ring in boost.Rings do
				T.ok(ring.Aim - ring.Along > 0, "a ring always pushes forward")
			end
		end
	end
	-- without SUPER most plain throws still have room for a ring
	local total = 0
	for i = 100, 2600, 7 do
		local plain = math.min(i, Throw.Distance.MaxDistance)
		local _, apex = ThrowMath.Flight(plain)
		total += 1
		if SkyBoost.Roll(rng, plain, apex, ThrowMath.BonusLimit(plain), 1) then
			pushed += 1
		end
	end
	T.ok(pushed > total * 0.6, string.format("plain throws with room for a ring: %d / %d", pushed, total))
end)
