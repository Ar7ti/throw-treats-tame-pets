--!strict
-- Sound mix: how loud every sound plays, how often it may play and how much its pitch wanders.
-- Ids live in Source/Game/AssetsIds/Sounds (same keys); Features/Services/SoundController reads this table;
-- the maths is Logic/Audio (Lune-tested in tests/Audio.spec). Presentation numbers only, no balance (invariant 3).
--
-- Levelling (the "-14 LUFS-ish" pass): every id was played once in Studio through an AudioPlayer -> AudioAnalyzer
-- (2026-11-26, Volume 1) and its RMS while sounding is `Rms` below. A sound plays at Volume = Target / Rms, where
-- Target is the loudness of its class (or its own `Target`), clamped to [MinVolume, MaxVolume]. So a quiet library
-- recording and a hot one end up equally loud, and the classes stack: hover < UI < gameplay < stings, music a bed
-- under the gameplay sounds. The Settings sliders scale the two SoundGroups on top of this (Controllers/SettingsApply).

local Audio = {}

-- Loudness classes: RMS a sound of the class reaches at its Volume (AudioAnalyzer units, 0..1).
Audio.Targets = {
	Hover = 0.008, -- barely there: mouse-over, info toasts
	Ui = 0.022, -- clicks, windows, errors
	Sfx = 0.04, -- gameplay: throw, land, coins, pets, reps
	Sting = 0.055, -- purchases, level ups, events
	Ambience = 0.016, -- wind loops
}
Audio.MinVolume = 0.05
Audio.MaxVolume = 6 -- Sound.Volume tops out at 10; the quiet Pro Sound Effects chimes need ~4
Audio.DefaultGap = 0.05 -- seconds: no sound restarts faster than this unless its entry says so

-- Overlapping copies (Overlap = true: cash ticks, reps, pops) play as separate Sounds; at most this many at once on
-- one client, each destroyed when it ends (and after CopyLifetime at the latest).
Audio.MaxCopies = 10
Audio.CopyLifetime = 8

export type Entry = {
	Rms: number, -- measured (see the header)
	Class: string, -- a key of Audio.Targets
	Target: number?, -- own loudness instead of the class one (the reveal ladder)
	Gap: number?, -- min seconds between two plays of this sound (rate limit)
	Pitch: { number }?, -- { min, max } PlaybackSpeed, a fresh roll every play (repeats never sound identical)
	Overlap: boolean?, -- quick repeats overlap (copies) instead of restarting
	Region: { number }?, -- { start, length } seconds: only this slice of the file plays
}

-- One entry per SFX key of AssetsIds/Sounds (tests/Audio.spec checks both ways).
Audio.Sfx = {
	-- UI
	UiClick = { Rms = 0.1367, Class = "Ui", Gap = 0.04, Pitch = { 0.96, 1.04 } },
	UiHover = { Rms = 0.0312, Class = "Hover", Gap = 0.08, Pitch = { 1.05, 1.15 } },
	WindowOpen = { Rms = 0.092, Class = "Ui", Gap = 0.2, Pitch = { 1.02, 1.08 } },
	WindowClose = { Rms = 0.1557, Class = "Ui", Gap = 0.2 },
	ErrorSound = { Rms = 0.0397, Class = "Ui", Gap = 0.4 },
	NotEnoughMoney = { Rms = 0.1939, Class = "Ui", Gap = 0.4 },
	ToastInfo = { Rms = 0.0312, Class = "Hover", Gap = 0.5, Pitch = { 0.9, 0.95 } },

	-- Rewards / economy
	MoneySound = { Rms = 0.1329, Class = "Sfx", Gap = 0.15, Pitch = { 0.95, 1.08 }, Overlap = true },
	CoinCollect = { Rms = 0.0554, Class = "Sfx", Gap = 0.1, Pitch = { 0.92, 1.1 }, Overlap = true },
	Purchase = { Rms = 0.1698, Class = "Sting", Gap = 0.3 },
	UpgradeBuy = { Rms = 0.0308, Class = "Sting", Gap = 0.3 },
	LevelUp = { Rms = 0.1559, Class = "Sting", Gap = 1 },
	StarDing = { Rms = 0.0255, Class = "Sfx", Gap = 0.1, Pitch = { 0.95, 1.15 }, Overlap = true },
	MaxUpgrade = { Rms = 0.0775, Class = "Sting", Gap = 0.3 },
	Achievement = { Rms = 0.1165, Class = "Sting", Gap = 0.5 },

	-- Throw
	ThrowCharge = { Rms = 0.12, Class = "Ui", Gap = 0.5, Region = { 0, 0.9 } },
	ThrowWhoosh = { Rms = 0.0939, Class = "Sfx", Gap = 0.2, Pitch = { 0.94, 1.06 } },
	SnowThud = { Rms = 0.0157, Class = "Sfx", Gap = 0.1, Pitch = { 0.9, 1.1 } },
	SnowThudBig = { Rms = 0.0474, Class = "Sting", Gap = 0.3, Pitch = { 0.85, 0.95 } },

	-- Reveal ladder: one step louder per rarity (tests/Audio.spec checks it only goes up)
	RevealCommon = { Rms = 0.0071, Class = "Sting", Target = 0.03, Gap = 0.5 },
	RevealUncommon = { Rms = 0.0111, Class = "Sting", Target = 0.037, Gap = 0.5 },
	RevealRare = { Rms = 0.1071, Class = "Sting", Target = 0.045, Gap = 0.5 },
	RevealEpic = { Rms = 0.2947, Class = "Sting", Target = 0.055, Gap = 0.5 },
	RevealLegendary = { Rms = 0.1805, Class = "Sting", Target = 0.065, Gap = 0.5 },
	RevealMythic = { Rms = 0.2039, Class = "Sting", Target = 0.075, Gap = 0.5 },
	RevealSecret = { Rms = 0.2158, Class = "Sting", Target = 0.085, Gap = 0.5 },

	-- Pets, gifts, eggs
	PetPop = { Rms = 0.0684, Class = "Sfx", Gap = 0.12, Pitch = { 0.95, 1.1 }, Overlap = true },
	PetPlace = { Rms = 0.0474, Class = "Sfx", Gap = 0.1, Pitch = { 1.15, 1.3 }, Overlap = true },
	-- no sleigh bells; a cardboard rub (Rms estimated, Studio was busy: measure when free)
	GiftShake = { Rms = 0.05, Class = "Sfx", Gap = 0.2, Pitch = { 0.95, 1.1 }, Region = { 0, 0.6 } },
	GiftOpen = { Rms = 0.0521, Class = "Sfx", Gap = 0.3 },
	-- egg hatch reel tick (Controllers/EggHatch plays copies at a pitch from the reel speed, its own gap
	-- Config/HatchReel.Sounds.TickGap); quieter than a click so 20 a second never drown the music
	ReelTick = { Rms = 0.0312, Class = "Ui", Target = 0.016, Gap = 0.035 },

	-- Training
	DumbbellRep = { Rms = 0.0755, Class = "Sfx", Target = 0.025, Gap = 0.2, Pitch = { 0.9, 1.12 }, Overlap = true },

	-- Weather / events
	EventStart = { Rms = 0.1071, Class = "Sting", Target = 0.045, Gap = 3 }, -- the RevealRare stinger, no bells
	AuroraSting = { Rms = 0.007, Class = "Sting", Target = 0.035, Gap = 3 },
	ServerLuck = { Rms = 0.0121, Class = "Sting", Gap = 1 },
	BlizzardWind = { Rms = 0.0092, Class = "Ambience" },
	BreezeWind = { Rms = 0.0092, Class = "Ambience", Target = 0.009 },
} :: { [string]: Entry }

-- Sounds inside pet models (the Rodin pets' jingle / step loops, e.g. JingleReindeer) play through their own
-- group under the SFX group (Controllers/SettingsApply). the constant bells are annoying; 0 = off.
Audio.PetSounds = {
	GroupName = "PetSfxGroup",
	Volume = 0,
}

-- Sounds the server plays for a player after it confirmed an action (soundController:PlaySFX(name, player)).
Audio.Server = {
	FoodBuy = "Purchase", -- Shop/TreatShop: a treat bought
	DailyClaim = "Achievement", -- Rewards/DailyRewards
	RobuxGrant = "Purchase", -- Monetization: a Robux product granted
	ServerLuck = "ServerLuck", -- Events: server luck boosted (everyone)
	TreadmillUnlock = "UpgradeBuy", -- Training/Treadmill
}

-- Music: a calm winter playlist and an upbeat one while a weather event runs, crossfading between them.
Audio.Music = {
	Calm = "Winter", -- AssetsIds/Sounds Music playlist names
	Event = "Event",
	CrossfadeSeconds = 2.5,
	PollSeconds = 1, -- Controllers/Music checks the weather this often
	CalmTarget = 0.038, -- a bed under the gameplay sounds (Targets.Sfx); "there is no music"
	EventTarget = 0.046,
	-- Christmas music, the best-known hits. Rms measured like the SFX (6 s from 0:20); the new
	-- tracks are estimated from the measured pop tracks (0.146 .. 0.182) until Studio is free to measure them.
	Rms = {
		Winter1 = 0.1458,
		Winter2 = 0.0245,
		Winter3 = 0.0308,
		Winter4 = 0.15,
		Winter5 = 0.15,
		Winter6 = 0.15,
		Winter7 = 0.15,
		Winter8 = 0.15,
		Winter9 = 0.15,
		Event1 = 0.1819,
		Event2 = 0.149,
		Event3 = 0.0443,
		Event4 = 0.15,
		Event5 = 0.15,
		Event6 = 0.15,
	} :: { [string]: number },
	-- Weather events (Config/Events.Order) that switch to the Event playlist; others keep the calm one.
	EventWeather = {
		Snowfall = true,
		Blizzard = true,
		Wind = true,
		AuroraNight = true,
		GiftSnowfall = true,
		GoldenHour = true,
	} :: { [string]: boolean },
}

-- The audit: every player action / event and the sound it plays. `Sound` = "" means silent on
-- purpose (`Why` says why). tests/Audio.spec checks every named sound exists. The PR table is this list.
Audio.Cues = {
	{ Event = "UI button press", Sound = "UiClick", Where = "Common/usePressAnimation" },
	{ Event = "UI button hover (mouse)", Sound = "UiHover", Where = "Common/usePressAnimation" },
	{
		Event = "Window opens",
		Sound = "WindowOpen",
		Where = "Shop/_State.Open (every window: shops, rack, settings, sell)",
	},
	{ Event = "Window closes", Sound = "WindowClose", Where = "Shop/_State.Close" },
	{ Event = "Error toast", Sound = "ErrorSound", Where = "App/RootUI" },
	{ Event = "Not enough cash toast", Sound = "NotEnoughMoney", Where = "App/RootUI" },
	{ Event = "Success toast", Sound = "StarDing", Where = "App/RootUI (Config/Juice.ToastSounds)" },
	{ Event = "Info toast", Sound = "ToastInfo", Where = "App/RootUI (Config/Juice.ToastSounds)" },
	{ Event = "Throw: power meter opens", Sound = "ThrowCharge", Where = "Throw/ThrowController" },
	{ Event = "Throw: arm swing / release", Sound = "ThrowWhoosh", Where = "Throw/ThrowController" },
	{ Event = "Throw: golden snowflake hit", Sound = "StarDing", Where = "Throw/ThrowController" },
	{ Event = "Throw (Spin input): one lap of the spin", Sound = "ThrowWhoosh", Where = "Config/Throw.Spin.Sounds" },
	{ Event = "Throw (Spin input): PERFECT release", Sound = "StarDing", Where = "Config/Throw.Spin.Sounds" },
	{ Event = "Throw: treat lands", Sound = "SnowThud", Where = "Throw/_GiftReveal.Land" },
	{ Event = "Throw: big treat lands (grade 4+)", Sound = "SnowThudBig", Where = "Throw/_GiftReveal.Land" },
	{ Event = "Gift shakes", Sound = "GiftShake", Where = "Throw/_GiftReveal" },
	{ Event = "Gift opens (Rare+ / Rainbow)", Sound = "GiftOpen", Where = "Throw/_GiftReveal" },
	{ Event = "Pet reveal: Common", Sound = "RevealCommon", Where = "Config/Juice.ThrowSounds.Reveal" },
	{ Event = "Pet reveal: Uncommon", Sound = "RevealUncommon", Where = "Config/Juice.ThrowSounds.Reveal" },
	{ Event = "Pet reveal: Rare", Sound = "RevealRare", Where = "Config/Juice.ThrowSounds.Reveal" },
	{ Event = "Pet reveal: Epic", Sound = "RevealEpic", Where = "Config/Juice.ThrowSounds.Reveal" },
	{ Event = "Pet reveal: Legendary", Sound = "RevealLegendary", Where = "Config/Juice.ThrowSounds.Reveal" },
	{ Event = "Pet reveal: Mythic", Sound = "RevealMythic", Where = "Config/Juice.ThrowSounds.Reveal" },
	{ Event = "Pet reveal: Secret / Rainbow", Sound = "RevealSecret", Where = "Config/Juice.ThrowSounds.Reveal" },
	{ Event = "Pet reveal: NEW pet celebration", Sound = "StarDing", Where = "Config/Throw.Gift.Celebrate" },
	{ Event = "Gift card pops", Sound = "PetPop", Where = "Throw/_GiftReveal" },
	{ Event = "Flight reward: coins / food", Sound = "CoinCollect", Where = "Config/FlightRewards" },
	{ Event = "Flight reward: potion", Sound = "MaxUpgrade", Where = "Config/FlightRewards" },
	{ Event = "Egg hatch: the egg lands", Sound = "SnowThud", Where = "Controllers/EggHatch (Config/HatchReel)" },
	{ Event = "Egg hatch: the egg wobbles", Sound = "GiftShake", Where = "Controllers/EggHatch (Config/HatchReel)" },
	{ Event = "Egg hatch: the shell cracks", Sound = "GiftOpen", Where = "Controllers/EggHatch (Config/HatchReel)" },
	{ Event = "Egg hatch: the egg bursts", Sound = "PetPop", Where = "Controllers/EggHatch (Config/HatchReel)" },
	{ Event = "Egg reel: a card passes the marker", Sound = "ReelTick", Where = "Controllers/EggHatch" },
	{ Event = "Egg reel: a reel stops on its pet", Sound = "StarDing", Where = "Controllers/EggHatch" },
	{ Event = "Egg hatches (reveal ladder by the best pet)", Sound = "RevealCommon", Where = "Controllers/EggHatch" },
	{ Event = "Pet into the hands", Sound = "PetPop", Where = "Controllers/HeldPets" },
	{ Event = "Pet placed on the plot", Sound = "PetPlace", Where = "Controllers/PlotPets (Config/Juice.WorldPop)" },
	{ Event = "Pet sold", Sound = "MoneySound", Where = "Shop/SellWindow (Config/Animals.SellWindow)" },
	{ Event = "Cash gain flies in (sell, daily, packs)", Sound = "CoinCollect", Where = "Screens/CashCoins" },
	{
		Event = "Plot income tick",
		Sound = "",
		Where = "-",
		Why = "owner rule 2026-11-24: no sound per income tick",
	},
	{ Event = "Food / treat bought", Sound = "Purchase", Where = "server Shop/TreatShop (Audio.Server)" },
	{ Event = "Treat equipped", Sound = "UiClick", Where = "the EQUIP button (Common/usePressAnimation)" },
	{ Event = "Pet slot bought", Sound = "UpgradeBuy", Where = "server PlotSlots (Config/Plot.SlotShop)" },
	{ Event = "Dumbbell tier bought", Sound = "UpgradeBuy", Where = "server Training/DumbbellShop" },
	{ Event = "Upgrade sign: press / short of cash", Sound = "UiClick", Where = "Controllers/_UpgradeSignCard" },
	{ Event = "Treadmill unlocked", Sound = "UpgradeBuy", Where = "server Training/Treadmill (Audio.Server)" },
	{ Event = "Dumbbell rep", Sound = "DumbbellRep", Where = "Training/DumbbellLift (own lifter)" },
	{ Event = "Training level up", Sound = "LevelUp", Where = "Training/LevelUpPunch (Config/Dumbbells.LevelUp)" },
	{ Event = "x2 offer appears", Sound = "StarDing", Where = "Config/Dumbbells.Sounds" },
	{ Event = "x2 boost starts", Sound = "MaxUpgrade", Where = "Config/Dumbbells.Sounds" },
	{ Event = "Advent door opens", Sound = "StarDing", Where = "Shop/_AdventWindow (Config/Advent)" },
	{ Event = "NEW EQUIPMENT banner", Sound = "StarDing", Where = "Training/NewEquipment" },
	{ Event = "Daily claim", Sound = "Achievement", Where = "server Rewards/DailyRewards (Audio.Server)" },
	{ Event = "Robux purchase granted", Sound = "Purchase", Where = "server Monetization (Audio.Server)" },
	{ Event = "Weather event starts", Sound = "EventStart", Where = "Controllers/Weather" },
	{ Event = "Blizzard wind (loop)", Sound = "BlizzardWind", Where = "Controllers/Weather" },
	{ Event = "Wind event (loop)", Sound = "BreezeWind", Where = "Controllers/Weather" },
	{ Event = "Aurora Night begins", Sound = "AuroraSting", Where = "Controllers/Weather (Config/Events)" },
	{ Event = "Gift Snowfall gift collected", Sound = "CoinCollect", Where = "Screens/CashCoins (cash flies in)" },
	{ Event = "Server luck boosted", Sound = "ServerLuck", Where = "server Events, every player (Audio.Server)" },
	{ Event = "Music: no event", Sound = "Winter", Kind = "Music", Where = "Controllers/Music" },
	{ Event = "Music: weather event", Sound = "Event", Kind = "Music", Where = "Controllers/Music (crossfade)" },
	{
		Event = "Index reward claim",
		Sound = "Achievement",
		Where = "night task 02 (not on main yet)",
		Why = "the Index claim button lands with task 02; it should play Achievement",
	},
}

return Audio
