--!strict
-- Logic/ChosenPower (block C): THROW POWER slider clamp, the power a throw uses, zone ticks and "Lands in".
local T = require("./T")
local ChosenPower = require("../src/shared/Logic/ChosenPower")
local Treats = require("../src/shared/Config/Treats")
local ThrowMath = require("../src/shared/Logic/ThrowMath")
local Zones = require("../src/shared/Config/Zones")

T.test("ChosenPower.Clamp: junk and >= power mean full power, else 1..power", function()
	T.eq(ChosenPower.Clamp("x", 500), nil, "string")
	T.eq(ChosenPower.Clamp(0 / 0, 500), nil, "NaN")
	T.eq(ChosenPower.Clamp(math.huge, 500), nil, "inf")
	T.eq(ChosenPower.Clamp(500, 500), nil, "max")
	T.eq(ChosenPower.Clamp(9000, 500), nil, "above max")
	T.eq(ChosenPower.Clamp(-5, 500), 1, "below 1")
	T.eq(ChosenPower.Clamp(120.7, 500), 120, "floored")
end)

T.test("ChosenPower.Effective: a throw never uses more than the player's power", function()
	T.eq(ChosenPower.Effective(500, nil), 500, "nil = full")
	T.eq(ChosenPower.Effective(500, 120), 120, "chosen")
	T.eq(ChosenPower.Effective(500, 9000), 500, "stale chosen above power")
	T.eq(ChosenPower.Effective(0, 120), 0, "no power yet")
	T.eq(ChosenPower.Effective(500, "x"), 500, "junk")
end)

T.test(
	"ChosenPower.ZoneFor / Landing = the server's distance (ThrowMath.Distance) for powers across zones 1-12",
	function()
		T.eq(ChosenPower.ZoneFor(0).Index, 1, "no power = first zone")
		local seen = {}
		for level = 1, 300, 0.5 do
			local power = ThrowMath.PowerFor(level)
			for _, treat in { Treats.Default, Treats.List[#Treats.List].Id } do
				for _, meter in { ChosenPower.NormalMeter, 1 } do
					local server = ThrowMath.ZoneAt(ThrowMath.Distance(power, meter, treat))
					T.eq(
						ChosenPower.ZoneFor(power, treat, meter).Index,
						server.Index,
						`level {level} {treat} meter {meter}`
					)
					seen[server.Index] = true
				end
				local landing = ChosenPower.Landing(power, treat)
				T.eq(landing.PerfectDistance, ThrowMath.Distance(power, 1, treat), "PERFECT distance = server")
				T.eq(
					landing.NormalDistance,
					ThrowMath.Distance(power, ChosenPower.NormalMeter, treat),
					"normal = server"
				)
			end
		end
		for index = 1, #Zones.List do
			T.ok(seen[index], `zone {index} reachable in the preview`)
		end
		-- the live report (2026-11-27): Power 56.9M with a top treat is far past Ice Caves on a PERFECT
		local landing = ChosenPower.Landing(56.9e6, Treats.List[#Treats.List].Id)
		T.ok(landing.Perfect.Index >= 7, `56.9M + best treat, PERFECT: {landing.Perfect.Id}`)
		-- normal throw with the free treat at each zone's PowerLevel still lands in that zone (ECONOMY.md §3)
		for _, zone in Zones.List do
			local power = ThrowMath.PowerFor(zone.PowerLevel)
			T.eq(ChosenPower.ZoneFor(power, Treats.Default, ChosenPower.NormalMeter).Index, zone.Index, zone.Id)
		end
	end
)

T.test("ChosenPower slider: ends map to 1 and full power, round trip, ticks in order inside (0, 1]", function()
	local power = ThrowMath.PowerFor(140)
	T.eq(ChosenPower.FromSlider(1, power), power, "t=1 = full power")
	T.eq(ChosenPower.FromSlider(0, power), 1, "t=0 = 1")
	T.eq(ChosenPower.ToSlider(nil, power), 1, "nil sits at the right end")
	local mid = ChosenPower.FromSlider(0.5, power)
	T.ok(math.abs(ChosenPower.ToSlider(mid, power) - 0.5) < 0.01, "round trip")
	local ticks = ChosenPower.Ticks(power, Treats.Default, ChosenPower.NormalMeter)
	T.eq(#ticks, 4, "zones 2-5 reachable at level 140 on a normal throw")
	local last = 0
	for _, tick in ticks do
		T.ok(tick.T > last and tick.T <= 1, `{tick.Zone.Id} tick in order`)
		T.eq(
			ChosenPower.ZoneFor(ChosenPower.FromSlider(tick.T + 0.001, power), Treats.Default, ChosenPower.NormalMeter).Index,
			tick.Zone.Index,
			"tick = zone"
		)
		last = tick.T
	end
	T.eq(#ChosenPower.Ticks(0), 0, "no ticks without power")
	local far = ChosenPower.Ticks(56.9e6, Treats.List[#Treats.List].Id)
	T.ok(#far >= 6 and far[#far].Zone.Index >= 7, `PERFECT ticks reach zones 7+ ({#far} ticks)`)
end)
