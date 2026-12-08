--!strict
-- The HUD POWER bar's maths: fill from the server-published Power, the smooth tween across level
-- boundaries, and the "+N" pop amount.
local T = require("./T")
local Hud = require("../src/shared/Config/Hud")
local PowerBar = require("../src/shared/Logic/PowerBar")
local TrainLevel = require("../src/shared/Logic/TrainLevel")

T.test("PowerBar.Of: fill is XP into the level / XP the level needs, junk is an empty level 1", function()
	for _, junk in { 0, -5, 0 / 0, "12" :: any, nil :: any } do
		local p = PowerBar.Of(junk)
		T.eq(p.Level, 1, "junk level")
		T.eq(p.Fill, 0, "junk fill")
		T.eq(p.At, 1, "junk At")
	end
	for level = 1, 300, 7 do
		local from, to = TrainLevel.PowerFor(level), TrainLevel.PowerFor(level + 1)
		local start = PowerBar.Of(from)
		T.eq(start.Level, level, "level at its threshold")
		T.near(start.Fill, 0, 1e-6, "empty at the threshold of level " .. level)
		local half = PowerBar.Of(from + (to - from) / 2)
		T.eq(half.Level, level, "half way is still the same level")
		T.near(half.Fill, 0.5, 1e-6, "half full in level " .. level)
		T.eq(half.ThrowPower, TrainLevel.ThrowPower(from), "Throw Power is the HUD's whole studs")
		local _, xp, need = TrainLevel.Progress(from + (to - from) / 2)
		T.near(half.Fill, xp / need, 1e-9, "fill = xp / need")
		local almost = PowerBar.Of(to - (to - from) * 1e-4)
		T.ok(almost.Fill > 0.99 and almost.Fill < 1, "just below the next level is nearly full, never 1")
		T.eq(PowerBar.Of(to).Level, level + 1, "the next threshold is the next level")
	end
	T.ok(PowerBar.Of(math.huge).Fill >= 0 and PowerBar.Of(math.huge).Fill < 1, "infinity stays drawable")
end)

T.test("PowerBar.Tween: eases from -> to, wraps across levels, skips beyond maxLaps, drops at once", function()
	T.eq(PowerBar.Tween(3.2, 3.6, 0, 1), 3.2, "starts where it was")
	T.eq(PowerBar.Tween(3.2, 3.6, 1, 1), 3.6, "ends at the target")
	local mid = PowerBar.Tween(3.2, 3.6, 0.5, 1)
	T.ok(mid > 3.4 and mid < 3.6, "ease-out is past half way at half time")
	local last = 3.2
	for step = 1, 20 do
		local at = PowerBar.Tween(3.2, 4.3, step / 20, 1)
		T.ok(at >= last, "monotonic")
		last = at
	end
	-- crossing level 4: the fill runs up to the end of the bar, then wraps to the next level's fill
	local before = PowerBar.FillOf(PowerBar.Tween(3.2, 4.3, 0.2, 1))
	T.ok(before > 0.2, "fills up first")
	T.near(PowerBar.FillOf(PowerBar.Tween(3.2, 4.3, 1, 1)), 0.3, 1e-9, "then wraps to the new level's fill")
	-- 50 levels at once with maxLaps 1: starts one level below the target, not 50
	T.ok(PowerBar.Tween(3.2, 53.5, 0, 1) >= 52, "big jumps skip ahead")
	T.eq(PowerBar.Tween(3.2, 53.5, 0, 0), 53, "maxLaps 0 starts at the target level's empty bar")
	T.eq(PowerBar.Tween(9.5, 2.1, 0.3, 1), 2.1, "a drop shows at once")
	T.eq(PowerBar.Ease(0), 0, "ease 0")
	T.eq(PowerBar.Ease(1), 1, "ease 1")
	T.eq(PowerBar.Ease(2), 1, "ease clamps")
end)

T.test("PowerBar.FillOf / Gain: fractional part; +N is the Throw Power gained, never negative", function()
	T.near(PowerBar.FillOf(7.25), 0.25, 1e-9, "fraction")
	T.eq(PowerBar.FillOf(7), 0, "whole = empty")
	local from = TrainLevel.PowerFor(10)
	T.eq(PowerBar.Gain(from, from + 1e-6), 0, "no level crossed, no pop")
	T.eq(
		PowerBar.Gain(from, TrainLevel.PowerFor(12)),
		TrainLevel.ThrowPower(TrainLevel.PowerFor(12)) - TrainLevel.ThrowPower(from),
		"two levels"
	)
	T.ok(PowerBar.Gain(from, TrainLevel.PowerFor(11)) > 0, "one level shows a positive +N")
	T.eq(PowerBar.Gain(TrainLevel.PowerFor(12), from), 0, "a drop pops nothing")
end)

T.test("PowerBar.FillWidth: the part under the icon is hidden lead, the rest fills by the fraction", function()
	T.eq(PowerBar.FillWidth(0, 100, 20), 20, "empty = just the hidden lead")
	T.eq(PowerBar.FillWidth(1, 100, 20), 100, "full = the whole track")
	T.eq(PowerBar.FillWidth(0.5, 100, 20), 60, "half of the visible 80 px")
	T.eq(PowerBar.FillWidth(2, 100, 20), 100, "clamped")
	T.eq(PowerBar.FillWidth(0.5, 100, 500), 100, "lead never wider than the track")
	T.eq(PowerBar.FillWidth(0.5, -4, 3), 0, "a collapsed track draws nothing")
end)

T.test(
	"Config/Hud.PowerBar: colours parse, times are short and positive, phone sizes keep the gear >= 44 px",
	function()
		local bar = Hud.PowerBar
		for _, key in
			{ "Rim", "Frame", "Track", "FillTop", "FillBottom", "ChosenTop", "ChosenBottom", "PopColor", "LevelColor" }
		do
			T.ok(
				type(bar[key]) == "string" and #bar[key] == 7 and string.sub(bar[key], 1, 1) == "#",
				key .. " is #RRGGBB"
			)
		end
		T.ok(bar.FillSeconds > 0 and bar.FillSeconds <= 1, "fill tween is short")
		T.ok(bar.Pop.Seconds > 0 and bar.Pop.Seconds <= 1.5, "pop is short")
		T.ok(bar.Pop.FadeFrom > 0 and bar.Pop.FadeFrom < 1, "pop holds, then fades")
		T.ok(bar.MaxLaps >= 0 and bar.MaxLaps <= 2, "bounded laps")
		T.ok(bar.BarHeight > 0.4 and bar.BarHeight <= 1, "bar is most of the row")
		T.ok(bar.LevelMinRows >= 2, "the level chip needs room")
	end
)

T.test(
	"PowerBar.Bounce / Fade / Sweep: the +N pop overshoots and settles, holds then fades; the shimmer crosses",
	function()
		local bar = Hud.PowerBar.Pop
		T.near(PowerBar.Bounce(0, bar.BounceFrom, bar.BouncePeak), bar.BounceFrom, 1e-6, "starts small")
		T.near(PowerBar.Bounce(0.12, bar.BounceFrom, bar.BouncePeak), bar.BouncePeak, 1e-6, "peaks")
		T.near(PowerBar.Bounce(0.32, bar.BounceFrom, bar.BouncePeak), 1, 1e-6, "settles at 1")
		T.near(PowerBar.Bounce(1, bar.BounceFrom, bar.BouncePeak), 1, 1e-6, "stays 1")
		T.ok(bar.BouncePeak > 1 and bar.BounceFrom < 1, "a real bounce")
		T.ok(bar.Height >= Hud.PowerBar.ValueHeight, "the pop is at least the number's size")
		T.eq(PowerBar.Fade(0.3, 0.65), 0, "holds")
		T.near(PowerBar.Fade(0.825, 0.65), 0.5, 1e-6, "half way through the fade")
		T.eq(PowerBar.Fade(2, 0.65), 1, "gone, clamped")
		T.eq(PowerBar.Sweep(0), -1, "shimmer starts left of the fill")
		T.eq(PowerBar.Sweep(1), 1, "and ends right of it")
		local last = -2
		for i = 0, 20 do
			local x = PowerBar.Sweep(i / 20)
			T.ok(x >= last, "monotonic")
			last = x
		end
		local s = Hud.PowerBar.Shimmer
		T.ok(s.Seconds > 0 and s.Seconds <= 1 and s.Band > 0 and s.Band < 0.5, "a short, narrow sweep")
		T.ok(Hud.PowerBar.EndGlow.Seconds > 0 and Hud.PowerBar.EndGlow.Seconds <= 1, "a short end glow")
	end
)

T.test(
	"PowerBar.WrapFill: a level-up runs to full, stays full WrapHoldSeconds, then refills (#149 release fix)",
	function()
		local cfg = { FillSeconds = 0.45, WrapHoldSeconds = 0.3, MaxLaps = 1 }
		T.near(PowerBar.WrapSeconds(2.4, 2.9, cfg), 0.45, 1e-9, "no level-up: just the tween")
		T.near(PowerBar.WrapSeconds(2.4, 3.2, cfg), 0.75, 1e-9, "level-up: + the hold")
		local _, early = PowerBar.WrapFill(2.4, 3.2, 0.05, cfg)
		T.ok(early > 0.4 and early < 1, "first half: rising from 0.4 to full")
		for _, t in { 0.225, 0.3, 0.4, 0.524 } do
			local at, fill = PowerBar.WrapFill(2.4, 3.2, t, cfg)
			T.eq(fill, 1, `full at {t} s`)
			T.eq(at, 3, `on the boundary at {t} s`)
		end
		local _, after = PowerBar.WrapFill(2.4, 3.2, 0.53, cfg)
		T.ok(after < 0.05, "then it wraps to empty")
		local endAt, endFill = PowerBar.WrapFill(2.4, 3.2, 0.75, cfg)
		T.near(endAt, 3.2, 1e-9, "ends on the new level")
		T.near(endFill, 0.2, 1e-9, "with the new progress")
		local dropAt = PowerBar.WrapFill(3.2, 1.5, 0.1, cfg)
		T.eq(dropAt, 1.5, "a drop shows at once")
		local farAt = PowerBar.WrapFill(1.1, 9.5, 0.01, cfg)
		T.ok(farAt >= 8, "many levels: only the last lap is swept")
	end
)
