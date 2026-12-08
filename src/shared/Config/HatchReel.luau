--!strict
-- Egg hatch reel ("a hatch animation like the crate opening in Tower Defense
-- Simulator, the same idea but more beautiful and longer"). Our own look; only the genre idea is shared (a horizontal
-- strip of rewards that spins and slows onto the result). Presentation numbers only (no balance, invariant 3): the
-- server already decided and saved the pets before the client plays any of this (Eggs/_EggOpen, Monetization).
-- Maths: Logic/HatchReel (Lune: tests/HatchReel.spec). Visuals: Controllers/EggHatch (client only, pooled, bounded).
--
-- One opening = the egg intro (drop -> wobble -> cracks with light in the best pet's rarity colour -> burst), then
-- the reels in waves (x1: one reel; x3: three reels stacked; x10: as many rows as fit the screen, wave after wave),
-- each reel spinning fast and easing out onto the won pet's card, then the finale (x1: the card flips to the 3D pet;
-- x3 / x10: a results grid). Times in seconds, sizes in 1080p canvas px (times Common/UiScale).

local HatchReel = {}

-- The egg intro (shared by every reel of the opening).
HatchReel.Intro = {
	Drop = 0.4, -- falls in from above the screen and lands with a squash
	Wobble = 0.75, -- wobbles harder and harder
	Crack = 0.65, -- cracks appear one by one, light in the rarity colour leaks out
	Burst = 0.22, -- swells and bursts (white flash + shell pieces), the reel slides in under it
	DropFrom = -0.55, -- share of the screen height above the centre where the drop starts
	Squash = 0.22, -- landing squash (share of the egg size)
	WobbleDegrees = { 5, 24 }, -- tilt at the start / end of the wobble
	WobbleHz = { 2.2, 6.5 },
	Cracks = 6, -- crack lines on the shell
	Size = 460, -- egg viewport size (canvas px; clamped to 55% of the screen height)
	Pieces = 14, -- shell pieces flying out at the burst
	PieceSeconds = 0.9,
}

-- The strip of cards. Fillers are drawn from the egg's REAL odds (Logic/HatchReel.Strip, the same table the ODDS
-- window shows); the card at StopIndex is the pet the server granted.
HatchReel.Strip = {
	Length = 44, -- cards in one strip
	StopFromEnd = 4, -- the result card has this many cards after it (the strip never runs out on screen)
}

-- Cards and rows (canvas px). On a short screen the rows shrink, never below MinHeight (Logic/HatchReel.Rows).
HatchReel.Card = {
	Width = 150,
	Height = 176,
	Gap = 12,
	MinHeight = 60, -- SCREEN px: a card is never shorter than this (phone 667x330: 3 rows per wave)
	RowGap = 14,
	RowPad = 10, -- the reel window's frame around its cards (canvas px, at least MinPad screen px)
	MinPad = 6,
	-- The title on top and the tap hint at the bottom (canvas px, with screen-px minimums); the rows live between
	-- them (Logic/HatchReel.Band), so nothing overlaps on a 667x330 phone.
	TitleTop = 20,
	TitleHeight = 64,
	MinTitleTop = 8,
	MinTitleHeight = 26,
	HintBottom = 18,
	HintHeight = 40,
	MinHintBottom = 6,
	MinHintHeight = 20,
	BandMargin = 8, -- screen px between the band and the title / hint
	MaxRows = 5, -- rows per wave on a tall screen
	RowWidth = 1180, -- reel window width (clamped to the screen width minus margins)
}

-- The spin of one reel: Offset = Distance x Ease(t / Seconds), Ease(u) = 1 - (1 - u)^EasePower (fast start, long
-- slow-down). The reel stops a little off the card centre (Jitter x half a card, random), then settles onto it.
HatchReel.Spin = {
	First = 2.9, -- the first wave
	Next = 1.9, -- later waves (x10) are quicker
	BigExtra = 0.6, -- Mythic / Secret / Rainbow in the wave: a longer, slower crawl to the stop
	EasePower = 4,
	Jitter = 0.7, -- share of half a card the stop may miss the centre by (then settles)
	Settle = 0.28,
	RowStagger = 0.22, -- in a wave, row r stops RowStagger x (r - 1) later than the first row
	WaveGap = 0.35, -- pause between a wave's last stop and the next wave
}

-- The won card: flips (scale X to 0 and back) to the 3D pet with a bounce. Mythic and better (or a Rainbow
-- mutation) get a gold flash and a longer hold.
HatchReel.Reveal = {
	Flip = 0.42,
	Hold = 1.2, -- the finale stays at least this long before a tap closes it
	BigFromRank = 6, -- Rarities.Order: Mythic
	BigMutation = "Rainbow",
	BigHold = 2.4,
	FlashPeak = 0.55, -- gold flash peak opacity (1 - transparency)
	FlashSeconds = 0.5,
	BigSize = 470, -- the x1 finale card height (canvas px; clamped to 56% of the screen height)
	Rays = 14, -- light rays behind the finale card (Rare and better)
	RaysFromRank = 3,
	RaySpeed = 22, -- degrees per second
	Confetti = 40,
	ConfettiSeconds = 1.7,
	CloseAfter = 6, -- the finale closes itself after this (tap closes sooner, after Hold)
	GridCard = { Width = 170, Height = 210, Gap = 12, Columns = 5 },
	GridStagger = 0.07,
}

-- The Mythic moment.
-- Any Big result (Mythic / Secret / Rainbow) plays this between the reels and the finale card:
-- Charge the screen goes black, a glow in the rarity colour pulses faster and faster, rays spin up, the screen
-- shakes harder (Kicks camera kicks + a rumble that rises in pitch)
-- Boom full white flash, the reveal sting, a burst of confetti
-- Show the 3D pet punches in huge (PetFill of the screen height) and spins Spins full turns, the rarity word
-- ("MYTHIC!!") slams in above it with a wobble, the pet's name below
-- then the normal finale card. A tap after SkipAfter jumps to the finale card. Logic/HatchReel.MomentPhase.
HatchReel.Moment = {
	Charge = 1.6,
	Show = 2.8,
	SkipAfter = 1.2,
	Spins = 1,
	PetFill = 0.72,
	PetZoom = 0.95, -- share of the pet frame the model fills (View.Fit fill)
	Rays = 22,
	RaySpeed = 40, -- degrees per second at the start of the charge (x4 at the boom)
	Kicks = 4,
	Shake = 14, -- px at the end of the charge (canvas px, x UI scale)
	Confetti = 110,
	ConfettiSeconds = 2.4,
	WordSize = 210, -- canvas px height of "MYTHIC!!"
	FlashSeconds = 0.7,
}

-- Server-wide line when someone hatches a Big pet (Services/Eggs/_EggOpen.Reveal -> Notify:ShowAll).
HatchReel.Announce = { Max = 2, Seconds = 5 }

-- Block colour on each egg shell (the shell itself is Config/Eggs Color).
HatchReel.EggSpots = { Regular = "#4FB4FF", Premium = "#E0631A" } :: { [string]: string }

HatchReel.SkipAfter = 1.5 -- a tap jumps to the finale after this many seconds
HatchReel.Queue = 4 -- openings that arrive while one plays wait here (more are dropped from the show, not the pets)

-- Sounds (AssetsIds/Sounds keys). Tick: one per card passing the marker, pitch from the reel's speed (fast = high);
-- Stop: the reel lands; the finale plays the reveal ladder of the best pet (Config/Juice.ThrowSounds.Reveal).
HatchReel.Sounds = {
	Drop = "SnowThud",
	Shake = "GiftShake",
	Crack = "GiftOpen",
	Burst = "PetPop",
	Tick = "ReelTick",
	Stop = "StarDing",
	TickPitch = { 0.85, 1.3 }, -- slowest / fastest
	TickFastSpeed = 14, -- cards per second at which the tick reaches its top pitch
	TickGap = 0.04, -- seconds: at most one tick this often per opening (a blur of cards ticks like a ratchet)
}

return HatchReel
