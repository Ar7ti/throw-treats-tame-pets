--!strict
local Advent = {}
Advent.LastDoor = 24
Advent.TeaserFrom = 27 -- November, UTC
Advent.LuckMultiplier = 2
-- a missed door (its date has passed, not opened) is claimable late for free; there is no
-- paid unlock (the old AdventMissedDoor product was removed 2026-11-25).
Advent.RequestsPerSecond = 3
Advent.OpenSound = "StarDing"

-- Rewards: they grow towards Christmas and always fit the
-- player's progress, so a door is worth coming back for at any point of the game.
-- Cash = Amount seconds of the player's plot income (5 min on Dec 1 -> 45 min on Dec 22), min. MinCash
-- Luck = x LuckMultiplier pet luck for Amount seconds (30 -> 90 min; stacks onto the time left)
-- Treat = the next food the player does not own yet (a real upgrade; all owned -> DuplicateTreatSeconds of income)
-- ZonePet = the pet of rank Rank in the player's best zone (Stats.BestDistance), with Mutation if set: a top pet
-- of wherever the player is, never a skip past it (Logic/Advent.ZonePet)
-- Pet = an exclusive pet by Id (Dec 24: Jingle Reindeer, % of the best pet)
-- Egg = Amount eggs Id opened for real (random pet by the egg's odds, the hatch reel), not the non-random pet
-- Extra = a second reward on the same door (Dec 24: + one Premium egg, )
-- Eggs only on Dec 24: an egg pet earns a fixed last-zone income, so earlier it would skip the game.
export type Reward = { Kind: string, Amount: number?, Id: string?, Rank: number?, Mutation: string?, Extra: Reward? }
Advent.Rewards = {
	{ Kind = "Cash", Amount = 300 },
	{ Kind = "Luck", Amount = 1800 },
	{ Kind = "Treat" },
	{ Kind = "Cash", Amount = 600 },
	{ Kind = "ZonePet", Rank = 5 },
	{ Kind = "Luck", Amount = 2700 },
	{ Kind = "Cash", Amount = 900 },
	{ Kind = "Treat" },
	{ Kind = "Luck", Amount = 2700 },
	{ Kind = "Cash", Amount = 1200 },
	{ Kind = "ZonePet", Rank = 6 },
	{ Kind = "Treat" },
	{ Kind = "Luck", Amount = 3600 },
	{ Kind = "Cash", Amount = 1500 },
	{ Kind = "ZonePet", Rank = 6, Mutation = "Golden" },
	{ Kind = "Treat" },
	{ Kind = "Luck", Amount = 3600 },
	{ Kind = "Cash", Amount = 1800 },
	{ Kind = "ZonePet", Rank = 7 },
	{ Kind = "Treat" },
	{ Kind = "Luck", Amount = 5400 },
	{ Kind = "Cash", Amount = 2700 },
	{ Kind = "ZonePet", Rank = 7, Mutation = "Rainbow" },
	{ Kind = "Pet", Id = "JingleReindeer", Extra = { Kind = "Egg", Id = "Premium", Amount = 1 } },
} :: { Reward }
Advent.MinCash = 150
Advent.DuplicateTreatSeconds = 120
-- Window look (Screens/Shop/_AdventWindow; "much prettier, generate everything with ChatGPT").
-- 1080p reference px; the window keeps every door >= 44 px on a 667x330 phone at MaxScreen (invariant 6).
-- Art: assets/ui/advent/*.png (gpt-image through the owner's ChatGPT account), ids in AssetsIds/Ui.Advent*.
Advent.Look = {
	Width = 1360,
	Height = 680,
	MaxScreen = 0.7, -- lead run 2026-11-25: the calendar takes at most 70% of the screen
	-- the board picture (1024x683) is 9-sliced: corners (holly, gift piles) keep their shape
	Slice = { Left = 253, Top = 160, Right = 771, Bottom = 463, Scale = 0.855 },
	Inner = { X = 0.07, Y = 0.19, W = 0.86, H = 0.68 }, -- doors + footer, inside the candy-cane frame
	DoorsShare = 0.89, -- of Inner: the door grid; the footer line below
	Columns = 8,
	Cell = 132, -- px, square door tiles (>= 44 px on the smallest phone)
	Gap = { X = 10, Y = 8 },
	Banner = { W = 760, H = 253, Y = -118, TextW = 0.62, TextH = 0.36, TextY = 0.54 },
	CloseY = -18,
	Plaque = { X = 0.5, Y = 0.58, Size = 0.4 }, -- the round plaque of the door pictures (fraction of the tile)
	Plaque24 = { X = 0.5, Y = 0.63, Size = 0.36 },
	PeekIcon = 0.4, -- reward icon in the closed door's lower right corner
	OpenIcon = 0.56, -- reward icon in the opened niche
	Pill = { Width = 0.9, Height = 0.24, Y = 0.88 },
	Outline = "#14213D",
	Number = "#14213D",
	LockedNumber = "#5D7FA8",
	MissedTint = "#FFD9B0", -- a missed door is the red door in a warmer light, with a CLAIM! pill
	TodayPill = "#2FBF4A",
	MissedPill = "#F08A24",
	OpenedPill = "#1E4E8C",
	FooterText = "#DBF6FF",
	LuckText = "#FFE066",
	PulseSeconds = 0.55,
	TodayPulse = 0.06,
	MissedPulse = 0.03,
	OpenSeconds = 0.28,
	PopSeconds = 0.35,
}

return Advent
