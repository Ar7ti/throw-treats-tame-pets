--!strict
-- Logic/Meter + Logic/ThrowMath: meter ping-pong and server validation, distance, zones, odds, rolls, snowflakes.
local T = require("./T")
local Meter = require("../src/shared/Logic/Meter")
local ThrowMath = require("../src/shared/Logic/ThrowMath")
local Throw = require("../src/shared/Config/Throw")
local Treats = require("../src/shared/Config/Treats")
local Zones = require("../src/shared/Config/Zones")
local Pets = require("../src/shared/Config/Pets")

-- Deterministic LCG in [0, 1).
local function seeded(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function constant(value: number): () -> number
	return function()
		return value
	end
end

T.test(
	"Meter.At: Bounce - starts at the bottom, turns at the top after RiseShare, ping-pongs, stays in [0, 1]",
	function()
		local cycle = Throw.Meter.CycleSeconds
		local m = Throw.Meter :: any
		T.eq(m.Easing, "Bounce", "owner-approved curve (2026-11-21)")
		local rise = m.RiseShare
		T.near(Meter.At(0), 0, 1e-9, "start")
		T.near(Meter.At(cycle * rise), 1, 1e-9, "top at RiseShare of the cycle")
		T.ok(Meter.At(cycle * rise - 0.01) < 1 and Meter.At(cycle * rise + 0.01) < 1, "no dwell at the top")
		T.near(Meter.At(cycle), 0, 1e-9, "back down")
		T.near(Meter.At(cycle * rise / 2), 0.5 ^ m.Power, 1e-9, "half way up = 0.5 ^ Power")
		T.near(Meter.At(cycle * (rise + (1 - rise) / 2)), 0.5 ^ m.Power, 1e-9, "half way down = 0.5 ^ Power")
		T.ok(Meter.At(0.02 * cycle) < 0.02, "slow near the bottom (short dwell)")
		T.near(Meter.At(0.37), Meter.At(0.37 + 3 * cycle), 1e-9, "periodic")
		for i = 0, 200 do
			local p = Meter.At(i * 0.013)
			T.ok(p >= 0 and p <= 1, "range")
		end
	end
)

T.test("Meter.Band: PERFECT / GREAT / normal edges", function()
	T.eq(Meter.Band(1).Id, "Perfect", "1")
	T.eq(Meter.Band(Throw.Bands[1].From).Id, "Perfect", "perfect edge")
	T.eq(Meter.Band(Throw.Bands[1].From - 1e-6).Id, "Great", "below perfect")
	T.eq(Meter.Band(Throw.Bands[2].From).Id, "Great", "great edge")
	T.eq(Meter.Band(Throw.Bands[2].From - 1e-6).Id, "Normal", "below great")
	T.eq(Meter.Band(0).Id, "Normal", "0")
	T.ok(Meter.Multiplier(1) > Meter.Multiplier(0.8), "multiplier grows")
	T.ok(Meter.Multiplier(0.8) > Meter.Multiplier(0.1), "multiplier grows low")
end)

T.test("Meter.Validate: honest taps pass, forged values are clamped, junk is rejected", function()
	local cycle = Throw.Meter.CycleSeconds
	local top = cycle * (Throw.Meter :: any).RiseShare
	-- An honest tap at the top, received 0.1 s later.
	local value, clamped = Meter.Validate(Meter.At(top), top + 0.1)
	T.eq(clamped, false, "honest accepted")
	T.near(value :: number, 1, 1e-9, "honest value kept")
	-- A forged 1.0 right after opening: the marker can't be above At(0.2) yet.
	local forged, forgedClamped = Meter.Validate(1, 0.2)
	T.eq(forgedClamped, true, "forged clamped")
	T.ok((forged :: number) <= Meter.At(0.2) + 1e-9, "clamped to reachable")
	T.ok(Meter.Band(forged :: number).Id ~= "Perfect", "forged is not PERFECT")
	T.eq((Meter.Validate("1", 1)), nil, "string rejected")
	T.eq((Meter.Validate(0 / 0, 1)), nil, "NaN rejected")
	-- A value just inside the old tolerance can't jump above the best reachable position (no free band).
	local reach = Meter.At(0.5)
	local nudged = Meter.Validate(math.min(1, reach + 0.1), 0.5)
	T.ok((nudged :: number) <= reach + 1e-9, "nudged value capped at the reachable maximum")
	T.eq((Meter.Validate(math.huge, 0.5)), reach, "inf capped at the reachable maximum")
end)

T.test("Level: 1 at power 0, monotonic, PowerFor inverts it", function()
	T.near(ThrowMath.Level(0), 1, 1e-9, "level 1")
	local last = 0
	for _, power in { 0, 10, 100, 1000, 1e5, 1e7 } do
		local level = ThrowMath.Level(power)
		T.ok(level > last, `power {power}`)
		last = level
		T.near(ThrowMath.PowerFor(level), power, 1e-6 * math.max(1, power), `inverse at {power}`)
	end
end)

T.test("Distance: ECONOMY.md §3 - a normal throw at each zone's power level reaches the zone start", function()
	-- "Normal throw" = meter multiplier ~1.0 (the GREAT edge) with the free treat (Config/Throw header).
	local meter = Throw.Bands[2].From
	T.near(Meter.Multiplier(meter), 1, 0.01, "GREAT edge is ~x1.0")
	for index = 2, #Zones.List do
		local zone = Zones.List[index]
		local d = ThrowMath.Distance(ThrowMath.PowerFor(zone.PowerLevel), meter, Treats.Default)
		T.ok(d >= zone.From and d <= zone.From + 12, `{zone.Id}: level {zone.PowerLevel} -> {d}`)
		local below = ThrowMath.Distance(ThrowMath.PowerFor(zone.PowerLevel - 3), meter, Treats.Default)
		T.ok(ThrowMath.ZoneAt(below).Index < zone.Index, `{zone.Id}: 3 levels below still short`)
	end
end)

T.test("Distance: monotonic in power, meter and treat tier; clamped to MaxDistance", function()
	local last = -1
	for _, power in { 0, 10, 100, 1000, 10000 } do
		local d = ThrowMath.Distance(power, 1, "Cookie")
		T.ok(d > last, `power {power}`)
		last = d
	end
	last = -1
	for i = 0, 10 do
		local d = ThrowMath.Distance(50, i / 10, "Cookie")
		T.ok(d > last, `meter {i / 10}`)
		last = d
	end
	last = -1
	for _, treat in Treats.List do
		local d = ThrowMath.Distance(50, 0.8, treat.Id)
		T.ok(d > last, `treat {treat.Id} flies farther`)
		last = d
	end
	T.eq(ThrowMath.Distance(1e300, 1, "StarPudding"), Throw.Distance.MaxDistance, "clamped")
	T.ok(ThrowMath.Distance(0, 1, "Cookie") < Zones.List[1].To, "a new player lands in zone 1")
	T.eq(ThrowMath.Distance(50, 0.8, "StarGift"), ThrowMath.Distance(50, 0.8, "SugarPlum"), "retired treat alias")
	T.eq(ThrowMath.Distance(50, 0.8, "Nope"), ThrowMath.Distance(50, 0.8, "Cookie"), "unknown treat = default")
end)

T.test("ZoneAt: zone edges and the open-ended last zone", function()
	T.eq(ThrowMath.ZoneAt(0).Index, 1, "0")
	for _, zone in Zones.List do
		T.eq(ThrowMath.ZoneAt(zone.From).Index, zone.Index, zone.Id .. " from")
	end
	T.eq(ThrowMath.ZoneAt(1e9).Index, #Zones.List, "far")
end)

-- Share of ranks >= Pets.LuckFromRank in a zone's odds.
local function topShare(odds: { { Value: string, Weight: number } }): number
	local sum = 0
	for _, entry in odds do
		if Pets.ById[entry.Value].Rank >= Pets.LuckFromRank then
			sum += entry.Weight
		end
	end
	return sum
end

-- Base weight of a zone's rank before luck: rank odds x Pets.RarityWeight (Mythic / Secret cut, ).
local function rawWeight(zoneIndex: number, rank: number): number
	local pet = Pets.ByZone[zoneIndex][rank]
	return Pets.RankOdds[rank] * (Pets.RarityWeight[pet.Rarity] or 1)
end
local function baseOdds(zoneIndex: number, rank: number): number
	local total = 0
	for r in Pets.ByZone[zoneIndex] do
		total += rawWeight(zoneIndex, r)
	end
	return rawWeight(zoneIndex, rank) / total
end

T.test("Odds: the zone's 8 pets, base = rank odds x rarity weight, sum to 1 at every luck and treat", function()
	for _, zone in Zones.List do
		local base = ThrowMath.Odds(zone.Index, 1)
		T.eq(#base, 8, zone.Id .. " 8 pets")
		for rank, entry in base do
			local pet = Pets.ById[entry.Value]
			T.eq(pet.Zone, zone.Index, "pet of the zone")
			T.eq(pet.Rank, rank, "rank order")
			T.near(entry.Weight, baseOdds(zone.Index, rank), 1e-12, `{zone.Id} rank {rank} base`)
		end
		for _, luck in { 1, 1.2, 2, 7.5, 15 } do
			for _, treat in Treats.List do
				local total = 0
				for _, entry in ThrowMath.Odds(zone.Index, luck, treat.Id) do
					total += entry.Weight
				end
				T.near(total, 1, 1e-9, `{zone.Id} luck {luck} {treat.Id}`)
			end
		end
	end
end)

T.test("Odds: luck moves weight to ranks 5-8, monotonically, in every zone", function()
	for _, zone in Zones.List do
		local last = -1
		for _, luck in { 1, 1.2, 1.7, 2.4, 3.5, 5, 7.5, 15 } do
			local share = topShare(ThrowMath.Odds(zone.Index, luck))
			T.ok(share > last, `{zone.Id} luck {luck}: {share}`)
			last = share
		end
		local odds1, odds2 = ThrowMath.Odds(zone.Index, 1), ThrowMath.Odds(zone.Index, 2)
		T.near(odds1[8].Weight, baseOdds(zone.Index, 8), 1e-12, "base rank 8")
		T.ok(odds2[8].Weight > odds1[8].Weight and odds2[1].Weight < odds1[1].Weight, `{zone.Id}: x2 luck`)
		-- Ranks below 5 keep their relative weights (only 5-8 are boosted).
		T.near(
			odds2[2].Weight / odds2[1].Weight,
			rawWeight(zone.Index, 2) / rawWeight(zone.Index, 1),
			1e-9,
			"ranks 1-4 ratio kept"
		)
	end
	T.near(topShare(ThrowMath.Odds(1, 1)), 0.12, 1e-9, "base share of ranks 5-8 (7 + 3.7 + 1 + 0.3 %, economy v2)")
end)

T.test("Odds: the favourite treat doubles that pet's weight (before normalizing)", function()
	for _, zone in Zones.List do
		for _, treat in Treats.List do
			local plain = ThrowMath.Odds(zone.Index, 1)
			local fav = ThrowMath.Odds(zone.Index, 1, treat.Id)
			local total = 0
			for rank, pet in Pets.ByZone[zone.Index] do
				total += rawWeight(zone.Index, rank) * (if pet.FavouriteTreat == treat.Id then 2 else 1)
			end
			for rank, pet in Pets.ByZone[zone.Index] do
				local raw = rawWeight(zone.Index, rank) * (if pet.FavouriteTreat == treat.Id then 2 else 1)
				T.near(fav[rank].Weight, raw / total, 1e-12, `{zone.Id} {treat.Id} rank {rank}`)
				if pet.FavouriteTreat == treat.Id then
					T.ok(fav[rank].Weight > plain[rank].Weight, `{pet.Id} likes {treat.Id}`)
				end
			end
		end
	end
	-- Zone 1: Snow Bunny loves Gingerbread -> exactly x2 its raw weight.
	local raw = ThrowMath.Odds(1, 1, "Gingerbread")
	T.near(raw[3].Weight / raw[1].Weight, 2 * Pets.RankOdds[3] / Pets.RankOdds[1], 1e-9, "Snow Bunny x2 vs Snow Mouse")
end)

T.test("RollPet: seeded rolls are deterministic, from the landing zone; luck shifts the mix up", function()
	for _, zone in Zones.List do
		local a, b = seeded(7), seeded(7)
		for _ = 1, 50 do
			local petA, rarityA = ThrowMath.RollPet(a, zone.Index, 1, "Cookie")
			local petB = ThrowMath.RollPet(b, zone.Index, 1, "Cookie")
			T.eq(petA, petB, "deterministic")
			local pet = Pets.ById[petA]
			T.eq(pet.Zone, zone.Index, "pet from the landing zone")
			T.eq(pet.Rarity, rarityA, "rarity matches")
		end
	end
	local function count(luck: number): number
		local rng, n = seeded(42), 0
		for _ = 1, 4000 do
			local id = ThrowMath.RollPet(rng, 1, luck)
			if Pets.ById[id].Rank >= Pets.LuckFromRank then
				n += 1
			end
		end
		return n
	end
	local c1, c2 = count(1), count(2)
	T.ok(c2 > c1, "x2 luck gives more rank 5-8 pets")
	T.near(c1 / 4000, 0.12, 0.02, "base rank 5-8 rate")
	T.eq((ThrowMath.RollPet(constant(0), 1, 1)), Pets.ByZone[1][1].Id, "0 -> rank 1")
	T.eq((ThrowMath.RollPet(constant(0.99999), 6, 1)), Pets.ByZone[6][8].Id, "top -> rank 8")
end)

T.test("Flight and Arc: bounded time, parabola lands at the distance", function()
	local seconds, apex = ThrowMath.Flight(100)
	T.ok(seconds >= Throw.Flight.MinSeconds and seconds <= Throw.Flight.MaxSeconds, "time bounded")
	T.ok(apex > 0, "apex")
	local _, longApex = ThrowMath.Flight(1e6)
	T.eq(longApex, Throw.Flight.ApexMax, "apex capped")
	local along, height = ThrowMath.Arc(0.5, 100, apex)
	T.near(along, 50, 1e-9, "half way")
	T.near(height, apex, 1e-9, "top at half")
	local endAlong, endHeight = ThrowMath.Arc(1, 100, apex)
	T.near(endAlong, 100, 1e-9, "lands")
	T.near(endHeight, 0, 1e-9, "on the ground")
end)

T.test("Snowflakes: the onboarding flake of the first throw rolls the mutation on the NORMAL table", function()
	T.eq(ThrowMath.SnowflakeMutation(2, true), false, "first throw: x2 pet luck, normal mutation table")
	T.eq(ThrowMath.SnowflakeMutation(2, false), true, "later throw through a flake: snowflake table")
	T.eq(ThrowMath.SnowflakeMutation(1, false), false, "no flake: normal table")
	T.eq(ThrowMath.SnowflakeMutation(1, true), false, "first throw without a flake: normal table")
end)

local Steer = require("../src/shared/Logic/Steer")
local Steering = require("../src/shared/Config/Steer")

T.test("Pickups: the guaranteed flake is assisted and later catches depend on the path", function()
	local seconds, apex = ThrowMath.Flight(90)
	local path = Steer.NewPath(Steering.MaxOffset, seconds)
	local pickups = ThrowMath.Pickups(constant(0.99), 90, apex, seconds, { Guaranteed = true })
	T.eq(#pickups, 1, "only the guaranteed pickup")
	T.eq(pickups[1].Kind, "Flake")
	T.ok(math.abs(pickups[1].Lateral) > ThrowMath.PickupRadius("Flake"), "off the path")
	T.ok(Steer.Caught(path, pickups[1], ThrowMath.PickupRadius("Flake")), "assisted catch")
	T.eq(ThrowMath.FlakeLuck(2), 2, "luck cap")
	local flake = { S = 0.5, Lateral = 9 }
	T.eq(Steer.Caught(path, flake, 6), false, "straight flight misses")
	T.ok(Steer.Accept(path, seconds / 2, 9, seconds / 2), "mid-flight sample")
	T.ok(Steer.Caught(path, flake, 6), "steered flight catches")
end)

T.test("Steering: enforce time, lane bounds, and speed on the reconstructed flight", function()
	local limit = Steer.Limit(12, 3)
	local path = Steer.NewPath(limit, 2)
	T.eq(Steer.Accept(path, 2.1, 3, 2.1), false, "after landing")
	T.eq(Steer.Accept(path, 1, 3, 0), false, "future sample")
	T.eq(Steer.Accept(path, 0.1, 0 / 0, 0.1), false, "invalid offset")
	T.ok(Steer.Accept(path, 0.1, 100, 0.1), "clamped sample")
	T.near(Steer.OffsetAt(path, 0.1), Steering.MaxSpeed * 0.1, 1e-9, "speed clamp")
	T.eq(Steer.Accept(path, 0.1, 3, 0.2), false, "duplicate time")
	T.ok(Steer.Accept(path, 1, 100, 1), "clamped sample")
	T.eq(Steer.OffsetAt(path, 1), limit, "lane clamp")
end)

local ThrowPayload = require("../src/shared/Logic/ThrowPayload")

local function fullResult(): { [string]: any }
	return {
		Ok = true,
		UserId = 7,
		Clamped = false,
		FirstThrow = true,
		Meter = 1,
		Band = "Perfect",
		Multiplier = 1.5,
		Distance = 120,
		ZoneIndex = 1,
		ZoneName = "Snowy Meadow",
		TreatId = "Cookie",
		Luck = 2,
		SnowflakeLuck = 2,
		Seconds = 1.35,
		Apex = 30,
		From = "from",
		To = "to",
		FlightId = 4,
		Pickups = {},
		Caught = { true },
		GiftCash = 15,
		PetId = "SnowBunny",
		Rarity = "Common",
		Mutation = "None",
		Uid = "3",
		Secret = "a future field",
	}
end

T.test(
	"ThrowPayload.Launch: others get the flight only, the thrower adds the meter outcome, nobody the roll",
	function()
		local result = fullResult()
		local other = ThrowPayload.Launch(result, false)
		local own = ThrowPayload.Launch(result, true)
		for _, key in ThrowPayload.FlightKeys do
			T.eq(other[key], result[key], "other " .. key)
			T.eq(own[key], result[key], "own " .. key)
		end
		for _, key in ThrowPayload.OwnKeys do
			T.eq(other[key], nil, "other has no " .. key)
			T.eq(own[key], result[key], "own " .. key)
		end
		for _, key in { "PetId", "Rarity", "Mutation", "Luck", "SnowflakeLuck", "Uid", "Secret" } do
			T.eq(other[key], nil, "launch to others hides " .. key)
			T.eq(own[key], nil, "launch to the thrower hides " .. key)
		end
	end
)

T.test("ThrowPayload.Reveal: carries the roll for the card, still only whitelisted fields", function()
	local reveal = ThrowPayload.Reveal(fullResult())
	T.eq(reveal.PetId, "SnowBunny")
	T.eq(reveal.Rarity, "Common")
	T.eq(reveal.Mutation, "None")
	T.eq(reveal.Uid, "3")
	T.eq(reveal.Distance, 120)
	T.eq(reveal.ZoneName, "Snowy Meadow")
	T.eq(reveal.Secret, nil, "unknown fields never leave the server")
end)

T.test("ThrowPayload.RevealDeadline: flight (clamped) + margin, junk = the longest flight", function()
	local f, margin = Throw.Flight, Throw.RevealTimeoutMargin
	T.eq(margin, 6, "margin covers the spin + landing beam")
	local normal = math.clamp(2, f.MinSeconds, f.MaxSeconds)
	T.near(ThrowPayload.RevealDeadline(2), normal + margin, 1e-9, "normal flight")
	T.near(ThrowPayload.RevealDeadline(0), f.MinSeconds + margin, 1e-9, "too short -> MinSeconds")
	T.near(ThrowPayload.RevealDeadline(999), f.MaxSeconds + margin, 1e-9, "too long -> MaxSeconds")
	T.near(ThrowPayload.RevealDeadline(nil), f.MaxSeconds + margin, 1e-9, "missing")
	T.near(ThrowPayload.RevealDeadline(0 / 0), f.MaxSeconds + margin, 1e-9, "NaN")
	for distance = 0, Throw.Distance.MaxDistance, 500 do
		local seconds = ThrowMath.Flight(distance)
		T.ok(ThrowPayload.RevealDeadline(seconds) > seconds, "deadline after landing at " .. distance)
	end
end)

-- Economy v2: with everything a free player can stack
-- (best treat x golden snowflake x full distance luck x luck potion) commons are still most throws and the top two
-- ranks of a zone stay a chase.
T.test("Odds: commons stay the bulk and the top ranks a chase at the most luck a free player stacks", function()
	local Snowflakes = require("../src/shared/Config/Snowflakes")
	local FlightRewards = require("../src/shared/Config/FlightRewards")
	local best = Treats.List[#Treats.List].Luck
	local potion = FlightRewards.Potion.Multiplier
	local luck = best * Snowflakes.LuckMultiplier * Throw.DistanceLuck.Max * potion
	T.ok(luck <= 25, `the free luck stack is x{luck}`)
	for _, zone in Zones.List do
		local common, top = 0, 0
		for rank, entry in ThrowMath.Odds(zone.Index, luck) do
			if rank < Pets.LuckFromRank then
				common += entry.Weight
			elseif rank >= 7 then
				top += entry.Weight
			end
		end
		T.ok(common >= 0.45, string.format("%s x%.1f: commons %.1f%%", zone.Id, luck, common * 100))
		T.ok(top <= 0.08, string.format("%s x%.1f: ranks 7-8 %.1f%%", zone.Id, luck, top * 100))
	end
	-- a normal throw with a mid treat: the zone's rank 7 is rarer than 1 in 40
	for _, zone in Zones.List do
		T.ok(ThrowMath.Odds(zone.Index, 2)[7].Weight < 1 / 40, `{zone.Id}: rank 7 at x2`)
	end
end)
