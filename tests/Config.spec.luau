--!strict
-- Config integrity: odds sum to 1, prices rise, every referenced pet / product exists, models match rarities.
local T = require("./T")
local Rarities = require("../src/shared/Config/Rarities")
local Zones = require("../src/shared/Config/Zones")
local Pets = require("../src/shared/Config/Pets")
local Mutations = require("../src/shared/Config/Mutations")
local Treats = require("../src/shared/Config/Treats")
local Throw = require("../src/shared/Config/Throw")
local Snowflakes = require("../src/shared/Config/Snowflakes")
local Treadmills = require("../src/shared/Config/Treadmills")
local Plot = require("../src/shared/Config/Plot")
local Income = require("../src/shared/Config/Income")
local Eggs = require("../src/shared/Config/Eggs")
local Products = require("../src/shared/Config/Products")
local Rewards = require("../src/shared/Config/Rewards")
local Limits = require("../src/shared/Config/Limits")

local EPS = 1e-9

local function isHex(color: any): boolean
	return type(color) == "string" and string.match(color, "^#%x%x%x%x%x%x$") ~= nil
end

T.test("Rarities: unique ids, hex colours, Legendary and Mythic exist", function()
	local seen = {}
	for _, rarity in Rarities.List do
		T.ok(not seen[rarity.Id], "duplicate rarity " .. rarity.Id)
		seen[rarity.Id] = true
		T.ok(isHex(rarity.Color), rarity.Id .. " colour")
	end
	T.ok(Rarities.ById.Legendary and Rarities.ById.Mythic, "Legendary + Mythic")
end)

-- Zones 7-12: the place's Biomes 7-12 (StartDistance), PowerLevel = the normal-throw level.
T.test(
	"Zones: ECONOMY.md §3 + §10 - 12 contiguous bands (0..850, then the biomes 1038..2382) with power levels",
	function()
		local froms = { 0, 170, 340, 510, 680, 850, 1038, 1254, 1494, 1758, 2046, 2382 }
		local levels = { 1, 28, 62, 96, 130, 165, 171.6, 179.5, 188.1, 197.7, 208.1, 220.3 }
		T.eq(#Zones.List, 12, "zone count")
		for index, zone in Zones.List do
			T.eq(zone.Index, index, "index")
			T.eq(zone.From, froms[index], zone.Id .. " From")
			T.eq(zone.PowerLevel, levels[index], zone.Id .. " power level")
			T.eq(zone.To, if index < #Zones.List then froms[index + 1] else math.huge, zone.Id .. " To")
			T.ok(isHex(zone.Color), zone.Id .. " colour")
		end
		T.ok(Zones.LaneLength > Zones.List[#Zones.List].From, "lane reaches the last zone")
	end
)

T.test("Pets: 96 throw pets, 8 per zone with ranks 1-8 and rising income; valid fields", function()
	local count = 0
	for _, pet in Pets.List do
		T.eq(Pets.ById[pet.Id], pet, "unique id " .. pet.Id)
		T.ok(Rarities.ById[pet.Rarity], pet.Id .. " rarity")
		T.ok(pet.Size > 0, pet.Id .. " size")
		T.ok(isHex(pet.Color), pet.Id .. " colour")
		if pet.Zone > 0 then
			count += 1
			T.ok(Zones.List[pet.Zone], pet.Id .. " zone")
			T.ok(pet.IncomePerSec > 0, pet.Id .. " income")
			T.ok(pet.FavouriteTreat and Treats.ById[pet.FavouriteTreat], pet.Id .. " favourite treat")
			T.eq(pet.Egg, nil, pet.Id .. " is not an egg pet")
		elseif pet.Egg then
			T.ok(Eggs.ById[pet.Egg], pet.Id .. " egg pet has an egg")
			T.ok(pet.IncomePerSec > 0 and pet.IncomePercent == nil, pet.Id .. " fixed $/s")
		else
			-- Special pets: Zone 0 without an Egg, granted directly,
			-- never rolled from throws or eggs. Income may scale for limited rewards.
			T.ok(pet.IncomePerSec > 0 or (pet.IncomePercent or 0) > 0, pet.Id .. " special pet income")
		end
	end
	T.eq(count, 96, "throw pets")
	for zone in Zones.List do
		local pool = Pets.ByZone[zone]
		T.eq(#pool, 8, `zone {zone} pets`)
		for rank = 2, 8 do
			T.eq(pool[rank].Rank, rank, `zone {zone} rank {rank}`)
			T.ok(pool[rank].IncomePerSec > pool[rank - 1].IncomePerSec, `zone {zone} rank {rank} earns more`)
			T.ok(Rarities.Order[pool[rank].Rarity] >= Rarities.Order[pool[rank - 1].Rarity], `zone {zone} rarity order`)
		end
	end
end)

T.test(
	"Pets: ECONOMY.md §1 ratios - best ~25x worst in zones 1-6 (~1.15x in 7-12, §11), next zone first ~1.5-1.6x (7-12: ~1.03x)",
	function()
		local lines = {}
		for zone in Zones.List do
			local pool = Pets.ByZone[zone]
			local spread = pool[8].IncomePerSec / pool[1].IncomePerSec
			-- Economy v3: zones 7-12 are a flat ladder just above Santa's
			-- Village (x1.15 inside a zone, x1.18 a zone): every price is capped by 2^53 (exact cash), so the
			-- late game can only last days if the late income stays near zone 6's.
			if zone <= 6 then
				T.ok(spread >= 24 and spread <= 26, `zone {zone} best/worst {spread}`)
			else
				T.ok(spread >= 1.1 and spread <= 1.2, `zone {zone} best/worst {spread}`)
			end
			local jump = if zone > 1 then pool[1].IncomePerSec / Pets.ByZone[zone - 1][8].IncomePerSec else 0
			if zone > 1 and zone <= 6 then
				T.ok(jump >= 1.5 and jump <= 1.7, `zone {zone} first / previous best {jump}`)
			elseif zone > 6 then
				T.ok(jump > 1 and jump <= 1.1, `zone {zone} first / previous best {jump}`)
			end
			table.insert(lines, string.format("z%d best/worst %.1fx, first/prev best %.2fx", zone, spread, jump))
		end
		print("    " .. table.concat(lines, "; "))
	end
)

T.test("Pets: rank odds sum to 1 and fall with rank; luck from rank 5; favourite x2", function()
	T.eq(#Pets.RankOdds, 8, "8 ranks")
	local total = 0
	for rank, chance in Pets.RankOdds do
		total += chance
		if rank > 1 then
			T.ok(chance < Pets.RankOdds[rank - 1], `rank {rank} rarer`)
		end
	end
	T.near(total, 1, EPS, "rank odds")
	T.eq(Pets.LuckFromRank, 5, "luck shifts to ranks 5-8")
	T.eq(Pets.FavouriteMultiplier, 2, "favourite treat x2")
end)

T.test("Pets: model contracts are unique and assigned to their own pets", function()
	-- GoldenEagle: the owner's Claude Design model, added in the place on 2026-11-22 (exported in #59).
	local expected = {
		ScarfPenguin = "ScarfPenguin",
		FrostFox = "FrostFox", -- Rodin mesh (2026-11-25) replaced the brick FrostFox_Studs
		GlacierShark = "GlacierShark",
		GoldenEagle = "GoldenEagle",
		JingleReindeer = "JingleReindeer",
		-- Rodin (Hyper3D) mesh pets, tools/pets, 2026-11-25
		ElkSpirit = "ElkSpirit",
		SkaterPuffin = "Puffin", -- on the old Puffin row until the row is renamed
		CrystalBeetle = "CrystalBeetle",
		IceGolem = "IceGolem",
		CrystalStag = "CrystalStag",
		AuroraMoth = "AuroraMoth",
		FrostWyrmling = "FrostWyrmling",
		Yeti = "Yeti",
		GingerGolem = "GingerGolem",
		Nutcracker = "Nutcracker",
		KrampusGoat = "KrampusGoat",
		FrostbiteDragon = "FrostbiteDragon",
		SnowMouse = "SnowMouse", -- Rodin via MCP from concepts/SnowMouse/hero.png (2026-11-25)
		PineconeHedgehog = "Hedgehog",
		CaptainWalrus = "Walrus",
		IceBat = "IceBat",
		MittenBunny = "MittenBunny",
		MossbackMoose = "MossbackMoose",
		HotTubOtter = "HotTubOtter",
		RoyalNarwhal = "RoyalNarwhal",
		MarshmallowCapybara = "MarshmallowCapybara",
		CactusElephant = "CactusElephant",
		AuroraKirin = "AuroraKirin",
		YuleLogGuy = "YuleLogGuy",
		ShrimpKitty = "ShrimpKitty",
		PinefootMonkey = "PinefootMonkey",
		TangerineChimp = "TangerineChimp",
		CocoaNinja = "CocoaNinja",
		SnowballCroc = "SnowballCroc",
		FridgeCamel = "FridgeCamel",
		SnowglobeFrog = "SnowglobeFrog",
		AuroraWhale = "AuroraWhale",
		PlanetCow = "PlanetCow",
		SnowmanTitan = "SnowmanTitan",
		BobsledCroc = "BobsledCroc",
		ToySoldierBear = "ToySoldierBear",
		ElfPup = "ElfPup",
		IcePhoenixChick = "IcePhoenixChick",
		Wolverine = "Wolverine",
		SnowLeopard = "SnowLeopard",
		SnowYak = "SnowYak",
		MountainGoat = "MountainGoat",
		Reindeer = "Reindeer",
		PineMarten = "PineMarten",
		GlacierTurtle = "GlacierTurtle",
		FrostyPanda = "FrostyPanda",
		SnowmanBear = "SnowmanBear",
		CocoaPup = "CocoaPup",
		SnowyOwl = "SnowyOwl",
		MittenKitten = "MittenKitten",
		WinterWisp = "WinterWisp",
		CometDragon = "CometDragon",
		StarlightSeal = "StarlightSeal",
		AuroraKitsune = "AuroraKitsune",
		FlurryPegasus = "FlurryPegasus",
		SnowglobeCat = "SnowglobeCat",
		PolarGriffin = "PolarGriffin",
		SledHusky = "SledHusky",
		-- zones 7-12 (2026-11-27): skinned Rodin pets, model = id
		AstroPug = "AstroPug",
		MeteorBoar = "MeteorBoar",
		UfoFrog = "UfoFrog",
		RocketTortoise = "RocketTortoise",
		NebulaLynx = "NebulaLynx",
		GalaxyWolf = "GalaxyWolf",
		StarforgeGolem = "StarforgeGolem",
		MoonMammoth = "MoonMammoth",
		PeppermintPig = "PeppermintPig",
		GumdropGecko = "GumdropGecko",
		LollipopLlama = "LollipopLlama",
		FrostingFlamingo = "FrostingFlamingo",
		ToffeeTiger = "ToffeeTiger",
		CupcakeRhino = "CupcakeRhino",
		SugarDragon = "SugarDragon",
		DonutDino = "DonutDino",
		MagmaMole = "MagmaMole",
		ObsidianArmadillo = "ObsidianArmadillo",
		FrostfireSalamander = "FrostfireSalamander",
		BlazeLynx = "BlazeLynx",
		MagmaRam = "MagmaRam",
		VolcanoTortoise = "VolcanoTortoise",
		FrostfireGolem = "FrostfireGolem",
		LavaLampGiraffe = "LavaLampGiraffe",
		BubbleCrab = "BubbleCrab",
		IcicleSeahorse = "IcicleSeahorse",
		CoralAxolotl = "CoralAxolotl",
		AnglerPup = "AnglerPup",
		SubmarineSeal = "SubmarineSeal",
		AuroraManta = "AuroraManta",
		AbyssLeviathan = "AbyssLeviathan",
		ShipwreckCrab = "ShipwreckCrab",
		CloudSheep = "CloudSheep",
		HaloPup = "HaloPup",
		SeraphCat = "SeraphCat",
		SunLion = "SunLion",
		CelestialUnicorn = "CelestialUnicorn",
		AuroraPhoenix = "AuroraPhoenix",
		DivineGriffin = "DivineGriffin",
		SkyKingdomTurtle = "SkyKingdomTurtle",
		KnightHamster = "KnightHamster",
		JesterFerret = "JesterFerret",
		CastleSnail = "CastleSnail",
		PrismPeacock = "PrismPeacock",
		IceKnightBear = "IceKnightBear",
		CrownLion = "CrownLion",
		QueenWyvern = "QueenWyvern",
		CastleElephant = "CastleElephant",
	}
	local used = {}
	for _, pet in Pets.List do
		if pet.Model then
			T.eq(expected[pet.Model], pet.Id, pet.Id .. " model")
			T.ok(not used[pet.Model], "model used twice " .. pet.Model)
			used[pet.Model] = true
		end
	end
	for model in expected do
		T.ok(used[model], "model unused " .. model)
	end
	-- Sizes of the modelled pets are kept (PR #16 builds and the perf budget rely on them).
	T.eq(Pets.ById.ScarfPenguin.Size, 1.0, "penguin size")
	T.eq(Pets.ById.FrostFox.Size, 1.3, "fox size")
	T.eq(Pets.ById.GlacierShark.Size, 2.5, "shark size")
end)

T.test("Pets: size is per pet, not by zone (a far zone has a small pet)", function()
	local smallFar = false
	for _, pet in Pets.List do
		if pet.Zone >= 5 and pet.Size <= 1.5 then
			smallFar = true
		end
	end
	T.ok(smallFar, "expected at least one small pet in zone 5+")
end)

T.test("Pets: retired overnight ids resolve to a live pet (old saves keep working)", function()
	for old, new in Pets.Retired do
		T.ok(Pets.ById[new] and Pets.ById[new].Id == new, `{old} -> {new} exists`)
		T.eq(Pets.ById[old], Pets.ById[new], old .. " alias")
	end
	for _, id in { "SnowHare", "IceOtter", "StarWhale", "FrostPhoenix", "Squirrel" } do
		T.ok(Pets.ById[id], id .. " still resolves")
	end
end)

T.test("Mutations: ECONOMY.md §6 - two tables summing to 1, None first, x1.5/3/5/10/20", function()
	local normal, flake = 0, 0
	for _, mutation in Mutations.List do
		T.ok(mutation.Chance > 0, mutation.Id .. " normal chance")
		T.ok(mutation.SnowflakeChance >= 0, mutation.Id .. " snowflake chance")
		normal += mutation.Chance
		flake += mutation.SnowflakeChance
	end
	T.near(normal, 1, EPS, "normal chances")
	T.near(flake, 1, EPS, "snowflake chances")
	T.eq(Mutations.List[1].Id, "None", "None first")
	local expected = { None = 1, Golden = 1.5, Frost = 3, Aurora = 5, Crystal = 10, Rainbow = 20 }
	T.eq(#Mutations.List, 6, "None + 5 mutations")
	for id, multiplier in expected do
		T.eq(Mutations.ById[id].IncomeMultiplier, multiplier, id)
	end
	T.near(Mutations.ById.None.Chance, 0.795, EPS, "79.5% no mutation on a normal throw")
	local rainbow = Mutations.ById.Rainbow
	for _, mutation in Mutations.List do
		T.ok(rainbow.Chance <= mutation.Chance, "Rainbow rarest on a normal throw")
		if mutation.Id ~= "None" and mutation.Id ~= "Rainbow" then
			T.ok(Mutations.Visuals.TintStrength[mutation.Id], mutation.Id .. " has a look")
		end
	end
end)

T.test("Treats: ECONOMY.md §5 - 12 + 20 in order, first free, price / distance / luck strictly rising", function()
	T.eq(#Treats.List, 32, "treats: the doc's 12 + the owner's 20 (task 04)")
	T.eq(Treats.List[1].Price, 0, "first free")
	T.eq(Treats.List[1].Id, Treats.Default, "default is tier 1")
	-- economy v2 (2026-11-27): luck 1 -> 2.5 over the twelve (was the doc's 1 -> 7.5, which stacked to ~x30)
	local docLuck = { 1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.65, 1.8, 1.95, 2.1, 2.3, 2.5 }
	local docBonus = { 0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 34 }
	for i, treat in Treats.List do
		if i <= #docLuck then
			T.eq(treat.Luck, docLuck[i], treat.Id .. " luck")
			T.near(treat.DistanceMultiplier, 1 + docBonus[i] / 100, EPS, treat.Id .. " distance bonus")
		else
			-- the foods after the doc's ladder have no doc price
			T.eq(treat.DocPrice, treat.Price, treat.Id .. " doc price = price")
		end
		T.eq(Treats.Tier[treat.Id], i, treat.Id .. " tier")
		-- cash is a double: a price above 2^53 is not an exact whole number (a "$1 short" buy would pass)
		T.ok(treat.Price < 2 ^ 53 and treat.Price == math.floor(treat.Price), treat.Id .. " price is an exact integer")
		T.ok(Rarities.ById[treat.Rarity], treat.Id .. " rarity")
		if i > 1 then
			local before = Treats.List[i - 1]
			T.ok(treat.Price > before.Price, treat.Id .. " price")
			T.ok(treat.DistanceMultiplier > before.DistanceMultiplier, treat.Id .. " distance")
			T.ok(treat.Luck > before.Luck, treat.Id .. " luck rises")
			if i <= #docLuck then
				T.ok(treat.DocPrice > before.DocPrice, treat.Id .. " doc price")
			end
		end
	end
	for old, new in Treats.Retired do
		T.eq(Treats.ById[old], Treats.ById[new], old .. " alias")
	end
end)

T.test("Treadmills: first free, price and power per step rising, dash sane", function()
	T.eq(Treadmills.List[1].Price, 0, "first free")
	T.eq(Treadmills.List[1].Id, Treadmills.Default, "default")
	for i = 2, #Treadmills.List do
		local a, b = Treadmills.List[i - 1], Treadmills.List[i]
		T.ok(b.Price > a.Price, b.Id .. " price")
		T.ok(b.PowerPerStep > a.PowerPerStep, b.Id .. " power")
	end
	T.ok(Treadmills.Dash.Multiplier > 1 and Treadmills.Dash.MaxTapsPerSecond > 0, "dash")
end)

T.test("Throw: bands ordered from the top and end at 0; window and flight sane", function()
	local last = math.huge
	for _, band in Throw.Bands do
		T.ok(band.From < last, band.Id .. " ordered")
		T.ok(band.Multiplier >= 1, band.Id .. " multiplier")
		last = band.From
	end
	T.eq(last, 0, "last band catches everything")
	T.ok(Throw.Accept.MinHoldSeconds < Throw.Accept.MaxHoldSeconds, "accept window")
	T.ok(Throw.Flight.MinSeconds < Throw.Flight.MaxSeconds, "flight")
	T.ok(Throw.Distance.MaxDistance <= Zones.LaneLength, "max distance inside the lane")
	T.ok(Snowflakes.LuckMultiplier == 2, "snowflake x2 luck")
end)

T.test("Plot and Income: owner numbers", function()
	T.eq(Plot.StartSlots, 5, "start slots (B2)")
	T.eq(Plot.MaxSlots, 15, "max slots (B2)")
	T.ok(Plot.HeldScale < 1, "held pet shown smaller")
	-- #9: with no owner-uploaded clip the arms are posed procedurally; forearms forward, not over the head.
	local pose = Plot.HoldPose
	T.ok(pose.ShoulderPitch > 0 and pose.ShoulderPitch < 90, "hold: upper arms forward")
	T.ok(
		pose.ShoulderPitch + pose.ElbowPitch > 70 and pose.ShoulderPitch + pose.ElbowPitch < 120,
		"hold: forearms level"
	)
	T.ok(pose.BlendSeconds > 0 and pose.BlendSeconds <= 0.3, "hold: quick blend (juice rule 0.1-0.3 s)")
	T.ok(pose.WithinStuds > 0, "hold: posed near the camera only")
	T.eq(Income.TickSeconds, 1, "tick")
	T.eq(Income.OfflineCapHours, 24, "offline cap")
end)

T.test("Eggs: odds sum to 1, pets exist, products exist, non-random alternative exists", function()
	for _, egg in Eggs.List do
		local total = 0
		for _, entry in egg.Odds do
			T.ok(Pets.ById[entry.PetId], egg.Id .. " unknown pet " .. entry.PetId)
			total += entry.Chance
		end
		T.near(total, 1, EPS, egg.Id .. " odds")
		T.ok(Pets.ById[egg.NonRandom.PetId], egg.Id .. " non-random pet")
		T.ok(Products.Products[egg.NonRandom.ProductKey], egg.Id .. " non-random product")
		for _, amount in Eggs.Amounts do
			T.ok(Products.Products[egg.ProductKeys[amount]], `{egg.Id} x{amount} product`)
		end
	end
	T.ok(Eggs.ById.Premium and Eggs.ById.Regular, "Premium and Regular")
	T.eq(Eggs.ById.Premium.CashPrice, nil, "Premium is Robux only")
	T.eq(Eggs.ById.Regular.CashPrice, nil, "Regular is Robux only too")
end)

T.test("Eggs: pools are their own egg pets with a fixed $/s rising with rarity", function()
	local function shares(egg)
		local list = {}
		for _, entry in egg.Odds do
			local pet = Pets.ById[entry.PetId]
			T.eq(pet.Egg, egg.Id, entry.PetId .. " belongs to " .. egg.Id)
			table.insert(list, tostring(pet.IncomePerSec))
		end
		return table.concat(list, "/")
	end
	T.eq(
		shares(Eggs.ById.Premium),
		"1000000000/2000000000/4000000000/8000000000/15000000000/30000000000/100000000000",
		"premium $/s"
	)
	T.eq(shares(Eggs.ById.Regular), "20000000/50000000/120000000/300000000/700000000/1500000000", "regular $/s")
	T.eq(#Pets.OfEgg("Premium"), 7, "6 exclusive + 1 secret")
	T.eq(Pets.ById[Eggs.ById.Premium.Odds[7].PetId].Rarity, "Secret", "secret pet")
end)

T.test("Products: ids are whole numbers >= 0 (0 = SOON), prices positive", function()
	for _, group in { Products.Passes, Products.Products } do
		for key, product in group :: any do
			T.ok(type(product.Id) == "number" and product.Id >= 0 and product.Id % 1 == 0, key .. " id")
			T.ok(product.Robux > 0, key .. " robux")
		end
	end
end)

T.test("Rewards: 7 daily rewards with known kinds (no eggs); Limits sane", function()
	T.eq(#Rewards.Daily, 7, "days")
	for day, first in Rewards.Daily do
		local reward: Rewards.DailyReward? = first
		while reward do
			T.ok(reward.Kind == "Cash" or reward.Kind == "Power" or reward.Kind == "Luck", `day {day} kind`)
			T.ok((reward.Seconds or reward.LevelShare or 0) > 0, `day {day} amount`)
			reward = reward.Extra
		end
	end
	T.ok(Limits.RequestsPerSecond.Default > 0, "default rate")
	T.ok(Limits.InventoryCap > 0 and Limits.ReceiptHistory > 0, "caps")
end)
