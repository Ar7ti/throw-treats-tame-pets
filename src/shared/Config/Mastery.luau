--!strict
-- Zone mastery.
-- Every `Throws` landings in the player's BEST zone (the farthest zone their best throw reached, saved BestDistance)
-- give a milestone reward. The server counts the real landing zone (Services/Throw -> Services/Mastery/Mastery); pure
-- rules in Logic/Mastery; the HUD pill (Screens/Mastery/MasteryPill) shows "Mastery 7/8" and pops the reward.
-- Behind = a landing this many zones short of the best zone counts too. 1 (pacing, tests/pacing/gaps): a zone the
-- player has only just reached is hit by maybe one throw in eight, so with 0 the frontier stalls for
-- 40-60 min again; with 1 every late stage waits <= ~30 min. 0 = strictly the best zone.
-- FromZone = mastery starts once the best zone is this one (Ice Caves): zones 1-3 already bring something new every
-- 1-2 min, and milestone cash there would make the early food ladder trivially cheap (Pacing.spec).
-- Rewards scale with progress:
-- Cash = Cash.Seconds of the player's plot income (+ SecondsPerMilestone per milestone already reached in that zone,
-- up to MaxSeconds), never under Cash.Min. Kept small on purpose: more makes the strongest free player
-- (2.5 h play + AFK lifting) finish under 3 days (Pacing v3 rule).
-- Luck = every LuckEvery-th milestone also starts the flight luck potion (Config/FlightRewards.Potion: the same
-- x1.5, the same saved LuckPotionUntil, the same rule: a new one restarts the full time)
-- Power = every PowerEvery-th milestone also adds PowerShare of the XP the player's current training level needs
-- (Logic/TrainLevel): a real Throw Power bump at any stage
-- Saved per zone (Data.Mastery[zoneId] = { Throws, Claimed }), so a zone's counter is kept when a farther zone opens.
local Mastery = {}

Mastery.Throws = 8 -- landings per milestone
Mastery.Behind = 1
Mastery.FromZone = 4
Mastery.Cash = {
	Seconds = 60,
	SecondsPerMilestone = 5,
	MaxSeconds = 120,
	Min = 100,
}
Mastery.LuckEvery = 3
Mastery.PowerEvery = 5
Mastery.PowerShare = 0.25

-- Player attributes the server publishes (the HUD reads only these, invariant 5).
Mastery.Attributes = {
	Zone = "MasteryZone", -- best zone's display name ("" = mastery not open yet)
	Count = "MasteryCount", -- landings towards the next milestone
	Need = "MasteryNeed", -- = Throws
	Level = "MasteryLevel", -- milestones reached in the best zone
}
Mastery.Remote = "MasteryReward" -- server -> the player: { Zone, Milestone, Cash, PotionUntil, Power }

-- HUD pill: centred in Roblox's top bar row (its icons sit at the edges), above the NEW EQUIPMENT banner.
Mastery.Pill = {
	W = 300, -- 1080p reference px
	MinW = 176, -- screen px
	MaxW = 320,
	H = 44, -- screen px: fixed, the top bar row is 58 px on every device
	-- the Codex plate (AssetsIds/Ui.PanelMastery, assets/ui/panels/mastery-bar.png 1024x512): its flat centre for the
	-- 9-slice (min x, min y, max x, max y), the plate height that maps to SliceRef px, how much taller the art is drawn
	Slice = { 270, 200, 754, 360 },
	SliceRef = 230,
	PlateGrow = 0.7,
	TopBar = 58, -- Roblox's top bar row height (screen px)
	ClearLeft = 196, -- screen px: Roblox's buttons + our TopbarPlus Settings gear end before this on the left
	Bar = "#FFC83D", -- fill
	Track = "#0E1A38",
}
Mastery.Pop = {
	Seconds = 3.2, -- on screen, after the throw reveal is over
	GrowSeconds = 0.25,
	Title = "#FFE066",
	Cash = "#62F04A",
	Luck = "#7FE3FF",
	Power = "#FF9A3D",
}
Mastery.Texts = {
	Pill = "Mastery", -- "Mastery 3/8"
	Pop = "MASTERY %d!", -- milestone number
	Luck = "x%s LUCK %d min",
	Power = "+%s Throw XP",
	-- the hint under the pill (zone colour, zone name, landings left): shown when it appears, after a landing, on a tap
	Hint = 'Throw into <font color="%s">%s</font>: <font color="#FFE066">%d more</font> = reward!',
}
Mastery.Sound = "StarDing" -- soundController SFX for the milestone ("" = silent)

return Mastery
