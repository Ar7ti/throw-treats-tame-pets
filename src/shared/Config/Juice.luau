--!strict
-- Feedback timings ("juice", #80): client-only looks and sounds. No balance lives here (invariant 3 is about
-- balance; these are presentation numbers kept in one place so every effect feels the same).
-- Used by Features/Services/Juice (client) and Logic/Juice (pure, Lune-tested).

local Juice = {}

-- Plot income drips every Income.TickSeconds; the HUD sums them and shows at most one "+$N" per BatchSeconds.
-- No sound per tick.
Juice.Income = {
	BatchSeconds = 2,
	MaxPopups = 2, -- "+$N" labels on screen at once
	PopupSeconds = 1.2, -- rise + fade of one "+$N"
}

-- The cash number counts up to the new value instead of jumping. A drop (spending) shows at once.
Juice.CountUp = {
	Seconds = 0.4,
}

-- A short swell of a HUD row (e.g. the cash row when a "+$N" shows): up to Scale and back in Seconds.
Juice.Bump = {
	Scale = 1.08,
	Seconds = 0.15,
}

-- A pet the local player puts on a plot drops in: scale From -> Over -> exactly 1 (Logic/Juice.PopScale) plus one
-- burst of snow. Only on a change while playing (never the first render on join) and only near the camera.
Juice.WorldPop = {
	From = 0.3,
	Over = 1.1,
	Seconds = 0.25,
	Puff = 12, -- snow particles per burst
	WithinStuds = 120, -- farther from the camera: the pet just appears
	-- The first pets a plot shows after its owner changes (join: the saved plot loads) never pop, if they come
	-- within this many seconds of the change. A new player's first placed pet comes much later (after a throw).
	LoadGraceSeconds = 10,
	Sound = "PetPlace",
}

-- A pet taken into the hands (Controllers/HeldPets) pops from From to its held size (same curve as WorldPop); the
-- local player hears a soft pop (the hotbar slot itself is AUTORUN-owned and has no click sound).
Juice.Held = {
	From = 0.5,
	WithinStuds = 80, -- other players' held pets pop only this close to the camera
	Sound = "PetPop",
	SoundGap = 0.15,
}

-- Cash that does not come from plot income (SELL, Daily, cash packs, offline): coins fly from the middle of the
-- screen into the cash row, one coin sound, the row pulses when they land. Income drips never fly coins.
Juice.Coins = {
	Count = 8, -- coins per gain (pooled: never more than Pool on screen)
	Pool = 10,
	Seconds = 0.45, -- flight of one coin
	Stagger = 0.04, -- delay between coins
	Spread = 70, -- px (1080p reference) around the screen centre where coins start
	Size = 44, -- px (1080p reference)
	SettleSeconds = 0.3, -- a cash change waits this long for its IncomeDrip before it is judged
	DripKeepSeconds = 3, -- an IncomeDrip explains cash changes for this long
	MinOfRate = 0.5, -- a gain must be more than this many seconds of income to fly coins
	Sound = "CoinCollect",
	SoundGap = 0.5,
}

-- Toast sounds (App/RootUI): errors already had theirs; success and info toasts get one (names in AssetsIds/Sounds).
Juice.ToastSounds = {
	Success = "StarDing",
	Info = "ToastInfo",
	Gap = 0.5, -- at most one per kind per Gap seconds (several toasts at once = one sound)
}

-- Throw sounds: sounds only, the approved cutscene is unchanged. Only the thrower hears
-- them (own throw). Reveal sting by rarity rank (Config/Rarities.Order): the first entry whose MinRank <= rank wins;
-- a Rainbow mutation always plays the top sting.
Juice.ThrowSounds = {
	Charge = "ThrowCharge", -- the power meter opens
	EggShake = "GiftShake", -- an egg starts to shake (Controllers/EggHatch uses Config/HatchReel.Sounds now); it opens with the Reveal sting of its best pet
	Whoosh = "ThrowWhoosh", -- the arm swings (Controllers/Throw/ThrowController swoosh)
	Land = "SnowThud", -- the treat hits the snow
	Flake = "StarDing", -- flew through a golden snowflake (x2 luck)
	FlakeGap = 0.15,
	-- one sting per rarity, each bigger and louder than the one below (Config/Audio levels them).
	Reveal = {
		{ MinRank = 7, Sound = "RevealSecret" },
		{ MinRank = 6, Sound = "RevealMythic" },
		{ MinRank = 5, Sound = "RevealLegendary" },
		{ MinRank = 4, Sound = "RevealEpic" },
		{ MinRank = 3, Sound = "RevealRare" },
		{ MinRank = 2, Sound = "RevealUncommon" },
		{ MinRank = 1, Sound = "RevealCommon" },
	},
	TopMutation = "Rainbow",
}

-- Windows pop in when they open (Shop/_Kit.Window, the THROW POWER popup): scale From -> 1 with a Back ease-out.
-- Closing stays instant (a tap on X answers at once).
Juice.PopIn = {
	From = 0.85,
	Seconds = 0.18,
	OpenSound = "WindowOpen", -- played by Shop/_State.Open / Close (AssetsIds/Sounds names)
	CloseSound = "WindowClose",
}

-- Camera kick: a small FOV swell on BIG moments only (an egg gives a Mythic+ or a Rainbow pet). Never while a
-- scripted camera runs (throw cutscene, training: camera not Custom, attr Training) and never with ReducedMotion.
Juice.Kick = {
	Fov = 5, -- degrees added at the peak
	Seconds = 0.3,
	MinRank = 6, -- Config/Rarities.Order: Mythic and up
	Mutation = "Rainbow", -- or this mutation, at any rarity
}

-- A refused action shakes its marker sideways (the placement ring when PLACE is off the plot).
Juice.Shake = {
	Pixels = 10,
	Seconds = 0.25,
	Cycles = 3,
}

-- At most this many snow puffs per plot update when pets leave a plot (PICK UP, SELL, the owner leaving).
Juice.LeavePuffs = 6

-- LocalPlayer attribute that turns big motion off (client only, never saved). Default: Roblox's own
-- "Reduce Motion" setting (GuiService.ReducedMotionEnabled). Sounds stay on.
Juice.ReducedMotionAttribute = "ReducedMotion"

return Juice
