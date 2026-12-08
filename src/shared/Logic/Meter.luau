--!strict
-- The vertical throw meter, pure and clock-injected so the client draws it and the
-- server validates it with the same math (Config/Throw):
-- Meter.At(t) marker position in [0, 1] t seconds after the meter opened (starts at 0, ping-pong)
-- Meter.Band(position) the band (PERFECT / GREAT / normal) the marker is in
-- Meter.Validate(value, elapsed) -> accepted position, clamped? (server: the client's tap vs its own clock)
local Throw = require("../Config/Throw")

local Meter = {}

export type Band = {
	Id: string,
	Label: string,
	From: number,
	Multiplier: number,
	Color: string,
}

function Meter.At(t: number): number
	local cycle = Throw.Meter.CycleSeconds
	local phase = (math.max(0, t) % cycle) / cycle -- 0 -> 1 over one bottom -> top -> bottom sweep
	if Throw.Meter.Easing == "Bounce" then
		local cfg = Throw.Meter :: any
		local rise = cfg.RiseShare or 0.5
		local v = if phase < rise then phase / rise else 1 - (phase - rise) / (1 - rise)
		return v ^ (cfg.Power or 2)
	end
	if Throw.Meter.Easing == "Heavy" then
		local rise = (Throw.Meter :: any).RiseShare or 0.5
		if phase < rise then
			return (1 - math.cos(phase / rise * math.pi)) / 2 -- up: quicker
		end
		return (1 + math.cos((phase - rise) / (1 - rise) * math.pi)) / 2 -- down from the top: slower, smooth
	end
	if Throw.Meter.Easing == "Sine" then
		return (1 - math.cos(phase * 2 * math.pi)) / 2
	end
	return 1 - math.abs(1 - 2 * phase) -- linear triangle
end

function Meter.Band(position: number): Band
	for _, band in Throw.Bands do
		if position >= band.From then
			return band
		end
	end
	return Throw.Bands[#Throw.Bands]
end

-- Total meter multiplier shown as "X..." on top: meter floor scaling times the band bonus.
function Meter.Multiplier(position: number): number
	local floor = Throw.Distance.MeterFloor
	return (floor + (1 - floor) * position) * Meter.Band(position).Multiplier
end

-- Server check. `elapsed` = server seconds since it opened the meter. The client's tap happened somewhere in
-- [elapsed - MaxLatencySeconds, elapsed]; the marker positions reachable in that window form [lo, hi]. The value is
-- clamped into [lo, hi], so a forged or stale value can never beat the best reachable position (QA #15: accepting
-- the raw value within PhaseTolerance let a client add +0.12 and jump a band). `clamped` = moved by more than
-- PhaseTolerance (suspicious). Non-numbers / NaN return nil (rejected).
function Meter.Validate(value: any, elapsed: number): (number?, boolean)
	if type(value) ~= "number" or value ~= value then
		return nil, true
	end
	local accept = Throw.Accept
	local from = math.max(0, elapsed - accept.MaxLatencySeconds)
	local steps = math.max(1, accept.SampleSteps)
	local lo, hi = math.huge, -math.huge
	for i = 0, steps do
		local position = Meter.At(from + (elapsed - from) * i / steps)
		lo, hi = math.min(lo, position), math.max(hi, position)
	end
	local accepted = math.clamp(value, lo, hi)
	return accepted, math.abs(accepted - value) > accept.PhaseTolerance
end

return Meter
