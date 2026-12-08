--!strict
-- THROW POWER slider (block C, ): a player may throw weaker on purpose, into an easier zone.
-- The chosen power is session-only (player attribute ChosenPower; nil = full power, which keeps following the
-- player's power as it grows) and the server clamps it. The slider runs in throw levels (Logic/ThrowMath.Level), so
-- the zone ticks (Config/Zones.PowerLevel) are evenly readable instead of bunched at the left.
-- ChosenPower.Clamp(value, power) server: attribute value for a request (nil = full power)
-- ChosenPower.Effective(power, chosen) the power a throw uses: min(chosen, power)
-- ChosenPower.ZoneFor(power, treatId?, meter?) the zone a throw at that power lands in: exactly the server's
-- Logic/ThrowMath.Distance (treat, meter, the zones 7-12 stretch), meter 1 =
-- PERFECT (default), ChosenPower.NormalMeter = a normal (~x1.0) throw
-- ChosenPower.Landing(power, treatId?) -> { Normal, Perfect, NormalDistance, PerfectDistance } for the panel
-- ChosenPower.FromSlider(t, power) / ToSlider(chosen, power) / Ticks(power, treatId?, meter?) slider maths
-- (the panel said "Lands in: ICE CAVES" at max power for a zone 12 player: it read the nominal
-- Config/Zones.PowerLevel, without the treat, the PERFECT band and the stretch)
local Throw = require("../Config/Throw")
local ThrowMath = require("./ThrowMath")
local Treats = require("../Config/Treats")
local Zones = require("../Config/Zones")

local ChosenPower = {}

-- the GREAT edge: Meter.Multiplier ~x1.0 (Config/Throw header: "a normal throw")
ChosenPower.NormalMeter = Throw.Bands[2].From

local function number(value: any): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function ChosenPower.Clamp(value: any, power: number): number?
	if not number(value) or value >= power then
		return nil
	end
	return math.max(1, math.floor(value))
end

function ChosenPower.Effective(power: number, chosen: any): number
	if not number(chosen) then
		return power
	end
	return math.clamp(chosen, math.min(1, power), power)
end

local function distance(power: number, treatId: string?, meter: number?): number
	local treat = if treatId and Treats.ById[treatId] then treatId else Treats.Default
	return ThrowMath.Distance(math.max(0, power), meter or 1, treat)
end

function ChosenPower.ZoneFor(power: number, treatId: string?, meter: number?): Zones.Zone
	return ThrowMath.ZoneAt(distance(power, treatId, meter))
end

function ChosenPower.Landing(power: number, treatId: string?)
	local normal = distance(power, treatId, ChosenPower.NormalMeter)
	local perfect = distance(power, treatId, 1)
	return {
		Normal = ThrowMath.ZoneAt(normal),
		Perfect = ThrowMath.ZoneAt(perfect),
		NormalDistance = normal,
		PerfectDistance = perfect,
	}
end

local function maxLevel(power: number): number
	return math.max(1, ThrowMath.Level(power))
end

-- t in [0, 1] -> power, linear in level; t = 1 is exactly the player's power.
function ChosenPower.FromSlider(t: number, power: number): number
	local clamped = math.clamp(t, 0, 1)
	if clamped >= 1 then
		return power
	end
	return math.max(1, math.floor(ThrowMath.PowerFor(1 + clamped * (maxLevel(power) - 1))))
end

function ChosenPower.ToSlider(chosen: any, power: number): number
	local top = maxLevel(power)
	if top <= 1 then
		return 1
	end
	local level = ThrowMath.Level(ChosenPower.Effective(power, chosen))
	return math.clamp((level - 1) / (top - 1), 0, 1)
end

-- Zone thresholds the player can reach, as slider positions (the first zone starts at 0 and has no tick): the level
-- where a throw (treat, meter: as ZoneFor) first lands in the zone, found by bisection (distance grows with level).
function ChosenPower.Ticks(power: number, treatId: string?, meter: number?): { { T: number, Zone: Zones.Zone } }
	local top = maxLevel(power)
	local ticks = {}
	if top <= 1 then
		return ticks
	end
	local function at(level: number): number
		return distance(ThrowMath.PowerFor(level), treatId, meter)
	end
	for _, zone in Zones.List do
		if zone.Index > 1 and at(top) >= zone.From then
			local lo, hi = 1, top
			if at(lo) < zone.From then
				for _ = 1, 40 do
					local mid = (lo + hi) / 2
					if at(mid) >= zone.From then
						hi = mid
					else
						lo = mid
					end
				end
				table.insert(ticks, { T = (hi - 1) / (top - 1), Zone = zone })
			end
		end
	end
	return ticks
end

return ChosenPower
