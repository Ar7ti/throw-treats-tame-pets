--!strict
-- Pet roster: 8 pets per zone, Rank 1..8 inside the zone. A throw that lands in a zone rolls
-- one of its 8 pets with Pets.RankOdds (luck shifts weight to ranks >= Pets.LuckFromRank, the equipped treat being
-- a pet's FavouriteTreat doubles its weight: Logic/ThrowMath). Rarity is the label/colour only.
-- IncomePerSec is the base $/s on the plot before the mutation multiplier (Config/Mutations).
-- egg pets earn a FIXED IncomePerSec (raised the same evening to the last zone's level: zone 6 pets
-- earn up to 2.5B/s; Regular 20M..1.5B, Premium 1B..30B, Secret 100B) (the %-of-best-pet income is only for the calendar pet
-- JingleReindeer, IncomePercent). Egg pets (Egg = "Premium" | "Regular", Zone = 0) never drop from throws; was: IncomePercent x the
-- player's best non-egg pet rate, fixed at grant time in the saved pet's Income field (Lib/PetGrant, Logic/EggIncome).
-- Size is each pet's own (uniform model scale, 1 = as built), NOT tied to the zone, so a
-- far zone can drop a small, expensive Legendary. Shown height in studs = StudsPerSize * Size * ShownScale.
-- Model: name of a ready model in ReplicatedStorage.Assets.Pets (tools/build/pets/Pets.luau); nil = placeholder
-- block ("TODO model").

export type Pet = {
	Id: string,
	Name: string,
	Zone: number, -- 0 = egg-only pet
	Rank: number, -- 1..8 inside the zone (egg pets: position in the egg)
	Rarity: string,
	IncomePerSec: number, -- egg pets: 0 (their income is IncomePercent of the best pet)
	FavouriteTreat: string?, -- Config/Treats id (throw pets)
	Egg: string?, -- Config/Eggs id (egg pets)
	IncomePercent: number?, -- egg pets: 1.5 = 150% of the player's best pet
	Size: number,
	Model: string?,
	Color: string,
}

local Pets = {}

-- Size 1 = 8 studs tall (an R15 is ~5): Rare penguin 8, Epic fox 10.4, Mythic shark 20.
Pets.StudsPerSize = 8
-- ): every pet everywhere (plot, hands, reveal / landing, icons) is drawn this much of its
-- Config size: ONE knob, applied once in Logic/PetLook.TargetHeight, so the sizes between pets keep their ratios
-- (penguin 5.6, fox ~7.3, Mythic shark 14 studs; an R15 is ~5).
Pets.ShownScale = 0.7

-- In-zone base odds by rank, sum 1. Economy v2: the
-- top of each zone is a real chase (rank 7 1 in 100, rank 8 1 in ~330 before luck); commons are most throws.
Pets.RankOdds = { 0.35, 0.25, 0.17, 0.11, 0.07, 0.037, 0.01, 0.003 }
-- Luck (treat luck x golden snowflake x2) multiplies the weight of ranks >= this, then the odds are normalized.
Pets.LuckFromRank = 5
-- ): Mythic and Secret throw pets were too easy (Santa's Village: any Mythic 1 in 9
-- at x1). Their rank weight is multiplied by this before luck and normalizing (Logic/ThrowMath.Odds), so the shown
-- ODDS are the cut ones too. x1 Santa's Village now: any Mythic ~1 in 41, Frostbite Dragon ~1 in 300.
Pets.RarityWeight = { Mythic = 0.2, Secret = 0.2 } :: { [string]: number }
-- ): the most a single pet of each rank can get after every luck,
-- however big the luck is; what a capped pet loses goes back to the uncapped pets in proportion (Logic/ThrowMath.Odds).
-- nil = no cap. Without caps the luck formula already levels off (rank 8 tends to 7.3%, rank 5 to 43.9% as luck
-- grows), so every Server Luck step still raises the rare odds; the caps are the safety net that also bounds a
-- favourite-treat pet (x2 weight) at any luck.
-- Economy v2: caps lowered with the base odds (rank 7 <= 8%, rank 8 <= 3% at any luck).
Pets.RankCap = { nil, nil, nil, nil, 0.30, 0.18, 0.08, 0.03 } :: { number? }
-- ): common pets (ranks below LuckFromRank) keep showing up at high luck. While their
-- natural share is >= Knee nothing changes (x1 is the base table); below it the share is squeezed onto
-- [Floor, Knee]: share = Floor + natural * (Knee - Floor) / Knee. It never goes under Floor and still falls as luck
-- grows, so every Server Luck step still raises the rare share (Logic/ThrowMath.Odds, before RankCap).
-- Economy v2: commons keep >= 35% of throws at any luck (was 15%), the squeeze starts below 60% (was 40%).
Pets.CommonShare = { Floor = 0.35, Knee = 0.60 }
-- A pet whose FavouriteTreat is the equipped treat gets this weight multiplier.
Pets.FavouriteMultiplier = 2

-- stylua: ignore
Pets.List = {
	-- Zone 1: Snowy Meadow ($1-25/s)
	{ Id = "SnowMouse", Name = "Snow Mouse", Zone = 1, Rank = 1, Rarity = "Common", IncomePerSec = 1, FavouriteTreat = "Carrot", Size = 0.45, Model = "SnowMouse", Color = "#F4F8FF" },
	{ Id = "YuleLogGuy", Name = "Yule Log Guy", Zone = 1, Rank = 2, Rarity = "Common", IncomePerSec = 2, FavouriteTreat = "Carrot", Size = 0.6, Model = "YuleLogGuy", Color = "#6B3E26" },
	{ Id = "MittenBunny", Name = "Mitten Bunny", Zone = 1, Rank = 3, Rarity = "Common", IncomePerSec = 3, FavouriteTreat = "Apple", Size = 0.6, Model = "MittenBunny", Color = "#D8CBB8" },
	{ Id = "SnowyOwl", Name = "Snowy Owl", Zone = 1, Rank = 4, Rarity = "Uncommon", IncomePerSec = 5, FavouriteTreat = "Banana", Size = 0.8, Model = "SnowyOwl", Color = "#DDE9F7" },
	{ Id = "ShrimpKitty", Name = "Shrimp Kitty", Zone = 1, Rank = 5, Rarity = "Uncommon", IncomePerSec = 8, FavouriteTreat = "Carrot", Size = 0.7, Model = "ShrimpKitty", Color = "#F2C9C0" },
	{ Id = "Hedgehog", Name = "Pinecone Hedgehog", Zone = 1, Rank = 6, Rarity = "Uncommon", IncomePerSec = 12, FavouriteTreat = "Banana", Size = 0.6, Model = "PineconeHedgehog", Color = "#9C7B5C" },
	{ Id = "ScarfPenguin", Name = "Scarf Penguin", Zone = 1, Rank = 7, Rarity = "Rare", IncomePerSec = 18, FavouriteTreat = "Apple", Size = 1.0, Model = "ScarfPenguin", Color = "#2B3A55" },
	{ Id = "FrostFox", Name = "Frost Fox", Zone = 1, Rank = 8, Rarity = "Epic", IncomePerSec = 25, FavouriteTreat = "Banana", Size = 1.3, Model = "FrostFox", Color = "#9FE3FF" },
	-- Zone 2: Pine Forest ($40-1K/s)
	{ Id = "PinefootMonkey", Name = "Pinefoot Monkey", Zone = 2, Rank = 1, Rarity = "Common", IncomePerSec = 40, FavouriteTreat = "Carrot", Size = 0.6, Model = "PinefootMonkey", Color = "#3F8A4A" },
	{ Id = "TangerineChimp", Name = "Tangerine Chimp", Zone = 2, Rank = 2, Rarity = "Common", IncomePerSec = 80, FavouriteTreat = "Carrot", Size = 0.65, Model = "TangerineChimp", Color = "#F28C28" },
	{ Id = "PineMarten", Name = "Pine Marten", Zone = 2, Rank = 3, Rarity = "Uncommon", IncomePerSec = 120, FavouriteTreat = "Banana", Size = 0.8, Model = "PineMarten", Color = "#7A4E2E" },
	{ Id = "MarshmallowCapybara", Name = "Marshmallow Capybara", Zone = 2, Rank = 4, Rarity = "Uncommon", IncomePerSec = 200, FavouriteTreat = "Corn", Size = 1.0, Model = "MarshmallowCapybara", Color = "#F2D3A6" },
	{ Id = "MossbackMoose", Name = "Mossback Moose", Zone = 2, Rank = 5, Rarity = "Uncommon", IncomePerSec = 320, FavouriteTreat = "Banana", Size = 2.2, Model = "MossbackMoose", Color = "#5A3B28" },
	{ Id = "Reindeer", Name = "Reindeer", Zone = 2, Rank = 6, Rarity = "Rare", IncomePerSec = 480, FavouriteTreat = "Corn", Size = 1.6, Model = "Reindeer", Color = "#9B6B45" },
	{ Id = "CocoaNinja", Name = "Cocoa Ninja", Zone = 2, Rank = 7, Rarity = "Rare", IncomePerSec = 720, FavouriteTreat = "Cheese", Size = 1.0, Model = "CocoaNinja", Color = "#F4F0EA" },
	{ Id = "ElkSpirit", Name = "Elk Spirit", Zone = 2, Rank = 8, Rarity = "Epic", IncomePerSec = 1000, FavouriteTreat = "Corn", Size = 1.8, Model = "ElkSpirit", Color = "#9AF0D8" },
	-- Zone 3: Frozen Lake ($1.5K-38K/s)
	{ Id = "SnowballCroc", Name = "Snowball Croc", Zone = 3, Rank = 1, Rarity = "Common", IncomePerSec = 1500, FavouriteTreat = "Apple", Size = 0.8, Model = "SnowballCroc", Color = "#5FB84A" },
	{ Id = "Puffin", Name = "Puffin", Zone = 3, Rank = 2, Rarity = "Uncommon", IncomePerSec = 3000, FavouriteTreat = "Apple", Size = 0.7, Model = "SkaterPuffin", Color = "#2A2A35" },
	{ Id = "FridgeCamel", Name = "Fridge Camel", Zone = 3, Rank = 3, Rarity = "Uncommon", IncomePerSec = 4500, FavouriteTreat = "Apple", Size = 1.1, Model = "FridgeCamel", Color = "#9FE3C9" },
	{ Id = "SnowglobeFrog", Name = "Snowglobe Frog", Zone = 3, Rank = 4, Rarity = "Uncommon", IncomePerSec = 7500, FavouriteTreat = "WatermelonSlice", Size = 0.9, Model = "SnowglobeFrog", Color = "#7ED9A0" },
	{ Id = "HotTubOtter", Name = "Hot Tub Otter", Zone = 3, Rank = 5, Rarity = "Rare", IncomePerSec = 12000, FavouriteTreat = "Corn", Size = 1.0, Model = "HotTubOtter", Color = "#C98A3E" },
	{ Id = "Walrus", Name = "Captain Walrus", Zone = 3, Rank = 6, Rarity = "Rare", IncomePerSec = 18000, FavouriteTreat = "WatermelonSlice", Size = 2.2, Model = "CaptainWalrus", Color = "#2C3E6B" },
	{ Id = "RoyalNarwhal", Name = "Royal Narwhal", Zone = 3, Rank = 7, Rarity = "Legendary", IncomePerSec = 27000, FavouriteTreat = "GingerbreadMan", Size = 2.0, Model = "RoyalNarwhal", Color = "#2FA8B8" },
	{ Id = "AuroraWhale", Name = "Aurora Whale", Zone = 3, Rank = 8, Rarity = "Secret", IncomePerSec = 38000, FavouriteTreat = "WatermelonSlice", Size = 70, Model = "AuroraWhale", Color = "#1E2A6E" },
	-- Zone 4: Ice Caves ($60K-1.5M/s)
	{ Id = "IceBat", Name = "Ice Bat", Zone = 4, Rank = 1, Rarity = "Uncommon", IncomePerSec = 60000, FavouriteTreat = "Cheese", Size = 0.8, Model = "IceBat", Color = "#3B2F8F" },
	{ Id = "CrystalBeetle", Name = "Crystal Beetle", Zone = 4, Rank = 2, Rarity = "Uncommon", IncomePerSec = 120000, FavouriteTreat = "Cheese", Size = 0.7, Model = "CrystalBeetle", Color = "#7FE0F0" },
	{ Id = "CactusElephant", Name = "Cactus Elephant", Zone = 4, Rank = 3, Rarity = "Uncommon", IncomePerSec = 180000, FavouriteTreat = "Cheese", Size = 1.2, Model = "CactusElephant", Color = "#7CC26B" },
	{ Id = "SnowLeopard", Name = "Snow Leopard", Zone = 4, Rank = 4, Rarity = "Rare", IncomePerSec = 300000, FavouriteTreat = "CandyCane", Size = 1.8, Model = "SnowLeopard", Color = "#D9DDE3" },
	{ Id = "Wolverine", Name = "Wolverine", Zone = 4, Rank = 5, Rarity = "Rare", IncomePerSec = 480000, FavouriteTreat = "WatermelonSlice", Size = 1.4, Model = "Wolverine", Color = "#4E3B2C" },
	{ Id = "IceGolem", Name = "Ice Golem", Zone = 4, Rank = 6, Rarity = "Epic", IncomePerSec = 720000, FavouriteTreat = "CandyCane", Size = 3.0, Model = "IceGolem", Color = "#A8D8F0" },
	{ Id = "AuroraKirin", Name = "Aurora Kirin", Zone = 4, Rank = 7, Rarity = "Legendary", IncomePerSec = 1100000, FavouriteTreat = "HotCocoa", Size = 2.2, Model = "AuroraKirin", Color = "#7FE6FF" },
	{ Id = "CrystalStag", Name = "Crystal Stag", Zone = 4, Rank = 8, Rarity = "Legendary", IncomePerSec = 1500000, FavouriteTreat = "CandyCane", Size = 2.4, Model = "CrystalStag", Color = "#9AF0FF" },
	-- Zone 5: Aurora Peak ($2.5M-62M/s)
	{ Id = "MountainGoat", Name = "Mountain Goat", Zone = 5, Rank = 1, Rarity = "Uncommon", IncomePerSec = 2500000, FavouriteTreat = "GingerbreadMan", Size = 1.6, Model = "MountainGoat", Color = "#ECE6DA" },
	{ Id = "SnowYak", Name = "Snow Yak", Zone = 5, Rank = 2, Rarity = "Uncommon", IncomePerSec = 5000000, FavouriteTreat = "GingerbreadMan", Size = 2.8, Model = "SnowYak", Color = "#5A4636" },
	{ Id = "AuroraMoth", Name = "Aurora Moth", Zone = 5, Rank = 3, Rarity = "Rare", IncomePerSec = 7500000, FavouriteTreat = "GingerbreadMan", Size = 1.0, Model = "AuroraMoth", Color = "#7CF5C8" },
	{ Id = "IcePhoenixChick", Name = "Ice Phoenix Chick", Zone = 5, Rank = 4, Rarity = "Rare", IncomePerSec = 12000000, FavouriteTreat = "FrostedDonut", Size = 0.9, Model = "IcePhoenixChick", Color = "#7FE6FF" },
	{ Id = "FrostWyrmling", Name = "Frost Wyrmling", Zone = 5, Rank = 5, Rarity = "Epic", IncomePerSec = 20000000, FavouriteTreat = "CandyCane", Size = 1.8, Model = "FrostWyrmling", Color = "#6FB8FF" },
	{ Id = "Yeti", Name = "Yeti", Zone = 5, Rank = 6, Rarity = "Legendary", IncomePerSec = 30000000, FavouriteTreat = "ChristmasPudding", Size = 3.5, Model = "Yeti", Color = "#EEF3FA" },
	{ Id = "GlacierShark", Name = "Glacier Shark", Zone = 5, Rank = 7, Rarity = "Mythic", IncomePerSec = 45000000, FavouriteTreat = "FrostedDonut", Size = 2.5, Model = "GlacierShark", Color = "#4AA3E8" },
	{ Id = "PlanetCow", Name = "Planet Cow", Zone = 5, Rank = 8, Rarity = "Secret", IncomePerSec = 62000000, FavouriteTreat = "FrostedDonut", Size = 70, Model = "PlanetCow", Color = "#2A3A9E" },
	-- Zone 6: Santa's Village ($100M-2.5B/s)
	{ Id = "ElfPup", Name = "Elf Pup", Zone = 6, Rank = 1, Rarity = "Rare", IncomePerSec = 100000000, FavouriteTreat = "HotCocoa", Size = 0.9, Model = "ElfPup", Color = "#3FA34D" },
	{ Id = "GingerGolem", Name = "Gingerbread Golem", Zone = 6, Rank = 2, Rarity = "Rare", IncomePerSec = 200000000, FavouriteTreat = "HotCocoa", Size = 3.0, Model = "GingerGolem", Color = "#B86A32" },
	{ Id = "ToySoldierBear", Name = "Toy Soldier Bear", Zone = 6, Rank = 3, Rarity = "Rare", IncomePerSec = 300000000, FavouriteTreat = "HotCocoa", Size = 1.6, Model = "ToySoldierBear", Color = "#D93A3A" },
	{ Id = "Nutcracker", Name = "Nutcracker", Zone = 6, Rank = 4, Rarity = "Epic", IncomePerSec = 500000000, FavouriteTreat = "GoldenStarCookie", Size = 2.4, Model = "Nutcracker", Color = "#C8323C" },
	{ Id = "KrampusGoat", Name = "Krampus Goat", Zone = 6, Rank = 5, Rarity = "Legendary", IncomePerSec = 800000000, FavouriteTreat = "ChristmasPudding", Size = 3.0, Model = "KrampusGoat", Color = "#3A2A2A" },
	{ Id = "SnowmanTitan", Name = "Snowman Titan", Zone = 6, Rank = 6, Rarity = "Mythic", IncomePerSec = 1200000000, FavouriteTreat = "GoldenStarCookie", Size = 45, Model = "SnowmanTitan", Color = "#DDEBFF" },
	{ Id = "BobsledCroc", Name = "Bobsled Croc", Zone = 6, Rank = 7, Rarity = "Mythic", IncomePerSec = 1800000000, FavouriteTreat = "ChristmasPudding", Size = 45, Model = "BobsledCroc", Color = "#1F8F4E" },
	{ Id = "FrostbiteDragon", Name = "Frostbite Dragon", Zone = 6, Rank = 8, Rarity = "Mythic", IncomePerSec = 2500000000, FavouriteTreat = "GoldenStarCookie", Size = 5.5, Model = "FrostbiteDragon", Color = "#6FD3FF" },

	-- Economy v3: zones 7-12 earn 2.6B x 1.18^(zone - 7) x 1.15^((rank -
	-- 1) / 7), rounded to 10M (2.6B .. 6.84B; were 3.9B .. 37T). Every price is capped by 2^53 (exact cash), so
	-- the last zones can only take days if their income stays close to Santa's Village (2.5B best).
	-- Zone 7 Polar Night
	{ Id = "AstroPug", Name = "Astro Pug", Zone = 7, Rank = 1, Rarity = "Rare", IncomePerSec = 2600000000, FavouriteTreat = "SnowCone", Size = 0.8, Model = "AstroPug", Color = "#C9A57A" },
	{ Id = "MeteorBoar", Name = "Meteor Boar", Zone = 7, Rank = 2, Rarity = "Rare", IncomePerSec = 2650000000, FavouriteTreat = "CaramelApple", Size = 1.3, Model = "MeteorBoar", Color = "#4A4048" },
	{ Id = "UfoFrog", Name = "UFO Frog", Zone = 7, Rank = 3, Rarity = "Epic", IncomePerSec = 2710000000, FavouriteTreat = "PeppermintLollipop", Size = 1.2, Model = "UfoFrog", Color = "#5DB848" },
	{ Id = "RocketTortoise", Name = "Rocket Tortoise", Zone = 7, Rank = 4, Rarity = "Epic", IncomePerSec = 2760000000, FavouriteTreat = "FrostCupcake", Size = 1.8, Model = "RocketTortoise", Color = "#C8343C" },
	{ Id = "NebulaLynx", Name = "Nebula Lynx", Zone = 7, Rank = 5, Rarity = "Legendary", IncomePerSec = 2820000000, FavouriteTreat = "BerryPie", Size = 1.6, Model = "NebulaLynx", Color = "#8A4FD0" },
	{ Id = "GalaxyWolf", Name = "Galaxy Wolf", Zone = 7, Rank = 6, Rarity = "Legendary", IncomePerSec = 2870000000, FavouriteTreat = "MacaronTower", Size = 2.6, Model = "GalaxyWolf", Color = "#2A3A9E" },
	{ Id = "StarforgeGolem", Name = "Starforge Golem", Zone = 7, Rank = 7, Rarity = "Mythic", IncomePerSec = 2930000000, FavouriteTreat = "GingerbreadHouse", Size = 4.5, Model = "StarforgeGolem", Color = "#2E2A40" },
	{ Id = "MoonMammoth", Name = "Moon Mammoth", Zone = 7, Rank = 8, Rarity = "Secret", IncomePerSec = 2990000000, FavouriteTreat = "AuroraJelly", Size = 70, Model = "MoonMammoth", Color = "#B8B4C8" },
	-- Zone 8 Gingerbread Town
	{ Id = "PeppermintPig", Name = "Peppermint Pig", Zone = 8, Rank = 1, Rarity = "Rare", IncomePerSec = 3070000000, FavouriteTreat = "FrostCupcake", Size = 0.8, Model = "PeppermintPig", Color = "#E8424A" },
	{ Id = "GumdropGecko", Name = "Gumdrop Gecko", Zone = 8, Rank = 2, Rarity = "Epic", IncomePerSec = 3130000000, FavouriteTreat = "BerryPie", Size = 0.7, Model = "GumdropGecko", Color = "#8ED83A" },
	{ Id = "LollipopLlama", Name = "Lollipop Llama", Zone = 8, Rank = 3, Rarity = "Epic", IncomePerSec = 3190000000, FavouriteTreat = "MacaronTower", Size = 1.6, Model = "LollipopLlama", Color = "#F27AB8" },
	{ Id = "FrostingFlamingo", Name = "Frosting Flamingo", Zone = 8, Rank = 4, Rarity = "Legendary", IncomePerSec = 3260000000, FavouriteTreat = "GingerbreadHouse", Size = 1.4, Model = "FrostingFlamingo", Color = "#F59AC0" },
	{ Id = "ToffeeTiger", Name = "Toffee Tiger", Zone = 8, Rank = 5, Rarity = "Legendary", IncomePerSec = 3320000000, FavouriteTreat = "AuroraJelly", Size = 1.8, Model = "ToffeeTiger", Color = "#E8962E" },
	{ Id = "CupcakeRhino", Name = "Cupcake Rhino", Zone = 8, Rank = 6, Rarity = "Mythic", IncomePerSec = 3390000000, FavouriteTreat = "CrystalCandy", Size = 2.2, Model = "CupcakeRhino", Color = "#B57FD8" },
	{ Id = "SugarDragon", Name = "Sugar Glass Dragon", Zone = 8, Rank = 7, Rarity = "Mythic", IncomePerSec = 3460000000, FavouriteTreat = "RoyalWinterCake", Size = 4, Model = "SugarDragon", Color = "#F2689A" },
	{ Id = "DonutDino", Name = "Donut Dino", Zone = 8, Rank = 8, Rarity = "Secret", IncomePerSec = 3530000000, FavouriteTreat = "FrostSundae", Size = 60, Model = "DonutDino", Color = "#7A4A2E" },
	-- Zone 9 Ice Age Valley
	{ Id = "MagmaMole", Name = "Magma Mole", Zone = 9, Rank = 1, Rarity = "Epic", IncomePerSec = 3620000000, FavouriteTreat = "GingerbreadHouse", Size = 0.7, Model = "MagmaMole", Color = "#3A3640" },
	{ Id = "ObsidianArmadillo", Name = "Obsidian Armadillo", Zone = 9, Rank = 2, Rarity = "Epic", IncomePerSec = 3690000000, FavouriteTreat = "AuroraJelly", Size = 0.9, Model = "ObsidianArmadillo", Color = "#1E2A3A" },
	{ Id = "FrostfireSalamander", Name = "Frostfire Salamander", Zone = 9, Rank = 3, Rarity = "Legendary", IncomePerSec = 3770000000, FavouriteTreat = "CrystalCandy", Size = 1.2, Model = "FrostfireSalamander", Color = "#E8622E" },
	{ Id = "BlazeLynx", Name = "Blaze Lynx", Zone = 9, Rank = 4, Rarity = "Legendary", IncomePerSec = 3840000000, FavouriteTreat = "RoyalWinterCake", Size = 1.5, Model = "BlazeLynx", Color = "#30303A" },
	{ Id = "MagmaRam", Name = "Magma Ram", Zone = 9, Rank = 5, Rarity = "Mythic", IncomePerSec = 3920000000, FavouriteTreat = "FrostSundae", Size = 2.2, Model = "MagmaRam", Color = "#6A3A28" },
	{ Id = "VolcanoTortoise", Name = "Volcano Tortoise", Zone = 9, Rank = 6, Rarity = "Mythic", IncomePerSec = 4000000000, FavouriteTreat = "HoneyPancakes", Size = 2.4, Model = "VolcanoTortoise", Color = "#4A4A58" },
	{ Id = "FrostfireGolem", Name = "Frostfire Golem", Zone = 9, Rank = 7, Rarity = "Secret", IncomePerSec = 4080000000, FavouriteTreat = "CottonCandyCloud", Size = 4.5, Model = "FrostfireGolem", Color = "#5AB8F0" },
	{ Id = "LavaLampGiraffe", Name = "Lava Lamp Giraffe", Zone = 9, Rank = 8, Rarity = "Secret", IncomePerSec = 4160000000, FavouriteTreat = "GummyBearJar", Size = 60, Model = "LavaLampGiraffe", Color = "#F2932E" },
	-- Zone 10 Under-Ice Sea
	{ Id = "BubbleCrab", Name = "Bubble Crab", Zone = 10, Rank = 1, Rarity = "Epic", IncomePerSec = 4270000000, FavouriteTreat = "RoyalWinterCake", Size = 0.7, Model = "BubbleCrab", Color = "#3A78D8" },
	{ Id = "IcicleSeahorse", Name = "Icicle Seahorse", Zone = 10, Rank = 2, Rarity = "Legendary", IncomePerSec = 4360000000, FavouriteTreat = "FrostSundae", Size = 0.9, Model = "IcicleSeahorse", Color = "#A8E2F5" },
	{ Id = "CoralAxolotl", Name = "Coral Axolotl", Zone = 10, Rank = 3, Rarity = "Legendary", IncomePerSec = 4450000000, FavouriteTreat = "HoneyPancakes", Size = 1.1, Model = "CoralAxolotl", Color = "#F27A8A" },
	{ Id = "AnglerPup", Name = "Angler Pup", Zone = 10, Rank = 4, Rarity = "Mythic", IncomePerSec = 4540000000, FavouriteTreat = "CottonCandyCloud", Size = 1, Model = "AnglerPup", Color = "#1E3A7A" },
	{ Id = "SubmarineSeal", Name = "Submarine Seal", Zone = 10, Rank = 5, Rarity = "Mythic", IncomePerSec = 4630000000, FavouriteTreat = "GummyBearJar", Size = 1.8, Model = "SubmarineSeal", Color = "#2E3A6A" },
	{ Id = "AuroraManta", Name = "Aurora Manta", Zone = 10, Rank = 6, Rarity = "Mythic", IncomePerSec = 4720000000, FavouriteTreat = "SnowMochi", Size = 2.6, Model = "AuroraManta", Color = "#6A4FC8" },
	{ Id = "AbyssLeviathan", Name = "Abyss Leviathan", Zone = 10, Rank = 7, Rarity = "Secret", IncomePerSec = 4820000000, FavouriteTreat = "ChocoFountain", Size = 5, Model = "AbyssLeviathan", Color = "#2E8A8A" },
	{ Id = "ShipwreckCrab", Name = "Shipwreck Crab", Zone = 10, Rank = 8, Rarity = "Secret", IncomePerSec = 4910000000, FavouriteTreat = "LavaCake", Size = 70, Model = "ShipwreckCrab", Color = "#B8483A" },
	-- Zone 11 Hot Springs
	{ Id = "CloudSheep", Name = "Cloud Sheep", Zone = 11, Rank = 1, Rarity = "Epic", IncomePerSec = 5040000000, FavouriteTreat = "CottonCandyCloud", Size = 1.2, Model = "CloudSheep", Color = "#F4F6FA" },
	{ Id = "HaloPup", Name = "Halo Pup", Zone = 11, Rank = 2, Rarity = "Legendary", IncomePerSec = 5140000000, FavouriteTreat = "GummyBearJar", Size = 0.9, Model = "HaloPup", Color = "#F2F0E8" },
	{ Id = "SeraphCat", Name = "Seraph Cat", Zone = 11, Rank = 3, Rarity = "Legendary", IncomePerSec = 5250000000, FavouriteTreat = "SnowMochi", Size = 1.3, Model = "SeraphCat", Color = "#EDE6D8" },
	{ Id = "SunLion", Name = "Sun Lion", Zone = 11, Rank = 4, Rarity = "Mythic", IncomePerSec = 5350000000, FavouriteTreat = "ChocoFountain", Size = 2.8, Model = "SunLion", Color = "#F2B83A" },
	{ Id = "CelestialUnicorn", Name = "Celestial Unicorn", Zone = 11, Rank = 5, Rarity = "Mythic", IncomePerSec = 5460000000, FavouriteTreat = "LavaCake", Size = 2.4, Model = "CelestialUnicorn", Color = "#E0F0F8" },
	{ Id = "AuroraPhoenix", Name = "Aurora Phoenix", Zone = 11, Rank = 6, Rarity = "Mythic", IncomePerSec = 5570000000, FavouriteTreat = "CometCookie", Size = 3, Model = "AuroraPhoenix", Color = "#8A5AD8" },
	{ Id = "DivineGriffin", Name = "Divine Griffin", Zone = 11, Rank = 7, Rarity = "Secret", IncomePerSec = 5680000000, FavouriteTreat = "FeastPlatter", Size = 4, Model = "DivineGriffin", Color = "#E8D8B0" },
	{ Id = "SkyKingdomTurtle", Name = "Sky Kingdom Turtle", Zone = 11, Rank = 8, Rarity = "Secret", IncomePerSec = 5800000000, FavouriteTreat = "GalaxyCake", Size = 70, Model = "SkyKingdomTurtle", Color = "#2EA8A0" },
	-- Zone 12 Frost Giant Ruins
	{ Id = "KnightHamster", Name = "Knight Hamster", Zone = 12, Rank = 1, Rarity = "Epic", IncomePerSec = 5950000000, FavouriteTreat = "ChocoFountain", Size = 0.7, Model = "KnightHamster", Color = "#E0A85A" },
	{ Id = "JesterFerret", Name = "Jester Ferret", Zone = 12, Rank = 2, Rarity = "Legendary", IncomePerSec = 6070000000, FavouriteTreat = "LavaCake", Size = 0.9, Model = "JesterFerret", Color = "#7A3A9A" },
	{ Id = "CastleSnail", Name = "Castle Snail", Zone = 12, Rank = 3, Rarity = "Legendary", IncomePerSec = 6190000000, FavouriteTreat = "CometCookie", Size = 1.2, Model = "CastleSnail", Color = "#5A9AE8" },
	{ Id = "PrismPeacock", Name = "Prism Peacock", Zone = 12, Rank = 4, Rarity = "Mythic", IncomePerSec = 6320000000, FavouriteTreat = "FeastPlatter", Size = 1.6, Model = "PrismPeacock", Color = "#4FD0E0" },
	{ Id = "IceKnightBear", Name = "Ice Knight Bear", Zone = 12, Rank = 5, Rarity = "Mythic", IncomePerSec = 6440000000, FavouriteTreat = "GalaxyCake", Size = 2.4, Model = "IceKnightBear", Color = "#D8E6F5" },
	{ Id = "CrownLion", Name = "Crown Lion", Zone = 12, Rank = 6, Rarity = "Mythic", IncomePerSec = 6570000000, FavouriteTreat = "GalaxyCake", Size = 2.8, Model = "CrownLion", Color = "#E8A040" },
	{ Id = "QueenWyvern", Name = "Crystal Queen Wyvern", Zone = 12, Rank = 7, Rarity = "Secret", IncomePerSec = 6710000000, FavouriteTreat = "GalaxyCake", Size = 4.5, Model = "QueenWyvern", Color = "#B89AE8" },
	{ Id = "CastleElephant", Name = "Castle Elephant", Zone = 12, Rank = 8, Rarity = "Secret", IncomePerSec = 6840000000, FavouriteTreat = "GalaxyCake", Size = 70, Model = "CastleElephant", Color = "#6A9AE0" },
	-- Premium egg (Robux only): % of the best pet (ECONOMY.md §7). the doc lists 5 shares for 6
	-- pets (150/200/300/500/900); the missing 5th is 700%.
	{ Id = "SnowglobeCat", Name = "Snowglobe Cat", Zone = 0, Rank = 1, Rarity = "Epic", IncomePerSec = 1000000000, Egg = "Premium", Size = 1.0, Model = "SnowglobeCat", Color = "#BDE6FF" },
	{ Id = "FlurryPegasus", Name = "Flurry Pegasus", Zone = 0, Rank = 2, Rarity = "Epic", IncomePerSec = 2000000000, Egg = "Premium", Size = 2.2, Model = "FlurryPegasus", Color = "#F2F7FF" },
	{ Id = "AuroraKitsune", Name = "Aurora Kitsune", Zone = 0, Rank = 3, Rarity = "Legendary", IncomePerSec = 4000000000, Egg = "Premium", Size = 1.4, Model = "AuroraKitsune", Color = "#8CF5D2" },
	{ Id = "PolarGriffin", Name = "Polar Griffin", Zone = 0, Rank = 4, Rarity = "Legendary", IncomePerSec = 8000000000, Egg = "Premium", Size = 2.8, Model = "PolarGriffin", Color = "#E8EEF5" },
	{ Id = "StarlightSeal", Name = "Starlight Seal", Zone = 0, Rank = 5, Rarity = "Mythic", IncomePerSec = 15000000000, Egg = "Premium", Size = 1.2, Model = "StarlightSeal", Color = "#3D3A8C" },
	{ Id = "CometDragon", Name = "Comet Dragon", Zone = 0, Rank = 6, Rarity = "Mythic", IncomePerSec = 30000000000, Egg = "Premium", Size = 4.0, Model = "CometDragon", Color = "#5FD0FF" },
	{ Id = "WinterWisp", Name = "Winter Wisp", Zone = 0, Rank = 7, Rarity = "Secret", IncomePerSec = 100000000000, Egg = "Premium", Size = 1.1, Model = "WinterWisp", Color = "#FFFFFF" },
	-- Regular egg (Robux, or cash at a growing price): % of the best pet.
	{ Id = "MittenKitten", Name = "Mitten Kitten", Zone = 0, Rank = 1, Rarity = "Rare", IncomePerSec = 20000000, Egg = "Regular", Size = 0.7, Model = "MittenKitten", Color = "#E85A6A" },
	{ Id = "CocoaPup", Name = "Cocoa Pup", Zone = 0, Rank = 2, Rarity = "Rare", IncomePerSec = 50000000, Egg = "Regular", Size = 0.8, Model = "CocoaPup", Color = "#7A4A2A" },
	{ Id = "SledHusky", Name = "Sled Husky", Zone = 0, Rank = 3, Rarity = "Epic", IncomePerSec = 120000000, Egg = "Regular", Size = 1.4, Model = "SledHusky", Color = "#B8C4D6" },
	{ Id = "SnowmanBear", Name = "Snowman Bear", Zone = 0, Rank = 4, Rarity = "Epic", IncomePerSec = 300000000, Egg = "Regular", Size = 1.8, Model = "SnowmanBear", Color = "#F7FAFF" },
	{ Id = "FrostyPanda", Name = "Frosty Panda", Zone = 0, Rank = 5, Rarity = "Legendary", IncomePerSec = 700000000, Egg = "Regular", Size = 1.6, Model = "FrostyPanda", Color = "#2E2E38" },
	{ Id = "GlacierTurtle", Name = "Glacier Turtle", Zone = 0, Rank = 6, Rarity = "Mythic", IncomePerSec = 1500000000, Egg = "Regular", Size = 2.0, Model = "GlacierTurtle", Color = "#4FB4C9" },
	-- Special pets (Zone 0, no Egg): granted directly (rewards, test grants), never rolled from throws or eggs.
	{ Id = "JingleReindeer", Name = "Jingle Reindeer", Zone = 0, Rank = 1, Rarity = "Legendary", IncomePerSec = 0, IncomePercent = 2.5, Size = 1.8, Model = "JingleReindeer", Color = "#AA5B47" },
	-- Golden Eagle, first pet from a Claude Design voxel GLB (wings up), Legendary, a bit large.
	{ Id = "GoldenEagle", Name = "Golden Eagle", Zone = 0, Rank = 1, Rarity = "Legendary", IncomePerSec = 1500000, Size = 2.0, Model = "GoldenEagle", Color = "#C8901E" },
} :: { Pet }

-- Retired pet ids from the overnight roster (PRs #14-#18) -> the new pet that takes their place, so a saved pet
-- with an old id keeps working (invariant 2: saved data is never rewritten; lookups go through Pets.ById, which
-- carries these aliases). Ids that kept their name (FrostFox, ScarfPenguin, GlacierShark, Hedgehog, ...) need none.
Pets.Retired = {
	-- 2026-11-25 Rodin batch: placeholder rows replaced by modelled pets (same zone, rank and income slot).
	Robin = "YuleLogGuy",
	SnowBunny = "MittenBunny",
	Ermine = "ShrimpKitty",
	Chipmunk = "PinefootMonkey",
	RedSquirrel = "TangerineChimp",
	Lynx = "MarshmallowCapybara",
	Moose = "MossbackMoose",
	BrownBear = "CocoaNinja",
	Lemming = "SnowballCroc",
	ArcticTern = "FridgeCamel",
	SealPup = "SnowglobeFrog",
	Otter = "HotTubOtter",
	Narwhal = "RoyalNarwhal",
	Beluga = "AuroraWhale",
	FrostLizard = "CactusElephant",
	PolarBear = "AuroraKirin",
	Mammoth = "PlanetCow",
	SnowQueenOwl = "SnowmanTitan",
	SleighReindeer = "BobsledCroc",
	SnowHare = "MittenBunny",
	Bullfinch = "YuleLogGuy",
	SnowOwlet = "SnowyOwl",
	Fawn = "Reindeer",
	PineOwl = "PineMarten",
	Squirrel = "TangerineChimp",
	Seal = "SnowglobeFrog",
	IceOtter = "HotTubOtter",
	AuroraSwan = "FridgeCamel",
	CaveBat = "IceBat",
	AuroraFox = "AuroraMoth",
	StarWhale = "AuroraWhale",
	FrostPhoenix = "IcePhoenixChick",
	IceDragon = "FrostbiteDragon",
	NorthStarElk = "ElkSpirit",
} :: { [string]: string }

-- Lookup by id: live ids plus the Retired aliases (pointing at their replacement). Iterate Pets.List, not this.
Pets.ById = {} :: { [string]: Pet }
for _, pet in Pets.List do
	Pets.ById[pet.Id] = pet
end
for old, new in Pets.Retired do
	Pets.ById[old] = Pets.ById[new]
end

-- The 8 throw pets of one zone, indexed by rank.
Pets.ByZone = {} :: { [number]: { Pet } }
for _, pet in Pets.List do
	if pet.Zone > 0 then
		local list = Pets.ByZone[pet.Zone] or {}
		Pets.ByZone[pet.Zone] = list
		list[pet.Rank] = pet
	end
end

-- Throw pets of one zone and rarity, in rank order.
function Pets.Of(zone: number, rarity: string): { Pet }
	local found = {}
	for _, pet in Pets.ByZone[zone] or {} do
		if pet.Rarity == rarity then
			table.insert(found, pet)
		end
	end
	return found
end

-- Egg-only pets of one egg, in rank order.
function Pets.OfEgg(eggId: string): { Pet }
	local found = {}
	for _, pet in Pets.List do
		if pet.Egg == eggId then
			table.insert(found, pet)
		end
	end
	table.sort(found, function(a, b)
		return a.Rank < b.Rank
	end)
	return found
end

return Pets
