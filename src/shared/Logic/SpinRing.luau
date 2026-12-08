--!strict
-- Spin input (Config/Throw.Input = "Spin", owner prototype 2026-11-26): the glowing ring around the avatar draws the
-- SAME meter value the server validates (Logic/Meter.At), only as a spark going round a ring. Pure, tested in
-- tests/SpinRing.spec.luau.
-- Angles are degrees clockwise from the TOP of the ring, in [0, 360). One meter cycle = one lap:
-- rising (bottom -> top) the spark climbs the right side: angle = 180 + 180 * position
-- falling (top -> bottom) it goes down the left side: angle = 180 * (1 - position)
-- So the distance of the spark from the top is 180 * (1 - position), and a band that starts at From is a window
-- of half-width 180 * (1 - From) around the top: the spark is inside the PERFECT window exactly when
-- Meter.Band(Meter.At(t)) is PERFECT (GREAT likewise). Band numbers stay in Config/Throw.Bands.
local Throw = require("../Config/Throw")
local Meter = require("./Meter")

local SpinRing = {}

export type Window = { Id: string, Label: string, Color: string, Half: number }

local function riseShare(): number
	local meter = Throw.Meter :: any
	if meter.Easing == "Bounce" or meter.Easing == "Heavy" then
		return meter.RiseShare or 0.5
	end
	return 0.5
end

-- true while the meter goes up (bottom -> top) at t seconds after it opened.
function SpinRing.Rising(t: number): boolean
	local cycle = Throw.Meter.CycleSeconds
	local phase = (math.max(0, t) % cycle) / cycle
	return phase < riseShare()
end

function SpinRing.AngleOf(position: number, rising: boolean): number
	local p = math.clamp(position, 0, 1)
	local angle = if rising then 180 + 180 * p else 180 * (1 - p)
	return angle % 360
end

-- The spark's angle t seconds after the server opened the throw (the same clock as Meter.At).
function SpinRing.Angle(t: number): number
	return SpinRing.AngleOf(Meter.At(t), SpinRing.Rising(t))
end

-- Degrees between the angle and the top of the ring, in [0, 180].
function SpinRing.FromTop(angle: number): number
	local a = angle % 360
	return math.min(a, 360 - a)
end

-- The meter value an angle stands for (inverse of AngleOf, either side).
function SpinRing.Position(angle: number): number
	return 1 - SpinRing.FromTop(angle) / 180
end

-- The band the spark is in at that angle (the window it is inside, or the normal band).
function SpinRing.BandAt(angle: number): Meter.Band
	return Meter.Band(SpinRing.Position(angle))
end

-- Windows to draw, widest first (GREAT under PERFECT): every band with a label, half-width in degrees.
function SpinRing.Windows(): { Window }
	local list: { Window } = {}
	for _, band in Throw.Bands do
		if band.Label ~= "" and band.From > 0 then
			table.insert(list, { Id = band.Id, Label = band.Label, Color = band.Color, Half = 180 * (1 - band.From) })
		end
	end
	table.sort(list, function(a, b)
		return a.Half > b.Half
	end)
	return list
end

-- The SUPER PERFECT window (Config/Throw.Super), drawn over PERFECT at the very top: the spark is inside it exactly
-- when the meter value is >= Super.From (Logic/SuperThrow.Is decides on the server).
function SpinRing.SuperWindow(): Window
	local super = Throw.Super
	return { Id = "Super", Label = super.Label, Color = super.Color, Half = 180 * (1 - super.From) }
end

-- Centre angles of the short tangential segments that draw an arc of half-width `half` around the top.
function SpinRing.Segments(half: number, step: number): { number }
	local count = math.max(1, math.ceil(2 * half / math.max(0.5, step)))
	local width = 2 * half / count
	local list = table.create(count) :: { number }
	for i = 1, count do
		table.insert(list, (-half + width * (i - 0.5)) % 360)
	end
	return list
end

-- Screen offset (px, y down) of a point on a ring of `radius` at `angle` from the ring's centre.
function SpinRing.Point(angle: number, radius: number): (number, number)
	local r = math.rad(angle)
	return math.sin(r) * radius, -math.cos(r) * radius
end

-- 0 (cold) .. 1 (hot): how much the ring and spark have heated up.
function SpinRing.Heat(position: number): number
	return math.clamp(position, 0, 1)
end

-- Laps started by t (a lap starts when the spark leaves the bottom). A whoosh plays when this goes up.
function SpinRing.Laps(t: number): number
	return math.floor(math.max(0, t) / Throw.Meter.CycleSeconds)
end

-- Whoosh pitch for the n-th lap of this hold (0 = the first), rising and capped.
function SpinRing.Pitch(lap: number): number
	local sounds = Throw.Spin.Sounds
	return math.min(sounds.PitchStart + sounds.PitchStep * math.max(0, lap), sounds.PitchMax)
end

-- Ring radius in screen px for a screen height.
function SpinRing.Radius(screenHeight: number): number
	local ring = Throw.Spin.Ring
	return math.max(ring.MinRadius, screenHeight * ring.RadiusShare)
end

-- A release this long after the press throws; sooner is a tap (the spin stops, nothing is sent).
function SpinRing.IsThrow(heldSeconds: number): boolean
	return heldSeconds >= Throw.Spin.MinHoldSeconds
end

return SpinRing
