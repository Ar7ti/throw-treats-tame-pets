--!strict
-- Logic/SuperThrow + the SUPER window of Logic/SpinRing (Config/Throw.Super, 2026-11-27).
local T = require("./T")
local SuperThrow = require("../src/shared/Logic/SuperThrow")
local SpinRing = require("../src/shared/Logic/SpinRing")
local Meter = require("../src/shared/Logic/Meter")
local ThrowMath = require("../src/shared/Logic/ThrowMath")
local ThrowPayload = require("../src/shared/Logic/ThrowPayload")
local Throw = require("../src/shared/Config/Throw")
local Snowflakes = require("../src/shared/Config/Snowflakes")
local Treats = require("../src/shared/Config/Treats")
local Zones = require("../src/shared/Config/Zones")
local Pets = require("../src/shared/Config/Pets")
local FlightRewards = require("../src/shared/Config/FlightRewards")

local SUPER = Throw.Super

T.test("SuperThrow: a very narrow band at the centre of PERFECT (the top of the ring)", function()
	local perfect = Throw.Bands[1]
	T.eq(perfect.Id, "Perfect", "Bands[1] is PERFECT")
	T.ok(SUPER.From > perfect.From and SUPER.From < 1, "SUPER inside PERFECT")
	T.ok(1 - SUPER.From <= (1 - perfect.From) / 2, "SUPER is at most half of PERFECT")
	T.ok(SuperThrow.Half() > 2, "the window is still big enough to see on the ring")
	T.near(SuperThrow.Half(), SpinRing.SuperWindow().Half, 1e-9, "ring window = rule")
	for _, window in SpinRing.Windows() do
		T.ok(window.Half > SuperThrow.Half(), window.Id .. " wider than SUPER")
	end
end)

T.test("SuperThrow.Is: band edges, junk, the first throw", function()
	T.eq(SuperThrow.Is(1), true, "1")
	T.eq(SuperThrow.Is(SUPER.From), true, "edge")
	T.eq(SuperThrow.Is(SUPER.From - 1e-6), false, "just below")
	T.eq(SuperThrow.Is(Throw.Bands[1].From), false, "a plain PERFECT")
	T.eq(SuperThrow.Is(0.5), false, "normal")
	T.eq(SuperThrow.Is(0 / 0), false, "NaN")
	T.eq(SuperThrow.Is("1"), false, "string")
	T.eq(SuperThrow.Is(nil), false, "nil")
	T.eq(SuperThrow.Is(1, true), SUPER.FirstThrow, "first throw follows Config")
	T.eq(SuperThrow.Is(1, false), true, "not the first throw")
end)

T.test("SuperThrow: the spark is in the SUPER window exactly when the meter value is SUPER", function()
	local window = SpinRing.SuperWindow()
	local cycle = Throw.Meter.CycleSeconds
	local seen = 0
	for i = 0, 20000 do
		local t = i * cycle * 3 / 20000
		local inside = SpinRing.FromTop(SpinRing.Angle(t)) <= window.Half + 1e-9
		local super = SuperThrow.Is(Meter.At(t))
		T.eq(inside, super, "super window at t = " .. t)
		if super then
			seen += 1
		end
	end
	T.ok(seen > 0, "the SUPER band is reachable")
	-- narrow: the marker is inside it for less than half the time it is inside PERFECT
	local perfect = 0
	for i = 0, 20000 do
		if Meter.Band(Meter.At(i * cycle * 3 / 20000)).Id == "Perfect" then
			perfect += 1
		end
	end
	T.ok(seen < perfect / 2, string.format("SUPER %d samples vs PERFECT %d", seen, perfect))
end)

T.test("SuperThrow.Distance: farther by the share, at most ExtraMaxStuds and the lane", function()
	T.eq(SuperThrow.Distance(300, false), 300, "no super = unchanged")
	T.near(SuperThrow.Distance(300, true), 300 * (1 + SUPER.DistanceShare), 1e-9, "share")
	T.ok(SuperThrow.Distance(300, true) > 300, "noticeably farther")
	T.eq(SuperThrow.Distance(2000, true, math.huge), 2000 + SUPER.ExtraMaxStuds, "capped extra")
	T.eq(SuperThrow.Distance(2550, true), Throw.Distance.MaxDistance, "never past the lane")
	T.ok(SUPER.ExtraMaxStuds <= 340, "never more than one zone's width")
	T.ok(SuperThrow.Distance(ThrowMath.Distance(0, 1, Treats.Default), true) > ThrowMath.Distance(0, 1, Treats.Default))
end)

T.test("SuperThrow.Luck: x2, sharing the golden snowflake's single x2", function()
	T.eq(SuperThrow.Luck(1, false), 1, "nothing")
	T.eq(SuperThrow.Luck(1, true), SUPER.LuckMultiplier, "super alone = x2")
	local flake = ThrowMath.FlakeLuck(1)
	T.eq(SuperThrow.Luck(flake, false), flake, "flake alone")
	T.eq(SuperThrow.Luck(flake, true), Snowflakes.LuckMultiplier ^ Snowflakes.MaxStack, "flake + super = one x2")
	-- the most luck a free player stacks stays inside tests/Throw.spec's bound with SUPER on top
	local best = Treats.List[#Treats.List].Luck
	local luck = best * SuperThrow.Luck(flake, true) * Throw.DistanceLuck.Max * FlightRewards.Potion.Multiplier
	T.ok(luck <= 25, `the free luck stack with SUPER is x{luck}`)
	for _, zone in Zones.List do
		local common = 0
		for rank, entry in ThrowMath.Odds(zone.Index, luck) do
			if rank < Pets.LuckFromRank then
				common += entry.Weight
			end
		end
		T.ok(common >= 0.45, zone.Id .. ": commons stay the bulk")
	end
end)

T.test("ThrowPayload: Super and the sky booster rings reach every client at launch, never the roll", function()
	local result = { UserId = 1, Super = true, Boost = { Base = 100 }, PetId = "x", Luck = 9 }
	local other = ThrowPayload.Launch(result, false)
	T.eq(other.Super, true, "others see the golden trail")
	T.eq(other.Boost, result.Boost, "others see the rings")
	T.eq(other.PetId, nil, "no roll")
	T.eq(other.Luck, nil, "no luck")
	T.eq(ThrowPayload.Reveal(result).Super, true, "reveal keeps it")
end)
