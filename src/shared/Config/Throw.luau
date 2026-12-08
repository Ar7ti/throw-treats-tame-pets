--!strict
-- Spin-throw: a vertical meter, a marker slides up and down; one tap throws with the
-- power where it stopped. The server accepts the meter value only inside a window checked against its own clock
-- and computes distance = f(player power, meter value, treat):
-- level = 1 + ln(1 + power / LevelPower) / LevelGrowth (the doc's "power level"; Power = saved stat;
-- each level costs LevelGrowth more power than the last, ~x1.11)
-- meterFactor = MeterFloor + (1 - MeterFloor) * meter (meter in [0, 1])
-- distance = (BaseDistance + StudsPerLevel * level) * meterFactor * band.Multiplier (past StretchFrom the
-- rest x StretchFactor: zones 7-12)
-- * treat.DistanceMultiplier (clamped to MaxDistance)
-- A "normal throw" = meterFactor * band = 1.0 (the GREAT edge, meter 0.75) with the free treat: then distance =
-- 30 + 5 * level, so the §3 power levels 28 / 62 / 96 / 130 / 165 land at 170 / 340 / 510 / 680 / 855 studs, the
-- zone starts (tests/Throw.spec.luau pins it). PERFECT (x1.5) reaches a zone ~1/3 of the levels earlier.
-- Bands are checked from the top: meter >= band.From gets that band's label and "X..." multiplier.

local Throw = {}

Throw.Meter = {
	CycleSeconds = 1.7, -- one full bottom -> top -> bottom sweep
	Easing = "Bounce", -- ): NO stop at the top (instant turn, hard to hit PERFECT), a short
	-- dwell at the bottom; a bit quicker up than down. position = v ^ Power, v = linear ramp 0 -> 1 -> 0
	RiseShare = 0.45, -- share of the cycle spent going up
	Power = 1.8, -- > 1: slow near the bottom, fastest at the top
}

-- Meter artwork: neutral glass around one continuous pearlescent fill.
Throw.MeterLook = {
	-- a light white-rimmed tube with one smooth gradient (top = strong, bottom = weak).
	Rim = 10, -- white rim width (reference px)
	Dividers = 7, -- the tube is cut into this many equal parts by thin lines
	Outline = "#14213D",
	LiquidColors = { "#6FE24A", "#B9EC3A", "#FFE23C", "#FFB327", "#FF7A22" },
	ShimmerSeconds = 4,
	ShimmerOffset = 0.06,
}

-- stylua: ignore
Throw.Bands = {
	{ Id = "Perfect", Label = "PERFECT!", From = 0.92, Multiplier = 1.5, Color = "#FFD84A" },
	{ Id = "Great", Label = "GREAT!", From = 0.75, Multiplier = 1.2, Color = "#7CF57A" },
	{ Id = "Normal", Label = "", From = 0, Multiplier = 1.0, Color = "#FFFFFF" },
}

-- SUPER PERFECT: a very narrow band at the exact
-- centre of the PERFECT window = the top of the spin ring (meter >= From; PERFECT is >= Bands[1].From). The server
-- decides it from the validated meter value (Logic/SuperThrow.Is on Logic/Meter.Validate's result), never from a
-- client claim. Outcome: the throw flies DistanceShare farther (at most ExtraMaxStuds, about one zone, so the far
-- zones' stretch does not turn it into a jump over two) and x2 pet luck that SHARES the golden snowflake's single x2
-- (Snowflakes.MaxStack): a SUPER through a golden snowflake is still x2, never x4 (tests/Throw.spec free luck stack).
-- With Bounce easing the marker is fastest at the top: From 0.965 is ~33 ms of each lap (PERFECT ~77 ms), a ring
-- window of +-6.3 degrees (PERFECT +-14.4). The forced PERFECT of the first throw is not SUPER (FirstThrow = false).
Throw.Super = {
	From = 0.965,
	DistanceShare = 0.2,
	ExtraMaxStuds = 260,
	LuckMultiplier = 2,
	FirstThrow = false,
	Label = "SUPER PERFECT!",
	Color = "#FFE14D",
	Stroke = "#6A3C00",
	Glow = "#FFF7C9", -- the SUPER arc on the spin ring + the flash
	-- client look (presentation only; ReducedMotion: no flash, no sparkles, no pulse; the text, trail and sound stay)
	Sound = "RevealRare", -- Roblox_UI_Tonal_Stinger, played when the server's launch says Super
	StarSound = "StarDing",
	Flash = { Seconds = 0.5, Transparency = 0.3 }, -- gold screen flash on the server-confirmed SUPER
	TextSeconds = 1.6, -- the big word stays this long after the treat leaves the hand, then fades over FadeSeconds
	FadeSeconds = 0.4,
	Trail = { Lifetime = 0.9, Width = 3.2, Colors = { "#FFF7C9", "#FFD84A", "#FF9F1A" }, Sparkles = 22 },
	WindowThickness = 32, -- px of the SUPER arc on the spin ring (drawn over PERFECT); the "Meter" input's tube
	-- shows the same band as a gold cap at its top
}

-- Bonus distance (SUPER PERFECT, sky booster rings; 2026-11-27): progress to a new zone stays earned by power and the
-- meter. A bonus pushes the treat farther inside the zone the throw reaches without it, up to EdgeStuds before that
-- zone's end (the open last zone: the lane end), so it adds meters and distance luck (Throw.DistanceLuck) but never
-- skips zone pacing (tests/Pacing.spec: with StayInZone = false a 20% bonus on ~1 throw in 6 put zone 5 at ~40 min
-- instead of ~135). Logic/ThrowMath.BonusLimit.
Throw.Bonus = { StayInZone = true, EdgeStuds = 3 }

Throw.Distance = {
	BaseDistance = 30,
	StudsPerLevel = 5,
	MeterFloor = 0.35,
	-- zones 7-12: the lane now runs to Frost Giant Ruins (2382) and a bit past it (was 1030)
	MaxDistance = 2600,
	-- Zones 7-12: the part of a throw past StretchFrom studs flies StretchFactor times farther
	-- (Logic/ThrowMath.Distance). After Santa's Village the pacing sim player gains only ~1.5 throw levels an hour
	-- (~15 studs), so without it Frost Giant Ruins (2382) would need level ~214 (~5e7 x the power). StretchFrom = a
	-- normal throw at Santa's Village's PowerLevel (~859): every throw that lands in zones 1-6 flies as before.
	StretchFrom = 860,
	StretchFactor = 5.5,
}

-- Power (treadmill steps, packs, rewards) -> level. Tuned with the Lune pacing simulation (tests/pacing/).
Throw.Level = {
	LevelPower = 200,
	LevelGrowth = 0.125,
}

-- Server-side validation window: the client asks to start (the server stamps its own clock), then sends the
-- meter value; the server recomputes the meter phase at receive time and compares.
Throw.Accept = {
	MinHoldSeconds = 0.15, -- faster than this after start = rejected
	MaxHoldSeconds = 60, -- the cutscene waits for the tap; open longer than this = expired
	PhaseTolerance = 0.12, -- a value moved more than this into the reachable range is reported as Clamped
	MaxLatencySeconds = 0.4, -- the client's tap may be this much older than the server's receive time
	SampleSteps = 40, -- server samples the latency window this finely to find the reachable meter values
}

-- Where a throw may start (Map.ThrowOrigin contract): along = offset . LookVector, lateral = offset . RightVector.
Throw.Start = {
	MaxAlongStuds = 14, -- |along| from the throw line
	LaneMargin = 8, -- lateral must stay inside the lane width (ThrowOrigin.Size.X / 2) minus this
	LaunchHeight = 4, -- treat leaves this far above the throw line
	-- "when 2 players throw they stack inside each other": the cutscene put every thrower on the
	-- line centre. Each thrower now gets their own spot along the line (RightVector studs) by their plot index (unique
	-- per server, max 5 players); Logic/ThrowSlots. The throw distance is measured along the LookVector only.
	SlotOffsets = { 0, -12, 12, -24, 24 },
}

Throw.Flight = {
	MinSeconds = 2.2, -- the treat flies slower, the player watches the zones go by
	MaxSeconds = 6,
	SecondsPerStud = 1 / 300, -- flight time = clamp(MinSeconds + distance * this, MinSeconds, MaxSeconds)
	ApexRatio = 0.07, -- apex height = min(distance * ApexRatio, ApexMax); flies far, not up
	ApexMax = 40,
}

-- Per-player remote caps (Net.Connect/Handle 3rd argument).
Throw.RequestsPerSecond = { Start = 3, Release = 4 }

Throw.CooldownSeconds = 1.5 -- after landing, before the next throw may start
Throw.RevealSeconds = 3 -- reveal cutscene length (pet appears at the landing spot, card on screen)
Throw.CardSeconds = 5 -- the reveal card closes by itself after this (or on tap)
Throw.RevealPetSeconds = 6 -- the revealed pet stays at the landing spot this long, then is removed
-- If ThrowRevealed never arrives, the thrower's client gives the camera and controls back this long after the
-- flight ends (Logic/ThrowPayload.RevealDeadline). The server fires the reveal at the landing, so this only covers
-- a lost remote or a failed grant.
Throw.RevealTimeoutMargin = 6 -- covers the client spin + landing beam before the reveal

-- Client camera while the treat flies (studs behind / above the treat).
Throw.Camera = {
	FollowBack = 28,
	FollowUp = 14,
	RevealDistance = 22,
	RevealHeight = 9,
}

-- Throw-power input: "Meter" = the approved vertical meter (tap to throw), "Spin" = hold
-- to spin the treat overhead, release to throw (a glowing ring with a spark, Screens/Throw/_SpinRing). Both send the
-- SAME value: Logic/Meter.At(seconds since the server opened the throw), so the server, Bands, "+N" and distances are
-- identical; the ring only draws that value (Logic/SpinRing: spark in the top window <=> Meter.Band is PERFECT / GREAT).
-- Switching back to "Meter" restores exactly the meter behaviour.
Throw.Input = "Spin"

-- Client spin-throw (look + client input only; Throw.Input = "Spin").
Throw.Spin = {
	TurnsPerSecond = 1.2,
	ArmSwingSeconds = 0.25,
	MinHoldSeconds = 0.2, -- a release sooner than this after the press is a tap: the spin stops, nothing is thrown
	Ring = {
		RadiusShare = 0.24, -- ring radius = this share of the screen height (px), so a 667x330 phone gets 66 px
		MinRadius = 56, -- px
		LiftStuds = 1.5, -- ring centre = the avatar's root + this (screen position of the character)
		Thickness = 12, -- px of the base ring
		WindowThickness = 24, -- px of the GREAT / PERFECT arcs
		SegmentDegrees = 4, -- the arcs are drawn from short tangential segments this long
		SparkSize = 42, -- px
		Trail = 7, -- ghost sparks behind the spark
		TrailSeconds = 0.022, -- time between two ghosts (they follow the real angle, so they bunch where it is slow)
		Cold = "#7FD8FF", -- ring + spark colour at meter 0
		Hot = "#FF6A2E", -- at meter 1 (the spark and ring heat up with power)
		Idle = "#FFFFFF",
		-- the owner's ring PNG (AssetsIds/Ui.SpinRing): the band's centre line sits at this share of the image half-size,
		-- so the image is drawn 1 / ArtBand times the ring's diameter and the arcs ride on the glass
		ArtBand = 0.834, -- the ring before the press (spark hidden)
		FrozenSeconds = 0.6, -- the ring stays this long after the release, spark frozen in its band colour
		FadeSeconds = 0.25,
	},
	Orbit = {
		HeightStuds = 3.4, -- the treat circles this far above the root (overhead, like a sling)
		RadiusStuds = 2.2,
		TrailLifetime = 0.25,
	},
	-- band-coloured screen flash on a PERFECT / GREAT release (not with ReducedMotion)
	Flash = { Seconds = 0.35, Transparency = 0.45 },
	Sounds = {
		Whoosh = "ThrowWhoosh", -- one whoosh per lap (the spark passes the bottom), a little higher each lap
		PitchStart = 0.8,
		PitchStep = 0.12,
		PitchMax = 1.6,
		Volume = 0.8,
		Perfect = "StarDing", -- played on a PERFECT release
	},
	Hint = {
		Throws = math.huge, -- always the full "HOLD ..." hint (players did not know to hold)
		Text = {
			Keyboard = "HOLD LEFT MOUSE or SPACE to spin, RELEASE to throw!",
			Touch = "HOLD your finger on the screen to spin, RELEASE to throw!",
			Gamepad = "HOLD A or R2 to spin, RELEASE to throw!",
		},
		Short = "HOLD & RELEASE!",
	},
}
Throw.FirstThrowPerfect = true -- GDD §5: the first throw is always PERFECT + through a golden snowflake

-- Luck grows with the distance flown (the "X LUCK" counter on top always goes up during the
-- flight). luck = treat luck x snowflake luck x DistanceLuck; DistanceLuck = min(1 + distance / StudsPerX, Max)
-- (past FarFrom: + (distance - FarFrom) / FarStudsPerX instead).
-- Balance knob: StudsPerX = math.huge turns it off. Rerun the pacing sim after changing it.
-- Economy v2: was { 500, 3 } (x2 in Ice Caves, x2.7 in Santa's Village); with the treat luck and
-- a golden snowflake that put ~x30 on the far zones and their top pets dropped before the commons. Still rises the
-- whole flight, now to x1.5 at Santa's Village.
-- Zones 7-12: Max 1.5 capped it at 850
-- studs. Past FarFrom it keeps rising, slower (FarStudsPerX), to Max x2 at the end of the lane (2600), so the X counts
-- up the whole flight and the free luck stack stays <= x25 (tests/Throw.spec); zones 1-6 exactly as before.
Throw.DistanceLuck = { StudsPerX = 1700, FarFrom = 850, FarStudsPerX = 3500, Max = 2 }

-- Client cutscene (presentation only, owner redesign 2026-11-21 from the reference screens).
Throw.Cutscene = {
	MeterBack = 10, -- camera behind the avatar while the meter runs (studs)
	MeterUp = 3.6,
	MeterSide = 3.2, -- to the right, so the avatar sits left of the meter
	SwayStuds = 0.45, -- slow camera sway
	CameraLerp = 7,
	SpinSeconds = 0.55, -- quick spin after the tap
	SpinTurns = 2,
	SpeedLinesAfter = 0.5, -- speed lines stay this long after the spin
	FollowBack = 26, -- flight camera
	FollowUp = 12,
	BeamSeconds = 1.3, -- light beam at the landing before the pet appears
	RevealBack = 9,
	RevealSide = 5,
	RevealUp = 2.5,
	PopSeconds = 0.45,
	RevealMinSeconds = 0.7, -- taps before this do not close the reveal
	RevealAutoClose = 12,
	StepBackStuds = 18, -- after the reveal the avatar steps back off the line (stepping on again starts a throw)
	FadeSeconds = 0.22, -- black fade while the avatar is placed on the centre of the line
	WindupSeconds = 0.55, -- throw: wind-up with the treat behind the head
	SwingSeconds = 0.17, -- fast swing, the treat leaves the hand at its end
	FollowSeconds = 0.45, -- follow-through
	ReturnSeconds = 0.35,
	LandPause = 0.45, -- treat on the ground (snow puff + bounce) before it pops into the gift box
	GuessSeconds = 2.6, -- after the pet is out: the name letters open one by one (random order), "1 in N" counts up
	LuckyFrom = 20, -- "LUCKY!" burst when the pet was 1 in this or rarer
	ReleaseAt = 1.05, -- R15_TreatThrow: seconds from the tap to its Release marker (the treat leaves the hand)
	OrbitRadius = 9, -- camera circles the avatar during the throw animation
}

-- Gift reveal v2: the treat lands (snow puff,
-- a small bounce, the land sound) -> [v2: a black fade; v3: the gift drops in] -> the box shakes (rarer = more shakes and a longer build-up, each
-- one stronger) while light leaks from its seams in the rarity colour (Rainbow cycles hues) -> the lid pops off with
-- a burst of snow + confetti and a short zoom pulse -> the pet rises out of the box and hops to its spot, idling ->
-- THEN the HUD opens the name letter by letter with "1 in N" (Cutscene.GuessSeconds, unchanged) -> Reveal. A tap
-- skips straight to the end state (pet out, Reveal). Presentation only. Land -> pet out = Logic/GiftReveal.Total
-- (v3: ~2.5 s for Common..Rare, at most 4.5 s for every rarity incl. the Rainbow TopShake; tests/GiftRevealPopOut.spec). Model: ReplicatedStorage.Assets.Reveal.Gift (tools/build/RevealGift.luau).
-- ReducedMotion: no shaking, flying, rising or zoom; fades, light and sounds stay.
Throw.Gift = {
	BounceStuds = 1.2, -- default hop of the treat on the snow (then a smaller one); Landing.Bounce sets it by grade
	BounceSeconds = 0.4,
	-- v3 pop-out: no black cut any more. The camera glides
	-- from the flight to the landing while the gift DROPS from the sky onto the treat (Drop), hits the snow with a
	-- squash-and-spring (Impact), shakes (Shakes), squashes down once more (Anticipation), [Flash tiers: freezes
	-- white-hot for ExtraBeat], then POPS: lid off, ribbon snaps, the four walls flop open flat (Unfold) and the pet
	-- shoots out in an arc, growing past full size (PopOut), lands on the open box with a squash bounce (LandSquash)
	-- and does its signature beat (a happy hop with a spin, Signature) while the HUD name reveal starts.
	Drop = { Seconds = 0.3, From = 14, Turns = 0.25 }, -- studs it falls from, quarter turn while falling
	Impact = { Seconds = 0.24, Squash = 0.3 }, -- squash-and-spring of the box when it lands
	Anticipation = { Seconds = 0.2, Squash = 0.26 }, -- the last squash down right before the pop
	ExtraBeat = 0.4, -- Flash tiers (Mythic, Secret, Rainbow): the box freezes white-hot this long, then the flash
	PopOut = { Seconds = 0.55, Apex = 4, StartScale = 0.3, Overshoot = 1.15, Share = 0.7 },
	LandSquash = { Seconds = 0.35, Amount = 0.12 }, -- uniform scale dip-and-overshoot when the pet lands
	Signature = { Seconds = 0.6, HopOfHeight = 0.22, HopMax = 6, Turns = 1 }, -- hop = HopOfHeight x pet height
	-- the walls flop open to OpenDegrees (petals leaning out, not a flat floor mat), then the open box fades away
	-- FadeAfterLand s after the pet lands (FadeSeconds long) so the pet is the hero of the shot (fix round 2026-11-26)
	Unfold = { Seconds = 0.3, OpenDegrees = 62, FadeAfterLand = 0.2, FadeSeconds = 0.4, Thickness = 0.3 },
	-- Giants (pet taller than From studs): the gift is scaled up to BoxOfHeight x the pet's height so the box the
	-- giant comes out of stays readable in the far shot; from the anticipation on the camera pulls back to the final
	-- shot with PullLerp (1/s, slower than Frame.Lerp) in one continuous move instead of a jump behind the flash.
	Giant = { From = 40, BoxOfHeight = 0.14, PullLerp = 3.5 },
	-- Camera (Logic/GiftReveal.FrameDistance): the box (with its bow) or the pet fills Fill of the screen height;
	-- the shot looks back up the lane from Up / Side of the distance and glides there at Lerp (1/s). Giant pets (Size 45-70, up to ~400 studs
	-- tall) are framed by their VisibleHeight: the camera pulls back while the pet grows out of the box.
	-- FocusAt = the height (share of the framed thing) the camera aims at: > 0.5 keeps its head clear of the banner.
	-- A shot farther than HazeFrom studs (giants) lowers the local Atmosphere density / haze to HazeKeep while the
	-- reveal runs (put back after), so the giant is not washed out by the distance haze.
	-- stylua: ignore
	Frame = {
		Fill = 0.5, BoxFill = 0.42, MinStuds = 4, Up = 0.32, Side = 0.3, PushIn = 0.12, Lerp = 6, FocusAt = 0.62,
		HazeFrom = 120, HazeKeep = 0.15, HazeFadeSeconds = 0.6,
	},
	-- Reveal tiers by rarity rank (first MinRank <= rank; the TopMutation gets TopTier). Rays = light rays turning
	-- behind the pet in the rarity colour (0 = none); Punch = camera kick (Punch) + the reveal sting; Flash = a white
	-- screen flash at the pop and the white-hot ExtraBeat; Aura = a ring bursting over the snow + a ring that stays
	-- turning round the pet's feet. Stars = a star / sparkle burst round the pet at the pop (ParticleEmitter:Emit count);
-- Vignette = the screen edges tinted in a dark rarity colour while the pet is shown (Vignette below).
	-- stylua: ignore
	Tiers = {
		{ MinRank = 6, Id = "Legend", Rays = 16, Punch = true, Flash = true, Aura = true, Stars = 45, Vignette = true }, -- Mythic, Secret
		{ MinRank = 3, Id = "Rare", Rays = 10, Punch = true, Flash = false, Aura = false, Stars = 25, Vignette = true }, -- Rare, Epic, Legendary
		{ MinRank = 1, Id = "Plain", Rays = 0, Punch = false, Flash = false, Aura = false, Stars = 0, Vignette = false }, -- Common, Uncommon
	},
	TopTier = {
		MinRank = 1,
		Id = "Top",
		Rays = 18,
		Punch = true,
		Flash = true,
		Aura = true,
		Stars = 55,
		Vignette = true,
	}, -- the TopMutation
	-- Rays: Alpha = transparency at the ray's base (0 = solid); Backdrop = share of the rays' size of a disc in the
	-- rarity colour darkened by BackdropDark behind them (transparency BackdropAlpha), so the rays read on white snow.
	-- stylua: ignore
	Rays = {
		Max = 18, OfHeight = 2.6, MinStuds = 12, Width = 0.12, TurnDegrees = 40, Alpha = 0, Seconds = 0.35,
		Backdrop = 0.78, BackdropDark = 0.45, BackdropAlpha = 0.3,
	},
	-- screen edges tinted in the rarity colour darkened by Dark (transparency Alpha at the very edge), Depth = share
	-- of the screen each edge band covers, fading in over Seconds
	Vignette = { Dark = 0.55, Alpha = 0.3, Depth = 0.22, Seconds = 0.35 },
	Punch = { Fov = 9, Seconds = 0.4, ShakeStuds = 0.45, ShakeSeconds = 0.45, ShakeHz = 15 },
	-- white screen flash at the pop: short and capped (Peak alpha) so the lid and walls are seen flying off
	Flash = { In = 0.04, Out = 0.22, Peak = 0.45 },
	-- Flash tiers' white-hot beat: the box stays opaque, a Highlight in the rarity colour fills up to FillPeak
	WhiteHot = { FillPeak = 0.35 },
	Aura = { Seconds = 0.7, OfFootprint = 3, MinStuds = 10, Segments = 20, Height = 0.25, TurnDegrees = 60 },
	Scale = 1, -- gift model scale (the placeholder box is 4 x 3.2 x 4 studs, lid 4.6 x 1 x 4.6)
	-- Shakes by rarity rank (Config/Rarities.Order): the first entry whose MinRank <= rank wins; a TopMutation pet
	-- always gets the first entry. Count shakes over BuildSeconds, the gaps shrinking (ShakeEase), each stronger.
	-- rarer = longer build-up, more shakes, more coloured light beams (Beams) and sparks
	-- (Sparks = particles per second at full glow) around the box; Epic < Legendary < Mythic < Rainbow (TopShake),
	-- every step strictly bigger (tests/GiftReveal.spec.luau).
	-- stylua: ignore
	Shakes = {
		{ MinRank = 6, Count = 6, BuildSeconds = 2.2, Beams = 6, Sparks = 40 }, -- Mythic, Secret
		{ MinRank = 5, Count = 5, BuildSeconds = 1.8, Beams = 4, Sparks = 25 }, -- Legendary
		{ MinRank = 4, Count = 4, BuildSeconds = 1.4, Beams = 2, Sparks = 12 }, -- Epic
		{ MinRank = 3, Count = 3, BuildSeconds = 1.1, Beams = 0, Sparks = 0 }, -- Rare
		{ MinRank = 1, Count = 2, BuildSeconds = 0.9, Beams = 0, Sparks = 0 }, -- Common, Uncommon
	},
	TopShake = { MinRank = 1, Count = 7, BuildSeconds = 2.35, Beams = 8, Sparks = 60 }, -- the TopMutation (Rainbow)
	TopMutation = "Rainbow",
	-- How the box moves while it shakes. Pets under VariantsBelowRank get one of Variants at random (Tilt = side
	-- tilts, Hop = bigger hops, Twist = turns left / right); rarer pets always get RareVariant (all of it).
	-- Each value multiplies ShakeDegrees (Tilt), the hop (Hop) or TwistDegrees (Twist).
	-- stylua: ignore
	Variants = {
		{ Id = "Tilt", Tilt = 1, Hop = 1, Twist = 0 },
		{ Id = "Hop", Tilt = 0.35, Hop = 2.6, Twist = 0 },
		{ Id = "Twist", Tilt = 0.4, Hop = 1, Twist = 1 },
	},
	VariantsBelowRank = 4, -- Common, Uncommon, Rare: a random variant; Epic and rarer: RareVariant
	RareVariant = { Id = "Rumble", Tilt = 1, Hop = 1.4, Twist = 0.5 },
	TwistDegrees = 22,
	-- Light beams rising from the box during the build-up (rule.Beams of them, capped by Max) in the glow colour,
	-- brighter with the seam light, slowly turning. Sparks: one ParticleEmitter on the box, rate capped by MaxRate.
	Beams = { Max = 8, Studs = 16, Width = 0.6, Lean = 18, TurnDegrees = 45, Transparency = 0.3 },
	Sparks = { MaxRate = 60, Lifetime = 0.9, Speed = 7 },
	-- A pet new to the player's Index (payload New, set by the server from data.Index before the grant) or a pet of
	-- FromRank and rarer (or the TopMutation) is celebrated at the pop: a slight camera shake (not under
	-- ReducedMotion), an extra star burst, a NEW! badge over a new pet and Sound.
	Celebrate = {
		FromRank = 5, -- Legendary and rarer
		ShakeStuds = 0.35,
		ShakeSeconds = 0.5,
		ShakeHz = 16,
		Stars = 35, -- ParticleEmitter:Emit count
		StarsSeconds = 1.6, -- the star anchor is destroyed after this
		Sound = "StarDing", -- a light sparkle on top of the reveal sting (two stings clashed)
		Badge = { Text = "NEW!", Width = 5, Height = 2.2, Above = 1.2, PopSeconds = 0.3 },
	},
	-- The treat hits the snow (WS4): snow burst + shockwave ring + bounce + sparkles in the treat's colour + thud
	-- (Config/Juice.ThrowSounds.Land). Everything grows with the treat's Grade (Config/Treats, 1..MaxGrade):
	-- value = Base + PerGrade * (grade - 1); counts are capped by MaxParticles. BigSound plays on top from BigFromGrade.
	Landing = {
		MaxGrade = 7, -- 7 = the Secret foods (task 04)
		Snow = { Base = 14, PerGrade = 5 }, -- snow particles
		Sparkles = { Base = 6, PerGrade = 6 }, -- sparkles in the treat's colour
		Ring = { Base = 7, PerGrade = 2 }, -- shockwave ring diameter (studs) at its end
		Bounce = { Base = 1.2, PerGrade = 0.15 }, -- studs of the treat's first hop
		Puffs = { Base = 8, PerGrade = 2 }, -- brick snow puffs flying out
		PuffRadius = { Base = 5, PerGrade = 0.6 },
		RingSeconds = 0.45,
		RingHeight = 0.2,
		RingSegments = 12, -- the ring is this many thin neon blocks in a circle
		Seconds = 1.6, -- the landing effect is destroyed after this
		MaxParticles = 60,
		BigFromGrade = 4,
		BigSound = "SnowThudBig",
	},
	ShakeSeconds = 0.26, -- one shake = ShakeWobbles quick tilts that die out
	ShakeWobbles = 2,
	ShakeDegrees = 15, -- peak tilt of the last shake; the first is ShakeSoftest of it
	ShakeSoftest = 0.35,
	ShakeHop = 0.5, -- studs the box hops on the last shake (earlier shakes hop less, by the same ramp)
	ShakeEase = 0.75, -- < 1: later shakes come faster
	-- Light leaking from the seam between the box and the lid (4 neon slits + one PointLight, brighter each shake).
	Glow = {
		-- stylua: ignore
		Colors = {
			Common = "#C9D1DC", Uncommon = "#6EE07A", Rare = "#3FA2FF", Epic = "#A94DFF",
			Legendary = "#FFC21A", Mythic = "#FF2A2A", Secret = "#FFFFFF",
		},
		HueSeconds = 1.1, -- Rainbow: one full hue turn
		SlitStuds = 0.35, -- height of the glowing seam
		Light = 2.5, -- PointLight brightness at full glow (above the lid; capped so the box never washes out)
		LightRange = 14,
	},
	OpenSeconds = 0.5, -- the lid flies off and the ribbon unties together, both fade
	RibbonFly = 3, -- studs the ribbon pieces fly out while they fade
	LidFly = 9, -- studs the lid flies up (and a little back) while it spins
	LidSpinTurns = 1,
	-- the pop: a short, sharp light ball in the rarity colour (BurstStuds x gift scale, starts BurstAlpha transparent)
	BurstStuds = 4.5,
	BurstSeconds = 0.2,
	BurstAlpha = 0.45,
	BurstLight = 4, -- PointLight brightness at the start of the burst
	BurstLinger = 1.8, -- s the burst holder (its confetti / snow particles) stays after the ball faded
	Confetti = 30, -- ParticleEmitter:Emit counts of the pop
	-- confetti PIECES: real little blocks in the rarity colours flying out and tumbling down, then fading
	-- (Size in studs x gift scale, Speed studs/s, Up = share of the speed upward, Gravity studs/s^2)
	-- stylua: ignore
	ConfettiPieces = { Count = 28, Size = { 0.6, 0.08, 0.36 }, Speed = 20, Up = 0.75, Gravity = 46, Seconds = 1.3 },
	Snow = 25,
	SkipAfter = 0.25, -- taps sooner than this after the gift appears do not skip
	-- HUD rarity banner (ThrowHud.RarityBanner): a pill under "1 in N" (Top / LuckyTop in 1080p canvas px); on a short
	-- canvas (height < ShortBelow px) it sits on the same row as "1 in N" so tall pets stay clear. The pet's name
	-- shows on it (Height grows to NameHeight) once the letters are spelled out. Special = dark gradient pills with a
	-- moving shine for the rarest results.
	-- stylua: ignore
	Banner = {
		SlideSeconds = 0.4, Top = 182, LuckyTop = 224, Width = 400, Height = 76, NameHeight = 100, ShortBelow = 900,
		RowGap = 16, OddsWidth = 460, OddsHeight = 110, OddsTop = 70, LuckyOddsTop = 112,
		Special = {
			Secret = { From = "#1A0F33", To = "#5A23A8", Text = "#FFFFFF", Shine = "#E9DCFF" },
			Mythic = { From = "#3A0610", To = "#C0142F", Text = "#FFD84A", Shine = "#FFE9A8" },
		},
	},
	-- names in AssetsIds/Sounds; Open plays only for a pet of rank >= OpenFromRank (or the TopMutation), on top of the
	-- rarity sting Config/Juice.ThrowSounds.Reveal
	Sounds = { Shake = "GiftShake", Pop = "PetPop", Open = "GiftOpen", OpenFromRank = 3 },
}

-- Character animations (made with the fwjelaa kit in Blender, tools/anims/). An id here is a published Animation
-- asset owned by the experience creator (user 824298538): it plays through the Animator and replicates. While an id is
-- "" the KeyframeSequence ReplicatedStorage.Assets.Animations.<Name> plays through Shared/Animation/KeyframePlayer,
-- in Studio AND in the live game. Publishing: build/anims (tools/anims/README.md), then the ids here.
Throw.AnimationIds = {
	R15_TreatThrow = "rbxassetid://89321151904583",
	R15_TreatHold = "rbxassetid://101308644578471",
}
-- Published by the owner (#157): the Animator plays them on the thrower and replicates them to everyone.

return Throw
