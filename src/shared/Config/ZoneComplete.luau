--!strict
-- Zone complete bonus: a player who has found all 8 pets of a zone (Pet
-- Index, Logic/IndexRewards) claims a ZONE COMPLETE reward in the Index, once per zone:
-- cash = max(MinCash, sum of the zone's 8 pets' IncomePerSec x CashSeconds) (Logic/ZoneComplete.Reward)
-- item = ItemReward (a boost item into the saved item inventory, Config/Boosts), every zone; none while
-- Config/Boosts.Enabled is false
-- bonus = +IncomeBonus of ALL plot income for each claimed zone from BonusFromZone on, at most MaxBonus in total
-- (Logic/ZoneComplete.Bonus). Player-wide and permanent (saved data.ZoneComplete[zoneId] = true), applied
-- where the x2 Cash pass is (Services/IncomeService:Rate): live drips, offline income and every "seconds of
-- income" reward follow it.
-- Why only from zone 7 (2026-11-27): the pacing law (tests/Pacing.spec "Pacing v3": 2.5 h of play a day + AFK never
-- reaches zone 12 in under 72 h) sits at 73 h on main; ANY permanent income bonus from the early zones (even +1 % per
-- zone) moved the fastest run under 72 h in the sim, which models the bonus. Zones 7-12 complete around / after zone 12
-- is reached, so their bonus keeps the law; zones 1-6 pay cash + the boost item.
-- Server: Services/IndexRewards (Net function IndexClaimZone, the red badge counts claimable zones too).

local ZoneComplete = {}

ZoneComplete.CashSeconds = 60 -- seconds of the zone's 8 pets' summed base $/s
ZoneComplete.MinCash = 1000
ZoneComplete.ItemReward = { Item = "CashPotion", Count = 1 } -- Config/Boosts item id
ZoneComplete.BonusFromZone = 7 -- zones with this index or higher add the income bonus
ZoneComplete.IncomeBonus = 0.05 -- +5 % income per claimed zone (from BonusFromZone)
ZoneComplete.MaxBonus = 0.3 -- never more than +30 % in total (all of zones 7-12)

ZoneComplete.ClaimRequestsPerSecond = 4 -- Net.Handle rate per player

-- Remotes (server -> the player): Found = the 8th pet of a zone was just found (toast + banner), Claimed = the reward
-- was paid (celebration banner + sound). Payload { Kind, Zone (index), Cash, Bonus (total fraction now) }.
ZoneComplete.Remote = "ZoneComplete"
ZoneComplete.Attribute = "ZoneBonus" -- player attribute: the total income bonus fraction (0.15 = +15 %)

-- Look + words (Screens/Index/IndexWindow, Screens/Index/ZoneCompleteBanner).
ZoneComplete.Look = {
	Gold = "#FFD23F",
	Gold2 = "#FFF27A",
	GoldDark = "#B8860B",
	Complete = "COMPLETE", -- on a claimed zone's button
	Claim = "CLAIM", -- on a claimable zone's button
	ClaimButton = "ZONE COMPLETE! CLAIM %s", -- %s = Logic/ZoneComplete.RewardText
	Claimed = "ZONE COMPLETE! Got %s", -- the claimed zone's bar; %s = Logic/ZoneComplete.RewardText
	HeaderBonus = "Zone bonus %s income", -- %s = "+15%"
	FoundToast = "Zone complete: %s! Claim your bonus in the Index",
	Banner = {
		FoundTitle = "ZONE COMPLETE!",
		FoundText = "%s: all 8 pets found! Claim your bonus in the Index",
		ClaimedTitle = "ZONE BONUS!",
		ClaimedText = "%s", -- Logic/ZoneComplete.RewardText
		ClaimedTotal = "  (income bonus now %s)",
		Seconds = 5,
		Sound = "MaxUpgrade", -- SoundController SFX name
		W = 760, -- 1080p reference px (the Banner slot's ratio)
		H = 150,
	},
}

return ZoneComplete
