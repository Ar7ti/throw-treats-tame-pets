--!strict
-- Procedural idle/walk poses per pet model (Motor6D name -> Transform CFrame). Ported from the owner's
-- StarterPlayerScripts.PetFollowDemo (2026-11-20). t = phase in cycles, k = translation scale (AnimScale * model
-- scale). A new modelled pet adds its entry here (keyed by Config Pets `Model`); placeholders use Generic.
-- cycle = seconds per walk step cycle, idle = seconds per idle cycle.

export type Pose = { [string]: CFrame }
export type Style = {
	cycle: number,
	idle: number,
	idlePose: (t: number, k: number) -> Pose,
	walkPose: (t: number, k: number) -> Pose,
}

local A = math.rad
local CF, Ang = CFrame.new, CFrame.Angles
local function S(t: number, phase: number?): number
	return math.sin(2 * math.pi * (t + (phase or 0)))
end

local Styles: { [string]: Style } = {}

Styles.FrostFox_Studs = {
	cycle = 0.6,
	idle = 2,
	idlePose = function(t, k)
		local blink = t % 1
		return {
			body = CF(0, 0.08 * k * S(t), 0) * Ang(A(1.5 * S(t, 0.25)), 0, 0),
			head = Ang(A(3 * S(t, 0.1)), A(6 * S(t * 0.5)), 0),
			ear_R = Ang(0, 0, (blink > 0.55 and blink < 0.65) and A(-18) or 0),
			ear_L = Ang(0, 0, (blink > 0.15 and blink < 0.25) and A(18) or 0),
			tail1 = Ang(0, A(6 * S(t)), 0),
			tail2 = Ang(0, A(9 * S(t, 0.15)), 0),
			tail3 = Ang(0, A(12 * S(t, 0.3)), 0),
			arm_R = Ang(A(4 * S(t, 0.25)), 0, 0),
			arm_L = Ang(A(4 * S(t, 0.25)), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		return {
			body = CF(0, 0.15 * k * math.abs(s), 0) * Ang(0, A(3 * s), 0),
			head = Ang(A(-3 * math.abs(s)), A(-2 * s), 0),
			leg_FR = Ang(A(28 * s), 0, 0),
			leg_BL = Ang(A(28 * s), 0, 0),
			leg_FL = Ang(A(-28 * s), 0, 0),
			leg_BR = Ang(A(-28 * s), 0, 0),
			arm_R = Ang(A(-15 * s), 0, 0),
			arm_L = Ang(A(15 * s), 0, 0),
			ear_R = Ang(0, 0, A(-6 * math.abs(s))),
			ear_L = Ang(0, 0, A(6 * math.abs(s))),
			tail1 = Ang(0, A(8 * S(t, 0.1)), 0),
			tail2 = Ang(0, A(10 * S(t, 0.2)), 0),
			tail3 = Ang(0, A(12 * S(t, 0.3)), 0),
		}
	end,
}

-- Keyed tracks for one-shot moments inside a loop (fwjelaa method: the ease shapes the move FROM a key to the next;
-- "i" accelerates into the next key, "o" decelerates out of it, "s" smooth). keys = { {u, value, ease}, ... }.
local function keyed(u: number, keys: { { any } }): number
	if u <= keys[1][1] then
		return keys[1][2]
	end
	for i = 1, #keys - 1 do
		local u0, v0, e = keys[i][1], keys[i][2], keys[i][3]
		local u1, v1 = keys[i + 1][1], keys[i + 1][2]
		if u <= u1 then
			local x = (u - u0) / (u1 - u0)
			if e == "i" then
				x = x * x * x
			elseif e == "o" then
				x = 1 - (1 - x) ^ 3
			else
				x = x * x * (3 - 2 * x)
			end
			return v0 + (v1 - v0) * x
		end
	end
	return keys[#keys][2]
end

-- Golden Eagle. Idle (4 s loop): breathing, bird-like head snaps left/right and a
-- curious head tilt, then a big wing flap with a little hop (wind-up, power downstroke, second smaller beat,
-- settle); wing tips lag 1.5% behind the arms. Walk: a heavy waddle-hop with half-open balancing wings, alternating
-- legs, pigeon head bob and a swaying tail. Joints: body, head, tail, wing_R/L, wing_R/L_hand, leg_R/L.
local EAGLE_FLAP = {
	{ 0, 0, "s" },
	{ 0.60, 0, "s" },
	{ 0.66, -14, "i" },
	{ 0.71, 58, "o" },
	{ 0.76, -12, "i" },
	{ 0.80, 34, "o" },
	{ 0.86, -4, "s" },
	{ 0.92, 0, "s" },
}
local EAGLE_HOP = { { 0, 0, "s" }, { 0.68, 0, "o" }, { 0.74, 1, "s" }, { 0.80, 0.35, "s" }, { 0.86, 0, "s" } }
local EAGLE_LOOK = {
	{ 0, 0, "s" },
	{ 0.10, 0, "o" },
	{ 0.13, 28, "s" },
	{ 0.30, 28, "o" },
	{ 0.33, -22, "s" },
	{ 0.50, -22, "o" },
	{ 0.53, 0, "s" },
}
local EAGLE_TILT = { { 0, 0, "s" }, { 0.36, 0, "o" }, { 0.39, 14, "s" }, { 0.46, 14, "s" }, { 0.50, 0, "s" } }

Styles.GoldenEagle = {
	cycle = 0.8,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local f = keyed(u, EAGLE_FLAP)
		local fl = keyed((u - 0.015) % 1, EAGLE_FLAP)
		local h = keyed(u, EAGLE_HOP)
		local sway = 3 * S(b)
		return {
			body = CF(0, k * (0.06 * S(b) + 0.7 * h), 0) * Ang(A(1.5 * S(b, 0.25) - 6 * h), 0, 0),
			head = Ang(A(3 * S(b, 0.1) + 8 * h), A(keyed(u, EAGLE_LOOK)), A(keyed(u, EAGLE_TILT))),
			wing_R = Ang(A(-0.15 * f), 0, A(f + sway)),
			wing_L = Ang(A(-0.15 * f), 0, A(-(f + sway))),
			wing_R_hand = Ang(0, 0, A(0.6 * fl + 5 * S(b, 0.12))),
			wing_L_hand = Ang(0, 0, A(-(0.6 * fl + 5 * S(b, 0.12)))),
			tail = Ang(A(3 * S(b) - 10 * h), A(5 * S(b, 0.3)), 0),
			leg_R = CF(0, k * 0.45 * h, 0) * Ang(A(-14 * h), 0, 0),
			leg_L = CF(0, k * 0.45 * h, 0) * Ang(A(-10 * h), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.32 * math.abs(s), 0) * Ang(A(-7), A(4 * s), A(7 * s)),
			head = CF(0, 0, -k * 0.22 * S(2 * t)) * Ang(A(5), A(-3 * s), A(-5 * s)),
			leg_R = CF(0, k * 0.3 * math.max(0, c), 0) * Ang(A(26 * s), 0, 0),
			leg_L = CF(0, k * 0.3 * math.max(0, -c), 0) * Ang(A(-26 * s), 0, 0),
			wing_R = Ang(0, 0, A(30 + 12 * S(t, 0.1))),
			wing_L = Ang(0, 0, A(-(30 - 12 * S(t, 0.1)))),
			wing_R_hand = Ang(0, 0, A(10 * S(t, 0.2))),
			wing_L_hand = Ang(0, 0, A(-10 * S(t, 0.2))),
			tail = Ang(A(-4), A(10 * S(t, 0.3)), 0),
		}
	end,
}

-- Jingle Reindeer. Hyper3D Rodin mesh cut into rigid parts; antlers ride
-- on the head joint. Idle (4 s loop): breathing, looks right then left, a proud head toss and a front-hoof stomp,
-- quick deer tail flicks. Walk: springy trot, diagonal leg pairs with lift, small head nod. Joints: body, head,
-- tail, leg_FR/FL/BR/BL (legs hang from Root so the body bob never opens the hip seams).
local RD_LOOK = {
	{ 0, 0, "s" },
	{ 0.12, 0, "o" },
	{ 0.17, 22, "s" },
	{ 0.32, 22, "o" },
	{ 0.37, -18, "s" },
	{ 0.52, -18, "o" },
	{ 0.57, 0, "s" },
}
local RD_TOSS =
	{ { 0, 0, "s" }, { 0.66, 0, "o" }, { 0.70, -10, "i" }, { 0.75, 16, "o" }, { 0.82, -4, "s" }, { 0.9, 0, "s" } }
local RD_STOMP =
	{ { 0, 0, "s" }, { 0.76, 0, "o" }, { 0.81, 1, "i" }, { 0.85, 0, "o" }, { 0.88, 0.25, "i" }, { 0.91, 0, "s" } }

Styles.JingleReindeer = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local st = keyed(u, RD_STOMP)
		return {
			body = CF(0, k * 0.05 * S(b), 0) * Ang(A(1.2 * S(b, 0.25) + 2 * st), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + keyed(u, RD_TOSS)), A(keyed(u, RD_LOOK)), A(2 * S(t * 1.5))),
			tail = Ang(A(4 * S(t * 6)), A(14 * S(t * 6, 0.2)), 0),
			leg_FR = CF(0, k * 0.35 * st, 0) * Ang(A(22 * st), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.14 * math.abs(s), 0) * Ang(A(-2), A(3 * s), A(2 * s)),
			head = Ang(A(4 * math.abs(s) - 3), A(-3 * s), 0),
			tail = Ang(A(6), A(10 * S(t, 0.3)), 0),
			leg_FR = CF(0, k * 0.18 * math.max(0, c), 0) * Ang(A(18 * s), 0, 0),
			leg_BL = CF(0, k * 0.18 * math.max(0, c), 0) * Ang(A(18 * s), 0, 0),
			leg_FL = CF(0, k * 0.18 * math.max(0, -c), 0) * Ang(A(-18 * s), 0, 0),
			leg_BR = CF(0, k * 0.18 * math.max(0, -c), 0) * Ang(A(-18 * s), 0, 0),
		}
	end,
}

-- Scarf Penguin. Hyper3D Rodin mesh cut into rigid parts; ice skates ride the legs,
-- earmuffs ride the head, the two scarf tails are one part on its own joint. Idle (4 s loop): breathing, looks right
-- then left, scarf tails fluttering in the wind (lag behind the body), then the signature skater glide: leans
-- forward, lifts one skate back, spreads the wings and lets the scarf fly up, then settles. Walk: short waddle,
-- body rolls side to side, the unweighted skate lifts, wings held out for balance, scarf trails and swings.
-- Joints: body, head, scarf, wing_R/L, leg_R/L (legs hang from Root so the body roll never opens the hips).
local PG_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.13, 20, "s" },
	{ 0.28, 20, "o" },
	{ 0.33, -16, "s" },
	{ 0.48, -16, "o" },
	{ 0.53, 0, "s" },
}
local PG_GLIDE =
	{ { 0, 0, "s" }, { 0.6, 0, "s" }, { 0.64, -0.15, "i" }, { 0.7, 1, "o" }, { 0.84, 1, "s" }, { 0.92, 0, "s" } }

Styles.ScarfPenguin = {
	cycle = 0.55,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local g = keyed(u, PG_GLIDE)
		local gl = keyed((u - 0.02) % 1, PG_GLIDE)
		local lift = math.max(0, g)
		return {
			body = CF(0, k * 0.04 * S(b), 0) * Ang(A(1.2 * S(b, 0.25) - 13 * g), 0, A(3 * lift)),
			head = Ang(A(2 * S(b, 0.1) + 12 * g), A(keyed(u, PG_LOOK) * (1 - lift)), A(2 * S(t * 1.5))),
			scarf = Ang(A(-5 - 3 * S(t * 3, 0.15) - 16 * math.max(0, gl)), A(6 * S(t * 2, 0.2)), A(2 * S(t * 3, 0.3))),
			wing_R = Ang(0, 0, A(4 + 2 * S(b, 0.15) + 48 * lift)),
			wing_L = Ang(0, 0, A(-(4 + 2 * S(b, 0.15) + 48 * lift))),
			leg_L = CF(0, k * 0.28 * lift, 0) * Ang(A(-34 * lift), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.1 * math.abs(s), 0) * Ang(A(-3), A(4 * s), A(9 * s)),
			head = Ang(A(2), A(-3 * s), A(-6 * s)),
			scarf = Ang(A(-12 - 4 * S(2 * t, 0.1)), A(-9 * S(t, 0.03)), A(-4 * S(t, 0.03))),
			wing_R = Ang(0, 0, A(20 + 8 * S(t, 0.1))),
			wing_L = Ang(0, 0, A(-(20 - 8 * S(t, 0.1)))),
			leg_R = CF(0, k * 0.22 * math.max(0, s), 0) * Ang(A(14 * c), 0, 0),
			leg_L = CF(0, k * 0.22 * math.max(0, -s), 0) * Ang(A(-14 * c), 0, 0),
		}
	end,
}

-- Frost Fox. Hyper3D Rodin mesh cut into rigid parts; ears ride the head, the
-- whole tail with its glowing crystal tip is one part on the tail joint. Idle (4 s loop): breathing, lazy tail swish
-- (lags 2% behind), looks right then left, then the signature fox play-bow: front end dips, head stays up, tail
-- wags fast, then a happy little hop on all four paws (legs move with the body so the hip seams stay closed) and a
-- soft landing squash. Walk: light springy trot, diagonal paw pairs with lift, tail held up and swaying behind.
-- Joints: body, head, tail, leg_FR/FL/BR/BL (legs hang from Root).
local FX_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.13, 24, "s" },
	{ 0.27, 24, "o" },
	{ 0.32, -20, "s" },
	{ 0.46, -20, "o" },
	{ 0.51, 0, "s" },
}
local FX_BOW = { { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.64, 1, "s" }, { 0.76, 1, "s" }, { 0.80, 0, "s" } }
local FX_HOP = {
	{ 0, 0, "s" },
	{ 0.80, 0, "o" },
	{ 0.82, -0.25, "o" },
	{ 0.86, 1, "i" },
	{ 0.90, 0, "o" },
	{ 0.92, -0.2, "s" },
	{ 0.96, 0, "s" },
}

Styles.FrostFox = {
	cycle = 0.5,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local bow = keyed(u, FX_BOW)
		local h = keyed(u, FX_HOP)
		local air = math.max(0, h)
		local lift = CF(0, k * 0.45 * h, 0)
		local wag = A(20 * bow * S(t * 10))
		return {
			body = lift
				* CF(0, k * (0.04 * S(b) - 0.08 * bow), 0)
				* Ang(A(1.2 * S(b, 0.25) - 10 * bow + 4 * air), 0, 0),
			head = Ang(
				A(2 * S(b, 0.1) + 13 * bow - 6 * air),
				A(keyed(u, FX_LOOK) * (1 - bow)),
				A(3 * S(t * 1.5) + 8 * bow)
			),
			tail = Ang(A(4 * bow + 6 * air), A(8 * S(t * 2, 0.02)) + wag, 0),
			leg_FR = lift * Ang(A(-6 * bow + 16 * air), 0, 0),
			leg_FL = lift * Ang(A(-6 * bow + 16 * air), 0, 0),
			leg_BR = lift * Ang(A(-14 * air), 0, 0),
			leg_BL = lift * Ang(A(-14 * air), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.12 * math.abs(s), 0) * Ang(A(-2), A(3 * s), A(2 * s)),
			head = Ang(A(3 * math.abs(s) - 2), A(-3 * s), A(-2 * s)),
			tail = Ang(A(5 + 3 * S(2 * t, 0.02)), A(12 * S(t, 0.02)), 0),
			leg_FR = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_FL = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
		}
	end,
}

-- Pinecone Hedgehog. Hyper3D Rodin mesh cut into rigid parts: the face,
-- ears and snout ride the head; every pinecone scale and the berry sprig stay on the body. Idle (4 s loop):
-- breathing, small looks, a quick nose-up sniff, then the signature snow shake (a fast wiggle like a wet dog that
-- shakes the snow off its scales) and a settle. Walk: a quick scurry, short diagonal steps with a little hop.
-- Joints: body, head, leg_FR/FL/BR/BL (legs hang from Root).
local HH_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.1, 14, "s" },
	{ 0.2, 14, "o" },
	{ 0.24, -12, "s" },
	{ 0.3, -12, "o" },
	{ 0.34, 0, "s" },
}
local HH_SNIFF = { { 0, 0, "s" }, { 0.36, 0, "o" }, { 0.39, 1, "s" }, { 0.5, 1, "s" }, { 0.53, 0, "s" } }
local HH_SHAKE = { { 0, 0, "s" }, { 0.64, 0, "o" }, { 0.67, 1, "i" }, { 0.8, 1, "o" }, { 0.86, 0, "s" } }
local HH_CROUCH = {
	{ 0, 0, "s" },
	{ 0.6, 0, "o" },
	{ 0.64, 1, "s" },
	{ 0.67, 0, "o" },
	{ 0.86, 0, "s" },
	{ 0.9, 0.4, "s" },
	{ 0.95, 0, "s" },
}

Styles.PineconeHedgehog = {
	cycle = 0.4,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local sn = keyed(u, HH_SNIFF)
		local sh = keyed(u, HH_SHAKE)
		local cr = keyed(u, HH_CROUCH)
		local wig = sh * S(t * 36)
		return {
			body = CF(0, k * (0.04 * S(b) - 0.12 * cr), 0) * Ang(A(1 * S(b, 0.25) + 3 * cr), A(4 * wig), A(11 * wig)),
			head = Ang(A(2 * S(b, 0.1) + sn * (9 + 4 * S(t * 28)) - 4 * cr), A(keyed(u, HH_LOOK)), A(-5 * wig)),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.12 * math.abs(s), 0) * Ang(A(-2), A(3 * s), A(3 * s)),
			head = Ang(A(3 * math.abs(s) - 2), A(-3 * s), 0),
			leg_FR = CF(0, k * 0.14 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_BL = CF(0, k * 0.14 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_FL = CF(0, k * 0.14 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
			leg_BR = CF(0, k * 0.14 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
		}
	end,
}

-- Elk Spirit. Hyper3D Rodin mesh cut into rigid parts: the huge antlers and the mane
-- ride the head, the tail has its own joint; the glowing runes shimmer through PetFX. Idle (4 s loop): slow calm
-- breathing, a long look to each side, a soft tail sway, then the signature spirit bow: lowers the head and antlers
-- in a deep slow bow with one front hoof forward, holds, and rises back tall. Walk: a graceful, floaty trot with
-- diagonal pairs, a slow head nod and the tail flowing behind. Joints: body, head, tail, leg_FR/FL/BR/BL.
local ES_LOOK = {
	{ 0, 0, "s" },
	{ 0.05, 0, "o" },
	{ 0.14, 24, "s" },
	{ 0.26, 24, "o" },
	{ 0.35, -20, "s" },
	{ 0.47, -20, "o" },
	{ 0.55, 0, "s" },
}
local ES_BOW =
	{ { 0, 0, "s" }, { 0.6, 0, "o" }, { 0.7, 1, "s" }, { 0.8, 1, "o" }, { 0.86, -0.2, "s" }, { 0.92, 0, "s" } }

Styles.ElkSpirit = {
	cycle = 0.8,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local bow = keyed(u, ES_BOW)
		local bl = keyed((u - 0.02) % 1, ES_BOW)
		local down = math.max(0, bow)
		return {
			body = CF(0, k * (0.04 * S(b) - 0.08 * down), 0) * Ang(A(1 * S(b, 0.25) - 5 * bow), 0, 0),
			head = Ang(A(1.5 * S(b, 0.1) - 24 * bow), A(keyed(u, ES_LOOK) * (1 - down)), A(1.5 * S(t * 1.2))),
			tail = Ang(A(4 + 6 * math.max(0, bl)), A(10 * S(t * 3, 0.15)), 0),
			leg_FL = CF(0, k * 0.1 * down, 0) * Ang(A(20 * down), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.16 * math.abs(s), 0) * Ang(A(-1.5), A(2 * s), A(2 * s)),
			head = Ang(A(3 * S(2 * t, 0.15) - 2), A(-2 * s), 0),
			tail = Ang(A(8), A(14 * S(t, 0.25)), 0),
			leg_FR = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(20 * s), 0, 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(20 * s), 0, 0),
			leg_FL = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-20 * s), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-20 * s), 0, 0),
		}
	end,
}

-- Skater Puffin. Hyper3D Rodin mesh cut into rigid parts; hat, pompom and
-- beak ride the head, the scarf stays on the body, skates ride the legs. Idle (4 s loop): breathing, little wing
-- flutters, looks right then left, then the signature mini axel: crouch, hop, one full spin in the air (the legs
-- orbit the body axis so the whole puffin turns), landing squash with the wings flung out, then settle.
-- Walk: skating strokes - each skate pushes out sideways in turn while the body glides and rolls over the other,
-- wings held out for balance. Joints: body, head, wing_R/L, leg_R/L (legs hang from Root).
local PF_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.13, 22, "s" },
	{ 0.26, 22, "o" },
	{ 0.31, -18, "s" },
	{ 0.44, -18, "o" },
	{ 0.49, 0, "s" },
}
local PF_HOP = {
	{ 0, 0, "s" },
	{ 0.60, 0, "o" },
	{ 0.65, -0.2, "o" },
	{ 0.72, 1, "s" },
	{ 0.78, 0, "i" },
	{ 0.81, -0.25, "o" },
	{ 0.86, 0, "s" },
}
local PF_SPIN = { { 0, 0, "s" }, { 0.66, 0, "s" }, { 0.78, 1, "s" } }
local PF_ARMS = {
	{ 0, 0, "s" },
	{ 0.60, 0, "o" },
	{ 0.65, -0.3, "s" },
	{ 0.78, 0.2, "o" },
	{ 0.82, 1, "s" },
	{ 0.9, 1, "s" },
	{ 0.97, 0, "s" },
}
local PF_HIP = 1.05 -- leg pivot distance from the body axis at k = 1 (7-stud build)

local function orbit(k: number, side: number, a: number): CFrame
	-- moves a leg hung from Root around the body's vertical axis by angle a (side 1 = right, -1 = left)
	local x, z = side * PF_HIP * k, 0.14 * k
	local c, s = math.cos(a), math.sin(a)
	return CF(x * c + z * s - x, 0, -x * s + z * c - z) * Ang(0, a, 0)
end

Styles.SkaterPuffin = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local h = keyed(u, PF_HOP)
		local spin = 2 * math.pi * keyed(u, PF_SPIN)
		local arms = keyed(u, PF_ARMS)
		local up = CF(0, k * 0.5 * math.max(0, h) + k * 0.12 * math.min(0, h), 0)
		local tuck = math.max(0, h) * (1 - arms)
		local flap = 3 * S(b, 0.15) + (u < 0.5 and 6 * math.max(0, S(t * 8)) or 0)
		return {
			body = up * CF(0, k * 0.03 * S(b), 0) * Ang(A(1.2 * S(b, 0.25) - 6 * math.min(0, h)), spin, 0),
			head = Ang(A(2 * S(b, 0.1) - 8 * math.max(0, arms)), A(keyed(u, PF_LOOK)), A(2 * S(t * 1.5))),
			wing_R = Ang(0, 0, A(4 + flap + 55 * arms - 10 * tuck)),
			wing_L = Ang(0, 0, A(-(4 + flap + 55 * arms - 10 * tuck))),
			leg_R = up * orbit(k, 1, spin) * Ang(A(-8 * tuck), 0, 0),
			leg_L = up * orbit(k, -1, spin) * Ang(A(10 * tuck), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local pr, pl = math.max(0, s), math.max(0, -s)
		return {
			body = CF(0, k * 0.05 * math.abs(s), 0) * Ang(A(-6), A(5 * s), A(7 * s)),
			head = Ang(A(4), A(-4 * s), A(-5 * s)),
			wing_R = Ang(0, 0, A(28 + 6 * S(t, 0.1))),
			wing_L = Ang(0, 0, A(-(28 - 6 * S(t, 0.1)))),
			leg_R = CF(0, k * 0.15 * pr, 0) * Ang(A(-8 * pr), 0, A(14 * pr)),
			leg_L = CF(0, k * 0.15 * pl, 0) * Ang(A(-8 * pl), 0, A(-14 * pl)),
		}
	end,
}

-- Captain Walrus. Hyper3D Rodin mesh cut into rigid parts: cap, moustache
-- and the glowing ice tusks ride the head; the front flippers are arms, the flat flipper feet stay on the body. Idle (4 s
-- loop): heavy breathing with a chest puff, a stern look to each side, then the signature captain's salute: puffs the
-- chest, snaps the right flipper up to the cap, holds it with a proud nod and drops it. Walk: a heavy side-to-side
-- waddle with flippers swinging for balance. Joints: body, head, arm_R/L.
local CW_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.12, 18, "s" },
	{ 0.24, 18, "o" },
	{ 0.3, -16, "s" },
	{ 0.42, -16, "o" },
	{ 0.48, 0, "s" },
}
local CW_SALUTE =
	{ { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.62, 1.08, "o" }, { 0.65, 1, "s" }, { 0.8, 1, "s" }, { 0.86, 0, "i" } }
local CW_PUFF = { { 0, 0, "s" }, { 0.54, 0, "o" }, { 0.6, 1, "s" }, { 0.82, 1, "s" }, { 0.9, 0, "s" } }

Styles.CaptainWalrus = {
	cycle = 0.75,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local sal = keyed(u, CW_SALUTE)
		local puff = keyed(u, CW_PUFF)
		local nod = keyed(u, { { 0, 0, "s" }, { 0.66, 0, "o" }, { 0.7, -8, "s" }, { 0.75, 0, "s" } })
		return {
			body = CF(0, k * (0.05 * S(b) + 0.06 * puff), 0) * Ang(A(1.5 * S(b, 0.25) + 3 * puff), 0, 0),
			head = Ang(A(1.5 * S(b, 0.1) + 4 * puff + nod), A(keyed(u, CW_LOOK) * (1 - puff)), 0),
			arm_R = Ang(A(25 * sal), 0, A(4 + 3 * S(b, 0.15) + 105 * sal)),
			arm_L = Ang(0, 0, A(-(4 + 3 * S(b, 0.15)))),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		return {
			body = CF(0, k * 0.08 * math.abs(s), 0) * Ang(A(-2), A(6 * s), A(11 * s)),
			head = Ang(A(2), A(-3 * s), A(-6 * s)),
			arm_R = Ang(A(-14 * s), 0, A(16 + 8 * S(t, 0.1))),
			arm_L = Ang(A(14 * s), 0, A(-(16 - 8 * S(t, 0.1)))),
		}
	end,
}

-- Crystal Beetle. Hyper3D Rodin mesh cut into rigid parts: the geode shell is
-- the body, the antennae ride the head, 8 legs (4 rows x 2 sides) hang from Root. Idle (4 s loop): slow breathing,
-- antenna-head looks and tilts, little leg shuffles, then the signature crystal show-off: rears up on the back legs,
-- waves the front pair, shimmies the geode shell side to side, and drops back down. Walk: a quick bug scurry in two
-- alternating groups of four legs (FR, F2L, B2R, BL vs FL, F2R, B2L, BR) with a small body sway.
-- Joints: body, head, leg_FR/FL, leg_F2R/F2L, leg_B2R/B2L, leg_BR/BL.
local CB_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.1, 18, "s" },
	{ 0.22, 18, "o" },
	{ 0.26, -16, "s" },
	{ 0.38, -16, "o" },
	{ 0.42, 0, "s" },
}
local CB_RISE = {
	{ 0, 0, "s" },
	{ 0.56, 0, "o" },
	{ 0.62, 1, "s" },
	{ 0.82, 1, "s" },
	{ 0.88, -0.15, "i" },
	{ 0.92, 0, "s" },
}
local CB_SHIMMY = { { 0, 0, "s" }, { 0.64, 0, "s" }, { 0.68, 1, "s" }, { 0.78, 1, "s" }, { 0.82, 0, "s" } }
local CB_A = { "leg_FR", "leg_F2L", "leg_B2R", "leg_BL" }
local CB_B = { "leg_FL", "leg_F2R", "leg_B2L", "leg_BR" }

Styles.CrystalBeetle = {
	cycle = 0.42,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local r = keyed(u, CB_RISE)
		local up = math.max(0, r)
		local sh = keyed(u, CB_SHIMMY) * S(t * 14)
		local wave = up * S(t * 8)
		local shuffle = u > 0.44 and u < 0.52 and A(8 * S(t * 25)) or 0
		local pose: Pose = {
			body = CF(0, k * (0.03 * S(b) + 0.04 * math.min(0, r)), 0) * Ang(A(1 * S(b, 0.25) + 7 * r), 0, A(6 * sh)),
			head = Ang(A(2 * S(b, 0.1) - 4 * up), A(keyed(u, CB_LOOK)), A(5 * S(t * 1.5) - 4 * sh)),
			leg_FR = CF(0, k * 0.32 * up, 0) * Ang(A(30 * up + 14 * wave), 0, 0),
			leg_FL = CF(0, k * 0.32 * up, 0) * Ang(A(30 * up - 14 * wave), 0, 0),
			leg_F2R = CF(0, k * 0.14 * up, 0) * Ang(A(10 * up) + shuffle, 0, 0),
			leg_F2L = CF(0, k * 0.14 * up, 0) * Ang(A(10 * up) - shuffle, 0, 0),
		}
		return pose
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		local pose: Pose = {
			body = CF(0, k * 0.06 * math.abs(s), 0) * Ang(A(-1), A(3 * s), A(2 * s)),
			head = Ang(A(2 * math.abs(s) - 1), A(-4 * s), 0),
		}
		for _, j in CB_A do
			pose[j] = CF(0, k * 0.16 * math.max(0, c), 0) * Ang(A(18 * s), 0, 0)
		end
		for _, j in CB_B do
			pose[j] = CF(0, k * 0.16 * math.max(0, -c), 0) * Ang(A(-18 * s), 0, 0)
		end
		return pose
	end,
}

-- Ice Golem. Hyper3D Rodin mesh cut into rigid parts: each arm swings from the
-- shoulder and carries its shoulder boulder, the small head has its own joint, the glowing chest core shimmers
-- through PetFX. Idle (4 s loop): slow heavy breathing, a slow look to each side, then the signature ground slam:
-- raises both fists high, slams them down with a crouch, a little rebound and a proud straighten. Walk: a slow,
-- heavy stomp with a big side sway, high knees and opposite arm swings. Joints: body, head, arm_R/L, leg_R/L.
local IG_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.16, 20, "s" },
	{ 0.28, 20, "o" },
	{ 0.38, -18, "s" },
	{ 0.48, -18, "o" },
	{ 0.56, 0, "s" },
}
local IG_RAISE = {
	{ 0, 0, "s" },
	{ 0.6, 0, "o" },
	{ 0.7, 1, "s" },
	{ 0.74, 1, "s" },
	{ 0.77, 0.25, "i" },
	{ 0.84, 0.3, "s" },
	{ 0.92, 0, "s" },
}
local IG_CROUCH =
	{ { 0, 0, "s" }, { 0.74, 0, "s" }, { 0.77, 1, "i" }, { 0.8, 0.6, "o" }, { 0.84, 0.75, "s" }, { 0.92, 0, "s" } }

Styles.IceGolem = {
	cycle = 1,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.2
		local r = keyed(u, IG_RAISE)
		local cr = keyed(u, IG_CROUCH)
		return {
			body = CF(0, k * (0.06 * S(b) - 0.25 * cr), 0) * Ang(A(1.2 * S(b, 0.25) - 4 * r + 10 * cr), 0, 0),
			head = Ang(A(1 * S(b, 0.1) + 8 * r - 6 * cr), A(keyed(u, IG_LOOK) * (1 - r)), 0),
			arm_R = Ang(A(130 * r + 25 * cr), 0, A(3 + 2 * S(b, 0.15))),
			arm_L = Ang(A(130 * r + 25 * cr), 0, A(-(3 + 2 * S(b, 0.15)))),
			leg_R = Ang(A(-6 * cr), 0, 0),
			leg_L = Ang(A(-6 * cr), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.12 * math.abs(s), 0) * Ang(A(-2), A(4 * s), A(6 * s)),
			head = Ang(A(2), A(-3 * s), A(-3 * s)),
			arm_R = Ang(A(-18 * s), 0, A(6)),
			arm_L = Ang(A(18 * s), 0, A(-6)),
			leg_R = CF(0, k * 0.3 * math.max(0, c), 0) * Ang(A(10 * s), 0, 0),
			leg_L = CF(0, k * 0.3 * math.max(0, -c), 0) * Ang(A(-10 * s), 0, 0),
		}
	end,
}

-- Aurora Moth. Hyper3D Rodin mesh cut into rigid parts: fluffy body + abdomen are
-- the body, the feathery antennae ride the head, two big wing sheets on wing_R/L, 6 short legs hang from Root.
-- Idle (4 s loop): breathing, slow wing fanning, head looks, then the signature aurora hover: folds the wings over
-- its back, snaps them open into fast flaps and lifts off the ground with dangling legs (legs rise with the body so
-- nothing separates), floats, and settles. Walk: a tripod scurry (FR, ML, BR vs FL, MR, BL), wings half-open and
-- fluttering. Joints: body, head, wing_R/L, leg_FR/FL, leg_MR/ML, leg_BR/BL.
local AM_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.13, 20, "s" },
	{ 0.25, 20, "o" },
	{ 0.3, -18, "s" },
	{ 0.42, -18, "o" },
	{ 0.47, 0, "s" },
}
local AM_FOLD = { { 0, 0, "s" }, { 0.52, 0, "o" }, { 0.58, 1, "s" }, { 0.62, 1, "o" }, { 0.64, 0, "s" } }
local AM_FLAP = { { 0, 0, "s" }, { 0.62, 0, "s" }, { 0.65, 1, "s" }, { 0.86, 1, "s" }, { 0.92, 0, "s" } }
local AM_HOVER = {
	{ 0, 0, "s" },
	{ 0.64, 0, "o" },
	{ 0.72, 1, "s" },
	{ 0.84, 1, "i" },
	{ 0.9, 0, "o" },
	{ 0.93, -0.2, "s" },
	{ 0.97, 0, "s" },
}
local AM_A = { "leg_FR", "leg_ML", "leg_BR" }
local AM_B = { "leg_FL", "leg_MR", "leg_BL" }

Styles.AuroraMoth = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local fold = keyed(u, AM_FOLD)
		local flap = keyed(u, AM_FLAP)
		local h = keyed(u, AM_HOVER)
		local air = math.max(0, h)
		local lift = CF(0, k * (0.9 * air + 0.06 * air * S(t * 6) + 0.1 * math.min(0, h)), 0)
		local w = 8 + 6 * S(b, 0.2) + 62 * fold + flap * (20 + 34 * S(t * 24))
		local dangle = A(-10 * air)
		local pose: Pose = {
			body = lift * CF(0, k * 0.03 * S(b), 0) * Ang(A(1 * S(b, 0.25) - 5 * air), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 6 * air), A(keyed(u, AM_LOOK) * (1 - air)), A(2 * S(t * 1.5))),
			wing_R = Ang(0, A(-w), 0),
			wing_L = Ang(0, A(w), 0),
		}
		for _, j in AM_A do
			pose[j] = lift * Ang(dangle, 0, 0)
		end
		for _, j in AM_B do
			pose[j] = lift * Ang(dangle, 0, 0)
		end
		return pose
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		local w = 22 + 10 * S(t * 2, 0.1)
		local pose: Pose = {
			body = CF(0, k * 0.07 * math.abs(s), 0) * Ang(A(-2), A(3 * s), A(2 * s)),
			head = Ang(A(2 * math.abs(s) - 1), A(-3 * s), 0),
			wing_R = Ang(0, A(-w), 0),
			wing_L = Ang(0, A(w), 0),
		}
		for _, j in AM_A do
			pose[j] = CF(0, k * 0.14 * math.max(0, c), 0) * Ang(A(18 * s), 0, 0)
		end
		for _, j in AM_B do
			pose[j] = CF(0, k * 0.14 * math.max(0, -c), 0) * Ang(A(-18 * s), 0, 0)
		end
		return pose
	end,
}

-- Crystal Stag. Hyper3D Rodin mesh cut into rigid parts; the huge crystal
-- antlers ride the head, the crystal tail has its own joint. Idle (4 s loop): slow proud breathing, looks right then
-- left, then the signature crystal rear-up: rises on the hind legs, front hooves paw the air twice, antlers thrown
-- back, tail flicks up; lands with a heavy stomp and a short head shake, then settles. Walk: high-stepping proud
-- trot, head held high with a small nod, tail swaying. Joints: body, head, tail, leg_FR/FL/BR/BL (legs under Root).
local CS_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.15, 20, "s" },
	{ 0.28, 20, "o" },
	{ 0.37, -18, "s" },
	{ 0.48, -18, "o" },
	{ 0.55, 0, "s" },
}
local CS_REAR =
	{ { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.66, 1, "o" }, { 0.80, 1, "s" }, { 0.85, -0.18, "i" }, { 0.9, 0, "s" } }
local CS_SHAKE = { { 0, 0, "s" }, { 0.85, 0, "s" }, { 0.86, 1, "s" }, { 0.93, 1, "s" }, { 0.96, 0, "s" } }

Styles.CrystalStag = {
	cycle = 0.75,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local r = keyed(u, CS_REAR)
		local rl = keyed((u - 0.015) % 1, CS_REAR) -- antlers/tail lag
		local up = math.max(0, r)
		local paw = up > 0.6 and S(u * 14) or 0
		local shake = keyed(u, CS_SHAKE) * S(u * 40)
		return {
			body = CF(0, k * (0.04 * S(b) + 0.22 * up - 0.06 * math.max(0, -r)), 0)
				* Ang(A(1 * S(b, 0.25) + 20 * r), 0, 0),
			head = Ang(
				A(1.5 * S(b, 0.1) + 10 * math.max(0, rl) - 6 * up),
				A(keyed(u, CS_LOOK) * (1 - up) + 8 * shake),
				A(1.5 * S(t * 1.2))
			),
			tail = Ang(A(6 + 22 * math.max(0, rl)), A(10 * S(t * 3, 0.15)), 0),
			leg_FR = CF(0, k * 0.75 * up, k * -0.1 * up) * Ang(A(-45 * up + 18 * paw), 0, 0),
			leg_FL = CF(0, k * 0.75 * up, k * -0.1 * up) * Ang(A(-45 * up - 18 * paw), 0, 0),
			leg_BR = Ang(A(8 * up), 0, 0),
			leg_BL = Ang(A(8 * up), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.15 * math.abs(s), 0) * Ang(A(-1), A(2 * s), A(1.5 * s)),
			head = Ang(A(3 * S(2 * t, 0.15) + 2), A(-2 * s), 0),
			tail = Ang(A(10), A(14 * S(t, 0.25)), 0),
			leg_FR = CF(0, k * 0.24 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(20 * s), 0, 0),
			leg_FL = CF(0, k * 0.24 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-20 * s), 0, 0),
		}
	end,
}

-- Frost Wyrmling. Hyper3D Rodin mesh cut into rigid parts: crest and frost puff ride
-- the head, two small wings on the body, a two-joint tail chain; the crystal back spikes shimmer through PetFX.
-- Idle (4 s loop): quick baby breathing, curious head tilts and looks, little wing flutters, a lazy tail sway, then
-- the signature frost sneeze: the head rears back with a wind-up, snaps forward in a big sneeze that flares the
-- wings and kicks the tail up, then a happy shake. Walk: a bouncy puppy trot with fluttering wings and a swinging
-- tail (tail2 lags tail1). Joints: body, head, wing_R/L, tail1, tail2, leg_FR/FL/BR/BL.
local FW_LOOK = {
	{ 0, 0, "s" },
	{ 0.05, 0, "o" },
	{ 0.12, 22, "s" },
	{ 0.22, 22, "o" },
	{ 0.28, -20, "s" },
	{ 0.38, -20, "o" },
	{ 0.44, 0, "s" },
}
local FW_TILT = { { 0, 0, "s" }, { 0.14, 0, "o" }, { 0.17, 16, "s" }, { 0.22, 16, "s" }, { 0.25, 0, "s" } }
local FW_SNEEZE = {
	{ 0, 0, "s" },
	{ 0.58, 0, "o" },
	{ 0.66, -1, "s" },
	{ 0.7, -1.1, "s" },
	{ 0.72, 1, "i" },
	{ 0.76, 0.6, "o" },
	{ 0.84, 0, "s" },
}

Styles.FrostWyrmling = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local sn = keyed(u, FW_SNEEZE)
		local snl = keyed((u - 0.015) % 1, FW_SNEEZE)
		local burst = math.max(0, sn)
		local shake = keyed(u, { { 0, 0, "s" }, { 0.8, 0, "o" }, { 0.82, 1, "s" }, { 0.9, 1, "s" }, { 0.93, 0, "s" } })
			* S(t * 40)
		local flut = keyed(u, { { 0, 0, "s" }, { 0.46, 0, "o" }, { 0.48, 1, "s" }, { 0.54, 1, "s" }, { 0.56, 0, "s" } })
			* S(t * 44)
		return {
			body = CF(0, k * (0.04 * S(b) + 0.08 * burst), 0) * Ang(A(1.5 * S(b, 0.25) - 4 * sn), 0, A(6 * shake)),
			head = Ang(A(2 * S(b, 0.1) - 22 * sn), A(keyed(u, FW_LOOK)), A(keyed(u, FW_TILT) - 4 * shake)),
			wing_R = Ang(0, 0, A(6 + 3 * S(b, 0.2) + 20 * flut + 45 * math.max(0, snl))),
			wing_L = Ang(0, 0, A(-(6 + 3 * S(b, 0.2) + 20 * flut + 45 * math.max(0, snl)))),
			tail1 = Ang(A(-4 * S(b) - 20 * math.max(0, snl)), A(10 * S(t * 2, 0.1)), 0),
			tail2 = Ang(A(-10 * math.max(0, snl)), A(14 * S(t * 2, 0.25)), 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.18 * math.abs(s), 0) * Ang(A(-3), A(3 * s), A(3 * s)),
			head = Ang(A(4 * math.abs(s) - 3), A(-4 * s), 0),
			wing_R = Ang(0, 0, A(14 + 16 * S(2 * t, 0.1))),
			wing_L = Ang(0, 0, A(-(14 + 16 * S(2 * t, 0.1)))),
			tail1 = Ang(A(4), A(12 * S(t, 0.15)), 0),
			tail2 = Ang(0, A(16 * S(t, 0.3)), 0),
			leg_FR = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(24 * s), 0, 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(24 * s), 0, 0),
			leg_FL = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-24 * s), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-24 * s), 0, 0),
		}
	end,
}

-- Glacier Shark. Hyper3D Rodin mesh cut into rigid parts: jaws/head on their own
-- joint, fin-arms with icicle claws, sneaker legs under Root, a short tail fin; the glowing ice cracks shimmer and a
-- star trail follows its steps (PetFX). Idle (4 s loop): cool, heavy breathing, a slow look around with a cocky
-- head tilt, a lazy tail swish, then the signature chomp lunge: crouches, lunges forward with the fin-arms flung
-- wide and snaps its jaws twice (chomp, chomp), then straightens with a swagger. Walk: a confident sneaker swagger
-- with a shoulder roll, swinging fin-arms and a swishing tail. Joints: body, head, tail, arm_R/L, leg_R/L.
local GS_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.14, 22, "s" },
	{ 0.26, 22, "o" },
	{ 0.34, -18, "s" },
	{ 0.46, -18, "o" },
	{ 0.54, 0, "s" },
}
local GS_TILT = { { 0, 0, "s" }, { 0.16, 0, "o" }, { 0.2, 10, "s" }, { 0.3, 10, "s" }, { 0.34, 0, "s" } }
local GS_LUNGE =
	{ { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.62, -0.4, "s" }, { 0.66, 1, "i" }, { 0.8, 1, "s" }, { 0.88, 0, "s" } }
local GS_CHOMP = {
	{ 0, 0, "s" },
	{ 0.66, 0, "o" },
	{ 0.69, 1, "i" },
	{ 0.71, 0, "o" },
	{ 0.74, 1, "i" },
	{ 0.76, 0, "o" },
}

Styles.GlacierShark = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local lu = keyed(u, GS_LUNGE)
		local ll = keyed((u - 0.015) % 1, GS_LUNGE)
		local ch = keyed(u, GS_CHOMP)
		local up = math.max(0, lu)
		return {
			body = CF(0, k * (0.05 * S(b) - 0.15 * math.max(0, -lu) * 2), -k * 0.25 * up)
				* Ang(A(1.2 * S(b, 0.25) - 14 * lu), 0, 0),
			head = Ang(A(1.5 * S(b, 0.1) + 6 * up - 14 * ch), A(keyed(u, GS_LOOK) * (1 - up)), A(keyed(u, GS_TILT))),
			arm_R = Ang(A(30 * math.max(0, ll)), 0, A(4 + 2 * S(b, 0.15) + 45 * math.max(0, ll))),
			arm_L = Ang(A(30 * math.max(0, ll)), 0, A(-(4 + 2 * S(b, 0.15) + 45 * math.max(0, ll)))),
			tail = Ang(A(8 * up), A(14 * S(t * 2, 0.2)), 0),
			leg_R = Ang(A(-10 * up), 0, 0),
			leg_L = Ang(A(16 * up), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.12 * math.abs(s), 0) * Ang(A(-2), A(7 * s), A(5 * s)),
			head = Ang(A(2), A(-5 * s), A(-3 * s)),
			arm_R = Ang(A(-22 * s), 0, A(10)),
			arm_L = Ang(A(22 * s), 0, A(-10)),
			tail = Ang(0, A(18 * S(t, 0.2)), 0),
			leg_R = CF(0, k * 0.25 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_L = CF(0, k * 0.25 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
		}
	end,
}

-- Yeti. Hyper3D Rodin mesh cut into rigid parts: shaggy body + red scarf are
-- the body, the glowing ice horns ride the head, long arms from the shoulders, legs under the fur hem (from Root).
-- Idle (4 s loop): heavy breathing, slow looks, then the signature big hug: throws both arms wide open with a happy
-- head toss, then wraps them closed in a hug, squeezes (body squash, head tilted, rocking side to side) and lets go.
-- Walk: a heavy friendly stomp - big slow steps with lift, body rolls and bobs, arms swing opposite the legs.
-- Joints: body, head, arm_R/L, leg_R/L (legs hang from Root so the body roll never opens the hips).
local YE_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.14, 18, "s" },
	{ 0.26, 18, "o" },
	{ 0.32, -16, "s" },
	{ 0.44, -16, "o" },
	{ 0.5, 0, "s" },
}
local YE_OPEN = { { 0, 0, "s" }, { 0.56, 0, "o" }, { 0.63, 1, "s" }, { 0.69, 1, "o" }, { 0.73, 0, "s" } }
local YE_HUG = { { 0, 0, "s" }, { 0.69, 0, "i" }, { 0.74, 1, "s" }, { 0.86, 1, "o" }, { 0.93, 0, "s" } }

Styles.Yeti = {
	cycle = 0.8,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local open = keyed(u, YE_OPEN)
		local hug = keyed(u, YE_HUG)
		local rock = hug * S(t * 6)
		local breath = S(b)
		return {
			body = CF(0, k * (0.05 * breath - 0.12 * hug), 0)
				* Ang(A(1.5 * S(b, 0.25) - 4 * open + 3 * hug), 0, A(4 * rock)),
			head = Ang(A(2 * S(b, 0.1) - 12 * open + 4 * hug), A(keyed(u, YE_LOOK)), A(3 * S(t * 1.5) + 12 * hug)),
			arm_R = Ang(A(2 * breath + 15 * open + 45 * hug), 0, A(3 + 2 * breath + 75 * open - 30 * hug)),
			arm_L = Ang(A(2 * breath + 15 * open + 45 * hug), 0, A(-(3 + 2 * breath + 75 * open - 30 * hug))),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.18 * math.abs(s), 0) * Ang(A(-2), A(4 * s), A(5 * s)),
			head = Ang(A(3 * math.abs(s) - 1), A(-3 * s), A(-3 * s)),
			arm_R = Ang(A(-16 * s), 0, A(8)),
			arm_L = Ang(A(16 * s), 0, A(-8)),
			leg_R = CF(0, k * 0.25 * math.max(0, c), 0) * Ang(A(18 * s), 0, 0),
			leg_L = CF(0, k * 0.25 * math.max(0, -c), 0) * Ang(A(-18 * s), 0, 0),
		}
	end,
}

-- Gingerbread Golem. Hyper3D Rodin mesh cut into rigid parts: round-eared head,
-- shoulder pads ride the arms, the big candy cane rides arm_R. Idle (4 s loop): heavy breathing, grumpy looks right
-- then left, then the signature cane slam: lifts the candy cane high overhead, slams it down into the ground with a
-- crouch and a head nod, a little bounce, then straightens up. Walk: heavy cookie stomp, body rolls side to side,
-- the cane arm swings less than the free fist. Joints: body, head, arm_R/L, leg_R/L (legs hang from Root).
local GG_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.16, 18, "s" },
	{ 0.28, 18, "o" },
	{ 0.38, -16, "s" },
	{ 0.48, -16, "o" },
	{ 0.56, 0, "s" },
}
local GG_RAISE = {
	{ 0, 0, "s" },
	{ 0.58, 0, "o" },
	{ 0.68, 1, "s" },
	{ 0.72, 1, "o" },
	{ 0.75, 0.2, "i" },
	{ 0.84, 0.2, "s" },
	{ 0.92, 0, "s" },
}
local GG_SLAM =
	{ { 0, 0, "s" }, { 0.72, 0, "s" }, { 0.75, 1, "i" }, { 0.79, 0.45, "o" }, { 0.84, 0.6, "s" }, { 0.92, 0, "s" } }

Styles.GingerGolem = {
	cycle = 0.95,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.2
		local r = keyed(u, GG_RAISE)
		local sl = keyed(u, GG_SLAM)
		return {
			body = CF(0, k * (0.06 * S(b) - 0.22 * sl), 0) * Ang(A(1.2 * S(b, 0.25) - 5 * r + 9 * sl), A(-6 * r), 0),
			head = Ang(A(1 * S(b, 0.1) + 6 * r - 10 * sl), A(keyed(u, GG_LOOK) * (1 - r)), 0),
			arm_R = Ang(A(140 * r + 30 * sl), 0, A(-4 - 2 * S(b, 0.15))),
			arm_L = Ang(A(15 * sl - 5 * r), 0, A(4 + 2 * S(b, 0.15) + 10 * r)),
			leg_R = Ang(A(-5 * sl), 0, 0),
			leg_L = Ang(A(-5 * sl), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.12 * math.abs(s), 0) * Ang(A(-2), A(4 * s), A(6 * s)),
			head = Ang(A(2), A(-3 * s), A(-3 * s)),
			arm_R = Ang(A(-9 * s), 0, A(-5)),
			arm_L = Ang(A(20 * s), 0, A(6)),
			leg_R = CF(0, k * 0.3 * math.max(0, c), 0) * Ang(A(11 * s), 0, 0),
			leg_L = CF(0, k * 0.3 * math.max(0, -c), 0) * Ang(A(-11 * s), 0, 0),
		}
	end,
}

-- Nutcracker Knight. Hyper3D Rodin mesh cut into rigid parts: head with the tall
-- hat on its own joint, arms from the shoulders (the candy-cane sword rides the right arm), boots under Root.
-- Idle (4 s loop): stiff toy breathing, sharp mechanical head turns (snap, hold, snap back), then the signature
-- sword salute: heel-click hop, snaps the candy-cane sword up in front of the face, holds it proudly, and snaps it
-- back down. Walk: a stiff toy-soldier march - straight-leg kicks, rigid arm swings, almost no body roll.
-- Joints: body, head, arm_R/L, leg_R/L.
local NC_LOOK = {
	{ 0, 0, "s" },
	{ 0.1, 0, "i" },
	{ 0.12, 30, "o" },
	{ 0.24, 30, "i" },
	{ 0.26, -30, "o" },
	{ 0.38, -30, "i" },
	{ 0.4, 0, "o" },
}
local NC_SALUTE =
	{ { 0, 0, "s" }, { 0.58, 0, "i" }, { 0.62, 1.08, "o" }, { 0.64, 1, "s" }, { 0.82, 1, "i" }, { 0.86, 0, "o" } }
local NC_HOP = { { 0, 0, "s" }, { 0.54, 0, "o" }, { 0.56, 1, "i" }, { 0.58, 0, "o" } }

Styles.Nutcracker = {
	cycle = 0.6,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local sal = keyed(u, NC_SALUTE)
		local hop = keyed(u, NC_HOP)
		return {
			body = CF(0, k * (0.03 * S(b) + 0.25 * hop), 0) * Ang(A(1 * S(b, 0.25) - 2 * sal), 0, 0),
			head = Ang(A(4 * sal), A(keyed(u, NC_LOOK) * (1 - sal)), 0),
			arm_R = Ang(A(95 * sal), A(-20 * sal), A(2 + 18 * sal)),
			arm_L = Ang(0, 0, A(-2)),
			leg_R = CF(0, k * 0.25 * hop, 0) * Ang(0, 0, A(-4 * hop)),
			leg_L = CF(0, k * 0.25 * hop, 0) * Ang(0, 0, A(4 * hop)),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.08 * math.abs(s), 0) * Ang(0, A(2 * s), A(1.5 * s)),
			head = Ang(0, A(-1.5 * s), 0),
			arm_R = Ang(A(-24 * s), 0, A(3)),
			arm_L = Ang(A(24 * s), 0, A(-3)),
			leg_R = CF(0, k * 0.1 * math.max(0, c), 0) * Ang(A(22 * math.max(0, s)), 0, 0),
			leg_L = CF(0, k * 0.1 * math.max(0, -c), 0) * Ang(A(22 * math.max(0, -s)), 0, 0),
		}
	end,
}

-- Frostbite Dragon. Hyper3D Rodin mesh cut into rigid parts: horned head with the
-- frost-breath puff on the neck joint, two big crystal wings, a two-joint tail chain, legs under Root; the star gem
-- and aurora crystals shimmer and a star trail follows its steps (PetFX). Idle (4 s loop): slow mighty breathing with
-- wings gently fanning, a proud look to each side, a lazy tail curl, then the signature frost roar: rears the head
-- up and flares the wings wide, then thrusts the head forward in a long frosty roar with the tail lashing, and
-- settles. Walk: a heavy majestic stride, wings half-open and swaying, tail chain swinging (tail2 lags).
-- Joints: body, head, wing_R/L, tail1, tail2, leg_FR/FL/BR/BL.
local FD_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.16, 22, "s" },
	{ 0.28, 22, "o" },
	{ 0.38, -20, "s" },
	{ 0.5, -20, "o" },
	{ 0.56, 0, "s" },
}
local FD_REAR = {
	{ 0, 0, "s" },
	{ 0.58, 0, "o" },
	{ 0.66, 1, "s" },
	{ 0.7, 1, "i" },
	{ 0.73, -0.6, "o" },
	{ 0.84, -0.5, "s" },
	{ 0.92, 0, "s" },
}
local FD_WING = { { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.66, 1, "s" }, { 0.84, 0.9, "s" }, { 0.94, 0, "s" } }

Styles.FrostbiteDragon = {
	cycle = 1,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.2
		local r = keyed(u, FD_REAR)
		local w = keyed(u, FD_WING)
		local wl = keyed((u - 0.02) % 1, FD_WING)
		local roar = math.max(0, -r)
		return {
			body = CF(0, k * (0.06 * S(b) + 0.1 * math.max(0, r)), -k * 0.15 * roar)
				* Ang(A(1.2 * S(b, 0.25) + 6 * r), 0, 0),
			head = Ang(A(1.5 * S(b, 0.1) + 20 * r + 3 * roar * S(t * 30)), A(keyed(u, FD_LOOK) * (1 - w)), 0),
			wing_R = Ang(A(-10 * wl), 0, A(4 * S(b, 0.2) + 35 * wl)),
			wing_L = Ang(A(-10 * wl), 0, A(-(4 * S(b, 0.2) + 35 * wl))),
			tail1 = Ang(A(-3 * S(b) - 10 * w), A(8 * S(t * 2, 0.1) + 18 * roar * S(t * 6)), 0),
			tail2 = Ang(A(-6 * w), A(12 * S(t * 2, 0.25) + 22 * roar * S(t * 6, 0.1)), 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.12 * math.abs(s), 0) * Ang(A(-2), A(3 * s), A(3 * s)),
			head = Ang(A(3 * S(2 * t, 0.15) - 2), A(-4 * s), 0),
			wing_R = Ang(0, 0, A(10 + 8 * S(t, 0.15))),
			wing_L = Ang(0, 0, A(-(10 - 8 * S(t, 0.15)))),
			tail1 = Ang(A(3), A(12 * S(t, 0.15)), 0),
			tail2 = Ang(0, A(16 * S(t, 0.3)), 0),
			leg_FR = CF(0, k * 0.22 * math.max(0, c), 0) * Ang(A(16 * s), 0, 0),
			leg_BL = CF(0, k * 0.22 * math.max(0, c), 0) * Ang(A(16 * s), 0, 0),
			leg_FL = CF(0, k * 0.22 * math.max(0, -c), 0) * Ang(A(-16 * s), 0, 0),
			leg_BR = CF(0, k * 0.22 * math.max(0, -c), 0) * Ang(A(-16 * s), 0, 0),
		}
	end,
}

-- Krampus Goat. Hyper3D Rodin mesh cut into rigid parts: shaggy body + gold
-- tinsel collar are the body, the big curled horns with golden bells ride the head, short tail, legs hang from Root.
-- Idle (4 s loop): breathing, sly looks, quick tail flicks, then the signature cheeky jingle-buck: shakes the head fast
-- so the horn bells jingle, then bucks - front end dips, back legs kick up and back (they rise with the rump so the
-- hips stay closed) - and lands with a little bounce. Walk: springy goat trot, diagonal pairs with lift, head nod,
-- tail up and flicking. Joints: body, head, tail, leg_FR/FL/BR/BL.
local KG_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.13, 22, "s" },
	{ 0.26, 22, "o" },
	{ 0.31, -18, "s" },
	{ 0.44, -18, "o" },
	{ 0.49, 0, "s" },
}
local KG_SHAKE = { { 0, 0, "s" }, { 0.54, 0, "s" }, { 0.57, 1, "s" }, { 0.66, 1, "s" }, { 0.69, 0, "s" } }
local KG_BUCK = {
	{ 0, 0, "s" },
	{ 0.71, 0, "o" },
	{ 0.74, -0.2, "i" },
	{ 0.78, 1, "o" },
	{ 0.84, 0, "i" },
	{ 0.87, -0.25, "o" },
	{ 0.92, 0, "s" },
}

Styles.KrampusGoat = {
	cycle = 0.6,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local shake = keyed(u, KG_SHAKE) * S(t * 22)
		local buck = keyed(u, KG_BUCK)
		local kick = math.max(0, buck)
		local squash = math.min(0, buck)
		return {
			body = CF(0, k * (0.04 * S(b) + 0.1 * squash), 0) * Ang(A(1.2 * S(b, 0.25) - 8 * kick), 0, A(2 * shake)),
			head = Ang(A(2 * S(b, 0.1) + 6 * kick), A(keyed(u, KG_LOOK) + 6 * shake), A(16 * shake)),
			tail = Ang(A(6 + 20 * kick), A(16 * S(t * 7, 0.1)), 0),
			leg_BR = CF(0, k * 0.3 * kick, 0) * Ang(A(-38 * kick), 0, 0),
			leg_BL = CF(0, k * 0.3 * kick, 0) * Ang(A(-32 * kick), 0, 0),
			leg_FR = Ang(A(-6 * kick), 0, 0),
			leg_FL = Ang(A(-6 * kick), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.13 * math.abs(s), 0) * Ang(A(-2), A(3 * s), A(2 * s)),
			head = Ang(A(4 * math.abs(s) - 3), A(-3 * s), A(2 * s)),
			tail = Ang(A(10), A(14 * S(t * 2, 0.02)), 0),
			leg_FR = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(20 * s), 0, 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(20 * s), 0, 0),
			leg_FL = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-20 * s), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-20 * s), 0, 0),
		}
	end,
}

-- Snow Mouse (2026-11-25, Common, zone 1). Hyper3D Rodin mesh from assets/pets/concepts/SnowMouse/hero.png cut into
-- rigid parts: acorn cap + big ears ride the head, the cookie and both paws holding it are one part on joint cookie.
-- Idle (4 s loop): quick little breaths, curious looks right then left with a head tilt, then the signature nibble:
-- lifts the cookie up to the mouth, the head dips and nibbles fast four times, a happy bounce, cookie back down.
-- Walk: small bouncy hops on the stubby feet, body rocks side to side, cookie bobs a beat behind.
-- Joints: body, head, cookie, leg_R/L (legs hang from Root so the hop never opens the hips).
local SM_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.11, 24, "s" },
	{ 0.24, 24, "o" },
	{ 0.29, -20, "s" },
	{ 0.42, -20, "o" },
	{ 0.47, 0, "s" },
}
local SM_TILT = { { 0, 0, "s" }, { 0.13, 0, "o" }, { 0.17, 12, "s" }, { 0.22, 12, "o" }, { 0.26, 0, "s" } }
local SM_LIFT = { { 0, 0, "s" }, { 0.55, 0, "o" }, { 0.61, 1, "s" }, { 0.8, 1, "o" }, { 0.86, 0, "s" } }
local SM_CHEW = { { 0, 0, "s" }, { 0.62, 0, "s" }, { 0.64, 1, "s" }, { 0.78, 1, "s" }, { 0.8, 0, "s" } }
local SM_HOP =
	{ { 0, 0, "s" }, { 0.84, 0, "o" }, { 0.87, 1, "i" }, { 0.91, 0, "o" }, { 0.93, 0.2, "i" }, { 0.95, 0, "s" } }

Styles.SnowMouse = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local lift = keyed(u, SM_LIFT)
		local chew = keyed(u, SM_CHEW) * math.max(0, S(t * 16))
		local hop = keyed(u, SM_HOP)
		local hopLag = keyed((u - 0.012) % 1, SM_HOP)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.45 * hop), 0) * Ang(A(1.5 * S(b, 0.25) - 3 * lift), 0, 0),
			head = Ang(
				A(2 * S(b, 0.1) - 9 * lift - 7 * chew + 6 * hopLag),
				A(keyed(u, SM_LOOK) * (1 - lift)),
				A(keyed(u, SM_TILT) + 3 * S(t * 1.5))
			),
			cookie = CF(0, k * (0.35 * lift + 0.04 * chew), k * 0.12 * lift)
				* Ang(A(26 * lift + 2 * S(b, 0.2) - 8 * hopLag), 0, 0),
			leg_R = CF(0, k * 0.2 * hop, 0),
			leg_L = CF(0, k * 0.2 * hop, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.3 * math.abs(s), 0) * Ang(A(-4), A(4 * s), A(6 * s)),
			head = Ang(A(5 * math.abs(s) - 2), A(-3 * s), A(-4 * s)),
			cookie = Ang(A(6 * math.abs(S(t, 0.08))), 0, A(-3 * s)),
			leg_R = CF(0, k * 0.22 * math.max(0, c), 0) * Ang(A(24 * s), 0, 0),
			leg_L = CF(0, k * 0.22 * math.max(0, -c), 0) * Ang(A(-24 * s), 0, 0),
		}
	end,
}

-- Mitten Bunny (2026-11-25, Uncommon, zone 1). Hyper3D Rodin mesh cut into rigid parts: the two knitted mitten ears
-- are their own joint on the head, the pom-pom tail its own joint. Idle (4 s loop): breathing, looks right then left,
-- tail twitches, then the signature mitten wave: the ears flop back and wave forward twice like waving mittens,
-- with a little bounce. Walk: bouncy bunny hops, ears lag behind each hop. Joints: body, head, ears, tail, leg_R/L.
local MB_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.11, 8, "s" },
	{ 0.24, 8, "o" },
	{ 0.29, -8, "s" },
	{ 0.42, -8, "o" },
	{ 0.47, 0, "s" },
}
local MB_WAVE = {
	{ 0, 0, "s" },
	{ 0.58, 0, "o" },
	{ 0.62, 14, "i" },
	{ 0.66, -8, "o" },
	{ 0.70, 12, "i" },
	{ 0.74, -6, "o" },
	{ 0.80, 0, "s" },
}
local MB_HOP =
	{ { 0, 0, "s" }, { 0.6, 0, "o" }, { 0.63, 1, "i" }, { 0.67, 0, "o" }, { 0.7, 0.6, "i" }, { 0.74, 0, "s" } }

Styles.MittenBunny = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local hop = keyed(u, MB_HOP)
		local lag = keyed((u - 0.015) % 1, MB_HOP)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.35 * hop), 0) * Ang(A(1.2 * S(b, 0.25)), 0, 0),
			head = Ang(A(2 * S(b, 0.1)), A(keyed(u, MB_LOOK)), A(3 * S(t * 1.5))),
			ears = Ang(A(keyed(u, MB_WAVE) + 3 * S(b, 0.2) + 6 * lag), 0, A(2 * S(b, 0.35))),
			tail = Ang(A(4 * S(t * 8)), A(8 * S(t * 8, 0.2)), 0),
			leg_R = CF(0, k * 0.2 * hop, 0),
			leg_L = CF(0, k * 0.2 * hop, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.35 * math.abs(s), 0) * Ang(A(-4), A(3 * s), A(5 * s)),
			head = Ang(A(4 * math.abs(s) - 2), A(-3 * s), A(-3 * s)),
			ears = Ang(A(10 * math.abs(S(t, 0.08))), 0, A(-4 * s)),
			tail = Ang(A(6 * S(t, 0.2)), A(6 * S(t, 0.3)), 0),
			leg_R = CF(0, k * 0.22 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_L = CF(0, k * 0.22 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
		}
	end,
}

-- Hot Tub Otter (2026-11-25, Rare, zone 3). Hyper3D Rodin mesh: the tub, the otter body, its paws, the cocoa mug and the
-- steam AND the otter's head are one rigid body (a head joint tore the mug that sits against the face); only the tail
-- over the rim has a joint. Idle (4 s loop): the tub bobs like it floats and turns a little to look around, then the
-- signature bliss: the whole tub leans back with a happy sway, and the tail wags lazily. Walk: the whole tub hops on
-- its little wooden legs and rocks side to side. Joints: body, tail.
local HO_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.14, 7, "s" },
	{ 0.28, 7, "o" },
	{ 0.34, -7, "s" },
	{ 0.46, -7, "o" },
	{ 0.52, 0, "s" },
}
local HO_BLISS = { { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.66, 1, "s" }, { 0.84, 1, "o" }, { 0.92, 0, "s" } }

Styles.HotTubOtter = {
	cycle = 0.5,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local bliss = keyed(u, HO_BLISS)
		return {
			body = CF(0, k * 0.06 * S(b), 0) * Ang(
				A(1.5 * S(b, 0.25) + 6 * bliss),
				A(0.6 * keyed(u, HO_LOOK) * (1 - bliss)),
				A(1.5 * S(b, 0.5) + 2 * bliss * S(t * 2))
			),
			tail = Ang(0, A(6 * S(t * (2 + 3 * bliss))), A(5 * S(b, 0.3))),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		return {
			body = CF(0, k * 0.3 * math.abs(s), 0) * Ang(A(-3), A(2 * s), A(6 * s)),
			tail = Ang(0, A(10 * S(t, 0.2)), A(-6 * s)),
		}
	end,
}

-- Royal Narwhal (2026-11-25, Legendary, zone 3). Hyper3D Rodin mesh: head with the crown and the glowing crystal horn,
-- a tail fluke, four flipper-feet; the royal cape stays on the body. Idle (4 s loop): breathing, looks right then left,
-- fluke flicks, then the signature royal pose: lifts the horn high, puffs the chest, holds proudly, and flaps the
-- fluke twice. Walk: a stately trot, diagonal pairs, horn bobbing. Joints: body, head, tail, leg_FR/FL/BR/BL.
local RN_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.11, 8, "s" },
	{ 0.24, 8, "o" },
	{ 0.29, -8, "s" },
	{ 0.42, -8, "o" },
	{ 0.47, 0, "s" },
}
local RN_PROUD = { { 0, 0, "s" }, { 0.56, 0, "o" }, { 0.63, 1, "s" }, { 0.84, 1, "o" }, { 0.92, 0, "s" } }

Styles.RoyalNarwhal = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local pr = keyed(u, RN_PROUD)
		local fl = pr * math.max(0, S(t * 10))
		return {
			body = CF(0, k * (0.05 * S(b) + 0.15 * pr), 0) * Ang(A(1.2 * S(b, 0.25) + 4 * pr), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 12 * pr), A(keyed(u, RN_LOOK) * (1 - pr)), A(2 * S(t * 1.5))),
			tail = Ang(A(-6 * S(b, 0.3) - 18 * fl), A(5 * S(b, 0.4)), 0),
			leg_FR = CF(0, k * 0.08 * pr, 0),
			leg_FL = CF(0, k * 0.08 * pr, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.14 * math.abs(s), 0) * Ang(A(-2), A(3 * s), A(2 * s)),
			head = Ang(A(4 * math.abs(s) - 2), A(-3 * s), 0),
			tail = Ang(A(-10 * S(t, 0.3)), A(8 * S(t, 0.4)), 0),
			leg_FR = CF(0, k * 0.16 * math.max(0, c), 0) * Ang(A(18 * s), 0, 0),
			leg_BL = CF(0, k * 0.16 * math.max(0, c), 0) * Ang(A(18 * s), 0, 0),
			leg_FL = CF(0, k * 0.16 * math.max(0, -c), 0) * Ang(A(-18 * s), 0, 0),
			leg_BR = CF(0, k * 0.16 * math.max(0, -c), 0) * Ang(A(-18 * s), 0, 0),
		}
	end,
}

-- Mossback Moose (2026-11-25, Rare, zone 2). Hyper3D Rodin mesh: the head carries the wide antler forest and its
-- lanterns; the small forest on the back stays on the body; four legs under Root. Idle (4 s loop): slow heavy
-- breathing, a slow look to each side, then the signature snow shake: a big slow head roll that shakes the antler
-- forest, a front-hoof scrape, settle. Walk: heavy slow trot with a deep head nod. Joints: body, head, leg_FR/FL/BR/BL.
local MM_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.14, 7, "s" },
	{ 0.26, 7, "o" },
	{ 0.34, -7, "s" },
	{ 0.46, -7, "o" },
	{ 0.54, 0, "s" },
}
local MM_SHAKE = { { 0, 0, "s" }, { 0.6, 0, "o" }, { 0.64, 1, "s" }, { 0.78, 1, "o" }, { 0.84, 0, "s" } }
local MM_SCRAPE =
	{ { 0, 0, "s" }, { 0.8, 0, "o" }, { 0.84, 1, "i" }, { 0.88, 0, "o" }, { 0.91, 0.6, "i" }, { 0.95, 0, "s" } }

Styles.MossbackMoose = {
	cycle = 0.9,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local sh = keyed(u, MM_SHAKE)
		local sc = keyed(u, MM_SCRAPE)
		return {
			body = CF(0, k * 0.05 * S(b), 0) * Ang(A(1 * S(b, 0.25)), 0, A(1.5 * sh * S(t * 6, 0.1))),
			head = Ang(A(2 * S(b, 0.1) - 4 * sh), A(keyed(u, MM_LOOK)), A(7 * sh * S(t * 6))),
			leg_FR = CF(0, k * 0.25 * sc, 0) * Ang(A(-16 * sc), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.12 * math.abs(s), 0) * Ang(A(-1), A(2 * s), A(2 * s)),
			head = Ang(A(5 * math.abs(s) - 3), A(-2 * s), A(-2 * s)),
			leg_FR = CF(0, k * 0.18 * math.max(0, c), 0) * Ang(A(16 * s), 0, 0),
			leg_BL = CF(0, k * 0.18 * math.max(0, c), 0) * Ang(A(16 * s), 0, 0),
			leg_FL = CF(0, k * 0.18 * math.max(0, -c), 0) * Ang(A(-16 * s), 0, 0),
			leg_BR = CF(0, k * 0.18 * math.max(0, -c), 0) * Ang(A(-16 * s), 0, 0),
		}
	end,
}

-- Ice Bat (2026-11-25, Rare, zone 4). Hyper3D Rodin mesh: head with the big ears, two frosted ice wings on the body,
-- two blocky feet. Idle (4 s loop): breathing, wings half folded and twitching, looks around, then the signature
-- frost flap: stretches both wings wide, beats them fast and lifts off in a short hover, lands with a wing shake.
-- Walk: a waddle-hop with the wings held half open for balance. Joints: body, head, wing_R/L, leg_R/L.
local IB_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.11, 8, "s" },
	{ 0.24, 8, "o" },
	{ 0.29, -8, "s" },
	{ 0.42, -8, "o" },
	{ 0.47, 0, "s" },
}
local IB_FLAP = { { 0, 0, "s" }, { 0.56, 0, "o" }, { 0.6, 1, "s" }, { 0.82, 1, "o" }, { 0.88, 0, "s" } }
local IB_HOVER = {
	{ 0, 0, "s" },
	{ 0.6, 0, "o" },
	{ 0.66, 1, "s" },
	{ 0.78, 1, "o" },
	{ 0.84, 0, "i" },
	{ 0.86, 0.15, "o" },
	{ 0.9, 0, "s" },
}

Styles.IceBat = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local fl = keyed(u, IB_FLAP)
		local hv = keyed(u, IB_HOVER)
		local beat = fl * 30 * S(t * 18)
		local w = 6 * S(b, 0.2) + 20 * fl + beat
		local wl = 6 * S(b, 0.22) + 20 * fl + fl * 30 * S(t * 18, 0.03)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.7 * hv), 0) * Ang(A(1.5 * S(b, 0.25) - 4 * hv), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 5 * hv), A(keyed(u, IB_LOOK) * (1 - fl)), A(3 * S(t * 1.5))),
			wing_R = Ang(0, A(-8 * fl), A(w)),
			wing_L = Ang(0, A(8 * fl), A(-wl)),
			leg_R = CF(0, k * 0.5 * hv, 0) * Ang(A(-10 * hv), 0, 0),
			leg_L = CF(0, k * 0.5 * hv, 0) * Ang(A(-6 * hv), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.3 * math.abs(s), 0) * Ang(A(-4), A(3 * s), A(7 * s)),
			head = Ang(A(4 * math.abs(s) - 2), A(-3 * s), A(-4 * s)),
			wing_R = Ang(0, 0, A(18 + 8 * S(t, 0.1))),
			wing_L = Ang(0, 0, A(-(18 - 8 * S(t, 0.1)))),
			leg_R = CF(0, k * 0.22 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_L = CF(0, k * 0.22 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
		}
	end,
}

-- Snowglobe Frog (2026-11-25, Rare, new original). Hyper3D Rodin mesh: the snow-globe dome with its tiny village is
-- the head joint, four stubby legs. Idle (4 s loop): throat breathing, dome sways a little, then the signature globe
-- shake: a crouch and a big frog hop that rattles the dome, landing squash. Walk: short frog hops, front and back
-- legs in pairs, the dome wobbling a beat behind. Joints: body, head, leg_FR/FL/BR/BL.
local SF_HOP = {
	{ 0, 0, "s" },
	{ 0.56, 0, "o" },
	{ 0.62, -0.3, "i" },
	{ 0.68, 1, "o" },
	{ 0.76, 0, "i" },
	{ 0.8, -0.2, "o" },
	{ 0.86, 0, "s" },
}

Styles.SnowglobeFrog = {
	cycle = 0.55,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local h = keyed(u, SF_HOP)
		local hl = keyed((u - 0.02) % 1, SF_HOP)
		local up = math.max(0, h)
		return {
			body = CF(0, k * (0.04 * S(b) + 0.9 * h), 0) * Ang(A(1.5 * S(b, 0.25) - 8 * up), 0, 0),
			head = Ang(A(2 * S(b, 0.15) + 8 * hl), A(4 * S(t * 1.2)), A(3 * S(b, 0.3) + 6 * hl * S(t * 14))),
			leg_FR = CF(0, k * 0.3 * up, 0) * Ang(A(-12 * up), 0, 0),
			leg_FL = CF(0, k * 0.3 * up, 0) * Ang(A(-12 * up), 0, 0),
			leg_BR = CF(0, k * 0.4 * up, 0) * Ang(A(18 * up), 0, 0),
			leg_BL = CF(0, k * 0.4 * up, 0) * Ang(A(18 * up), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local up = math.max(0, s)
		return {
			body = CF(0, k * 0.4 * up, 0) * Ang(A(-6 * up), 0, A(2 * S(t, 0.25))),
			head = Ang(A(6 * S(t, 0.15)), 0, A(4 * S(t, 0.4))),
			leg_FR = CF(0, k * 0.2 * up, 0) * Ang(A(-14 * s), 0, 0),
			leg_FL = CF(0, k * 0.2 * up, 0) * Ang(A(-14 * s), 0, 0),
			leg_BR = CF(0, k * 0.25 * up, 0) * Ang(A(20 * s), 0, 0),
			leg_BL = CF(0, k * 0.25 * up, 0) * Ang(A(20 * s), 0, 0),
		}
	end,
}

-- Marshmallow Capybara (2026-11-25, Uncommon, new original). Hyper3D Rodin mesh of toasted marshmallow blocks: head
-- with the chocolate cap, four legs. Idle (4 s loop): very calm slow breathing, a slow smug look to each side, then the
-- signature chill: closes in a long slow nod as if dozing, then a happy little marshmallow jiggle. Walk: an unbothered
-- slow trot with a soft squishy bob. Joints: body, head, leg_FR/FL/BR/BL.
local MC_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.16, 8, "s" },
	{ 0.3, 8, "o" },
	{ 0.38, -8, "s" },
	{ 0.5, -8, "o" },
	{ 0.56, 0, "s" },
}
local MC_DOZE = { { 0, 0, "s" }, { 0.6, 0, "s" }, { 0.7, 1, "s" }, { 0.8, 1, "o" }, { 0.84, 0, "s" } }
local MC_JIGGLE = { { 0, 0, "s" }, { 0.84, 0, "o" }, { 0.86, 1, "s" }, { 0.94, 1, "o" }, { 0.97, 0, "s" } }

Styles.MarshmallowCapybara = {
	cycle = 0.8,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local dz = keyed(u, MC_DOZE)
		local jg = keyed(u, MC_JIGGLE) * S(t * 24)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.05 * jg), 0) * Ang(A(1 * S(b, 0.25)), 0, A(2.5 * jg)),
			head = Ang(A(2 * S(b, 0.1) - 10 * dz), A(keyed(u, MC_LOOK)), A(2 * S(t * 1.2) + 3 * jg)),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.12 * math.abs(s), 0) * Ang(A(-1), A(2 * s), A(3 * s)),
			head = Ang(A(3 * math.abs(s) - 2), A(-2 * s), A(-2 * s)),
			leg_FR = CF(0, k * 0.15 * math.max(0, c), 0) * Ang(A(16 * s), 0, 0),
			leg_BL = CF(0, k * 0.15 * math.max(0, c), 0) * Ang(A(16 * s), 0, 0),
			leg_FL = CF(0, k * 0.15 * math.max(0, -c), 0) * Ang(A(-16 * s), 0, 0),
			leg_BR = CF(0, k * 0.15 * math.max(0, -c), 0) * Ang(A(-16 * s), 0, 0),
		}
	end,
}

-- Aurora Kirin (2026-11-25, Legendary, new original). Hyper3D Rodin mesh: head with the glowing crystal horn and the top
-- of the aurora mane, an aurora crystal tail, four scaled legs with gold hoof cuffs. Idle (4 s loop): proud breathing,
-- the tail flows in slow waves, looks right then left, then the signature skyward rear: rises on the hind legs with the
-- horn raised to the sky, paws the air once, lands with a stomp. Walk: a light prancing trot, tail streaming.
-- Joints: body, head, tail, leg_FR/FL/BR/BL.
local AK_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.12, 8, "s" },
	{ 0.26, 8, "o" },
	{ 0.32, -8, "s" },
	{ 0.44, -8, "o" },
	{ 0.5, 0, "s" },
}
local AK_REAR =
	{ { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.66, 1, "s" }, { 0.8, 1, "o" }, { 0.86, -0.1, "i" }, { 0.9, 0, "s" } }

Styles.AuroraKirin = {
	cycle = 0.6,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local r = keyed(u, AK_REAR)
		local paw = r * S(t * 6)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.5 * r), k * 0.25 * r) * Ang(A(1.2 * S(b, 0.25) + 22 * r), 0, 0),
			head = Ang(A(2 * S(b, 0.1) - 10 * r), A(keyed(u, AK_LOOK) * (1 - r)), A(2 * S(t * 1.5))),
			tail = Ang(A(6 * S(b, 0.3) - 12 * r), A(10 * S(b, 0.4)), 0),
			leg_FR = CF(0, k * 0.9 * r, -k * 0.2 * r) * Ang(A(-30 * r + 15 * paw), 0, 0),
			leg_FL = CF(0, k * 0.9 * r, -k * 0.2 * r) * Ang(A(-30 * r - 15 * paw), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.16 * math.abs(s), 0) * Ang(A(-2), A(3 * s), A(2 * s)),
			head = Ang(A(5 * math.abs(s) - 3), A(-3 * s), 0),
			tail = Ang(A(8 * S(t, 0.3)), A(12 * S(t, 0.4)), 0),
			leg_FR = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_FL = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
		}
	end,
}

-- Meme-remix batch (2026-11-25, owner rule STYLE-GUIDE 2.5b). Hyper3D Rodin meshes cut with the standard biped/quad
-- plans (tools/pets/specs, mkspec). Every idle is a 4 s loop: breathing + looks + ONE signature beat; walks fit the body.
-- Shared keyed tracks for this batch:
local MR_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.12, 8, "s" },
	{ 0.26, 8, "o" },
	{ 0.32, -8, "s" },
	{ 0.44, -8, "o" },
	{ 0.5, 0, "s" },
}
local MR_BEAT = { { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.64, 1, "s" }, { 0.82, 1, "o" }, { 0.9, 0, "s" } }
local MR_SPIN = { { 0, 0, "s" }, { 0.6, 0, "i" }, { 0.8, 360, "o" }, { 1, 360, "s" } }
local MR_HOP =
	{ { 0, 0, "s" }, { 0.62, 0, "o" }, { 0.66, 1, "i" }, { 0.71, 0, "o" }, { 0.74, 0.35, "i" }, { 0.78, 0, "s" } }

local function bipedWalk(t: number, k: number, swing: number, bounce: number): Pose
	local s = S(t)
	local c = S(t, 0.25)
	return {
		body = CF(0, k * bounce * math.abs(s), 0) * Ang(A(-3), A(3 * s), A(4 * s)),
		head = Ang(A(4 * math.abs(s) - 2), A(-3 * s), A(-3 * s)),
		arm_R = Ang(A(-swing * s), 0, A(6)),
		arm_L = Ang(A(swing * s), 0, A(-6)),
		leg_R = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(24 * s), 0, 0),
		leg_L = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-24 * s), 0, 0),
	}
end

local function quadWalk(t: number, k: number, step: number, bounce: number): Pose
	local s = S(t)
	local c = S(t, 0.25)
	return {
		body = CF(0, k * bounce * math.abs(s), 0) * Ang(A(-1), A(2 * s), A(2 * s)),
		head = Ang(A(4 * math.abs(s) - 2), A(-2 * s), 0),
		tail = Ang(A(6 * S(t, 0.3)), A(12 * S(t, 0.4)), 0),
		leg_FR = CF(0, k * 0.18 * math.max(0, c), 0) * Ang(A(step * s), 0, 0),
		leg_BL = CF(0, k * 0.18 * math.max(0, c), 0) * Ang(A(step * s), 0, 0),
		leg_FL = CF(0, k * 0.18 * math.max(0, -c), 0) * Ang(A(-step * s), 0, 0),
		leg_BR = CF(0, k * 0.18 * math.max(0, -c), 0) * Ang(A(-step * s), 0, 0),
	}
end

-- Yule Log Guy (Common): a walking chocolate yule-log. Signature: a happy full spin on the spot, arms out.
-- Joints: body, arm_R/L, leg_R/L.
Styles.YuleLogGuy = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local spin = keyed(u, MR_SPIN) % 360
		local out = keyed(u, MR_BEAT)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.2 * keyed(u, MR_HOP)), 0)
				* Ang(A(1.5 * S(b, 0.25)), A(spin + keyed(u, MR_LOOK) * 0.5), 0),
			arm_R = Ang(A(4 * S(b, 0.2)), 0, A(4 + 50 * out)),
			arm_L = Ang(A(4 * S(b, 0.2)), 0, A(-4 - 50 * out)),
		}
	end,
	walkPose = function(t, k)
		return bipedWalk(t, k, 28, 0.3)
	end,
}

-- Pinefoot Monkey (Common): a monkey head on a little snowy pine tree with huge feet. Signature: a snow-shake wiggle
-- of the tree body with arms thrown up, then a little stomp. Joints: body, head, arm_R/L, leg_R/L.
Styles.PinefootMonkey = {
	cycle = 0.5,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local sh = keyed(u, MR_BEAT)
		local wig = sh * S(t * 28)
		return {
			body = CF(0, k * 0.05 * S(b), 0) * Ang(A(1.5 * S(b, 0.25)), A(8 * wig), A(6 * wig)),
			head = Ang(A(2 * S(b, 0.1)), A(keyed(u, MR_LOOK)), A(3 * S(t * 1.5) - 4 * wig)),
			arm_R = Ang(0, 0, A(6 * S(b, 0.2) + 70 * sh)),
			arm_L = Ang(0, 0, A(-6 * S(b, 0.2) - 70 * sh)),
			leg_R = CF(0, k * 0.25 * keyed(u, MR_HOP), 0),
		}
	end,
	walkPose = function(t, k)
		return bipedWalk(t, k, 30, 0.3)
	end,
}

-- Tangerine Chimp (Uncommon): a chimp in a peeled-tangerine suit. Signature: a proud chest drum with alternating fists,
-- head thrown back. Joints: body, head, arm_R/L, leg_R/L.
Styles.TangerineChimp = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local dr = keyed(u, MR_BEAT)
		local hit = S(t * 14)
		return {
			body = CF(0, k * 0.05 * S(b), 0) * Ang(A(1.5 * S(b, 0.25) + 5 * dr), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 10 * dr), A(keyed(u, MR_LOOK) * (1 - dr)), A(3 * S(t * 1.5))),
			arm_R = Ang(A(dr * (55 + 25 * math.max(0, hit))), 0, A(-10 * dr)),
			arm_L = Ang(A(dr * (55 + 25 * math.max(0, -hit))), 0, A(10 * dr)),
		}
	end,
	walkPose = function(t, k)
		return bipedWalk(t, k, 32, 0.32)
	end,
}

-- Fridge Camel (Uncommon): a camel with a frosty retro fridge body. Signature: a long lazy neck stretch and yawn, then a
-- shiver that rattles the fridge. Joints: body, head, tail, leg_FR/FL/BR/BL.
Styles.FridgeCamel = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local st = keyed(u, MR_BEAT)
		local shiver = keyed(u, MR_HOP) * S(t * 30)
		return {
			body = CF(0, k * 0.05 * S(b), 0) * Ang(A(1 * S(b, 0.25)), 0, A(2.5 * shiver)),
			head = Ang(A(2 * S(b, 0.1) + 14 * st), A(keyed(u, MR_LOOK) * (1 - st)), A(3 * shiver)),
			tail = Ang(A(5 * S(b, 0.3)), A(14 * S(t * 3)), 0),
		}
	end,
	walkPose = function(t, k)
		return quadWalk(t, k, 20, 0.14)
	end,
}

-- Shrimp Kitty (Uncommon): a cat with a shrimp tail and antennae. Signature: crouches and wiggles, then a playful pounce
-- with a tail flick. Joints: body, head, tail, leg_FR/FL/BR/BL.
local SK_POUNCE =
	{ { 0, 0, "s" }, { 0.56, 0, "o" }, { 0.62, -1, "s" }, { 0.7, -1, "i" }, { 0.74, 1, "o" }, { 0.8, 0, "s" } }
Styles.ShrimpKitty = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local p = keyed(u, SK_POUNCE)
		local crouch = math.max(0, -p)
		local leap = math.max(0, p)
		return {
			body = CF(0, k * (0.04 * S(b) - 0.2 * crouch + 0.6 * leap), -k * 0.5 * leap)
				* Ang(A(1.5 * S(b, 0.25) - 6 * crouch + 8 * leap), A(4 * crouch * S(t * 12)), 0),
			head = Ang(A(2 * S(b, 0.1) + 6 * crouch), A(keyed(u, MR_LOOK)), A(3 * S(t * 1.5))),
			tail = Ang(A(-10 * S(b, 0.3) - 20 * leap), A(16 * S(t * 2) + 10 * crouch * S(t * 12)), 0),
			leg_FR = CF(0, k * 0.4 * leap, 0) * Ang(A(-20 * leap), 0, 0),
			leg_FL = CF(0, k * 0.4 * leap, 0) * Ang(A(-20 * leap), 0, 0),
		}
	end,
	walkPose = function(t, k)
		return quadWalk(t, k, 22, 0.12)
	end,
}

-- Cocoa Ninja (Rare): a hot-cocoa mug with a ninja headband. Signature: a karate stance and a one-two punch, then a
-- bow. Joints: body, arm_R/L, leg_R/L.
local CN_PUNCH = { { 0, 0, "s" }, { 0.6, 0, "i" }, { 0.63, 1, "o" }, { 0.67, 0, "s" }, { 1, 0, "s" } }
local CN_PUNCH2 = { { 0, 0, "s" }, { 0.68, 0, "i" }, { 0.71, 1, "o" }, { 0.75, 0, "s" }, { 1, 0, "s" } }
local CN_BOW = { { 0, 0, "s" }, { 0.8, 0, "o" }, { 0.85, 1, "s" }, { 0.9, 1, "o" }, { 0.95, 0, "s" } }
Styles.CocoaNinja = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local stance = keyed(u, MR_BEAT)
		local p1 = keyed(u, CN_PUNCH)
		local p2 = keyed(u, CN_PUNCH2)
		local bow = keyed(u, CN_BOW)
		return {
			body = CF(0, k * (0.05 * S(b) - 0.15 * stance), 0)
				* Ang(A(1.5 * S(b, 0.25) - 18 * bow), A(keyed(u, MR_LOOK) * (1 - stance) + 10 * (p1 - p2)), 0),
			arm_R = Ang(A(30 * stance + 60 * p1), 0, A(4)),
			arm_L = Ang(A(30 * stance + 60 * p2), 0, A(-4)),
			leg_R = Ang(A(-12 * stance), 0, A(4 * stance)),
			leg_L = Ang(A(12 * stance), 0, A(-4 * stance)),
		}
	end,
	walkPose = function(t, k)
		return bipedWalk(t, k, 26, 0.28)
	end,
}

-- Snowball Croc (Rare): a crocodile with a packed-snowball body. Signature: a happy snowball roll-wiggle, tail swish
-- and a little hop. Joints: body, head, tail, leg_FR/FL/BR/BL.
Styles.SnowballCroc = {
	cycle = 0.55,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2.5
		local w = keyed(u, MR_BEAT)
		local hop = keyed(u, MR_HOP)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.4 * hop), 0) * Ang(A(1.5 * S(b, 0.25)), 0, A(10 * w * S(t * 8))),
			head = Ang(A(2 * S(b, 0.1) + 6 * hop), A(keyed(u, MR_LOOK)), A(-5 * w * S(t * 8))),
			tail = Ang(A(4 * S(b, 0.3)), A(10 * S(b, 0.4) + 25 * w * S(t * 8, 0.1)), 0),
		}
	end,
	walkPose = function(t, k)
		return quadWalk(t, k, 22, 0.15)
	end,
}

-- Cactus Elephant (Rare): an elephant with a frosted cactus body and fluffy slippers. Signature: lifts its head and
-- trunk in a proud trumpet with a little front-foot stomp. Joints: body, head, leg_FR/FL/BR/BL.
Styles.CactusElephant = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local tr = keyed(u, MR_BEAT)
		local st = keyed(u, MR_HOP)
		return {
			body = CF(0, k * 0.05 * S(b), 0) * Ang(A(1.2 * S(b, 0.25) + 3 * tr), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 16 * tr), A(keyed(u, MR_LOOK) * (1 - tr)), A(3 * tr * S(t * 6))),
			leg_FR = CF(0, k * 0.3 * st, 0) * Ang(A(-14 * st), 0, 0),
		}
	end,
	walkPose = function(t, k)
		return quadWalk(t, k, 18, 0.12)
	end,
}

-- Planet Cow (Secret, giant): a cosmic cow whose body is a frozen ringed planet. Signature: floats up and turns a slow
-- full orbit like a planet, then settles. Walk: a heavy, floaty stride. Joints: body, head, leg_FR/FL/BR/BL.
local PC_FLOAT = { { 0, 0, "s" }, { 0.5, 0, "o" }, { 0.6, 1, "s" }, { 0.9, 1, "o" }, { 1, 0, "s" } }
local PC_ORBIT = { { 0, 0, "s" }, { 0.58, 0, "s" }, { 0.9, 360, "s" }, { 1, 360, "s" } }
Styles.PlanetCow = {
	cycle = 0.9,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local fl = keyed(u, PC_FLOAT)
		local leg = Ang(A(-10 * fl), 0, 0)
		return {
			body = CF(0, k * (0.06 * S(b) + 0.8 * fl), 0)
				* Ang(A(1 * S(b, 0.25)), A(keyed(u, PC_ORBIT) % 360), A(2 * fl * S(t * 2))),
			head = Ang(A(2 * S(b, 0.1) + 6 * fl), A(keyed(u, MR_LOOK) * (1 - fl)), 0),
			leg_FR = CF(0, k * 0.8 * fl, 0) * leg,
			leg_FL = CF(0, k * 0.8 * fl, 0) * leg,
			leg_BR = CF(0, k * 0.8 * fl, 0) * leg,
			leg_BL = CF(0, k * 0.8 * fl, 0) * leg,
		}
	end,
	walkPose = function(t, k)
		return quadWalk(t, k, 16, 0.1)
	end,
}

-- Bobsled Croc (Mythic, giant): a crocodile fused with an ice racing bobsled. Signature: crouches, then a boost dash
-- forward with a tail whip and slides back. Walk: a low powerful crawl. Joints: body, head, tail, leg_FR/FL/BR/BL.
local BC_DASH =
	{ { 0, 0, "s" }, { 0.56, 0, "o" }, { 0.62, -0.4, "s" }, { 0.66, 1, "o" }, { 0.8, 1, "s" }, { 0.92, 0, "s" } }
Styles.BobsledCroc = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local d = keyed(u, BC_DASH)
		local go = math.max(0, d)
		local crouch = math.max(0, -d)
		return {
			body = CF(0, k * (0.05 * S(b) - 0.3 * crouch), -k * 1.2 * go) * Ang(A(1 * S(b, 0.25) - 4 * go), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 8 * go), A(keyed(u, MR_LOOK) * (1 - go)), 0),
			tail = Ang(A(-6 * go), A(8 * S(b, 0.4) + 30 * go * S(t * 6)), 0),
		}
	end,
	walkPose = function(t, k)
		return quadWalk(t, k, 20, 0.08)
	end,
}

-- Aurora Whale (Secret, giant): a colossal whale on four pillar legs with an ice castle on its back. Signature: a slow
-- breach - rears its front up to the sky, holds, and sinks back with a big tail lift. Walk: a slow, heavy stomp.
-- Joints: body, head, tail, leg_FR/FL/BR/BL.
Styles.AuroraWhale = {
	cycle = 1,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local br = keyed(u, MR_BEAT)
		return {
			body = CF(0, k * (0.06 * S(b) + 0.4 * br), k * 0.3 * br) * Ang(A(1 * S(b, 0.25) + 14 * br), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 6 * br), A(keyed(u, MR_LOOK) * 0.6 * (1 - br)), 0),
			tail = Ang(A(-6 * S(b, 0.3) - 18 * br), A(6 * S(b, 0.4)), 0),
			leg_FR = CF(0, k * 0.9 * br, -k * 0.2 * br) * Ang(A(-20 * br), 0, 0),
			leg_FL = CF(0, k * 0.9 * br, -k * 0.2 * br) * Ang(A(-20 * br), 0, 0),
		}
	end,
	walkPose = function(t, k)
		return quadWalk(t, k, 14, 0.1)
	end,
}

-- Snowman Titan (Mythic, giant): a heroic snowman warrior in ice armour. Signature: raises both fists high and slams
-- the ground with a crouch and a crown flash. Walk: a heavy golem stomp. Joints: body, head, arm_R/L, leg_R/L.
local ST_SLAM =
	{ { 0, 0, "s" }, { 0.56, 0, "o" }, { 0.64, 1, "s" }, { 0.7, 1, "i" }, { 0.74, -0.4, "o" }, { 0.86, 0, "s" } }
Styles.SnowmanTitan = {
	cycle = 0.9,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local sl = keyed(u, ST_SLAM)
		local up = math.max(0, sl)
		local down = math.max(0, -sl)
		return {
			body = CF(0, k * (0.05 * S(b) - 0.4 * down), 0) * Ang(A(1 * S(b, 0.25) + 12 * down - 4 * up), 0, 0),
			head = Ang(A(2 * S(b, 0.1) - 6 * up + 6 * down), A(keyed(u, MR_LOOK) * (1 - up)), 0),
			arm_R = Ang(A(110 * up - 20 * down), 0, A(10 * up)),
			arm_L = Ang(A(110 * up - 20 * down), 0, A(-10 * up)),
		}
	end,
	walkPose = function(t, k)
		return bipedWalk(t, k, 20, 0.15)
	end,
}

-- Batch 2026-11-26 helpers (the 23 ChatGPT-concept Rodin pets). b26Look = a head look right, then left, in a 4 s
-- idle; b26Quad = a quadruped trot with diagonal leg pairs, lift and a body bob; b26Lag = a value of a keyed track
-- read a little later in the cycle (overlap for tails, wings and ears).
local B26_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "o" },
	{ 0.11, 20, "s" },
	{ 0.24, 20, "o" },
	{ 0.29, -16, "s" },
	{ 0.42, -16, "o" },
	{ 0.47, 0, "s" },
}

local function b26Lag(u: number, keys: { { any } }, lag: number): number
	return keyed((u - lag) % 1, keys)
end

local function b26Quad(t: number, k: number, step: number, lift: number, bounce: number): Pose
	local s = S(t)
	local c = S(t, 0.25)
	return {
		body = CF(0, k * bounce * math.abs(s), 0) * Ang(A(-1.5), A(2 * s), A(2 * s)),
		head = Ang(A(4 * math.abs(s) - 2), A(-3 * s), 0),
		tail = Ang(A(5 * S(t, 0.3)), A(12 * S(t, 0.4)), 0),
		leg_FR = CF(0, k * lift * math.max(0, c), 0) * Ang(A(step * s), 0, 0),
		leg_BL = CF(0, k * lift * math.max(0, c), 0) * Ang(A(step * s), 0, 0),
		leg_FL = CF(0, k * lift * math.max(0, -c), 0) * Ang(A(-step * s), 0, 0),
		leg_BR = CF(0, k * lift * math.max(0, -c), 0) * Ang(A(-step * s), 0, 0),
	}
end

-- Sled Husky (2026-11-26, Epic, Regular egg). Rodin mesh from the ChatGPT concept: harness + glowing lantern stay on
-- the body. Idle (4 s loop): breathing, looks right then left, tail wags, then the signature sled howl: leans into the
-- harness as if hauling, sits back on the hind legs, throws the head up in a long howl (small head tremble) and
-- settles. Walk: a strong trot, diagonal pairs, tail up and swinging. Joints: body, head, tail, leg_FR/FL/BR/BL.
local SH_PULL = { { 0, 0, "s" }, { 0.52, 0, "o" }, { 0.58, 1, "s" }, { 0.64, 1, "o" }, { 0.68, 0, "s" } }
local SH_HOWL = { { 0, 0, "s" }, { 0.66, 0, "o" }, { 0.72, 1, "s" }, { 0.86, 1, "o" }, { 0.93, 0, "s" } }

Styles.SledHusky = {
	cycle = 0.6,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local p = keyed(u, SH_PULL)
		local h = keyed(u, SH_HOWL)
		local hl = b26Lag(u, SH_HOWL, 0.015)
		return {
			body = CF(0, k * (0.05 * S(b) - 0.12 * h), k * 0.1 * p) * Ang(A(1.2 * S(b, 0.25) - 6 * p + 9 * h), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 8 * p + 34 * h + 2 * h * S(t * 24)), A(keyed(u, B26_LOOK) * (1 - h)), 0),
			tail = Ang(A(4 * S(t * 6) + 12 * hl), A(16 * S(t * 6, 0.2) * (1 - hl)), 0),
			leg_FR = Ang(A(-10 * p - 6 * h), 0, 0),
			leg_FL = Ang(A(-10 * p - 6 * h), 0, 0),
			leg_BR = Ang(A(-8 * p + 10 * h), 0, 0),
			leg_BL = Ang(A(-8 * p + 10 * h), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 20, 0.18, 0.12)
		pose.tail = Ang(A(10 + 4 * S(t, 0.3)), A(14 * S(t, 0.35)), 0)
		return pose
	end,
}

-- Polar Griffin (2026-11-26, Legendary, Premium egg). Rodin mesh from the ChatGPT concept: the big frost-feather
-- wings are wing_R/L, the glowing chest gem stays on the body. Idle (4 s loop): breathing with slow wing breathing,
-- sharp owl-like head looks, then the signature skyward rear: rises on the hind legs, flings both wings wide and up,
-- two strong beats, lands on the front paws with a little bounce. Walk: a proud trot with half-open wings swaying.
-- Joints: body, head, wing_R/L, tail, leg_FR/FL/BR/BL.
local PGR_REAR = {
	{ 0, 0, "s" },
	{ 0.56, 0, "o" },
	{ 0.64, 1, "s" },
	{ 0.8, 1, "o" },
	{ 0.88, -0.15, "i" },
	{ 0.93, 0, "s" },
}
local PGR_WING = {
	{ 0, 0, "s" },
	{ 0.58, 0, "o" },
	{ 0.65, 1, "o" },
	{ 0.69, 0.45, "i" },
	{ 0.73, 1, "o" },
	{ 0.77, 0.5, "i" },
	{ 0.84, 0.8, "s" },
	{ 0.94, 0, "s" },
}

Styles.PolarGriffin = {
	cycle = 0.75,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local r = keyed(u, PGR_REAR)
		local w = keyed(u, PGR_WING)
		local wl = b26Lag(u, PGR_WING, 0.015)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.25 * math.max(0, r)), k * 0.1 * r)
				* Ang(A(1.2 * S(b, 0.25) + 22 * r), 0, 0),
			head = Ang(A(2 * S(b, 0.1) - 14 * r), A(keyed(u, B26_LOOK) * (1 - r)), 0),
			wing_R = Ang(A(-8 * wl), 0, A(3 * S(b, 0.2) + 48 * w)),
			wing_L = Ang(A(-8 * wl), 0, A(-(3 * S(b, 0.22) + 48 * wl))),
			tail = Ang(A(-4 * S(b) - 12 * r), A(8 * S(t * 2, 0.1)), 0),
			leg_FR = CF(0, k * 0.15 * math.max(0, r), 0) * Ang(A(-30 * r), 0, 0),
			leg_FL = CF(0, k * 0.15 * math.max(0, r), 0) * Ang(A(-24 * r), 0, 0),
			leg_BR = Ang(A(-14 * r), 0, 0),
			leg_BL = Ang(A(-14 * r), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 18, 0.2, 0.1)
		pose.wing_R = Ang(0, 0, A(12 + 6 * S(t, 0.15)))
		pose.wing_L = Ang(0, 0, A(-(12 - 6 * S(t, 0.15))))
		return pose
	end,
}

-- Snowglobe Cat (2026-11-26, Epic, Regular egg). Rodin mesh from the ChatGPT concept: the snow-globe dome with the
-- face inside is the head joint. Idle (4 s loop): breathing, slow cat looks, lazy tail curl, then the signature globe
-- shake: a quick side-to-side head shake that swirls the snow in the dome, then a satisfied head tilt and a slow
-- blink-nod. Walk: a soft cat prowl, low and smooth, tail up and curling. Joints: body, head, tail, leg_FR/FL/BR/BL.
local SC_SHAKE = { { 0, 0, "s" }, { 0.56, 0, "s" }, { 0.6, 1, "s" }, { 0.72, 1, "s" }, { 0.76, 0, "s" } }
local SC_TILT = { { 0, 0, "s" }, { 0.76, 0, "o" }, { 0.8, 16, "s" }, { 0.9, 16, "o" }, { 0.95, 0, "s" } }
local SC_NOD = { { 0, 0, "s" }, { 0.82, 0, "o" }, { 0.86, 8, "s" }, { 0.9, 0, "s" } }

Styles.SnowglobeCat = {
	cycle = 0.65,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local sh = keyed(u, SC_SHAKE)
		return {
			body = CF(0, k * 0.04 * S(b), 0) * Ang(A(1 * S(b, 0.25)), A(3 * sh * S(t * 20, 0.1)), 0),
			head = Ang(
				A(2 * S(b, 0.1) + keyed(u, SC_NOD)),
				A(keyed(u, B26_LOOK) * 0.7 + 24 * sh * S(t * 20)),
				A(keyed(u, SC_TILT))
			),
			tail = Ang(A(8 + 6 * S(t * 2)), A(18 * S(t * 2, 0.2) + 10 * sh * S(t * 20, 0.3)), 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 16, 0.14, 0.06)
		pose.tail = Ang(A(10 + 4 * S(t, 0.3)), A(12 * S(t * 0.5, 0.35)), 0)
		return pose
	end,
}

-- Flurry Pegasus (2026-11-26, Epic, Premium egg). Rodin mesh from the ChatGPT concept: the snowflake-plate wings are
-- wing_R/L, glowing hooves ride the legs. Idle (4 s loop): breathing, wing breathing, a look round, then the signature
-- hoof paw + flutter: paws the snow three times with the right front hoof, then the wings flutter fast and spread wide
-- while the body lifts on its toes. Walk: a high-stepping prance, wings half open and bobbing.
-- Joints: body, head, wing_R/L, tail, leg_FR/FL/BR/BL.
local FP_PAW = { { 0, 0, "s" }, { 0.5, 0, "s" }, { 0.53, 1, "s" }, { 0.68, 1, "s" }, { 0.71, 0, "s" } }
local FP_FLUT = { { 0, 0, "s" }, { 0.7, 0, "o" }, { 0.75, 1, "s" }, { 0.86, 1, "o" }, { 0.93, 0, "s" } }

Styles.FlurryPegasus = {
	cycle = 0.6,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local paw = keyed(u, FP_PAW) * math.max(0, S(t * 12))
		local f = keyed(u, FP_FLUT)
		local fl = b26Lag(u, FP_FLUT, 0.015)
		local beat = 14 * f * S(t * 20)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.12 * f), 0) * Ang(A(1.2 * S(b, 0.25) + 4 * f), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 10 * f - 6 * paw), A(keyed(u, B26_LOOK) * (1 - f)), A(3 * S(t * 1.5))),
			wing_R = Ang(A(-6 * fl), 0, A(4 * S(b, 0.2) + 40 * f + beat)),
			wing_L = Ang(A(-6 * fl), 0, A(-(4 * S(b, 0.22) + 40 * fl + beat))),
			tail = Ang(A(4 * S(t * 3) + 8 * fl), A(10 * S(t * 3, 0.2)), 0),
			leg_FR = CF(0, k * 0.3 * paw, 0) * Ang(A(26 * paw), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 20, 0.3, 0.12)
		pose.wing_R = Ang(0, 0, A(14 + 8 * S(t, 0.15)))
		pose.wing_L = Ang(0, 0, A(-(14 - 8 * S(t, 0.15))))
		return pose
	end,
}

-- Aurora Kitsune (2026-11-26, Legendary, Premium egg). Rodin mesh from the ChatGPT concept: the three aurora tails are
-- one fused mass on the tail joint, the forehead crystal rides the head. Idle (4 s loop): breathing, sly fox looks,
-- the tails sway like aurora curtains, then the signature fox pounce bow: a play bow with the tails fanning side to
-- side, a little spring up and a happy landing. Walk: a light springy fox trot, tails floating behind.
-- Joints: body, head, tail, leg_FR/FL/BR/BL.
local AK_BOW = { { 0, 0, "s" }, { 0.56, 0, "o" }, { 0.62, 1, "s" }, { 0.72, 1, "o" }, { 0.76, 0, "s" } }
local AK_HOP = {
	{ 0, 0, "s" },
	{ 0.74, 0, "o" },
	{ 0.78, 1, "i" },
	{ 0.83, 0, "o" },
	{ 0.86, -0.2, "o" },
	{ 0.9, 0, "s" },
}

Styles.AuroraKitsune = {
	cycle = 0.55,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local bow = keyed(u, AK_BOW)
		local hop = keyed(u, AK_HOP)
		return {
			body = CF(0, k * (0.05 * S(b) - 0.12 * bow + 0.5 * math.max(0, hop)), 0)
				* Ang(A(1.2 * S(b, 0.25) - 14 * bow), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 12 * bow), A(keyed(u, B26_LOOK) * (1 - bow)), A(4 * S(t * 1.5) + 8 * bow)),
			tail = Ang(A(6 * S(t * 2) + 10 * bow), A(14 * S(t * 2, 0.2) + 26 * bow * S(t * 10)), 0),
			leg_FR = Ang(A(-16 * bow), 0, 0),
			leg_FL = Ang(A(-16 * bow), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, hop), 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, hop), 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 20, 0.22, 0.14)
		pose.tail = Ang(A(8 + 5 * S(t, 0.3)), A(16 * S(t, 0.4)), 0)
		return pose
	end,
}

-- Starlight Seal (2026-11-26, Mythic, Premium egg). Rodin mesh from the ChatGPT concept: front flippers are arm_R/L,
-- the raised tail flipper is the tail, the star crown and glowing nose gem ride the head. Idle (4 s loop): breathing,
-- looks round, tail flipper sways, then the signature star balance: lifts the head high as if balancing the nose star,
-- claps the front flippers twice and gives a happy tail flap. Walk: a belly scoot, the body humps forward, flippers
-- paddle in turn, tail flicks. Joints: body, head, tail, arm_R/L.
local SS_UP = { { 0, 0, "s" }, { 0.52, 0, "o" }, { 0.58, 1, "s" }, { 0.84, 1, "o" }, { 0.9, 0, "s" } }
local SS_CLAP = {
	{ 0, 0, "s" },
	{ 0.62, 0, "o" },
	{ 0.66, 1, "i" },
	{ 0.69, 0.2, "o" },
	{ 0.72, 1, "i" },
	{ 0.75, 0, "s" },
}

Styles.StarlightSeal = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local up = keyed(u, SS_UP)
		local clap = keyed(u, SS_CLAP)
		local ul = b26Lag(u, SS_UP, 0.02)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.08 * up), 0) * Ang(A(1.5 * S(b, 0.25) + 6 * up), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 24 * up + 2 * up * S(t * 8)), A(keyed(u, B26_LOOK) * (1 - up)), 0),
			tail = Ang(A(6 * S(t * 2) - 18 * ul * math.max(0, S(t * 10))), A(8 * S(t * 2, 0.2)), 0),
			arm_R = Ang(A(-10 * up), A(28 * clap), A(-10 * up)),
			arm_L = Ang(A(-10 * up), A(-28 * clap), A(10 * up)),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		return {
			body = CF(0, k * 0.12 * math.max(0, s), 0) * Ang(A(-5 * s), 0, A(2 * S(t, 0.25))),
			head = Ang(A(5 * s), A(-3 * S(t, 0.25)), 0),
			tail = Ang(A(10 * S(t, 0.2)), A(8 * S(t, 0.4)), 0),
			arm_R = Ang(A(26 * s), 0, 0),
			arm_L = Ang(A(-26 * s), 0, 0),
		}
	end,
}

-- Comet Dragon (2026-11-26, Mythic, Premium egg). Rodin mesh from the ChatGPT concept: wings wing_R/L, the burning
-- ice-comet tail curls round the right side on the tail joint, crystal horns ride the head, the glowing chest core
-- stays on the body. Idle (4 s loop): heavy breathing, slow looks, the comet tail flickers, then the signature comet
-- roar: crouches, flares the wings wide, puffs the glowing chest and roars forward with a head tremble while the tail
-- lashes. Walk: a heavy stomp, wings half open, tail swinging. Joints: body, head, wing_R/L, tail, leg_FR/FL/BR/BL.
local CD_ROAR = {
	{ 0, 0, "s" },
	{ 0.54, 0, "o" },
	{ 0.6, -0.4, "i" },
	{ 0.68, 1, "o" },
	{ 0.84, 1, "o" },
	{ 0.92, 0, "s" },
}
local CD_WING = { { 0, 0, "s" }, { 0.58, 0, "o" }, { 0.66, 1, "o" }, { 0.86, 1, "o" }, { 0.94, 0, "s" } }

Styles.CometDragon = {
	cycle = 0.9,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local r = keyed(u, CD_ROAR)
		local roar = math.max(0, r)
		local w = keyed(u, CD_WING)
		local wl = b26Lag(u, CD_WING, 0.02)
		return {
			body = CF(0, k * (0.06 * S(b) + 0.12 * r), -k * 0.12 * roar) * Ang(A(1.2 * S(b, 0.25) + 8 * r), 0, 0),
			head = Ang(A(1.5 * S(b, 0.1) - 10 * roar + 3 * roar * S(t * 30)), A(keyed(u, B26_LOOK) * (1 - w)), 0),
			wing_R = Ang(A(-10 * wl), 0, A(4 * S(b, 0.2) + 40 * w)),
			wing_L = Ang(A(-10 * wl), 0, A(-(4 * S(b, 0.22) + 40 * wl))),
			tail = Ang(A(-3 * S(b)), A(8 * S(t * 3, 0.1) + 20 * roar * S(t * 6)), 0),
			leg_FR = Ang(A(-6 * r), 0, 0),
			leg_FL = Ang(A(-6 * r), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 16, 0.2, 0.1)
		pose.wing_R = Ang(0, 0, A(10 + 8 * S(t, 0.15)))
		pose.wing_L = Ang(0, 0, A(-(10 - 8 * S(t, 0.15))))
		pose.tail = Ang(A(3), A(14 * S(t, 0.2)), 0)
		return pose
	end,
}

-- Winter Wisp (2026-11-26, Secret, Premium egg). Rodin mesh from the ChatGPT concept: the hood with the glowing face
-- is the head, the snow-cloud trail and the floating ice spire are the tail, four stubby legs. Idle (4 s loop): it
-- floats (slow high bob), the hood sways, the cloud trail swirls, then the signature winter swirl: rises higher, spins
-- a full turn with the trail whipping round, and drifts back down. Walk: a glide-bob, legs barely paddling, the trail
-- streaming behind. Joints: body, head, tail, leg_FR/FL/BR/BL.
local WW_RISE = { { 0, 0, "s" }, { 0.54, 0, "o" }, { 0.62, 1, "s" }, { 0.86, 1, "o" }, { 0.94, 0, "s" } }
local WW_SPIN = { { 0, 0, "s" }, { 0.62, 0, "i" }, { 0.84, 360, "o" }, { 1, 360, "s" } }

Styles.WinterWisp = {
	cycle = 0.8,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local r = keyed(u, WW_RISE)
		local spin = keyed(u, WW_SPIN) % 360
		local float = 0.12 + 0.1 * S(b)
		return {
			body = CF(0, k * (float + 0.4 * r), 0) * Ang(A(2 * S(b, 0.25)), A(spin), A(2 * S(t * 2, 0.3))),
			head = Ang(A(3 * S(b, 0.1)), A(keyed(u, B26_LOOK) * (1 - r)), A(4 * S(t * 1.5))),
			tail = Ang(A(6 * S(t * 2)), A(14 * S(t * 2, 0.2) + 30 * r * S(t * 6)), 0),
			leg_FR = CF(0, k * (float + 0.4 * r), 0) * Ang(A(8 * S(b, 0.1)), 0, 0),
			leg_FL = CF(0, k * (float + 0.4 * r), 0) * Ang(A(8 * S(b, 0.2)), 0, 0),
			leg_BR = CF(0, k * (float + 0.4 * r), 0) * Ang(A(8 * S(b, 0.3)), 0, 0),
			leg_BL = CF(0, k * (float + 0.4 * r), 0) * Ang(A(8 * S(b, 0.4)), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local h = 0.15 + 0.06 * S(t * 2)
		return {
			body = CF(0, k * h, 0) * Ang(A(-6), A(3 * s), A(4 * s)),
			head = Ang(A(4), A(-3 * s), 0),
			tail = Ang(A(10), A(18 * S(t, 0.3)), 0),
			leg_FR = CF(0, k * h, 0) * Ang(A(10 * s), 0, 0),
			leg_BL = CF(0, k * h, 0) * Ang(A(10 * s), 0, 0),
			leg_FL = CF(0, k * h, 0) * Ang(A(-10 * s), 0, 0),
			leg_BR = CF(0, k * h, 0) * Ang(A(-10 * s), 0, 0),
		}
	end,
}

-- Mitten Kitten (2026-11-26, Rare, zone 1). Rodin mesh from the ChatGPT concept: knitted mittens ride the legs, the
-- scarf stays on the body. Idle (4 s loop): breathing, curious looks, tail flicks, then the signature mitten bat: sits
-- back a little and bats the air twice with the right front mitten, head tilted, then a happy wiggle. Walk: a bouncy
-- kitten trot with high mitten steps. Joints: body, head, tail, leg_FR/FL/BR/BL.
local MK_SIT = { { 0, 0, "s" }, { 0.54, 0, "o" }, { 0.6, 1, "s" }, { 0.82, 1, "o" }, { 0.88, 0, "s" } }
local MK_BAT = {
	{ 0, 0, "s" },
	{ 0.6, 0, "o" },
	{ 0.64, 1, "i" },
	{ 0.68, 0.2, "o" },
	{ 0.72, 1, "i" },
	{ 0.76, 0.2, "o" },
	{ 0.8, 0, "s" },
}

Styles.MittenKitten = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local sit = keyed(u, MK_SIT)
		local bat = keyed(u, MK_BAT)
		local wig = u > 0.82 and u < 0.92 and S(t * 24) or 0
		return {
			body = CF(0, k * (0.04 * S(b) - 0.06 * sit), 0) * Ang(A(1.2 * S(b, 0.25) + 10 * sit), A(4 * wig), 0),
			head = Ang(A(2 * S(b, 0.1) - 6 * sit), A(keyed(u, B26_LOOK) * (1 - sit)), A(14 * sit)),
			tail = Ang(A(10 + 6 * S(t * 3)), A(14 * S(t * 3, 0.2) + 10 * wig), 0),
			leg_FR = CF(0, k * 0.25 * bat, 0) * Ang(A(40 * bat + 8 * sit), 0, 0),
			leg_FL = Ang(A(8 * sit), 0, 0),
			leg_BR = Ang(A(-12 * sit), 0, 0),
			leg_BL = Ang(A(-12 * sit), 0, 0),
		}
	end,
	walkPose = function(t, k)
		return b26Quad(t, k, 24, 0.26, 0.16)
	end,
}

-- Snowy Owl (2026-11-26, Uncommon, zone 3). Rodin mesh from the ChatGPT concept: earmuff tufts ride the head, wings
-- wing_R/L, tail feathers, two talon legs. Idle (4 s loop): breathing, owl blinks-nods, then the signature owl turn:
-- the head swivels far round to one side, holds, snaps back to the front, and the wings give a quick ruffle. Walk: a
-- round waddle, wings a little out for balance, tail swaying. Joints: body, head, wing_R/L, tail, leg_R/L.
local SO_TURN = {
	{ 0, 0, "s" },
	{ 0.4, 0, "o" },
	{ 0.48, 110, "s" },
	{ 0.62, 110, "o" },
	{ 0.66, -10, "s" },
	{ 0.7, 0, "s" },
}
local SO_RUFF = { { 0, 0, "s" }, { 0.7, 0, "s" }, { 0.72, 1, "s" }, { 0.82, 1, "s" }, { 0.86, 0, "s" } }
local SO_NOD = {
	{ 0, 0, "s" },
	{ 0.12, 0, "o" },
	{ 0.15, 8, "s" },
	{ 0.19, 0, "s" },
	{ 0.26, 0, "o" },
	{ 0.29, 8, "s" },
	{ 0.33, 0, "s" },
}

Styles.SnowyOwl = {
	cycle = 0.5,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local r = keyed(u, SO_RUFF)
		local flap = 10 * r * S(t * 20)
		return {
			body = CF(0, k * 0.04 * S(b), 0) * Ang(A(1.2 * S(b, 0.25)), 0, A(2 * r * S(t * 20, 0.2))),
			head = Ang(A(2 * S(b, 0.1) + keyed(u, SO_NOD)), A(keyed(u, SO_TURN)), 0),
			wing_R = Ang(0, 0, A(3 * S(b, 0.2) + 14 * r + flap)),
			wing_L = Ang(0, 0, A(-(3 * S(b, 0.22) + 14 * r + flap))),
			tail = Ang(A(4 * S(b)), A(6 * S(t * 2, 0.2) + 8 * r * S(t * 20)), 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.2 * math.abs(s), 0) * Ang(A(-3), A(4 * s), A(8 * s)),
			head = Ang(A(4 * math.abs(s) - 2), A(-4 * s), A(-6 * s)),
			wing_R = Ang(0, 0, A(14 + 6 * S(t, 0.1))),
			wing_L = Ang(0, 0, A(-(14 - 6 * S(t, 0.1)))),
			tail = Ang(0, A(10 * S(t, 0.2)), 0),
			leg_R = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_L = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
		}
	end,
}

-- Cocoa Pup (2026-11-26, Rare, zone 2). Rodin mesh from the ChatGPT concept: the cocoa-mug hat with marshmallows and
-- the mug handle ride the head, the scarf stays on the body. Idle (4 s loop): panting breaths, a curious head tilt to
-- each side, then the signature happy zoomies: a fast tail wag frenzy and two little excited hops that make the cocoa
-- hat wobble. Walk: an eager puppy trot, ears and hat bobbing. Joints: body, head, tail, leg_FR/FL/BR/BL.
local CP_TILT = {
	{ 0, 0, "s" },
	{ 0.1, 0, "o" },
	{ 0.15, 18, "s" },
	{ 0.28, 18, "o" },
	{ 0.33, -18, "s" },
	{ 0.46, -18, "o" },
	{ 0.51, 0, "s" },
}
local CP_WAG = { { 0, 0, "s" }, { 0.54, 0, "o" }, { 0.58, 1, "s" }, { 0.88, 1, "o" }, { 0.92, 0, "s" } }
local CP_HOP = {
	{ 0, 0, "s" },
	{ 0.62, 0, "o" },
	{ 0.66, 1, "i" },
	{ 0.71, 0, "o" },
	{ 0.75, 1, "i" },
	{ 0.8, 0, "s" },
}

Styles.CocoaPup = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 6
		local wag = keyed(u, CP_WAG)
		local hop = keyed(u, CP_HOP)
		local hl = b26Lag(u, CP_HOP, 0.012)
		return {
			body = CF(0, k * (0.03 * S(b) + 0.35 * hop), 0) * Ang(A(1 * S(b, 0.25) - 4 * hop), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 6 * hl), A(6 * wag * S(t * 4)), A(keyed(u, CP_TILT))),
			tail = Ang(A(12 + 6 * wag), A(10 * S(t * 4) + 30 * wag * S(t * 24)), 0),
			leg_FR = CF(0, k * 0.15 * hop, 0),
			leg_FL = CF(0, k * 0.15 * hop, 0),
			leg_BR = CF(0, k * 0.15 * hop, 0),
			leg_BL = CF(0, k * 0.15 * hop, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 22, 0.22, 0.14)
		pose.tail = Ang(A(14), A(26 * S(t * 2, 0.3)), 0)
		return pose
	end,
}

-- Snowman Bear (2026-11-26, Epic, Regular egg). Rodin mesh from the ChatGPT concept: top hat + carrot nose ride the
-- head, the red scarf and coal buttons stay on the body, snowball tail. Idle (4 s loop): slow heavy breathing, a grumpy
-- look round, then the signature snowman stand: rears up on the hind legs, waves the right front paw, and drops back
-- down with a thump. Walk: a heavy rolling bear walk, body swaying. Joints: body, head, tail, leg_FR/FL/BR/BL.
local SB_STAND = {
	{ 0, 0, "s" },
	{ 0.54, 0, "o" },
	{ 0.62, 1, "s" },
	{ 0.82, 1, "i" },
	{ 0.87, -0.15, "o" },
	{ 0.92, 0, "s" },
}
local SB_WAVE = { { 0, 0, "s" }, { 0.62, 0, "s" }, { 0.65, 1, "s" }, { 0.79, 1, "s" }, { 0.82, 0, "s" } }

Styles.SnowmanBear = {
	cycle = 0.75,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local st = keyed(u, SB_STAND)
		local wave = keyed(u, SB_WAVE)
		return {
			body = CF(0, k * (0.05 * S(b) + 0.25 * math.max(0, st)), k * 0.12 * st)
				* Ang(A(1.2 * S(b, 0.25) + 24 * st), 0, 0),
			head = Ang(A(2 * S(b, 0.1) - 18 * st), A(keyed(u, B26_LOOK) * (1 - st)), A(6 * wave * S(t * 4))),
			tail = Ang(A(4 * S(b)), A(8 * S(t * 2, 0.2)), 0),
			leg_FR = CF(0, k * 0.2 * math.max(0, st), 0) * Ang(A(-30 * st), 0, A(-30 * wave + 18 * wave * S(t * 10))),
			leg_FL = CF(0, k * 0.2 * math.max(0, st), 0) * Ang(A(-30 * st), 0, 0),
			leg_BR = Ang(A(-12 * st), 0, 0),
			leg_BL = Ang(A(-12 * st), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 16, 0.14, 0.08)
		pose.body = pose.body * Ang(0, 0, A(4 * S(t)))
		return pose
	end,
}

-- Frosty Panda (2026-11-26, Legendary, Premium egg). Rodin mesh from the ChatGPT concept: the crystal bamboo staff and
-- its pack stay on the body, ears + forehead crystal ride the head. Idle (4 s loop): slow breathing, sleepy looks,
-- then the signature big lazy stretch: a long play-bow stretch with the front paws reaching forward, a wide head roll
-- (a yawn) and a shake back up. Walk: a lazy rolling panda amble. Joints: body, head, leg_FR/FL/BR/BL.
local FPD_STRETCH = { { 0, 0, "s" }, { 0.52, 0, "o" }, { 0.62, 1, "s" }, { 0.78, 1, "o" }, { 0.86, 0, "s" } }
local FPD_ROLL = { { 0, 0, "s" }, { 0.64, 0, "i" }, { 0.78, 360, "o" }, { 1, 360, "s" } }
local FPD_SHAKE = { { 0, 0, "s" }, { 0.86, 0, "s" }, { 0.88, 1, "s" }, { 0.94, 1, "s" }, { 0.96, 0, "s" } }

Styles.FrostyPanda = {
	cycle = 0.8,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local s = keyed(u, FPD_STRETCH)
		local roll = math.rad(keyed(u, FPD_ROLL))
		local sh = keyed(u, FPD_SHAKE)
		return {
			body = CF(0, k * (0.05 * S(b) - 0.1 * s), 0) * Ang(A(1.2 * S(b, 0.25) - 12 * s), 0, A(6 * sh * S(t * 24))),
			head = Ang(
				A(2 * S(b, 0.1) + 10 * s + 8 * s * math.sin(roll)),
				A(keyed(u, B26_LOOK) * 0.6 * (1 - s)),
				A(10 * s * math.cos(roll) - 10 * s)
			),
			leg_FR = CF(0, 0, -k * 0.12 * s) * Ang(A(-24 * s), 0, 0),
			leg_FL = CF(0, 0, -k * 0.12 * s) * Ang(A(-24 * s), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 15, 0.14, 0.08)
		pose.body = pose.body * Ang(0, 0, A(4 * S(t)))
		return pose
	end,
}

-- Glacier Turtle (2026-11-26, Mythic, Premium egg). Rodin mesh from the ChatGPT concept: the glacier shell with the
-- glowing crystal cave is the body, small head, stubby tail and legs. Idle (4 s loop): slow deep breathing, a slow
-- look round, then the signature shell hide: pulls the head back into the shell, hunkers down, then pops the head
-- out again with a stomp of both front feet. Walk: a slow heavy stomp, the shell rocking. Joints: body, head, tail,
-- leg_FR/FL/BR/BL.
local GT_HIDE =
	{ { 0, 0, "s" }, { 0.52, 0, "o" }, { 0.58, 1, "s" }, { 0.74, 1, "i" }, { 0.78, -0.25, "o" }, { 0.84, 0, "s" } }
local GT_STOMP = { { 0, 0, "s" }, { 0.78, 0, "o" }, { 0.82, 1, "i" }, { 0.86, 0, "s" } }

Styles.GlacierTurtle = {
	cycle = 1,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t
		local h = keyed(u, GT_HIDE)
		local st = keyed(u, GT_STOMP)
		return {
			body = CF(0, k * (0.04 * S(b) - 0.1 * math.max(0, h)), 0) * Ang(A(1 * S(b, 0.25) - 2 * st), 0, 0),
			head = CF(0, -k * 0.1 * math.max(0, h), k * 0.4 * math.max(0, h))
				* Ang(A(2 * S(b, 0.1) - 10 * h), A(keyed(u, B26_LOOK) * 0.7 * (1 - math.abs(h))), 0),
			tail = CF(0, 0, -k * 0.1 * math.max(0, h)) * Ang(0, A(6 * S(t * 2)), 0),
			leg_FR = CF(0, k * 0.2 * st, 0),
			leg_FL = CF(0, k * 0.2 * st, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 12, 0.16, 0.05)
		pose.body = pose.body * Ang(0, 0, A(3 * S(t)))
		return pose
	end,
}

-- Pine Marten (2026-11-26, Uncommon, zone 4). Rodin mesh from the ChatGPT concept: the big fluffy tail with the
-- pinecone tip is the tail joint. Idle (4 s loop): quick breaths, darting looks, tail sways, then the signature lookout
-- stand: rises up on the hind legs like a sentry, front paws tucked, looks right and left fast, and drops back down
-- with a tail flick. Walk: a slinky bounding lope, tail floating. Joints: body, head, tail, leg_FR/FL/BR/BL.
local PM_STAND = { { 0, 0, "s" }, { 0.52, 0, "o" }, { 0.6, 1, "s" }, { 0.82, 1, "i" }, { 0.88, 0, "s" } }
local PM_SCAN = {
	{ 0, 0, "s" },
	{ 0.62, 0, "o" },
	{ 0.65, 30, "s" },
	{ 0.7, 30, "o" },
	{ 0.73, -30, "s" },
	{ 0.78, -30, "o" },
	{ 0.81, 0, "s" },
}

Styles.PineMarten = {
	cycle = 0.45,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local st = keyed(u, PM_STAND)
		local sl = b26Lag(u, PM_STAND, 0.02)
		return {
			body = CF(0, k * (0.04 * S(b) + 0.3 * st), k * 0.15 * st) * Ang(A(1.2 * S(b, 0.25) + 34 * st), 0, 0),
			head = Ang(A(2 * S(b, 0.1) - 30 * st), A(keyed(u, B26_LOOK) * (1 - st) + keyed(u, PM_SCAN)), 0),
			tail = Ang(A(6 * S(t * 2) - 20 * sl), A(14 * S(t * 2, 0.2)), 0),
			leg_FR = CF(0, k * 0.3 * st, 0) * Ang(A(-50 * st), 0, 0),
			leg_FL = CF(0, k * 0.3 * st, 0) * Ang(A(-50 * st), 0, 0),
			leg_BR = Ang(A(-16 * st), 0, 0),
			leg_BL = Ang(A(-16 * st), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.16 * math.max(0, c), 0) * Ang(A(-6 * s), A(2 * s), 0),
			head = Ang(A(5 * s), 0, 0),
			tail = Ang(A(8 * S(t, 0.25)), A(10 * S(t * 0.5, 0.3)), 0),
			leg_FR = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(24 * s), 0, 0),
			leg_FL = CF(0, k * 0.2 * math.max(0, c), 0) * Ang(A(24 * s), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-24 * s), 0, 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, -c), 0) * Ang(A(-24 * s), 0, 0),
		}
	end,
}

-- Reindeer (2026-11-26, Rare, zone 2; a wild tundra deer, unlike Jingle Reindeer). Rodin mesh from the ChatGPT
-- concept: frosted antlers ride the head, the bell collar and blanket stay on the body. Idle (4 s loop): breathing,
-- calm grazing look down and up, then the signature bell shake: a fast head shake that rings the collar bells, then a
-- hoof scrape in the snow with the left front hoof. Walk: a light deer trot with a head nod. Joints: body, head, tail,
-- leg_FR/FL/BR/BL.
local RE_GRAZE = { { 0, 0, "s" }, { 0.1, 0, "o" }, { 0.18, 1, "s" }, { 0.34, 1, "o" }, { 0.42, 0, "s" } }
local RE_SHAKE = { { 0, 0, "s" }, { 0.52, 0, "s" }, { 0.55, 1, "s" }, { 0.66, 1, "s" }, { 0.69, 0, "s" } }
local RE_SCRAPE = { { 0, 0, "s" }, { 0.72, 0, "s" }, { 0.75, 1, "s" }, { 0.88, 1, "s" }, { 0.91, 0, "s" } }

Styles.Reindeer = {
	cycle = 0.6,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local g = keyed(u, RE_GRAZE)
		local sh = keyed(u, RE_SHAKE)
		local sc = keyed(u, RE_SCRAPE) * S(t * 10)
		return {
			body = CF(0, k * 0.05 * S(b), 0) * Ang(A(1.2 * S(b, 0.25) - 3 * g), A(3 * sh * S(t * 22, 0.1)), 0),
			head = Ang(A(2 * S(b, 0.1) - 30 * g), A(20 * sh * S(t * 22)), A(5 * sh * S(t * 22, 0.25))),
			tail = Ang(A(6 + 4 * S(t * 4)), A(12 * S(t * 4, 0.2)), 0),
			leg_FL = CF(0, k * 0.15 * math.max(0, sc), 0) * Ang(A(20 * sc), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 20, 0.22, 0.1)
		pose.head = Ang(A(5 * S(t * 2, 0.1) - 2), A(-3 * S(t)), 0)
		return pose
	end,
}

-- Mountain Goat (2026-11-26, Uncommon, zone 5). Rodin mesh from the ChatGPT concept: curled horns ride the head, the
-- climbing rope and pack stay on the body. Idle (4 s loop): breathing, chewing, looks round, then the signature head
-- butt: rears back on the hind legs, lowers the horns and lunges forward in a butt, bouncing back with a shake. Walk: a
-- sure-footed springy goat step. Joints: body, head, tail, leg_FR/FL/BR/BL.
local MG_BUTT = {
	{ 0, 0, "s" },
	{ 0.54, 0, "o" },
	{ 0.62, -1, "s" },
	{ 0.66, 1, "o" },
	{ 0.72, 1, "i" },
	{ 0.8, 0, "s" },
}

Styles.MountainGoat = {
	cycle = 0.5,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local bt = keyed(u, MG_BUTT)
		local back = math.max(0, -bt)
		local fwd = math.max(0, bt)
		local chew = u < 0.5 and 2 * S(t * 12) or 0
		return {
			body = CF(0, k * (0.05 * S(b) + 0.2 * back), k * (0.15 * back - 0.25 * fwd))
				* Ang(A(1.2 * S(b, 0.25) + 18 * back - 6 * fwd), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + chew - 10 * back + 26 * fwd), A(keyed(u, B26_LOOK) * (1 - math.abs(bt))), 0),
			tail = Ang(A(10 + 6 * S(t * 4)), A(10 * S(t * 4, 0.2)), 0),
			leg_FR = CF(0, k * 0.2 * back, 0) * Ang(A(-26 * back), 0, 0),
			leg_FL = CF(0, k * 0.2 * back, 0) * Ang(A(-26 * back), 0, 0),
			leg_BR = Ang(A(-10 * back + 12 * fwd), 0, 0),
			leg_BL = Ang(A(-10 * back + 12 * fwd), 0, 0),
		}
	end,
	walkPose = function(t, k)
		return b26Quad(t, k, 20, 0.22, 0.14)
	end,
}

-- Snow Yak (2026-11-26, Uncommon, zone 6). Rodin mesh from the ChatGPT concept: horns ride the head, the woven
-- blanket and the snow on the back stay on the body, shaggy tail. Idle (4 s loop): slow heavy breathing, a slow head
-- swing, then the signature snow shake: the whole shaggy body shakes hard side to side like a wet dog to throw off
-- the snow, head and tail flapping a beat behind. Walk: a slow heavy plod. Joints: body, head, tail, leg_FR/FL/BR/BL.
local SY_SHAKE = { { 0, 0, "s" }, { 0.56, 0, "o" }, { 0.6, 1, "s" }, { 0.76, 1, "o" }, { 0.8, 0, "s" } }

Styles.SnowYak = {
	cycle = 0.85,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.2
		local sh = keyed(u, SY_SHAKE)
		local sl = b26Lag(u, SY_SHAKE, 0.015)
		return {
			body = CF(0, k * 0.05 * S(b), 0)
				* Ang(A(1 * S(b, 0.25)), A(4 * sh * S(t * 16, 0.1)), A(10 * sh * S(t * 16))),
			head = Ang(
				A(2 * S(b, 0.1)),
				A(keyed(u, B26_LOOK) * 0.6 * (1 - sh) + 12 * sl * S(t * 16, 0.15)),
				A(-6 * sl * S(t * 16, 0.1))
			),
			tail = Ang(A(4 * S(b)), A(8 * S(t * 2) + 26 * sl * S(t * 16, 0.2)), 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 14, 0.12, 0.06)
		pose.body = pose.body * Ang(0, 0, A(3 * S(t)))
		return pose
	end,
}

-- Snow Leopard (2026-11-26, Rare, zone 5). Rodin mesh from the ChatGPT concept: crystal crown and ears ride the head,
-- the long thick tail is the tail joint. Idle (4 s loop): breathing, cool slow looks, tail tip curling, then the
-- signature hunter pounce: crouches low with the tail twitching, wiggles the rump, springs forward and lands soft.
-- Walk: a low smooth big-cat stalk, shoulders rolling, tail swinging. Joints: body, head, tail, leg_FR/FL/BR/BL.
local SL_CROUCH = { { 0, 0, "s" }, { 0.5, 0, "o" }, { 0.58, 1, "s" }, { 0.7, 1, "s" }, { 0.74, 0, "s" } }
local SL_LEAP =
	{ { 0, 0, "s" }, { 0.7, 0, "o" }, { 0.75, 1, "i" }, { 0.82, 0, "o" }, { 0.85, -0.2, "o" }, { 0.9, 0, "s" } }

Styles.SnowLeopard = {
	cycle = 0.7,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 1.5
		local c = keyed(u, SL_CROUCH)
		local l = keyed(u, SL_LEAP)
		local wig = (u > 0.62 and u < 0.7) and S(t * 20) or 0
		return {
			body = CF(0, k * (0.05 * S(b) - 0.15 * c + 0.45 * math.max(0, l)), -k * 0.2 * math.max(0, l))
				* Ang(A(1.2 * S(b, 0.25) - 4 * c + 6 * l), A(4 * wig), 0),
			head = Ang(A(2 * S(b, 0.1) + 10 * c), A(keyed(u, B26_LOOK) * (1 - c)), 0),
			tail = Ang(A(4 * S(t * 2) - 8 * c), A(12 * S(t * 2, 0.2) + 16 * c * S(t * 12)), 0),
			leg_FR = CF(0, k * 0.2 * math.max(0, l), 0) * Ang(A(-20 * c + 24 * l), 0, 0),
			leg_FL = CF(0, k * 0.2 * math.max(0, l), 0) * Ang(A(-20 * c + 24 * l), 0, 0),
			leg_BR = CF(0, k * 0.2 * math.max(0, l), 0) * Ang(A(16 * c - 24 * l), 0, 0),
			leg_BL = CF(0, k * 0.2 * math.max(0, l), 0) * Ang(A(16 * c - 24 * l), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 18, 0.16, 0.06)
		pose.body = pose.body * Ang(0, 0, A(3 * S(t, 0.1)))
		pose.tail = Ang(A(-4), A(16 * S(t, 0.35)), 0)
		return pose
	end,
}

-- Wolverine (2026-11-26, Rare, zone 4). Rodin mesh from the ChatGPT concept: ice claws ride the legs, the frosty mane
-- stays on the body, frosty tail. Idle (4 s loop): gruff breathing, low looks, tail flicks, then the signature claw
-- swipe: rears back, swipes the right ice claw down twice, and finishes with a puffed-up mane shake. Walk: a low,
-- stocky shuffle-trot, shoulders rolling. Joints: body, head, tail, leg_FR/FL/BR/BL.
local WV_REAR = { { 0, 0, "s" }, { 0.54, 0, "o" }, { 0.6, 1, "s" }, { 0.78, 1, "i" }, { 0.84, 0, "s" } }
local WV_SWIPE = {
	{ 0, 0, "s" },
	{ 0.6, 0, "o" },
	{ 0.64, 1, "i" },
	{ 0.68, -0.4, "o" },
	{ 0.72, 1, "i" },
	{ 0.76, -0.4, "o" },
	{ 0.8, 0, "s" },
}
local WV_SHAKE = { { 0, 0, "s" }, { 0.84, 0, "s" }, { 0.86, 1, "s" }, { 0.93, 1, "s" }, { 0.95, 0, "s" } }

Styles.Wolverine = {
	cycle = 0.55,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local r = keyed(u, WV_REAR)
		local sw = keyed(u, WV_SWIPE)
		local sh = keyed(u, WV_SHAKE)
		return {
			body = CF(0, k * (0.04 * S(b) + 0.18 * r), k * 0.08 * r)
				* Ang(A(1.2 * S(b, 0.25) + 16 * r), 0, A(6 * sh * S(t * 26))),
			head = Ang(A(2 * S(b, 0.1) - 10 * r), A(keyed(u, B26_LOOK) * (1 - r)), A(-6 * sh * S(t * 26, 0.1))),
			tail = Ang(A(4 * S(t * 3)), A(12 * S(t * 3, 0.2) + 14 * sh * S(t * 26, 0.2)), 0),
			leg_FR = CF(0, k * 0.25 * r, 0) * Ang(A(-30 * r + 40 * sw), 0, 0),
			leg_FL = CF(0, k * 0.2 * r, 0) * Ang(A(-20 * r), 0, 0),
			leg_BR = Ang(A(-10 * r), 0, 0),
			leg_BL = Ang(A(-10 * r), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 18, 0.16, 0.08)
		pose.body = pose.body * Ang(0, 0, A(3 * S(t)))
		return pose
	end,
}

-- Ice Phoenix Chick (2026-11-26, Rare, zone 6). Rodin mesh from the ChatGPT concept: the glowing crest rides the
-- head, ice-crystal wings wing_R/L, crystal tail, two feet. Idle (4 s loop): chirpy breathing, quick bird head looks,
-- then the signature first flight: crouches, flaps hard, hops up off the ground for a moment with the tail fanned,
-- and lands with a proud chest puff. Walk: a quick hopping waddle with half-open wings. Joints: body, head, wing_R/L,
-- tail, leg_R/L.
local IP_LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.1, 26, "s" },
	{ 0.24, 26, "o" },
	{ 0.26, -22, "s" },
	{ 0.4, -22, "o" },
	{ 0.42, 0, "s" },
}
local IP_FLAP = { { 0, 0, "s" }, { 0.54, 0, "o" }, { 0.6, 1, "s" }, { 0.8, 1, "o" }, { 0.86, 0, "s" } }
local IP_HOP = {
	{ 0, 0, "s" },
	{ 0.58, 0, "o" },
	{ 0.62, -0.2, "i" },
	{ 0.68, 1, "o" },
	{ 0.78, 1, "i" },
	{ 0.84, 0, "s" },
}
local IP_PUFF = { { 0, 0, "s" }, { 0.84, 0, "o" }, { 0.88, 1, "s" }, { 0.94, 0, "s" } }

Styles.IcePhoenixChick = {
	cycle = 0.4,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 3
		local f = keyed(u, IP_FLAP)
		local hop = keyed(u, IP_HOP)
		local pf = keyed(u, IP_PUFF)
		local beat = 30 * f * S(t * 22)
		return {
			body = CF(0, k * (0.04 * S(b) + 0.55 * math.max(0, hop) - 0.08 * math.max(0, -hop)), 0)
				* Ang(A(1.2 * S(b, 0.25) - 6 * pf), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 8 * pf), A(keyed(u, IP_LOOK) * (1 - f)), 0),
			wing_R = Ang(0, 0, A(4 * S(b, 0.2) + 30 * f + beat)),
			wing_L = Ang(0, 0, A(-(4 * S(b, 0.22) + 30 * f + beat))),
			tail = Ang(A(4 * S(b) - 14 * f), A(8 * S(t * 3, 0.2)), 0),
			leg_R = CF(0, k * 0.5 * math.max(0, hop), 0) * Ang(A(-10 * math.max(0, hop)), 0, 0),
			leg_L = CF(0, k * 0.5 * math.max(0, hop), 0) * Ang(A(-6 * math.max(0, hop)), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		local c = S(t, 0.25)
		return {
			body = CF(0, k * 0.28 * math.abs(s), 0) * Ang(A(-4), A(4 * s), A(7 * s)),
			head = Ang(A(5 * math.abs(s) - 2), A(-3 * s), A(-4 * s)),
			wing_R = Ang(0, 0, A(16 + 8 * S(t, 0.1))),
			wing_L = Ang(0, 0, A(-(16 - 8 * S(t, 0.1)))),
			tail = Ang(0, A(10 * S(t, 0.2)), 0),
			leg_R = CF(0, k * 0.22 * math.max(0, c), 0) * Ang(A(22 * s), 0, 0),
			leg_L = CF(0, k * 0.22 * math.max(0, -c), 0) * Ang(A(-22 * s), 0, 0),
		}
	end,
}

-- Elf Pup (2026-11-26, Rare, zone 6). Rodin mesh from the ChatGPT concept: the green elf hat with its bell and the
-- pointy ears ride the head, the bell collar and tunic stay on the body. Idle (4 s loop): panting, tail wag, then the
-- signature jingle hop: a playful head toss that swings the hat bell, three quick happy hops on the spot and a
-- cheeky head tilt. Walk: a perky prancing puppy trot. Joints: body, head, tail, leg_FR/FL/BR/BL.
local EP_TOSS = { { 0, 0, "s" }, { 0.52, 0, "o" }, { 0.56, 1, "s" }, { 0.6, -0.6, "s" }, { 0.64, 0, "s" } }
local EP_HOPS = { { 0, 0, "s" }, { 0.64, 0, "s" }, { 0.66, 1, "s" }, { 0.82, 1, "s" }, { 0.84, 0, "s" } }
local EP_TILT = { { 0, 0, "s" }, { 0.84, 0, "o" }, { 0.88, 18, "s" }, { 0.95, 18, "o" }, { 1, 0, "s" } }

Styles.ElfPup = {
	cycle = 0.42,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 6
		local hops = keyed(u, EP_HOPS) * math.max(0, S(t * 18))
		return {
			body = CF(0, k * (0.03 * S(b) + 0.35 * hops), 0) * Ang(A(1 * S(b, 0.25) - 4 * hops), 0, 0),
			head = Ang(A(2 * S(b, 0.1) - 18 * keyed(u, EP_TOSS)), A(keyed(u, B26_LOOK) * 0.6), A(keyed(u, EP_TILT))),
			tail = Ang(A(14), A(12 * S(t * 4) + 18 * hops), 0),
			leg_FR = CF(0, k * 0.12 * hops, 0),
			leg_FL = CF(0, k * 0.12 * hops, 0),
			leg_BR = CF(0, k * 0.12 * hops, 0),
			leg_BL = CF(0, k * 0.12 * hops, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 22, 0.26, 0.16)
		pose.tail = Ang(A(14), A(22 * S(t * 2, 0.3)), 0)
		return pose
	end,
}

-- Toy Soldier Bear (2026-11-26, Rare, zone 4). Rodin mesh from the ChatGPT concept: the tall plumed hat rides the
-- head, the arms with their epaulettes hold the belly drum (the drum stays on the body), four short legs. Idle (4 s
-- loop): breathing, a stiff toy-soldier look left and right, then the signature drum roll: both arms beat the drum
-- fast, then a crisp salute with the right arm and a little heel bounce. Walk: a stiff marching step, knees high,
-- arms drumming in time. Joints: body, head, arm_R/L, leg_FR/FL/BR/BL.
local TS_LOOK = {
	{ 0, 0, "s" },
	{ 0.06, 0, "s" },
	{ 0.08, 25, "s" },
	{ 0.22, 25, "s" },
	{ 0.24, -25, "s" },
	{ 0.38, -25, "s" },
	{ 0.4, 0, "s" },
}
local TS_ROLL = { { 0, 0, "s" }, { 0.46, 0, "s" }, { 0.48, 1, "s" }, { 0.68, 1, "s" }, { 0.7, 0, "s" } }
local TS_SALUTE = { { 0, 0, "s" }, { 0.72, 0, "o" }, { 0.76, 1, "s" }, { 0.88, 1, "o" }, { 0.92, 0, "s" } }

Styles.ToySoldierBear = {
	cycle = 0.55,
	idle = 4,
	idlePose = function(t, k)
		local u = t % 1
		local b = t * 2
		local roll = keyed(u, TS_ROLL)
		local sal = keyed(u, TS_SALUTE)
		local beat = roll * S(t * 28)
		local hop = sal * math.max(0, S(t * 8))
		return {
			body = CF(0, k * (0.03 * S(b) + 0.12 * hop), 0) * Ang(A(1 * S(b, 0.25)), 0, 0),
			head = Ang(A(2 * S(b, 0.1) + 4 * sal), A(keyed(u, TS_LOOK) * (1 - roll)), 0),
			arm_R = Ang(A(-14 * beat - 60 * sal), 0, A(-12 * sal)),
			arm_L = Ang(A(14 * beat), 0, 0),
		}
	end,
	walkPose = function(t, k)
		local pose = b26Quad(t, k, 22, 0.24, 0.1)
		pose.arm_R = Ang(A(-12 * math.max(0, S(t * 2))), 0, 0)
		pose.arm_L = Ang(A(-12 * math.max(0, S(t * 2, 0.5))), 0, 0)
		pose.head = Ang(0, 0, 0)
		return pose
	end,
}

-- Placeholders (TODO model) and any modelled pet without its own entry: a quadruped gait on whatever joints exist.
Styles.Generic = {
	cycle = 0.6,
	idle = 2,
	idlePose = function(t, k)
		return {
			body = CF(0, 0.08 * k * S(t), 0) * Ang(A(1.5 * S(t, 0.25)), 0, 0),
			head = Ang(A(3 * S(t, 0.1)), A(7 * S(t * 0.5)), 0),
			tail1 = Ang(0, A(8 * S(t)), 0),
		}
	end,
	walkPose = function(t, k)
		local s = S(t)
		return {
			body = CF(0, 0.15 * k * math.abs(s), 0) * Ang(0, A(3 * s), 0),
			head = Ang(A(-3 * math.abs(s)), A(-2 * s), 0),
			leg_FR = Ang(A(28 * s), 0, 0),
			leg_BL = Ang(A(28 * s), 0, 0),
			leg_FL = Ang(A(-28 * s), 0, 0),
			leg_BR = Ang(A(-28 * s), 0, 0),
			leg_R = Ang(A(24 * s), 0, 0),
			leg_L = Ang(A(-24 * s), 0, 0),
			tail1 = Ang(0, A(10 * S(t, 0.1)), 0),
		}
	end,
}

-- Skinned pets (zones 7-12, Rodin auto-rig, Bone poses): Shared/Pets/SkinnedStyles, merged by model name.
for name, style in require(script.Parent.SkinnedStyles) :: { [string]: Style } do
	Styles[name] = style
end

return Styles
