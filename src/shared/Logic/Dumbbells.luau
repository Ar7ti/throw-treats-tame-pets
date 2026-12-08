--!strict
-- Pure dumbbell rules (Config/Dumbbells), shared by the server, the client and the Lune tests:
-- Dumbbells.CanBuy(cash, savedTier, wanted) -> ok, reason, nextTier
-- reason: "Ok" | "Max" (nothing above the saved tier) | "NotNext" (wanted is not saved tier + 1: a stale or
-- doubled request) | "NotEnoughCash". Tiers are bought strictly one by one.
-- Dumbbells.Offered(wanted, announced) -> may the NEW EQUIPMENT banner buy tier `wanted`: only a tier the server
-- has announced (announced = the saved DumbbellAnnounced, the highest index told)
-- Dumbbells.InRing(x, y, z, radius, margin, height) -> is a point (in the ring anchor's own space) inside the
-- TRAIN ring: within radius + margin of the centre, from 1 stud under the anchor up to `height` above it.
-- Dumbbells.RepInterval(savedTier, boosted) -> seconds per rep (x2 boost = Boost.Multiplier times faster)
-- Dumbbells.Reps(clock, dt, interval, maxReps) -> reps due now, leftover clock (bounded catch-up)
-- Dumbbells.Gain(savedTier, reps, boosted, power?) -> power earned (x Boost.Multiplier while boosted); on the last
-- tier with the player's saved Power given, a rep is at least 1 / Config.TopTier.RepsPerLevel of the XP the
-- current training level needs (the top dumbbell keeps up with the level curve); every other tier gives its
-- PowerPerRep only below its MaxLevel, then Config.Cap.OverShare of it (at least 1): a maxed dumbbell trickles
-- Dumbbells.CapState(savedTier, power?) -> MaxLevel or nil, maxed, training level; CapText(index, power?) -> the
-- rack card tier line ("Tier 18 - up to Lv 210" / "Tier 18 - MAXED"); HudLevel(savedTier, power?) -> the level
-- bar text ("Level 205 / 210", "Level 210 MAX"), each with `maxed`
-- Dumbbells.PerRep(savedTier, power?) -> the power ONE unboosted rep of that tier gives at that Power (= Gain of
-- one rep: the number every "+N XP / rep" label shows, so a label never differs from what the server grants)
-- Dumbbells.LiftAmount(phase) -> 0..1 how far the curl is at `phase` (0..1 of one rep interval): up to
-- 1 at Lift.TopAt, back to 0 at the end, smooth at both ends.
-- The biceps curl (Config/Dumbbells.Lift.Curl). An arm is: armX = how far its line is from the middle of the
-- body, upper = shoulder -> elbow, fore = elbow -> fist (studs); bellRadius = half the dumbbell's width across
-- Dumbbells.CurlFlex(amount) -> elbow bend in degrees at `amount` (0..1) of the curl
-- its bar, bellHalf = half its length along the bar.
-- Dumbbells.CurlYaw(armX, upper, fore, bellRadius, bellHalf) -> whole degrees the arm is turned out: the least
-- turn from Curl.MinYaw up at which the dumbbell's upper end is clear of the head at the top (Curl.MaxYaw at most)
-- Dumbbells.CurlFist(amount, armX, upper, fore, bellRadius, bellHalf) -> x, y, forward, bx, by, bf: where the fist is
-- (x from the middle of the body, y from the shoulder joint, forward of it) and the unit direction of the
-- dumbbell's bar end that rises (for the tests and the Studio scenario that check nothing is clipped)
-- Dumbbells.OfferCooldown(r) -> seconds until the next x2 offer for r in [0, 1): Boost.CooldownMin..CooldownMax
-- Dumbbells.TapValid(offerId, offerUntil, tappedId, now) -> does this tap take the offer: there is an active
-- offer, the id is exactly its id, and it is not older than its lifetime + Boost.TapGraceSeconds
-- Dumbbells.PopScale(t) -> size of the stand t (0..1) into its pop: StandPop.From -> Over -> exactly 1
-- Dumbbells.CardState(index, savedTier, cash) -> "Owned" | "Current" | "Buy" | "Short" | "Locked": the button of
-- tier `index` on the rack window (Config/Dumbbells.Rack)
-- Dumbbells.ShouldAnnounce(cash, savedTier, announced) -> tier index to announce ("you can buy it now") or nil:
-- the next tier exists, the cash covers it and it was not announced before (announced = highest index told)
local Config = require("../Config/Dumbbells")
local Format = require("./Format")
local TrainLevel = require("./TrainLevel")

local Dumbbells = {}

function Dumbbells.CanBuy(cash: any, savedTier: any, wanted: any): (boolean, string, Config.Tier?)
	local _, index = Config.Get(savedTier)
	local nextTier = Config.Tiers[index + 1]
	if not nextTier then
		return false, "Max", nil
	end
	if wanted ~= index + 1 then
		return false, "NotNext", nextTier
	end
	if type(cash) ~= "number" or cash ~= cash or cash < nextTier.Price then
		return false, "NotEnoughCash", nextTier
	end
	return true, "Ok", nextTier
end

-- May `wanted` be bought from the NEW EQUIPMENT banner: only a tier the server has announced to the player.
function Dumbbells.Offered(wanted: any, announced: any): boolean
	return type(wanted) == "number"
		and type(announced) == "number"
		and announced == announced
		and wanted == wanted
		and wanted <= announced
end

function Dumbbells.InRing(x: number, y: number, z: number, radius: number, margin: number, height: number): boolean
	return x * x + z * z <= (radius + margin) ^ 2 and y >= -1 and y <= height
end

function Dumbbells.RepInterval(savedTier: any, boosted: boolean): number
	local tier = Config.Get(savedTier)
	return tier.RepInterval / (if boosted then Config.Boost.Multiplier else 1)
end

function Dumbbells.Reps(clock: number, dt: number, interval: number, maxReps: number): (number, number)
	local total = clock + math.max(0, dt)
	local reps = math.min(math.floor(total / interval), maxReps)
	local leftover = total - reps * interval
	if reps == maxReps then
		leftover = math.min(leftover, interval) -- bounded catch-up: drop a long stall
	end
	return reps, leftover
end

function Dumbbells.Gain(savedTier: any, reps: number, boosted: boolean, power: any?): number
	if reps <= 0 then
		return 0
	end
	local tier, index = Config.Get(savedTier)
	local perRep = tier.PowerPerRep
	if type(power) == "number" and power == power then
		local level = TrainLevel.Of(power)
		local cap = tier.MaxLevel
		if cap and level >= cap then
			-- economy v3: a maxed dumbbell only trickles; the next tier trains on
			perRep = math.max(1, math.floor(perRep * Config.Cap.OverShare))
		elseif index == #Config.Tiers then
			local need = TrainLevel.PowerFor(level + 1) - TrainLevel.PowerFor(level)
			if need == need and need < math.huge then
				perRep = math.max(perRep, math.floor(need / Config.TopTier.RepsPerLevel))
			end
		end
	end
	return reps * perRep * (if boosted then Config.Boost.Multiplier else 1)
end

function Dumbbells.PerRep(savedTier: any, power: any?): number
	return Dumbbells.Gain(savedTier, 1, false, power)
end

-- Economy v3: the dumbbell's cap as the player sees it. CapState(tier, power) -> MaxLevel (nil = no cap), maxed
-- (the player's training level is at or past it), the training level. CapText = the rack card's tier line;
-- HudLevel = the level bar's text ("Level 205 / 210", "Level 210 MAX", plain "Level N" on the uncapped last tier).
function Dumbbells.CapState(savedTier: any, power: any?): (number?, boolean, number)
	local tier = Config.Get(savedTier)
	local level = TrainLevel.Of(power)
	local cap = tier.MaxLevel
	return cap, cap ~= nil and level >= cap, level
end

function Dumbbells.CapText(index: number, power: any?): (string, boolean)
	local cap, maxed = Dumbbells.CapState(index, power)
	local look = Config.Cap
	if not cap then
		return string.format(look.RackNoCap, index), false
	end
	if maxed then
		return string.format(look.RackMaxed, index), true
	end
	return string.format(look.RackText, index, cap), false
end

function Dumbbells.HudLevel(savedTier: any, power: any?): (string, boolean)
	local cap, maxed, level = Dumbbells.CapState(savedTier, power)
	local look = Config.Cap
	if not cap then
		return "Level " .. Format.Commas(level), false
	end
	if maxed then
		return string.format(look.HudMaxed, Format.Commas(level)), true
	end
	return string.format(look.HudText, Format.Commas(level), Format.Commas(cap)), false
end

function Dumbbells.LiftAmount(phase: number): number
	local top = Config.Lift.TopAt
	local t = phase % 1
	local x = if t < top then t / top else 1 - (t - top) / (1 - top)
	return x * x * (3 - 2 * x) -- smoothstep: no snap at the bottom or the top
end

-- Elbow bend (degrees from a straight arm) `amount` (0..1) into the curl.
function Dumbbells.CurlFlex(amount: number): number
	local curl = Config.Lift.Curl
	return curl.ElbowRest + (curl.ElbowTop - curl.ElbowRest) * math.clamp(amount, 0, 1)
end

-- The fist from the shoulder joint (out from the arm's line, up, forward) and the unit direction of the bar end
-- that rises, for an arm turned out by `yawDegrees`.
local function fist(
	amount: number,
	yawDegrees: number,
	upper: number,
	fore: number
): (number, number, number, number, number, number)
	local curl = Config.Lift.Curl
	local tilt = math.rad(curl.ShoulderTilt)
	local angle = tilt + math.rad(Dumbbells.CurlFlex(amount)) -- of the forearm from straight down
	local yaw = math.rad(yawDegrees)
	local lean = math.rad(curl.Abduct)
	-- in the arm's own plane: down and forward
	local down = upper * math.cos(tilt) + fore * math.cos(angle)
	local ahead = upper * math.sin(tilt) + fore * math.sin(angle)
	-- the bar is across the forearm, in that plane; this end of it is the one that goes UP as the arm bends
	local barDown, barAhead = -math.sin(angle), math.cos(angle)
	local function place(d: number, a: number): (number, number, number)
		-- lean the plane out (abduction), then turn it out about the vertical (yaw)
		local side = d * math.sin(lean)
		return side * math.cos(yaw) + a * math.sin(yaw), -d * math.cos(lean), a * math.cos(yaw) - side * math.sin(yaw)
	end
	local x, y, forward = place(down, ahead)
	local bx, by, bf = place(barDown, barAhead)
	return x, y, forward, bx, by, bf
end

function Dumbbells.CurlYaw(armX: number, upper: number, fore: number, bellRadius: number, bellHalf: number): number
	local curl = Config.Lift.Curl
	local clear = curl.HeadHalf + curl.Gap + math.max(0, bellRadius)
	for yaw = curl.MinYaw, curl.MaxYaw do
		local x, _, _, bx = fist(1, yaw, upper, fore)
		if math.abs(armX) + x + bx * math.max(0, bellHalf) >= clear then
			return yaw
		end
	end
	return curl.MaxYaw
end

function Dumbbells.CurlFist(
	amount: number,
	armX: number,
	upper: number,
	fore: number,
	bellRadius: number,
	bellHalf: number
): (number, number, number, number, number, number)
	local yaw = Dumbbells.CurlYaw(armX, upper, fore, bellRadius, bellHalf)
	local x, y, forward, bx, by, bf = fist(amount, yaw, upper, fore)
	return math.abs(armX) + x, y, forward, bx, by, bf
end
function Dumbbells.OfferCooldown(r: number): number
	local boost = Config.Boost
	return boost.CooldownMin + (boost.CooldownMax - boost.CooldownMin) * math.clamp(r, 0, 1)
end

function Dumbbells.TapValid(offerId: number, offerUntil: number, tappedId: any, now: number): boolean
	return offerId ~= 0
		and type(tappedId) == "number"
		and tappedId == offerId
		and now <= offerUntil + Config.Boost.TapGraceSeconds
end

function Dumbbells.PopScale(t: number): number
	local pop = Config.StandPop
	local x = math.clamp(t, 0, 1)
	if x < 0.6 then
		local up = x / 0.6
		return pop.From + (pop.Over - pop.From) * (1 - (1 - up) ^ 2) -- fast up, slowing into the overshoot
	end
	local down = (x - 0.6) / 0.4
	return pop.Over + (1 - pop.Over) * (down * down * (3 - 2 * down))
end

-- The button of tier `index` on the rack (Config/Dumbbells.Rack) for a player at `savedTier` with `cash`:
-- "Owned" below the saved tier, "Current" at it, "Buy" / "Short" for the next one (cash covers it or not; unknown
-- cash is not shown as short), "Locked" for every tier after the next.
function Dumbbells.CardState(index: number, savedTier: any, cash: any): string
	local _, saved = Config.Get(savedTier)
	if index < saved then
		return "Owned"
	elseif index == saved then
		return "Current"
	elseif index > saved + 1 then
		return "Locked"
	end
	local tier = Config.Tiers[index]
	if tier and type(cash) == "number" and cash == cash and cash < tier.Price then
		return "Short"
	end
	return "Buy"
end

-- The tier a LOCKED rack card asks for first: the player's next tier (release fix 2026-11-26: the hint named the
-- tier right before the card, which is itself locked when the card is two or more tiers ahead).
function Dumbbells.LockedFirst(savedTier: any): Config.Tier?
	local _, index = Config.Get(savedTier)
	return Config.Tiers[index + 1]
end

function Dumbbells.ShouldAnnounce(cash: any, savedTier: any, announced: any): number?
	local _, index = Config.Get(savedTier)
	local nextTier = Config.Tiers[index + 1]
	if not nextTier or type(cash) ~= "number" or cash ~= cash or cash < nextTier.Price then
		return nil
	end
	local told = if type(announced) == "number" and announced == announced then announced else Config.StartTier
	return if told < index + 1 then index + 1 else nil
end

return Dumbbells
