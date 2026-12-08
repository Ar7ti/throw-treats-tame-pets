--!strict
-- Logic/HatchReel + Config/HatchReel. The reel only shows a decided result (the stop card is the
-- server's pet), its fillers follow the egg's real odds, the spin eases out onto the stop, ticks slow down, x3 / x10
-- run as rows in waves that fit a 667x330 phone, a single egg reveals in 4-6 s and the rarest get a longer show.
local T = require("./T")
local HatchReel = require("../src/shared/Logic/HatchReel")
local Config = require("../src/shared/Config/HatchReel")
local Eggs = require("../src/shared/Config/Eggs")
local HudLayout = require("../src/shared/Logic/HudLayout")
local Rarities = require("../src/shared/Config/Rarities")
local Pets = require("../src/shared/Config/Pets")
local Audio = require("../src/shared/Config/Audio")
local Sounds = require("../src/shared/Source/Game/AssetsIds/Sounds")

-- Deterministic uniform rng (LCG) for the strip tests.
local function lcg(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

T.test("HatchReel: the stop card is always the server's pet, the strip has the configured length", function()
	for _, egg in Eggs.List do
		for _, odds in egg.Odds do
			local cards, stop = HatchReel.Strip(egg, odds.PetId, Config.Strip, lcg(7))
			T.eq(#cards, Config.Strip.Length, `{egg.Id}: strip length`)
			T.eq(stop, Config.Strip.Length - Config.Strip.StopFromEnd, `{egg.Id}: stop index`)
			T.eq(cards[stop], odds.PetId, `{egg.Id}: stop card = result {odds.PetId}`)
			T.ok(stop + Config.Strip.StopFromEnd == #cards and Config.Strip.StopFromEnd >= 3, "cards after the stop")
		end
	end
end)

T.test("HatchReel: filler cards follow the egg's real odds (no fake near-misses)", function()
	local egg = Eggs.ById.Premium
	local counts: { [string]: number } = {}
	local fillers = 0
	local rng = lcg(12345)
	for _ = 1, 400 do
		local cards, stop = HatchReel.Strip(egg, "WinterWisp", Config.Strip, rng)
		for index, id in cards do
			if index ~= stop then
				counts[id] = (counts[id] or 0) + 1
				fillers += 1
			end
		end
	end
	for _, odds in egg.Odds do
		local share = (counts[odds.PetId] or 0) / fillers
		T.near(share, odds.Chance, 0.02, `{odds.PetId}: filler share {share} vs odds {odds.Chance}`)
	end
	-- the Secret result does not leak into its neighbours: they are plain rolls
	local secretNext = 0
	for seed = 1, 300 do
		local cards, stop = HatchReel.Strip(egg, "WinterWisp", Config.Strip, lcg(seed))
		if cards[stop - 1] == "WinterWisp" or cards[stop + 1] == "WinterWisp" then
			secretNext += 1
		end
	end
	T.ok(secretNext <= 6, `a Secret next to the stop only by chance ({secretNext} of 300)`)
end)

T.test("HatchReel: the spin eases out from fast to a stop on the result card", function()
	local pitch = HatchReel.Pitch(Config.Card)
	local stop = HatchReel.StopIndex(Config.Strip)
	local seconds, power = Config.Spin.First, Config.Spin.EasePower
	for _, roll in { 0, 0.25, 0.5, 0.75, 0.999 } do
		local target = HatchReel.StopOffset(stop, pitch, Config.Card.Width, Config.Spin.Jitter, roll)
		T.eq(HatchReel.CardUnder(target, pitch), stop, `roll {roll}: the reel stops on the result card`)
		T.ok(math.abs(target - HatchReel.CentreOffset(stop, pitch)) < Config.Card.Width / 2, "never past the card edge")
		T.eq(HatchReel.Offset(0, seconds, target, power), 0, "starts at the first card")
		T.near(HatchReel.Offset(seconds, seconds, target, power), target, 1e-9, "ends on the target")
		T.near(HatchReel.Offset(seconds * 5, seconds, target, power), target, 1e-9, "stays there")
	end
	local target = HatchReel.StopOffset(stop, pitch, Config.Card.Width, Config.Spin.Jitter, 0.5)
	local last, lastSpeed = -1, math.huge
	for step = 0, 20 do
		local t = seconds * step / 20
		local offset = HatchReel.Offset(t, seconds, target, power)
		local speed = HatchReel.Speed(t, seconds, target, power)
		T.ok(offset >= last, "the reel never runs backwards")
		T.ok(speed <= lastSpeed + 1e-6, "the reel only slows down")
		last, lastSpeed = offset, speed
	end
	T.eq(HatchReel.Speed(seconds, seconds, target, power), 0, "stopped at the end")
	-- fast enough to blur at the start, a slow crawl over the last cards
	T.ok(HatchReel.Speed(0, seconds, target, power) / pitch > 30, "starts faster than 30 cards / s")
	T.ok(HatchReel.Speed(seconds * 0.9, seconds, target, power) / pitch < 1, "under 1 card / s over the last 10%")
	-- half the strip passes in the first ~16% of the time: the long slow-down is where the suspense is
	T.ok(HatchReel.Offset(seconds * 0.2, seconds, target, power) > target * 0.5, "half the distance in the first 20%")
end)

T.test("HatchReel: ticks get lower as the reel slows; pooled frames cover the window", function()
	local s = Config.Sounds
	T.eq(HatchReel.TickPitch(100, s), s.TickPitch[2], "fast = top pitch")
	T.eq(HatchReel.TickPitch(0, s), s.TickPitch[1], "stopped = bottom pitch")
	T.ok(HatchReel.TickPitch(3, s) < HatchReel.TickPitch(10, s), "slower = lower")
	local pitch = 162
	for _, offset in { 0, 80, 1000, 1234.5, 43 * 162 } do
		local first, last = HatchReel.Visible(offset, pitch, 590, 44)
		T.ok(last - first + 1 <= HatchReel.PoolSize(pitch, 590), `offset {offset}: pool covers the visible cards`)
		local under = HatchReel.CardUnder(offset, pitch)
		T.ok(under >= first and under <= last, `offset {offset}: the card under the marker is drawn`)
		-- the cards just outside are fully off the window
		if first > 1 then
			T.ok(
				math.abs((first - 2) * pitch - offset) >= 590 + pitch / 2 - 1e-9,
				"card before the first is off-screen"
			)
		end
	end
	T.ok(HatchReel.PoolSize(pitch, 590) <= 10, "a row never needs more than 10 card frames")
end)

T.test("HatchReel: a single egg reveals in 4-6 s, skippable after 1.5 s; Mythic+ get a longer show", function()
	local plain = HatchReel.Plan(Config, 1, 1, { false })
	T.ok(plain.FinaleAt >= 4 and plain.FinaleAt <= 6, `x1 reveal at {plain.FinaleAt} s`)
	T.eq(Config.SkipAfter, 1.5, "skippable after 1.5 s")
	T.ok(Config.SkipAfter < plain.IntroEnd, "a tap can skip even the egg intro")
	local big = HatchReel.Plan(Config, 1, 1, { true })
	T.ok(big.FinaleAt > plain.FinaleAt, "a Mythic crawls to the stop longer")
	T.ok(big.HoldUntil - big.FinaleAt > plain.HoldUntil - plain.FinaleAt, "a Mythic stays longer")
	T.ok(big.FinaleAt <= 7, "even a Secret reveals within 7 s")
	T.eq(HatchReel.Big(Config.Reveal, Rarities.Order.Mythic, "None"), true, "Mythic is big")
	T.eq(HatchReel.Big(Config.Reveal, Rarities.Order.Secret, "None"), true, "Secret is big")
	T.eq(HatchReel.Big(Config.Reveal, Rarities.Order.Legendary, "None"), false, "Legendary is not")
	T.eq(HatchReel.Big(Config.Reveal, Rarities.Order.Rare, "Rainbow"), true, "a Rainbow pet is big")
end)

T.test("HatchReel: x3 / x10 run as rows in waves; rows stop one after another", function()
	local plan = HatchReel.Plan(Config, 10, 5, table.create(10, false))
	T.eq(#plan.Waves, 2, "x10 on 5 rows = 2 waves")
	T.eq(plan.Waves[1].First, 1)
	T.eq(plan.Waves[2].Last, 10)
	for _, wave in plan.Waves do
		for row = 2, #wave.Stops do
			T.ok(wave.Stops[row] > wave.Stops[row - 1], "rows stop one after another")
		end
		T.ok(wave.End > wave.Stops[#wave.Stops], "the wave ends after its last flip")
	end
	T.ok(plan.Waves[2].Start > plan.Waves[1].End, "the next wave starts after the first")
	T.ok(plan.Waves[2].Spin < plan.Waves[1].Spin, "later waves are quicker")
	T.eq(#HatchReel.Waves(10, 3), 4, "x10 on 3 rows = 4 waves")
	T.eq(#HatchReel.Waves(3, 5), 1, "x3 = one wave")
	T.ok(plan.FinaleAt < 14, `x10 desktop finale at {plan.FinaleAt} s`)
end)

T.test("HatchReel: rows fit the screen; phone 667x330 cards stay readable", function()
	for _, screen in { { 1920, 1080, false }, { 1280, 720, false }, { 667, 330, true }, { 812, 375, true } } do
		local w, h, touch = screen[1], screen[2], screen[3]
		local scale = HudLayout.Scale(w, h, touch)
		for _, count in { 1, 3, 10 } do
			local rows, height, width = HatchReel.Rows(count, h, scale, Config.Card)
			T.ok(rows >= 1 and rows <= math.min(count, Config.Card.MaxRows), `{w}x{h} x{count}: {rows} rows`)
			T.ok(height >= Config.Card.MinHeight, `{w}x{h} x{count}: card {height} px tall`)
			local band = HatchReel.Band(h, scale, Config.Card)
			local frame = 2 * HatchReel.RowPad(scale, Config.Card)
			local used = rows * (height + frame) + (rows - 1) * Config.Card.RowGap * scale
			T.ok(used <= band.Bottom - band.Top + 1e-6, `{w}x{h} x{count}: rows fit between title and hint ({used} px)`)
			T.ok(
				band.Top > band.TitleTop + band.TitleHeight and band.Bottom < h - band.HintBottom - band.HintHeight,
				"band clear of title / hint"
			)
			T.ok(width > 0 and width < w / 3, `{w}x{h}: card width {width}`)
		end
		if not touch and h >= 720 then
			T.eq((HatchReel.Rows(3, h, scale, Config.Card)), 3, `{w}x{h}: x3 side by side in one wave`)
		end
	end
	local phoneRows = HatchReel.Rows(10, 330, HudLayout.Scale(667, 330, true), Config.Card)
	T.ok(phoneRows >= 3, `phone x10: {phoneRows} rows per wave`)
	-- the Studio phone simulator gives 667x309 after the top bar
	T.ok((HatchReel.Rows(10, 309, HudLayout.Scale(667, 309, true), Config.Card)) >= 3, "phone 667x309: 3 rows")
end)

T.test("HatchReel: intro phases, drop, wobble, cracks and the flip", function()
	local intro = Config.Intro
	T.eq((HatchReel.IntroPhase(0, intro)), "Drop")
	T.eq((HatchReel.IntroPhase(intro.Drop + 0.01, intro)), "Wobble")
	T.eq((HatchReel.IntroPhase(intro.Drop + intro.Wobble + 0.01, intro)), "Crack")
	T.eq((HatchReel.IntroPhase(intro.Drop + intro.Wobble + intro.Crack + 0.01, intro)), "Burst")
	T.eq((HatchReel.IntroPhase(10, intro)), "Done")
	local high = HatchReel.Drop(0, intro.Squash)
	local landed, squash = HatchReel.Drop(0.85, intro.Squash)
	T.eq(high, 1, "starts at the top")
	T.eq(landed, 0, "lands")
	T.ok(squash > 0 and squash <= intro.Squash, "squashes on landing")
	T.eq(select(2, HatchReel.Drop(1, intro.Squash)) < 0.13, true, "springs back")
	local early, late = 0, 0
	for i = 0, 40 do
		local t = intro.Drop + (intro.Wobble + intro.Crack) * i / 40
		local a = math.abs(HatchReel.Wobble(t, intro))
		if i < 20 then
			early = math.max(early, a)
		else
			late = math.max(late, a)
		end
	end
	T.ok(late > early, "the wobble grows toward the burst")
	T.ok(late <= intro.WobbleDegrees[2] + 1e-9, "bounded tilt")
	T.eq(HatchReel.CracksShown(0, intro.Cracks), 1)
	T.eq(HatchReel.CracksShown(1, intro.Cracks), intro.Cracks)
	local x0, face0 = HatchReel.Flip(0)
	local xMid, faceMid = HatchReel.Flip(0.49)
	local x1, face1 = HatchReel.Flip(1)
	T.eq(x0, 1)
	T.eq(face0, false)
	T.ok(xMid < 0.1 and not faceMid, "edge-on at the middle")
	T.eq(x1, 1)
	T.eq(face1, true)
	local over = 0
	for i = 26, 49 do
		over = math.max(over, (HatchReel.Flip(i / 50)))
	end
	T.ok(over > 1, "the pet face bounces past full size")
end)

T.test("HatchReel: every sound it names exists and the tick is levelled and rate limited", function()
	for key, name in Config.Sounds do
		if type(name) == "string" then
			T.ok(Sounds.SFX[name] ~= nil, `{key}: {name}`)
		end
	end
	local tick = Audio.Sfx.ReelTick
	T.ok(tick ~= nil and tick.Gap ~= nil and tick.Gap >= 0.03, "ReelTick has its own gap")
	for _, odds in Eggs.ById.Regular.Odds do
		T.ok(Pets.ById[odds.PetId] ~= nil, `{odds.PetId} exists`)
	end
end)

-- the Mythic moment (a hard, long animation for Mythic / Secret / Rainbow from an egg).
T.test("Mythic moment: Charge -> Show -> Done, long enough to feel big, skippable, Big for Mythic+ only", function()
	local M = Config.Moment
	T.ok(M.Charge >= 1 and M.Show >= 2 and M.Charge + M.Show <= 6, "3-6 s in all")
	T.ok(M.SkipAfter < M.Charge + M.Show, "skippable before it ends")
	local phase, u = HatchReel.MomentPhase(0, M)
	T.eq(phase, "Charge")
	T.eq(u, 0)
	phase, u = HatchReel.MomentPhase(M.Charge * 0.5, M)
	T.eq(phase, "Charge")
	T.near(u, 0.5, 1e-9, "half the charge")
	phase, u = HatchReel.MomentPhase(M.Charge, M)
	T.eq(phase, "Show")
	T.eq(u, 0)
	phase = HatchReel.MomentPhase(M.Charge + M.Show + 0.01, M)
	T.eq(phase, "Done")
	T.ok(HatchReel.Big(Config.Reveal, Rarities.Order.Mythic, "None"), "Mythic is Big")
	T.ok(HatchReel.Big(Config.Reveal, Rarities.Order.Secret, "None"), "Secret is Big")
	T.ok(not HatchReel.Big(Config.Reveal, Rarities.Order.Legendary, "None"), "Legendary is not")
end)
