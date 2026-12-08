--!strict
-- Gift reveal maths: pure, no `game`, Lune-tested (tests/GiftReveal.spec.luau). The client
-- presentation lives in Controllers/Throw/_GiftReveal; the numbers in Config/Throw.Gift.
local GiftReveal = {}

export type ShakeRule = { MinRank: number, Count: number, BuildSeconds: number, Beams: number?, Sparks: number? }
export type Variant = { Id: string, Tilt: number, Hop: number, Twist: number }

-- The shake rule for a pet of rarity rank `rank` (1 = Common) and `mutation`: the first entry whose MinRank <= rank;
-- a TopMutation pet (Rainbow) gets rules.TopShake (else the first, biggest, entry).
function GiftReveal.ShakeRule(rules: any, rank: number?, mutation: string?): ShakeRule
	local list = rules.Shakes
	if mutation ~= nil and mutation == rules.TopMutation then
		return rules.TopShake or list[1]
	end
	for _, rule in list do
		if (rank or 1) >= rule.MinRank then
			return rule
		end
	end
	return list[#list]
end

-- How many times the gift shakes.
function GiftReveal.ShakeCount(rules: any, rank: number?, mutation: string?): number
	return GiftReveal.ShakeRule(rules, rank, mutation).Count
end

-- Start times of `count` shakes of `shake` seconds inside a `window`: the first at 0, the last ending exactly at
-- the window's end, the gaps shrinking (`ease` < 1) so the build-up speeds up toward the pop.
function GiftReveal.ShakeStarts(count: number, window: number, shake: number, ease: number?): { number }
	local starts = {}
	local room = math.max(0, window - shake)
	for i = 1, count do
		local u = if count <= 1 then 1 else (i - 1) / (count - 1)
		table.insert(starts, room * u ^ (ease or 1))
	end
	return starts
end

-- Tilt in degrees `t` seconds into one shake: `wobbles` swings that die out, exactly 0 outside [0, seconds].
function GiftReveal.ShakeTilt(t: number, seconds: number, degrees: number, wobbles: number): number
	if t <= 0 or t >= seconds then
		return 0
	end
	local u = t / seconds
	return degrees * math.sin(u * math.pi * 2 * wobbles) * (1 - u)
end

-- Peak tilt of shake `index` of `count`: the first is `softest` of `degrees`, the last is `degrees`.
function GiftReveal.ShakeDegrees(index: number, count: number, degrees: number, softest: number): number
	if count <= 1 then
		return degrees
	end
	return degrees * (softest + (1 - softest) * (index - 1) / (count - 1))
end

-- Height of a shake's little hop at `t` into it (0 outside, `studs` at the middle).
function GiftReveal.ShakeHop(t: number, seconds: number, studs: number): number
	if t <= 0 or t >= seconds then
		return 0
	end
	local u = t / seconds
	return studs * 4 * u * (1 - u)
end

-- How bright the light leaking from the seams is (0..1) `t` seconds into the build-up: each shake adds its share
-- while it plays, so the light steps up shake by shake and is full when the last one ends.
function GiftReveal.GlowLevel(t: number, starts: { number }, shake: number): number
	local count = #starts
	if count == 0 then
		return 0
	end
	local level = 0
	for _, start in starts do
		level += math.clamp((t - start) / math.max(shake, 1e-3), 0, 1)
	end
	return level / count
end

-- The seam light colour: a hex from rules.Glow.Colors (by rarity id, else `fallback`), or "Rainbow" for the
-- TopMutation (the client cycles the hue).
function GiftReveal.GlowColor(rules: any, rarityId: string?, mutation: string?, fallback: string): string
	if mutation ~= nil and mutation == rules.TopMutation then
		return "Rainbow"
	end
	local colors = rules.Glow.Colors
	return (rarityId and colors[rarityId]) or fallback
end

-- Rainbow hue (0..1) at `t` seconds, one full turn every `cycle` seconds.
function GiftReveal.Hue(t: number, cycle: number): number
	return (t / math.max(cycle, 1e-3)) % 1
end

-- Camera zoom pulse at u = 0..1: 0 at both ends, -`fov` (zoomed in) at the middle.
function GiftReveal.FovPulse(u: number, fov: number): number
	local k = math.clamp(u, 0, 1)
	return -fov * math.sin(k * math.pi)
end

-- v3: the reveal tier of a pet (rules.Tiers: the first entry whose MinRank <= rank;
-- the TopMutation gets rules.TopTier). A tier says how loud the pop is: Rays (light rays behind the pet), Punch
-- (camera kick + shake), Flash (white screen flash + the extra white-hot beat before the pop), Aura (ring on the snow).
export type Tier = {
	MinRank: number,
	Id: string,
	Rays: number,
	Punch: boolean,
	Flash: boolean,
	Aura: boolean,
	Stars: number?, -- star / sparkle burst round the pet at the pop (0 / nil = none)
	Vignette: boolean?, -- screen edges tinted in the rarity colour while the pet is shown
}

function GiftReveal.Tier(rules: any, rank: number?, mutation: string?): Tier
	if mutation ~= nil and mutation == rules.TopMutation then
		return rules.TopTier
	end
	for _, tier in rules.Tiers do
		if (rank or 1) >= tier.MinRank then
			return tier
		end
	end
	return rules.Tiers[#rules.Tiers]
end

export type Timeline = {
	Drop: number, -- the gift starts falling in (0 = the end of the treat's land pause)
	Impact: number, -- the gift hits the snow and squashes
	Shake: number, -- the shakes start
	Anticipate: number, -- the last squash down before the pop
	Beat: number, -- the white-hot freeze of a Flash tier (= Pop when the tier has no Flash)
	Pop: number, -- lid off, box unfolds, the pet shoots out
	Land: number, -- the pet lands on the open box (squash) -> the HUD name reveal starts
	Done: number, -- the signature beat is over, the pet idles
}

-- Beat start times (seconds from the gift appearing) of the v3 pop-out reveal for a pet of `rank` / `mutation`.
function GiftReveal.Timeline(rules: any, rank: number?, mutation: string?): Timeline
	local rule = GiftReveal.ShakeRule(rules, rank, mutation)
	local tier = GiftReveal.Tier(rules, rank, mutation)
	local impact = rules.Drop.Seconds
	local shake = impact + rules.Impact.Seconds
	local anticipate = shake + rule.BuildSeconds
	local beat = anticipate + rules.Anticipation.Seconds
	local pop = beat + (if tier.Flash then rules.ExtraBeat else 0)
	local land = pop + rules.PopOut.Seconds
	return {
		Drop = 0,
		Impact = impact,
		Shake = shake,
		Anticipate = anticipate,
		Beat = beat,
		Pop = pop,
		Land = land,
		Done = land + rules.Signature.Seconds,
	}
end

-- Seconds from the treat landing to the pet standing on the open box (the HUD name reveal starts then).
function GiftReveal.Total(rules: any, landPause: number, rank: number?, mutation: string?): number
	return landPause + GiftReveal.Timeline(rules, rank, mutation).Land
end

-- Squash keeping the volume: `squash` (< 1) pushes the height down to 1 - squash and widens the footprint by
-- 1 / sqrt(height); a negative `squash` stretches. Returns (width factor, height factor).
function GiftReveal.Squash(squash: number): (number, number)
	local y = math.clamp(1 - squash, 0.2, 3)
	return 1 / math.sqrt(y), y
end

-- How hard the box squashes `u` (0..1) into a squash-and-spring of `amount`: a dip to `amount`, a smaller
-- stretch back (negative), 0 at both ends.
function GiftReveal.SquashSpring(u: number, amount: number): number
	if u <= 0 or u >= 1 then
		return 0
	end
	if u < 0.4 then
		return amount * math.sin(u / 0.4 * math.pi)
	end
	return -amount * 0.35 * math.sin((u - 0.4) / 0.6 * math.pi)
end

-- The gift's fall at u = 0..1: height above the snow (studs), falling from `from` with gravity, 0 at the end.
function GiftReveal.DropHeight(u: number, from: number): number
	local k = math.clamp(u, 0, 1)
	return from * (1 - k * k)
end

-- The pet's jump out of the box at u = 0..1: (height of its feet above the snow, its scale factor). It leaves the
-- box top (`top` studs up) at `startScale`, flies an arc `apex` studs over the straight line, grows past full size
-- to `overshoot` at `share` of the way and lands on the snow at exactly scale 1.
function GiftReveal.PopOut(
	u: number,
	top: number,
	apex: number,
	startScale: number,
	overshoot: number,
	share: number
): (number, number)
	local k = math.clamp(u, 0, 1)
	local height = top * (1 - k) + apex * 4 * k * (1 - k)
	local scale
	if k < share then
		local r = k / share
		scale = startScale + (overshoot - startScale) * (1 - (1 - r) ^ 2)
	else
		local r = (k - share) / math.max(1 - share, 1e-3)
		scale = overshoot + (1 - overshoot) * r
	end
	return height, scale
end

-- Squash-and-stretch of the pet's landing at u = 0..1 as a uniform scale factor (a rigged pet cannot scale on one
-- axis): a dip by about `amount`, a smaller overshoot, exactly 1 at both ends.
function GiftReveal.LandBounce(u: number, amount: number): number
	if u <= 0 or u >= 1 then
		return 1
	end
	return 1 - amount * math.sin(u * math.pi * 2) * (1 - u) * 1.3
end

-- The signature beat at u = 0..1: (hop 0..1 of the hop height, turn 0..1 of the spin). A happy hop with one spin;
-- the hop is 0 at both ends and the turn exactly 1 at the end.
function GiftReveal.Signature(u: number): (number, number)
	local k = math.clamp(u, 0, 1)
	return 4 * k * (1 - k), 1 - (1 - k) ^ 3
end

-- Camera distance (studs) that shows a thing `height` studs tall at `fill` of the screen height through a
-- vertical field of view of `fovDegrees`; never closer than `minStuds`. Giant pets (Size 45-70) get far shots.
function GiftReveal.FrameDistance(height: number, fovDegrees: number, fill: number, minStuds: number): number
	local half = math.tan(math.rad(math.clamp(fovDegrees, 10, 120)) / 2)
	local wanted = math.max(height, 0.1) / math.clamp(fill, 0.05, 1) / (2 * half)
	return math.max(minStuds, wanted)
end

-- Fix round 2026-11-26: the gift's scale for a pet `petHeight` studs tall coming out of a box `boxHeight` studs
-- tall at scale 1. Normal pets keep rules.Scale; a giant (taller than rules.Giant.From) gets a box of
-- rules.Giant.BoxOfHeight x its height, so the box it pops out of stays readable in the far shot.
function GiftReveal.GiftScale(rules: any, petHeight: number, boxHeight: number): number
	local base = rules.Scale or 1
	local giant = rules.Giant
	if not giant or petHeight <= giant.From or boxHeight <= 0 then
		return base
	end
	return math.max(base, petHeight * giant.BoxOfHeight / boxHeight)
end

-- Height of the landing bounce at u = 0..1: a hop of `studs`, then one of a third of it; 0 at both ends.
function GiftReveal.Bounce(u: number, studs: number): number
	if u <= 0 or u >= 1 then
		return 0
	end
	if u < 0.65 then
		local k = u / 0.65
		return studs * 4 * k * (1 - k)
	end
	local k = (u - 0.65) / 0.35
	return studs / 3 * 4 * k * (1 - k)
end

-- How the box moves while it shakes (WS4): a pet under rules.VariantsBelowRank (and not the TopMutation) gets one
-- of rules.Variants picked by `roll` (0 <= roll < 1, the client's random number); rarer pets get rules.RareVariant.
function GiftReveal.PickVariant(rules: any, rank: number?, mutation: string?, roll: number): Variant
	local top = mutation ~= nil and mutation == rules.TopMutation
	if top or (rank or 1) >= rules.VariantsBelowRank then
		return rules.RareVariant
	end
	local list = rules.Variants
	local index = math.clamp(math.floor(math.clamp(roll, 0, 1) * #list) + 1, 1, #list)
	return list[index]
end

-- True when the pop is celebrated (camera shake, star burst, sound): a pet new to the Index, a pet of
-- rules.Celebrate.FromRank or rarer, or the TopMutation.
function GiftReveal.Celebrate(rules: any, rank: number?, mutation: string?, isNew: boolean?): boolean
	if isNew == true or (mutation ~= nil and mutation == rules.TopMutation) then
		return true
	end
	return (rank or 1) >= rules.Celebrate.FromRank
end

-- Camera shake offset (x, y studs) `t` seconds into a shake of `seconds`: two out-of-step sines that die out,
-- exactly 0 outside [0, seconds].
function GiftReveal.CameraShake(t: number, seconds: number, studs: number, hz: number): (number, number)
	if t <= 0 or t >= seconds then
		return 0, 0
	end
	local fade = 1 - t / seconds
	local w = t * hz * 2 * math.pi
	return studs * math.sin(w) * fade, studs * 0.6 * math.sin(w * 1.37 + 1) * fade
end

export type LandingFx = {
	Grade: number,
	Snow: number,
	Sparkles: number,
	Ring: number,
	Bounce: number,
	Puffs: number,
	PuffRadius: number,
	Big: boolean,
}

-- The landing effect of a treat of `grade` (Config/Treats Grade; nil or out of range is clamped to 1..MaxGrade):
-- every value = Base + PerGrade * (grade - 1), particle counts whole and capped by MaxParticles.
function GiftReveal.LandingFx(landing: any, grade: number?): LandingFx
	local g = math.clamp(math.floor(tonumber(grade) or 1), 1, landing.MaxGrade)
	local function value(spec: any): number
		return spec.Base + spec.PerGrade * (g - 1)
	end
	local function count(spec: any): number
		return math.min(math.floor(value(spec) + 0.5), landing.MaxParticles)
	end
	return {
		Grade = g,
		Snow = count(landing.Snow),
		Sparkles = count(landing.Sparkles),
		Ring = value(landing.Ring),
		Bounce = value(landing.Bounce),
		Puffs = count(landing.Puffs),
		PuffRadius = value(landing.PuffRadius),
		Big = g >= landing.BigFromGrade,
	}
end

-- Extra height of an arc at u = 0..1 (0 at both ends, `studs` at the middle).
function GiftReveal.Arc(u: number, studs: number): number
	local k = math.clamp(u, 0, 1)
	return studs * 4 * k * (1 - k)
end

return GiftReveal
