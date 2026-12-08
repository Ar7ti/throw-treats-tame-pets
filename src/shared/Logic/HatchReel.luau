--!strict
-- Egg hatch reel maths. Pure: the client
-- (Controllers/EggHatch) only draws what these return. The reel never decides anything: the card it stops on is the
-- pet the server already granted and saved; every other card is drawn with the egg's real odds (Logic/EggRoll, the
-- table the ODDS window shows), so the strip shows the true mix of the egg (invariant 5, no fake near-misses).
--
-- Strip geometry: card i (1-based) has its centre at (i - 1) x pitch on the strip; the reel's Offset is the strip
-- position under the centre marker, so card i sits exactly under the marker at Offset = (i - 1) x pitch.
local EggRoll = require("./EggRoll")
local JuiceLogic = require("./Juice")

local HatchReel = {}

export type Wave = { First: number, Last: number, Start: number, Spin: number, Stops: { number }, End: number }
export type Plan = { IntroEnd: number, Waves: { Wave }, FinaleAt: number, HoldUntil: number, Big: boolean }

-- Ease-out: 0 -> 0, 1 -> 1, fast start, long slow-down (power 4 = the reel crawls over the last cards).
function HatchReel.Ease(u: number, power: number): number
	u = math.clamp(u, 0, 1)
	return 1 - (1 - u) ^ power
end

function HatchReel.StopIndex(strip: any): number
	return math.max(2, strip.Length - strip.StopFromEnd)
end

-- The cards of one reel: Length pet ids, fillers rolled with the egg's real odds, the result at StopIndex.
function HatchReel.Strip(egg: any, resultId: string, strip: any, rng: () -> number): ({ string }, number)
	local stop = HatchReel.StopIndex(strip)
	local cards = table.create(strip.Length)
	for index = 1, strip.Length do
		cards[index] = if index == stop then resultId else EggRoll.Roll(egg, rng)
	end
	return cards, stop
end

function HatchReel.Pitch(card: any): number
	return card.Width + card.Gap
end

-- Where the reel stops: the result card's centre, missed by up to Jitter x half a card (roll in [0, 1)), so it lands
-- "just" on it and then settles; never past the card's edge.
function HatchReel.StopOffset(stopIndex: number, pitch: number, cardWidth: number, jitter: number, roll: number): number
	local miss = (math.clamp(roll, 0, 1) * 2 - 1) * math.clamp(jitter, 0, 0.95) * cardWidth / 2
	return (stopIndex - 1) * pitch + miss
end

function HatchReel.CentreOffset(stopIndex: number, pitch: number): number
	return (stopIndex - 1) * pitch
end

-- Strip offset at t seconds into a spin of `seconds` covering `distance` (px).
function HatchReel.Offset(t: number, seconds: number, distance: number, power: number): number
	return distance * HatchReel.Ease(t / seconds, power)
end

-- Speed (px / s) at t: the derivative of Offset (0 once stopped).
function HatchReel.Speed(t: number, seconds: number, distance: number, power: number): number
	local u = t / seconds
	if u >= 1 or u < 0 then
		return 0
	end
	return distance * power * (1 - u) ^ (power - 1) / seconds
end

-- The card under the marker at this offset.
function HatchReel.CardUnder(offset: number, pitch: number): number
	return math.floor(offset / pitch + 0.5) + 1
end

-- First / last card index (clamped to 1..length) touching a window of halfWidth px either side of the marker:
-- only these get a pooled card frame.
function HatchReel.Visible(offset: number, pitch: number, halfWidth: number, length: number): (number, number)
	local first = math.floor((offset - halfWidth - pitch / 2) / pitch) + 2
	local last = math.ceil((offset + halfWidth + pitch / 2) / pitch)
	return math.clamp(first, 1, length), math.clamp(last, 1, length)
end

-- Pooled frames a row needs: the most cards that can touch the window at once.
function HatchReel.PoolSize(pitch: number, halfWidth: number): number
	return math.ceil((2 * halfWidth + pitch) / pitch) + 1
end

-- Tick pitch from the reel's speed in cards per second: slow = low, fast = high.
function HatchReel.TickPitch(cardsPerSecond: number, sounds: any): number
	local k = math.clamp(cardsPerSecond / sounds.TickFastSpeed, 0, 1)
	return sounds.TickPitch[1] + (sounds.TickPitch[2] - sounds.TickPitch[1]) * k
end

-- Mythic and better, or the top mutation: gold flash, slower crawl, longer hold.
function HatchReel.Big(reveal: any, rank: number?, mutation: string?): boolean
	return (rank or 0) >= reveal.BigFromRank or mutation == reveal.BigMutation
end

-- Where the Mythic moment is `t` seconds after it started (Config/HatchReel.Moment): "Charge" (u 0..1 of the charge),
-- "Show" (u 0..1 of the show; the boom is its start) or "Done".
function HatchReel.MomentPhase(t: number, moment: any): (string, number)
	if t < moment.Charge then
		return "Charge", math.max(0, t) / moment.Charge
	end
	local show = t - moment.Charge
	if show < moment.Show then
		return "Show", show / moment.Show
	end
	return "Done", 1
end

-- Screen px of the reel window's frame around its cards (each side).
function HatchReel.RowPad(scale: number, card: any): number
	return math.max(card.MinPad, math.floor(card.RowPad * scale))
end

-- The title (top, height), the hint (bottom offset, height) and the band between them where the rows go (screen px).
export type Band = {
	TitleTop: number,
	TitleHeight: number,
	HintBottom: number,
	HintHeight: number,
	Top: number,
	Bottom: number,
}
function HatchReel.Band(screenHeight: number, scale: number, card: any): Band
	local titleTop = math.max(card.MinTitleTop, card.TitleTop * scale)
	local titleHeight = math.max(card.MinTitleHeight, card.TitleHeight * scale)
	local hintBottom = math.max(card.MinHintBottom, card.HintBottom * scale)
	local hintHeight = math.max(card.MinHintHeight, card.HintHeight * scale)
	return {
		TitleTop = titleTop,
		TitleHeight = titleHeight,
		HintBottom = hintBottom,
		HintHeight = hintHeight,
		Top = titleTop + titleHeight + card.BandMargin,
		Bottom = screenHeight - hintBottom - hintHeight - card.BandMargin,
	}
end

-- Rows per wave and the on-screen card size for `count` pets on a screen `screenHeight` px tall at UI scale `scale`.
-- The rows (cards + their window frame + gaps) fit the Band; full-size cards when they fit, else smaller, never
-- below MinHeight px; fewer rows (more waves) before that.
function HatchReel.Rows(count: number, screenHeight: number, scale: number, card: any): (number, number, number)
	local gap = card.RowGap * scale
	local band = HatchReel.Band(screenHeight, scale, card)
	local frame = 2 * HatchReel.RowPad(scale, card)
	local available = band.Bottom - band.Top
	local full = math.max(card.Height * scale, card.MinHeight) -- small UI scale (phones): never under MinHeight
	local rows = math.max(1, math.min(count, card.MaxRows))
	while rows > 1 and rows * (card.MinHeight + frame) + (rows - 1) * gap > available do
		rows -= 1
	end
	local height = math.clamp((available - (rows - 1) * gap) / rows - frame, card.MinHeight, full)
	return rows, height, height * card.Width / card.Height
end

-- Waves of `perWave` rows: { First, Last } pet indices.
function HatchReel.Waves(count: number, perWave: number): { { number } }
	local waves = {}
	local first = 1
	while first <= count do
		local last = math.min(count, first + perWave - 1)
		table.insert(waves, { first, last })
		first = last + 1
	end
	return waves
end

-- The whole opening's timeline. bigs[i] = pet i is a Big result (Logic above).
function HatchReel.Plan(config: any, count: number, perWave: number, bigs: { boolean }): Plan
	local intro = config.Intro
	local spin, reveal = config.Spin, config.Reveal
	local introEnd = intro.Drop + intro.Wobble + intro.Crack + intro.Burst
	local waves: { Wave } = {}
	local at = introEnd
	local anyBig = false
	for index, range in HatchReel.Waves(count, perWave) do
		local big = false
		for pet = range[1], range[2] do
			big = big or bigs[pet] == true
		end
		anyBig = anyBig or big
		local seconds = (if index == 1 then spin.First else spin.Next) + (if big then spin.BigExtra else 0)
		local stops = {}
		for row = 1, range[2] - range[1] + 1 do
			stops[row] = at + seconds + (row - 1) * spin.RowStagger
		end
		local finish = stops[#stops] + spin.Settle + reveal.Flip
		table.insert(
			waves,
			{ First = range[1], Last = range[2], Start = at, Spin = seconds, Stops = stops, End = finish }
		)
		at = finish + spin.WaveGap
	end
	local finale = if #waves > 0 then waves[#waves].End else introEnd
	return {
		IntroEnd = introEnd,
		Waves = waves,
		FinaleAt = finale,
		HoldUntil = finale + (if anyBig then reveal.BigHold else reveal.Hold),
		Big = anyBig,
	}
end

-- Intro phase at t: "Drop" | "Wobble" | "Crack" | "Burst" | "Done" and the progress 0..1 inside it.
function HatchReel.IntroPhase(t: number, intro: any): (string, number)
	local edges =
		{ { "Drop", intro.Drop }, { "Wobble", intro.Wobble }, { "Crack", intro.Crack }, { "Burst", intro.Burst } }
	local start = 0
	for _, edge in edges do
		local seconds = edge[2] :: number
		if t < start + seconds then
			return edge[1] :: string, math.clamp((t - start) / seconds, 0, 1)
		end
		start += seconds
	end
	return "Done", 1
end

-- Drop: the egg's height above its rest point (share of the drop) and its squash on landing (0 = none).
function HatchReel.Drop(u: number, squash: number): (number, number)
	u = math.clamp(u, 0, 1)
	local fall = 0.7 -- share of the drop spent falling, the rest is the squash and spring back
	if u < fall then
		local k = u / fall
		return 1 - k * k, 0
	end
	local k = (u - fall) / (1 - fall)
	return 0, squash * math.sin(k * math.pi) * (1 - k * 0.5)
end

-- Wobble (degrees) during the wobble and crack phases: amplitude and rate grow toward the burst.
function HatchReel.Wobble(t: number, intro: any): number
	local start = intro.Drop
	local length = intro.Wobble + intro.Crack
	local u = math.clamp((t - start) / length, 0, 1)
	if t < start then
		return 0
	end
	local degrees = intro.WobbleDegrees[1] + (intro.WobbleDegrees[2] - intro.WobbleDegrees[1]) * u
	local hz = intro.WobbleHz[1] + (intro.WobbleHz[2] - intro.WobbleHz[1]) * u
	return degrees * math.sin((t - start) * hz * 2 * math.pi)
end

-- Cracks drawn after `u` of the crack phase (1..Cracks, one by one; all of them by the end).
function HatchReel.CracksShown(u: number, cracks: number): number
	return math.clamp(math.floor(u * cracks) + 1, 1, cracks)
end

-- The flip: horizontal scale of the card at u (0..1) and whether the pet face shows. The front shrinks to 0, the
-- pet face grows back past 1 and settles (back-out bounce).
function HatchReel.Flip(u: number): (number, boolean)
	u = math.clamp(u, 0, 1)
	if u < 0.5 then
		return math.cos(u * math.pi), false
	end
	return JuiceLogic.BackOut((u - 0.5) * 2), true
end

return HatchReel
