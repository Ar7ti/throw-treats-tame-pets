--!strict
-- Idle/walk poses of the SKINNED pets (zones 7-12, 2026-11-27): Rodin auto-rig skeletons (one skinned MeshPart +
-- Bones), animated by PetAnimator through Bone.Transform. Poses are keyed by BONE name and written in the model
-- frame like every other PetStyles pose (+X tilts the top back / swings a leg forward, +Y turns left, front = -Z);
-- PetAnimator turns them into each bone's own frame. Merged into PetStyles by model name.
--
-- Quadruped / bird template bones: Hips > Spine > Spine1 > Spine2 > Spine3 > Neck > Neck1 > Head > Jaw;
-- Spine3 > Left|RightShoulder > Arm > ForeArm > FrontFoot (front legs, or a bird's wings); Hips > Left|RightUpLeg >
-- Leg > HindFoot (hind legs); Hips > Tail1..Tail6.
-- Hips carries the whole skeleton, so a Hips lift also lifts the feet: walks keep it small and hops are real hops.
-- Every pet = one shared gait (quad / waddle) + ONE signature beat in its 4 s idle (fwjelaa method: keyed moments,
-- overlap on the tail chain, seamless loops).

type Pose = { [string]: CFrame }
type Style = {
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

-- pose[name] = rotation (degrees, model axes) applied AFTER what is there
local function add(p: Pose, name: string, x: number, y: number?, z: number?, offset: Vector3?)
	local c = Ang(A(x), A(y or 0), A(z or 0))
	if offset then
		c = CF(offset) * c
	end
	p[name] = (p[name] or CFrame.identity) * c
end

-- Opts of one pet
export type Opts = {
	gait: string?, -- "quad" (default) | "waddle" (two-legged: hind legs walk, front limbs = arms / wings) | "crab" | "snail"
	step: number?, -- leg swing degrees
	knee: number?, -- knee fold while the foot is up
	bounce: number?, -- Hips lift per step (x k)
	tail: number?, -- tail wave degrees
	wings: boolean?, -- has wings: flapped in idle beats, held half open on the walk
	wingBone: string?, -- "Arm" (bird template: the front limbs ARE the wings, default) | "Wing" (dragon template)
	beat: string?, -- signature beat in the idle: hop | rear | shake | roar | stomp | spin | flap | bow | wiggle | nod
	beatAt: number?, -- where the beat starts in the 4 s loop (0..1), default 0.6
	power: number?, -- beat size multiplier
	armSwing: number?, -- waddle: arm swing degrees (bipeds)
}

local LOOK = {
	{ 0, 0, "s" },
	{ 0.08, 0, "o" },
	{ 0.14, 18, "s" },
	{ 0.28, 18, "o" },
	{ 0.34, -15, "s" },
	{ 0.48, -15, "o" },
	{ 0.54, 0, "s" },
}

local function tailWave(p: Pose, t: number, amp: number, speed: number, lift: number?)
	for i = 1, 6 do
		local ph = -0.07 * i -- each link lags the one before it
		add(p, "Tail" .. i, (lift or 0) / 6 + amp * 0.15 * S(t * speed, ph + 0.25), amp / 3 * S(t * speed, ph), 0)
	end
end

-- 0..1 envelope of a beat: wind-up at a, hit at a + 0.06, hold, settle by a + 0.3
local function env(u: number, a: number): number
	return keyed(u, { { 0, 0, "s" }, { a, 0, "o" }, { a + 0.05, 1, "s" }, { a + 0.2, 1, "s" }, { a + 0.3, 0, "s" } })
end

-- The pet's left side is -X (it faces -Z): a left wing rises with -Z rotation, a right wing with +Z.
local function wingsUp(p: Pose, wb: string, deg: number, tip: number?)
	add(p, "Left" .. wb, 0, 0, -deg)
	add(p, "Right" .. wb, 0, 0, deg)
	if tip then
		local t2 = if wb == "Wing" then "Wing1" else "ForeArm"
		add(p, "Left" .. t2, 0, 0, -tip)
		add(p, "Right" .. t2, 0, 0, tip)
	end
end

local function beat(p: Pose, kind: string, u: number, k: number, a: number, pw: number, wb: string?)
	if kind == "hop" then -- crouch, spring up with the legs tucked, land soft
		local h = keyed(u, {
			{ 0, 0, "s" },
			{ a, 0, "o" },
			{ a + 0.04, -0.25, "i" },
			{ a + 0.09, 1, "o" },
			{ a + 0.14, 0, "i" },
			{ a + 0.17, -0.15, "o" },
			{ a + 0.22, 0, "s" },
		})
		add(p, "Hips", 0, 0, 0, Vector3.new(0, k * 0.9 * pw * h, 0))
		local tuck = math.max(0, h) * 25 * pw
		add(p, "LeftArm", tuck)
		add(p, "RightArm", tuck)
		add(p, "LeftUpLeg", -tuck)
		add(p, "RightUpLeg", -tuck)
		add(p, "LeftForeArm", -tuck)
		add(p, "RightForeArm", -tuck)
		add(p, "Neck", 10 * h * pw)
	elseif kind == "rear" then -- rise on the hind legs, paw the air twice, stomp down
		local e = env(u, a)
		local paw = e * S(u * 14) * 25 * pw
		add(p, "Hips", 32 * e * pw)
		add(p, "LeftUpLeg", -32 * e * pw)
		add(p, "RightUpLeg", -32 * e * pw)
		add(p, "LeftArm", 20 * e * pw + paw)
		add(p, "RightArm", 20 * e * pw - paw)
		add(p, "LeftForeArm", -35 * e * pw)
		add(p, "RightForeArm", -35 * e * pw)
		add(p, "Neck", -18 * e * pw)
	elseif kind == "shake" then -- wet-dog shake from the head down the back
		local e = env(u, a)
		local f = e * pw
		add(p, "Neck", 0, 0, 22 * f * S(u * 30))
		add(p, "Spine2", 0, 0, -14 * f * S(u * 30, 0.1))
		add(p, "Spine", 0, 0, 9 * f * S(u * 30, 0.2))
		add(p, "Head", 0, 12 * f * S(u * 30, 0.05), 0)
	elseif kind == "roar" then -- rear back, thrust the head forward, jaw wide, tail lashes
		local wind = keyed(u, {
			{ 0, 0, "s" },
			{ a, 0, "o" },
			{ a + 0.06, 1, "s" },
			{ a + 0.1, -1, "o" },
			{ a + 0.25, -1, "s" },
			{ a + 0.33, 0, "s" },
		})
		local open = math.max(0, -wind)
		add(p, "Hips", 6 * math.max(0, wind) * pw)
		add(p, "Neck", (14 * wind - 6 * open) * pw, 0, 0)
		add(p, "Head", 8 * open * pw)
		add(p, "Jaw", -28 * open * pw)
		add(p, "Tail2", 0, 25 * open * S(u * 10) * pw, 0)
		if wb then
			wingsUp(p, wb, 55 * open * pw, 15 * open * pw)
		end
	elseif kind == "stomp" then -- front hoof lifts high and slams twice
		local st = keyed(u, {
			{ 0, 0, "s" },
			{ a, 0, "o" },
			{ a + 0.05, 1, "i" },
			{ a + 0.08, 0, "o" },
			{ a + 0.13, 1, "i" },
			{ a + 0.16, 0, "s" },
		})
		add(p, "RightArm", 45 * st * pw)
		add(p, "RightForeArm", -55 * st * pw)
		add(p, "Neck", -10 * st * pw)
		add(p, "Spine3", 4 * st * pw)
	elseif kind == "spin" then -- happy full turn on the spot with a little hop
		local r = keyed(u, { { 0, 0, "s" }, { a, 0, "i" }, { a + 0.16, 360, "o" } })
		local h = math.sin(math.clamp((u - a) / 0.16, 0, 1) * math.pi)
		p.Hips = CF(0, k * 0.4 * h * pw, 0) * Ang(0, A(r % 360), 0) * (p.Hips or CFrame.identity)
	elseif kind == "flap" then -- wings up, three fast beats, a lift, settle
		local e = env(u, a)
		local f = e * (0.55 + 0.45 * S(u * 18)) * pw
		wingsUp(p, wb or "Arm", 70 * f, 25 * f)
		add(p, "Hips", 0, 0, 0, Vector3.new(0, k * 0.35 * e * pw, 0))
		add(p, "Neck", 8 * e)
	elseif kind == "bow" then -- play bow: chest down, rear up, tail wags fast, pop back
		local e = env(u, a)
		add(p, "Hips", -14 * e * pw)
		add(p, "LeftUpLeg", 14 * e * pw)
		add(p, "RightUpLeg", 14 * e * pw)
		add(p, "LeftArm", -30 * e * pw)
		add(p, "RightArm", -30 * e * pw)
		add(p, "LeftForeArm", 40 * e * pw)
		add(p, "RightForeArm", 40 * e * pw)
		add(p, "Neck", 22 * e * pw)
		tailWave(p, u * 4, 30 * e * pw, 4)
	elseif kind == "wiggle" then -- hips sway side to side like a happy dance
		local e = env(u, a)
		add(p, "Hips", 0, 14 * e * S(u * 16) * pw, 8 * e * S(u * 16, 0.25) * pw)
		add(p, "Neck", 0, -10 * e * S(u * 16) * pw, 0)
	elseif kind == "flex" then -- biped: both arms up to the sides, forearms curled, chest out
		local e = env(u, a)
		wingsUp(p, "Arm", 75 * e * pw, 60 * e * pw)
		add(p, "Spine2", 8 * e * pw)
		add(p, "Neck", -6 * e * pw, 12 * e * S(u * 8) * pw, 0)
	elseif kind == "slam" then -- biped: fists over the head, slam down with a crouch, rebound
		local up = keyed(u, {
			{ 0, 0, "s" },
			{ a, 0, "o" },
			{ a + 0.08, 1, "s" },
			{ a + 0.11, -0.3, "i" },
			{ a + 0.18, -0.3, "s" },
			{ a + 0.28, 0, "s" },
		})
		local hit = math.max(0, -up) / 0.3
		add(p, "LeftArm", 150 * math.max(0, up) * pw - 20 * hit * pw)
		add(p, "RightArm", 150 * math.max(0, up) * pw - 20 * hit * pw)
		add(p, "Hips", 0, 0, 0, Vector3.new(0, -k * 0.35 * hit * pw, 0))
		add(p, "LeftUpLeg", 25 * hit * pw)
		add(p, "RightUpLeg", 25 * hit * pw)
		add(p, "LeftLeg", -40 * hit * pw)
		add(p, "RightLeg", -40 * hit * pw)
		add(p, "Spine1", -12 * hit * pw + 6 * math.max(0, up))
	elseif kind == "wave" then -- biped: right arm up, forearm waves three times
		local e = env(u, a)
		add(p, "RightArm", 0, 0, 130 * e * pw)
		add(p, "RightForeArm", 0, 0, (20 + 25 * S(u * 12)) * e * pw)
		add(p, "Neck", 0, -10 * e, 6 * e)
	elseif kind == "nod" then -- proud slow nod, chest out
		local e = env(u, a)
		add(p, "Spine3", 8 * e * pw)
		add(p, "Neck", -20 * e * S(u * 6, 0.25) * pw * 0.5 + 6 * e)
		add(p, "Head", -12 * e * math.max(0, S(u * 6)) * pw)
	end
end

-- Crab (custom template): Shell (root) > Head, Left|RightArm > Claw, Left|RightLeg1..3 > Leg<n>Lower. Legs splay
-- sideways: a forward swing is a yaw (Y), a lift raises the tip (-Z on the left side, +Z on the right).
local function crabStyle(o: Opts): Style
	local step = o.step or 18
	return {
		cycle = 0.5,
		idle = 4,
		idlePose = function(t: number, k: number): Pose
			local u = t % 1
			local p: Pose = {}
			add(p, "Shell", 1.5 * S(t * 2), 0, 0, Vector3.new(0, k * 0.04 * S(t * 2), 0))
			add(p, "Head", 0, keyed(u, LOOK) * 0.6, 0)
			-- signature: claws up, three snaps, a side shuffle
			local e = env(u, o.beatAt or 0.6)
			local snap = e * math.max(0, S(u * 18))
			for _, side in { "Left", "Right" } do
				local sg = if side == "Left" then -1 else 1
				add(p, side .. "Arm", 35 * e, 0, sg * 30 * e)
				add(p, side .. "Claw", -30 * snap, 0, 0)
			end
			add(p, "Shell", 0, 0, 6 * e * S(u * 9), Vector3.new(k * 0.25 * e * S(u * 9), 0, 0))
			return p
		end,
		walkPose = function(t: number, k: number): Pose
			local p: Pose = {}
			add(p, "Shell", 0, 3 * S(t), 2 * S(t * 2), Vector3.new(0, k * 0.04 * math.abs(S(t)), 0))
			for i = 1, 3 do
				for _, side in { "Left", "Right" } do
					local sg = if side == "Left" then -1 else 1
					-- tripod gait: legs 1 and 3 of one side move with leg 2 of the other
					local ph = if (i % 2 == 1) == (side == "Left") then 0 else 0.5
					local s, c = S(t, ph), S(t, ph + 0.25)
					add(p, side .. "Leg" .. i, 0, sg * step * s, -sg * 20 * math.max(0, c))
					add(p, side .. "Leg" .. i .. "Lower", 0, 0, sg * 12 * math.max(0, c))
				end
			end
			add(p, "LeftArm", 6 * S(t), 0, -10)
			add(p, "RightArm", -6 * S(t), 0, 10)
			return p
		end,
	}
end

-- Snail (custom template): Hips > Spine > Spine1 (> Shell) > Spine2 > Neck > Head > Left|RightEyeStalk. No legs: the
-- walk is a slow glide with a wave running along the foot; the idle beat peeks the head out and wiggles the stalks.
local function snailStyle(o: Opts): Style
	return {
		cycle = 1.1,
		idle = 4,
		idlePose = function(t: number, k: number): Pose
			local u = t % 1
			local p: Pose = {}
			add(p, "Spine1", 1.5 * S(t * 2))
			add(p, "Neck", 3 * S(t * 2, 0.2), keyed(u, LOOK), 0)
			local e = env(u, o.beatAt or 0.6)
			add(p, "Neck", -12 * e, 0, 0, Vector3.new(0, 0, -k * 0.25 * e))
			add(p, "LeftEyeStalk", 10 * S(t * 3), 0, -15 * e * S(u * 14))
			add(p, "RightEyeStalk", 10 * S(t * 3, 0.3), 0, 15 * e * S(u * 14, 0.2))
			add(p, "Shell", 0, 0, 3 * e * S(u * 10))
			return p
		end,
		walkPose = function(t: number, k: number): Pose
			local p: Pose = {}
			add(p, "Hips", 0, 0, 0, Vector3.new(0, 0, k * 0.05 * S(t)))
			add(p, "Spine", 4 * S(t), 0, 0)
			add(p, "Spine1", -4 * S(t, 0.15), 0, 0)
			add(p, "Spine2", 4 * S(t, 0.3), 0, 0)
			add(p, "Neck", -3 * S(t, 0.45), 4 * S(t * 0.5), 0)
			add(p, "LeftEyeStalk", 6 * S(t, 0.5))
			add(p, "RightEyeStalk", 6 * S(t, 0.6))
			return p
		end,
	}
end

local function makeStyle(o: Opts): Style
	local step = o.step or 24
	local knee = o.knee or 22
	local bounce = o.bounce or 0.05
	local tailAmp = o.tail or 10
	local wb: string? = if o.wings then (o.wingBone or "Arm") else nil
	local waddle = o.gait == "waddle"
	return {
		cycle = if waddle then 0.75 else 0.62,
		idle = 4,
		idlePose = function(t: number, k: number): Pose
			local u = t % 1
			local b = t * 2
			local p: Pose = {}
			add(p, "Spine1", 1.5 * S(b))
			add(p, "Spine3", -1.2 * S(b, 0.1))
			add(p, "Neck", 2 * S(b, 0.2), keyed(u, LOOK), 0)
			add(p, "Head", 2 * S(t * 1.5), 0, 3 * S(t * 1.5, 0.3))
			if wb then
				wingsUp(p, wb, 4 * S(b, 0.3))
			end
			tailWave(p, t, tailAmp, 3)
			if o.beat then
				beat(p, o.beat, u, k, o.beatAt or 0.6, o.power or 1, wb)
			end
			return p
		end,
		walkPose = function(t: number, k: number): Pose
			local s, c = S(t), S(t, 0.25)
			local p: Pose = {}
			local liftA, liftB = math.max(0, c), math.max(0, -c)
			add(p, "Hips", 0, 3 * s, (if waddle then 7 else 2) * s, Vector3.new(0, k * bounce * math.abs(s), 0))
			add(p, "Spine2", 0, -2 * s, 0)
			add(p, "Neck", 3 * math.abs(s) - 2, -3 * s, 0)
			add(p, "Head", -2 * math.abs(s))
			if waddle then
				add(p, "LeftUpLeg", step * s)
				add(p, "LeftLeg", -knee * liftA)
				add(p, "RightUpLeg", -step * s)
				add(p, "RightLeg", -knee * liftB)
				if wb then
					wingsUp(p, wb, 18 + 6 * S(t * 2))
				end
				if wb ~= "Arm" then -- real arms swing against the legs
					add(p, "LeftArm", -(o.armSwing or 14) * s)
					add(p, "RightArm", (o.armSwing or 14) * s)
					add(p, "LeftForeArm", -10)
					add(p, "RightForeArm", -10)
				end
			else
				-- diagonal pairs: front-right + back-left, front-left + back-right
				add(p, "RightArm", step * s)
				add(p, "RightForeArm", -knee * liftA)
				add(p, "LeftUpLeg", step * s)
				add(p, "LeftLeg", -knee * liftA)
				add(p, "LeftArm", -step * s)
				add(p, "LeftForeArm", -knee * liftB)
				add(p, "RightUpLeg", -step * s)
				add(p, "RightLeg", -knee * liftB)
				if wb == "Wing" then
					wingsUp(p, wb, 12 + 5 * S(t * 2))
				end
			end
			tailWave(p, t, tailAmp * 1.3, 1, 4)
			return p
		end,
	}
end

-- Zone 7 Candy Cane Canyon .. zone 12 Celestial Aurora
local PETS: { [string]: Opts } = {
	-- 7 Candy Cane Canyon
	PeppermintPig = { step = 26, bounce = 0.06, tail = 16, beat = "wiggle" },
	GumdropGecko = { step = 30, knee = 18, bounce = 0.03, tail = 18, beat = "nod" },
	LollipopLlama = { step = 22, bounce = 0.06, tail = 12, beat = "hop", power = 0.8 },
	FrostingFlamingo = { gait = "waddle", wings = true, step = 26, tail = 6, beat = "flap" },
	ToffeeTiger = { step = 26, tail = 14, beat = "roar" },
	CupcakeRhino = { step = 20, knee = 16, bounce = 0.04, tail = 10, beat = "stomp", power = 1.2 },
	SugarDragon = { wings = true, wingBone = "Wing", step = 24, tail = 16, beat = "roar" },
	DonutDino = { gait = "waddle", step = 24, armSwing = 8, tail = 12, beat = "roar" },
	-- 8 Frostfire Volcano
	MagmaMole = { gait = "waddle", step = 22, beat = "flex" },
	ObsidianArmadillo = { step = 22, knee = 16, bounce = 0.03, tail = 10, beat = "shake" },
	FrostfireSalamander = { step = 30, knee = 18, bounce = 0.03, tail = 20, beat = "wiggle" },
	BlazeLynx = { step = 26, tail = 14, beat = "bow" },
	VolcanoTortoise = { step = 16, knee = 12, bounce = 0.03, tail = 6, beat = "stomp" },
	MagmaRam = { step = 24, tail = 8, beat = "rear", power = 0.8 },
	FrostfireGolem = { gait = "waddle", step = 20, armSwing = 16, beat = "slam" },
	LavaLampGiraffe = { step = 20, knee = 18, tail = 10, beat = "nod" },
	-- 9 Sunken Ice Reef
	BubbleCrab = { gait = "crab", step = 18 },
	ShipwreckCrab = { gait = "crab", step = 14 },
	IcicleSeahorse = { step = 22, tail = 16, beat = "hop" },
	CoralAxolotl = { step = 28, knee = 16, bounce = 0.03, tail = 18, beat = "wiggle" },
	AnglerPup = { step = 26, tail = 14, beat = "bow" },
	AuroraManta = { wings = true, wingBone = "Wing", step = 20, tail = 14, beat = "flap" },
	SubmarineSeal = { step = 18, knee = 12, tail = 10, beat = "nod" },
	AbyssLeviathan = { step = 22, tail = 20, beat = "roar" },
	-- 10 Crystal Citadel
	KnightHamster = { step = 26, bounce = 0.06, tail = 6, beat = "hop" },
	JesterFerret = { step = 28, tail = 16, beat = "spin" },
	PrismPeacock = { step = 22, tail = 8, beat = "nod" },
	CastleSnail = { gait = "snail" },
	IceKnightBear = { gait = "waddle", step = 20, armSwing = 14, beat = "slam" },
	CrownLion = { step = 24, tail = 14, beat = "roar" },
	QueenWyvern = { wings = true, wingBone = "Wing", step = 24, tail = 16, beat = "roar" },
	CastleElephant = { step = 18, knee = 14, bounce = 0.03, tail = 8, beat = "stomp" },
	-- 11 Starfall Tundra
	AstroPug = { step = 26, bounce = 0.06, tail = 10, beat = "hop" },
	MeteorBoar = { step = 22, tail = 10, beat = "stomp" },
	NebulaLynx = { step = 26, tail = 14, beat = "bow" },
	UfoFrog = { gait = "waddle", step = 22, armSwing = 12, beat = "spin" },
	RocketTortoise = { step = 16, knee = 12, bounce = 0.03, tail = 6, beat = "hop", power = 0.7 },
	GalaxyWolf = { step = 26, tail = 16, beat = "roar" },
	StarforgeGolem = { gait = "waddle", step = 20, armSwing = 16, beat = "slam" },
	MoonMammoth = { step = 18, knee = 14, bounce = 0.03, tail = 8, beat = "stomp" },
	-- 12 Celestial Aurora
	HaloPup = { step = 26, bounce = 0.06, tail = 14, beat = "hop" },
	CloudSheep = { step = 22, bounce = 0.05, tail = 8, beat = "wiggle" },
	SeraphCat = { step = 26, tail = 16, beat = "bow" },
	CelestialUnicorn = { step = 24, tail = 14, beat = "rear" },
	SunLion = { step = 24, tail = 14, beat = "roar" },
	-- its low tail feathers are skinned to the legs: tiny steps so the tail does not stretch
	AuroraPhoenix = {
		gait = "waddle",
		wings = true,
		wingBone = "Wing",
		step = 8,
		knee = 6,
		bounce = 0.08,
		tail = 10,
		beat = "flap",
	},
	DivineGriffin = { wings = true, wingBone = "Wing", step = 24, tail = 14, beat = "rear" },
	SkyKingdomTurtle = { step = 14, knee = 10, bounce = 0.02, tail = 6, beat = "nod" },
}

local Skinned: { [string]: Style } = {}
for name, o in PETS do
	Skinned[name] = if o.gait == "crab" then crabStyle(o) elseif o.gait == "snail" then snailStyle(o) else makeStyle(o)
end
return Skinned
