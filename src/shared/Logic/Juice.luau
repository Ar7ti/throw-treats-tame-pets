--!strict
-- Pure maths of the feedback layer (#80): batching frequent events, count-up and bump curves, throttles.
-- No `game`: Lune runs this file in tests/Juice.spec.luau. The client side is Features/Services/Juice.

local JuiceLogic = {}

export type Batch = { Total: number, NextAt: number }

-- A batch shows the first event at once, then sums the rest and shows the sum at most once per `every` seconds.
function JuiceLogic.NewBatch(): Batch
	return { Total = 0, NextAt = -math.huge }
end

-- Adds `amount` at time `now`. Returns the sum to show now, or nil while the batch is still collecting.
function JuiceLogic.BatchAdd(batch: Batch, amount: number, now: number, every: number): number?
	batch.Total += amount
	return JuiceLogic.BatchFlush(batch, now, every)
end

-- Shows what was collected once the window is over (call it from a timer at batch.NextAt). Nil = nothing due.
function JuiceLogic.BatchFlush(batch: Batch, now: number, every: number): number?
	if batch.Total <= 0 or now < batch.NextAt then
		return nil
	end
	local total = batch.Total
	batch.Total = 0
	batch.NextAt = now + every
	return total
end

-- Ease-out (fast start, soft landing), t in 0..1.
function JuiceLogic.EaseOut(t: number): number
	local c = math.clamp(t, 0, 1)
	return 1 - (1 - c) * (1 - c)
end

-- The number shown `t` (0..1) of the way through a count from `from` to `to`. A drop shows at once.
function JuiceLogic.CountUp(from: number, to: number, t: number): number
	if to <= from or t >= 1 then
		return to
	end
	return from + (to - from) * JuiceLogic.EaseOut(t)
end

-- Scale of a swell that goes up to `peak` and back to exactly 1 over t = 0..1.
function JuiceLogic.Bump(t: number, peak: number): number
	if t <= 0 or t >= 1 then
		return 1
	end
	return 1 + (peak - 1) * math.sin(math.pi * t)
end

-- Back ease-out (overshoots a little, then settles on exactly 1), t in 0..1.
function JuiceLogic.BackOut(t: number): number
	if t >= 1 then
		return 1
	end
	local c = math.clamp(t, 0, 1) - 1
	local c1 = 1.70158
	return 1 + (c1 + 1) * c * c * c + c1 * c * c
end

-- Scale of a window opening at t = 0..1: From -> 1 along BackOut.
function JuiceLogic.PopIn(t: number, from: number): number
	return from + (1 - from) * JuiceLogic.BackOut(t)
end

-- Scale of a pop at t = 0..1: From -> Over during the first 60 %, then Over -> exactly 1 (ease-out both legs).
function JuiceLogic.PopScale(t: number, from: number, over: number): number
	if t <= 0 then
		return from
	end
	if t >= 1 then
		return 1
	end
	if t < 0.6 then
		return from + (over - from) * JuiceLogic.EaseOut(t / 0.6)
	end
	return over + (1 - over) * JuiceLogic.EaseOut((t - 0.6) / 0.4)
end

-- Telling income drips from other cash gains: drips add credit (kept `keep` seconds), a cash rise first uses up the
-- credit, what is left is a real gain (SELL, Daily, a pack).
export type Gains = { Credit: number, CreditUntil: number }

function JuiceLogic.NewGains(): Gains
	return { Credit = 0, CreditUntil = -math.huge }
end

function JuiceLogic.GainsDrip(gains: Gains, amount: number, now: number, keep: number)
	if now > gains.CreditUntil then
		gains.Credit = 0
	end
	gains.Credit += math.max(amount, 0)
	gains.CreditUntil = now + keep
end

-- The part of a cash rise `delta` that income does not explain (0 for a drop).
function JuiceLogic.GainsExtra(gains: Gains, delta: number, now: number): number
	if delta <= 0 then
		return 0
	end
	if now > gains.CreditUntil then
		gains.Credit = 0
	end
	local used = math.min(delta, gains.Credit)
	gains.Credit -= used
	return delta - used
end

-- The reveal sting for a pet of rarity rank `rank` (1 = Common) and `mutation`: Config/Juice.ThrowSounds rules.
function JuiceLogic.RevealSound(rules: any, rank: number?, mutation: string?): string
	local list = rules.Reveal
	if mutation ~= nil and mutation == rules.TopMutation then
		return list[1].Sound
	end
	for _, rule in list do
		if (rank or 1) >= rule.MinRank then
			return rule.Sound
		end
	end
	return list[#list].Sound
end

-- True when a set of new pets is a big moment: any rank >= minRank or any pet with `mutation`.
function JuiceLogic.BigMoment(
	pets: { { Rank: number?, Mutation: string? } },
	minRank: number,
	mutation: string
): boolean
	for _, pet in pets do
		if (pet.Rank or 0) >= minRank or pet.Mutation == mutation then
			return true
		end
	end
	return false
end

-- Sideways offset of a shake at t = 0..1: `cycles` swings that die out, exactly 0 at both ends.
function JuiceLogic.ShakeOffset(t: number, pixels: number, cycles: number): number
	if t <= 0 or t >= 1 then
		return 0
	end
	return pixels * math.sin(t * math.pi * 2 * cycles) * (1 - t)
end

-- Throttle: true (and remembers `now`) when `key` last passed at least `gap` seconds ago.
function JuiceLogic.Allow(state: { [string]: number }, key: string, now: number, gap: number): boolean
	local last = state[key]
	if last ~= nil and now - last < gap then
		return false
	end
	state[key] = now
	return true
end

return JuiceLogic
