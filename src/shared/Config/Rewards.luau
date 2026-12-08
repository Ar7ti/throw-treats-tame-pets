--!strict
-- Daily login streak: one claim per UTC day (Logic/Day).
-- Claiming on the next UTC day grows the streak (Day 1, 2, 3 ... with no end); MISSING A DAY STARTS AGAIN AT DAY 1
-- (the rule is written in the window, with the real time left to keep the streak). In December opening today's
-- Advent door counts as the day's login (the streak is kept; the door is the reward that day).
-- The 7 rewards loop every week and scale with the player's progress (Logic/Daily.Reward):
-- Cash = Seconds of the player's plot income (never under MinCash)
-- Power = LevelShare of the XP the player's current training level needs (a real Throw Power bump at any stage)
-- Luck = the flight luck potion (Config/FlightRewards.Potion multiplier) for Seconds; a running one is extended
-- Extra = a second reward on the same day (Day 7)
-- Every finished week of the streak adds WeekBonus to every reward (cash, XP, luck time), up to MaxBonus.

export type DailyReward = {
	Kind: string, -- "Cash" | "Power" | "Luck"
	Seconds: number?, -- Cash: seconds of income; Luck: potion seconds
	LevelShare: number?, -- Power
	Extra: DailyReward?,
	-- kept for the type of older code paths; no reward is an egg
	Amount: number?,
	EggId: string?,
}

local Rewards = {}

Rewards.Daily = {
	{ Kind = "Cash", Seconds = 180 },
	{ Kind = "Power", LevelShare = 0.25 },
	{ Kind = "Cash", Seconds = 300 },
	{ Kind = "Luck", Seconds = 900 },
	{ Kind = "Cash", Seconds = 600 },
	{ Kind = "Power", LevelShare = 0.5 },
	{ Kind = "Cash", Seconds = 1200, Extra = { Kind = "Luck", Seconds = 1800 } },
} :: { DailyReward }

Rewards.MinCash = 200
Rewards.WeekBonus = 0.25 -- +25% per finished week of the streak
Rewards.MaxBonus = 2 -- at most x2 (week 5 on)

-- The server re-checks "claimable" for everyone every DailyCheckSeconds (UTC midnight rollover, live reward amounts).
Rewards.DailyCheckSeconds = 30
Rewards.ClaimRequestsPerSecond = 2

-- Window + top-bar icon (Screens/Shop/DailyWindow, Screens/DailyStreak/DailyIcon).
Rewards.Window = {
	Title = "DAILY STREAK",
	Rule = "Come back every day! Miss a day = back to Day 1",
	Keep = "Claim within %s to keep your streak", -- the real time to the end of the next UTC day
	Next = "Next reward in %s",
	Streak = "DAY %d", -- the day the next claim gives (or today's, once claimed)
	Week = "Week %d bonus: x%s", -- shown from week 2 on
	TileH = 220, -- 1080p px (window body)
	TileW = 180,
	-- Codex art: AssetsIds/Ui keys; "" id = the code look
	Art = { Image = "PanelDaily", Slice = { 250, 180, 774, 440 }, SliceScale = 0.45, Inset = 44 },
	Tile = "DailyTile",
	TileToday = "DailyTileToday",
	Check = "DailyClaimed", -- the badge on a claimed day
	Today = "TODAY",
	IconSize = 92, -- one reward picture on a tile; two (Day 7) are IconSmall
	IconSmall = 66,
	CheckSize = 74,
	ClaimedTint = "#8A9BB8", -- a claimed tile is greyed under its check
	-- the reward picture of the n-th tile of a kind in the week (AssetsIds/Ui keys; bigger rewards later in the week)
	Icons = {
		Cash = { "CashPack1", "CashPack2", "CashPack3", "CashPack4" },
		Power = { "PowerPack1", "PowerPack2", "PowerPack3" },
		Luck = { "AdventLuck" },
	},
}
Rewards.Icon = {
	Name = "DailyStreak",
	Caption = "Daily streak",
	Label = "Daily", -- shown only while the icon picture id (AssetsIds/Ui.DailyStreak) is ""
	ImageScale = 0.7,
	Order = 2,
	Align = "Right", -- the top bar's right side (left: Roblox + Settings; centre: the mastery pill)
}
Rewards.Colors = {
	Cash = "#62F04A",
	Power = "#FF9A3D",
	Luck = "#7FE3FF",
	Today = "#FFC83D",
}

return Rewards
