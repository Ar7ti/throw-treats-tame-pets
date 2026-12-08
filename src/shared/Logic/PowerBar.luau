--!strict
-- The HUD POWER bar's maths. Pure: no
-- `game`, Lune runs it in tests/PowerBar.spec.luau. The server-published attribute `Power` (the saved training XP,
-- Logic/TrainLevel) is the only input; the bar never keeps a number of its own.
-- PowerBar.Of(power) -> Progress { Level, Fill (0..1), Xp, Need, ThrowPower, At = Level + Fill }
-- PowerBar.Tween(fromAt, toAt, t, maxLaps) -> the `At` to draw t (0..1) of the way through the fill tween; the fill
-- runs to the end, wraps to 0 and goes on when a level is crossed; more
-- than maxLaps levels at once skip ahead (no long spinning)
-- PowerBar.FillOf(at) -> the fill fraction (0..1) to draw for an `At` (its fractional part)
-- PowerBar.FillWidth(fill, trackW, lead) -> fill width in px: `lead` px (hidden under the icon) + the fill of the
-- rest, so the visible part is exactly `fill` of the visible track
-- PowerBar.Gain(before, after) -> Throw Power gained (the "+N" pop), 0 when it did not rise
-- PowerBar.Ease(t) -> ease-out cubic
-- PowerBar.Bounce(t, from, peak) / Fade(t, fadeFrom) / Sweep(t) -> the "+N" pop scale / fade and the shimmer offset
local TrainLevel = require("./TrainLevel")

local PowerBar = {}

export type Progress = {
	Level: number,
	Fill: number,
	Xp: number,
	Need: number,
	ThrowPower: number,
	At: number,
}

function PowerBar.Of(power: any): Progress
	local level, xp, need = TrainLevel.Progress(power)
	local fill = if need > 0 then math.clamp(xp / need, 0, 1) else 0
	if fill >= 1 then
		fill = 0.9999 -- Progress keeps xp < need for a real level; guard against rounding at the very end
	end
	return {
		Level = level,
		Fill = fill,
		Xp = xp,
		Need = need,
		ThrowPower = TrainLevel.ThrowPower(power),
		At = level + fill,
	}
end

function PowerBar.Ease(t: number): number
	local c = math.clamp(t, 0, 1)
	local inv = 1 - c
	return 1 - inv * inv * inv
end

function PowerBar.Tween(fromAt: number, toAt: number, t: number, maxLaps: number?): number
	if t >= 1 or fromAt == toAt then
		return toAt
	end
	if toAt < fromAt then
		return toAt -- a drop (a new profile, a reset) shows at once
	end
	local laps = math.max(0, math.floor(maxLaps or 1))
	-- Never sweep through more than `laps` level boundaries: start at most that many levels below the target.
	local from = math.max(fromAt, math.floor(toAt) - laps)
	return from + (toAt - from) * PowerBar.Ease(t)
end

-- The fill shown `elapsed` seconds into a gain from `fromAt` to `toAt` (level + progress). Without a level-up it is
-- the eased tween over FillSeconds. With one (release fix 2026-11-26) the bar first runs to FULL (half the time),
-- stays full for WrapHoldSeconds, then refills from empty to the new progress (the other half). Returns the level
-- position drawn and the fill (0..1).
function PowerBar.WrapSeconds(
	fromAt: number,
	toAt: number,
	cfg: { FillSeconds: number, WrapHoldSeconds: number }
): number
	local wraps = toAt > fromAt and math.floor(toAt) > math.floor(fromAt)
	return cfg.FillSeconds + (if wraps then cfg.WrapHoldSeconds else 0)
end

function PowerBar.WrapFill(
	fromAt: number,
	toAt: number,
	elapsed: number,
	cfg: { FillSeconds: number, WrapHoldSeconds: number, MaxLaps: number? }
): (number, number)
	local total = PowerBar.WrapSeconds(fromAt, toAt, cfg)
	if elapsed >= total or toAt <= fromAt then
		return toAt, PowerBar.FillOf(toAt)
	end
	local boundary = math.floor(toAt)
	if boundary <= math.floor(fromAt) then
		local at = PowerBar.Tween(fromAt, toAt, elapsed / cfg.FillSeconds, cfg.MaxLaps)
		return at, PowerBar.FillOf(at)
	end
	local half = cfg.FillSeconds / 2
	local start = math.max(fromAt, boundary - 1) -- never sweep more than the last lap
	if elapsed < half then
		local at = start + (boundary - start) * PowerBar.Ease(elapsed / half)
		return at, if at >= boundary then 1 else math.clamp(at - math.floor(start), 0, 1)
	elseif elapsed < half + cfg.WrapHoldSeconds then
		return boundary, 1
	end
	local t = (elapsed - half - cfg.WrapHoldSeconds) / half
	local at = boundary + (toAt - boundary) * PowerBar.Ease(t)
	return at, PowerBar.FillOf(at)
end

function PowerBar.FillOf(at: number): number
	local whole = math.floor(at)
	local fill = at - whole
	return math.clamp(fill, 0, 1)
end

function PowerBar.FillWidth(fill: number, trackW: number, lead: number): number
	local width = math.max(0, trackW)
	local hidden = math.clamp(lead, 0, width)
	return hidden + (width - hidden) * math.clamp(fill, 0, 1)
end

function PowerBar.Gain(before: any, after: any): number
	local _, gained = TrainLevel.Gained(before, after)
	return gained
end

-- The "+N" pop's scale at t (0..1) of its time (fix round 2026-11-26: a kid must notice it): from `from` up to
-- `peak` in the first 12 %, back down to 1 by 32 %, then 1.
function PowerBar.Bounce(t: number, from: number, peak: number): number
	local a = math.clamp(t, 0, 1)
	if a < 0.12 then
		return from + (peak - from) * PowerBar.Ease(a / 0.12)
	elseif a < 0.32 then
		return peak - (peak - 1) * PowerBar.Ease((a - 0.12) / 0.2)
	end
	return 1
end

-- Transparency of a label that holds and then fades: 0 until `fadeFrom`, then linearly to 1 at t = 1.
function PowerBar.Fade(t: number, fadeFrom: number): number
	local a = math.clamp(t, 0, 1)
	if a < fadeFrom then
		return 0
	end
	return math.clamp((a - fadeFrom) / math.max(1 - fadeFrom, 1e-3), 0, 1)
end

-- The shimmer band's UIGradient offset at t (0..1): it sweeps from just left of the fill to just right of it.
function PowerBar.Sweep(t: number): number
	return -1 + 2 * PowerBar.Ease(math.clamp(t, 0, 1))
end

return PowerBar
