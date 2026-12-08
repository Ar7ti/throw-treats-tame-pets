--!strict
-- Zones along the lane, measured in studs from Map.ThrowOrigin along its LookVector (+Z).
-- The landing zone sets which 8 pets can drop (Config/Pets, rank odds there). PowerLevel = the throw power level
-- (Logic/ThrowMath.Level) whose normal throw (meter x1.0, base treat) reaches the zone start (Config/Throw).
-- Rarities = the rarity range of the zone's pets (shown on the sign). The last zone has To = math.huge.
-- Zones 7-12: the place's Biomes 7-12; From = each biome's StartDistance attribute.

export type Zone = {
	Index: number,
	Id: string,
	Name: string,
	From: number,
	To: number,
	PowerLevel: number,
	Rarities: string, -- display text, e.g. "Common-Epic"
	Color: string, -- lane band / sign color
}

local Zones = {}

-- stylua: ignore
Zones.List = {
	{ Index = 1, Id = "SnowyMeadow", Name = "Snowy Meadow", From = 0, To = 170, PowerLevel = 1, Rarities = "Common-Epic", Color = "#EAF6FF" },
	{ Index = 2, Id = "PineForest", Name = "Pine Forest", From = 170, To = 340, PowerLevel = 28, Rarities = "Common-Epic", Color = "#BFE8C8" },
	{ Index = 3, Id = "FrozenLake", Name = "Frozen Lake", From = 340, To = 510, PowerLevel = 62, Rarities = "Common-Epic", Color = "#A9DDF5" },
	{ Index = 4, Id = "IceCaves", Name = "Ice Caves", From = 510, To = 680, PowerLevel = 96, Rarities = "Uncommon-Legendary", Color = "#8FB8F0" },
	{ Index = 5, Id = "AuroraPeak", Name = "Aurora Peak", From = 680, To = 850, PowerLevel = 130, Rarities = "Uncommon-Mythic", Color = "#C7A6F5" },
	{ Index = 6, Id = "SantasVillage", Name = "Santa's Village", From = 850, To = 1038, PowerLevel = 165, Rarities = "Rare-Mythic", Color = "#F5A6A6" },
	{ Index = 7, Id = "PolarNight", Name = "Polar Night", From = 1038, To = 1254, PowerLevel = 171.6, Rarities = "Rare-Secret", Color = "#3B4A9E" },
	{ Index = 8, Id = "GingerbreadTown", Name = "Gingerbread Town", From = 1254, To = 1494, PowerLevel = 179.5, Rarities = "Rare-Secret", Color = "#E39A5B" },
	{ Index = 9, Id = "IceAgeValley", Name = "Ice Age Valley", From = 1494, To = 1758, PowerLevel = 188.1, Rarities = "Epic-Secret", Color = "#8FD3E8" },
	{ Index = 10, Id = "UnderIceSea", Name = "Under-Ice Sea", From = 1758, To = 2046, PowerLevel = 197.7, Rarities = "Epic-Secret", Color = "#2E7FB8" },
	{ Index = 11, Id = "HotSprings", Name = "Hot Springs", From = 2046, To = 2382, PowerLevel = 208.1, Rarities = "Epic-Secret", Color = "#F28A5B" },
	{ Index = 12, Id = "FrostGiantRuins", Name = "Frost Giant Ruins", From = 2382, To = math.huge, PowerLevel = 220.3, Rarities = "Epic-Secret", Color = "#9AA8C8" },
} :: { Zone }

-- Map greybox lane length (studs); the last zone's band is drawn up to here.
Zones.LaneLength = 2700 -- zones 7-12 (2026-11-27): past Throw.Distance.MaxDistance 2600 (was 2500)

return Zones
