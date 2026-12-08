--!strict
-- Pet Index rewards ("in the Index every discovered pet gives a reward (cash +
-- power) to claim"). Only throw pets (Config/Pets Zone 1..6) are in the Index; each one pays ONCE, after it was
-- discovered (saved data.Index) and not yet claimed (saved data.IndexClaimed). Amounts scale with the pet and its
-- zone (Logic/IndexRewards.Reward):
-- cash = max(MinCash, pet.IncomePerSec x CashSeconds x RankBonus[rank])
-- power = max(MinPower, power of PowerLevels throw levels at the zone's entry level x RankBonus[rank])
-- so a whole zone's Index pays ~0.7 of a throw level and half a minute of each pet's income.

local IndexRewards = {}

IndexRewards.CashSeconds = 30 -- seconds of the pet's own base $/s (was 60, )
IndexRewards.MinCash = 50
IndexRewards.PowerLevels = 0.05 -- throw levels' worth of power at the zone's ENTRY level (below). Owner
-- 2026-11-26: 0.5 gave a full zone ~86% of the power needed to reach it (zone 1: +5 levels at once); 0.05 = ~0.7 level
-- Economy v2 (2026-11-27): the level the power is measured at = EntryLevelShare x the zone's PowerLevel. PowerLevel
-- is the level of a NORMAL throw with the free treat; players arrive with a PERFECT throw and a better treat at about
-- half of it (Ice Caves: level ~48, not 96). Measured at PowerLevel, one Ice Caves pet paid ~3x the power the player
-- had and the pacing sim skipped from Ice Caves to Santa's Village in 6 minutes.
IndexRewards.EntryLevelShare = 0.5
IndexRewards.MinPower = 2
-- Rank 1..8 inside the zone: the rarer the pet, the bigger the reward.
IndexRewards.RankBonus = { 1, 1.1, 1.25, 1.4, 1.6, 1.85, 2.2, 3 }

-- Remote rates per player per second (Net.Handle).
IndexRewards.ClaimRequestsPerSecond = 6

-- Zone panel scenes in the Index (Screens/Index/IndexWindow ZoneButton): sky top colour and hill colour per
-- Config/Zones id (missing = the zone colour and white snow).
IndexRewards.ZoneArt = {
	SnowyMeadow = { Sky = "#7CC4FF", Ground = "#F4FAFF" },
	PineForest = { Sky = "#5FB08A", Ground = "#E8F6EC" },
	FrozenLake = { Sky = "#4FA8E0", Ground = "#D6F0FF" },
	IceCaves = { Sky = "#3E6FC8", Ground = "#BFD8FF" },
	AuroraPeak = { Sky = "#7A4FD0", Ground = "#E6DAFF" },
	SantasVillage = { Sky = "#D05A5A", Ground = "#FFF0F0" },
	PolarNight = { Sky = "#1C2560", Ground = "#D8E0FF" },
	GingerbreadTown = { Sky = "#E08A5A", Ground = "#FFF2E0" },
	IceAgeValley = { Sky = "#5AA8C8", Ground = "#E8F8FF" },
	UnderIceSea = { Sky = "#1A4F8A", Ground = "#BFE6FF" },
	HotSprings = { Sky = "#E8744A", Ground = "#FFF0E6" },
	FrostGiantRuins = { Sky = "#5A6A8A", Ground = "#E6ECF5" },
} :: { [string]: { Sky: string?, Ground: string? } }

-- Window look (Screens/Index/IndexWindow), 1080p reference px.
IndexRewards.Window = {
	Name = "Index", -- Shop/_State key
	Title = "Pet Index",
	Width = 1500,
	Height = 820,
	HeaderColor = "#38B8FF",
	HeaderColor2 = "#7FE0FF",
	Hidden = "???",
	Undiscovered = "#141A2A", -- silhouette card face
}

return IndexRewards
