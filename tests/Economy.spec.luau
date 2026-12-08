--!strict
-- ECONOMY.md v1 rules that are not throw maths: treats strictly in order, egg pets earn a LIVE % of the best pet
-- (never stale, never compounding), cash egg price grows with the best pet, old saves with retired ids never break.
local T = require("./T")
local EggIncome = require("../src/shared/Logic/EggIncome")
local Eggs = require("../src/shared/Config/Eggs")
local Income = require("../src/shared/Config/Income")
local Mutations = require("../src/shared/Config/Mutations")
local Packs = require("../src/shared/Logic/Packs")
local PetEconomy = require("../src/shared/Logic/PetEconomy")
local Pets = require("../src/shared/Config/Pets")
local Rarities = require("../src/shared/Config/Rarities")
local Template = require("../src/shared/Features/Services/DataService/Template")
local TreatOrder = require("../src/shared/Logic/TreatOrder")
local Treats = require("../src/shared/Config/Treats")

T.test("TreatOrder: any affordable tier can be bought; ownership and cash still apply", function()
	local owned = table.clone(Template.Template.OwnedTreats)
	local second, third = Treats.List[2], Treats.List[3]
	T.eq((TreatOrder.Next(owned) :: any).Id, second.Id, "a new player's next treat")
	T.eq(TreatOrder.CanBuy(third.Price, owned, third.Id), true, "can skip an unowned tier")
	T.eq(select(2, TreatOrder.CanBuy(1e18, owned, Treats.Default)), "Owned", "owned")
	T.eq(select(2, TreatOrder.CanBuy(1e18, owned, "Nope")), "Unknown", "unknown")
	T.eq(select(2, TreatOrder.CanBuy(1e18, owned, "StarGift")), "Unknown", "a retired alias can't be bought")
	T.eq(select(2, TreatOrder.CanBuy(1e18, owned, "Gingerbread")), "Unknown", "nor an id of the old list")
	T.eq(select(2, TreatOrder.CanBuy(second.Price - 1, owned, second.Id)), "NotEnoughCash", "cash")
	T.eq(TreatOrder.CanBuy(second.Price, owned, second.Id), true, "exact price")
	-- Buy everything in order: each step unlocks exactly the next one.
	for i = 2, #Treats.List do
		local treat = Treats.List[i]
		T.eq((TreatOrder.Next(owned) :: any).Id, treat.Id, `next is tier {i}`)
		T.eq(TreatOrder.CanBuy(treat.Price, owned, treat.Id), true, treat.Id)
		owned[treat.Id] = true
	end
	T.eq(TreatOrder.Next(owned), nil, "all bought")
end)

T.test(
	"TreatOrder: an old id that still turns up (not yet migrated) counts as the treat of its slot, gaps fill in order",
	function()
		-- old ids of slots 1, 4 and 7 (StarGift is the overnight name of slot 7)
		local owned = { Cookie = true, Tangerine = true, StarGift = true }
		T.ok(TreatOrder.Owns(owned, Treats.List[1].Id), "Cookie counts as slot 1")
		T.ok(TreatOrder.Owns(owned, Treats.List[4].Id), "Tangerine counts as slot 4")
		T.ok(TreatOrder.Owns(owned, Treats.List[7].Id), "StarGift counts as slot 7")
		T.eq((TreatOrder.Next(owned) :: any).Id, Treats.List[2].Id, "fills the gap first")
		owned[Treats.List[2].Id], owned[Treats.List[3].Id] = true, true
		T.eq((TreatOrder.Next(owned) :: any).Id, Treats.List[5].Id, "skips the owned slot 4")
		owned[Treats.List[5].Id], owned[Treats.List[6].Id] = true, true
		T.eq((TreatOrder.Next(owned) :: any).Id, Treats.List[8].Id, "skips slot 7 (owned as StarGift)")
		T.ok(Treats.ById.StarGift == Treats.List[7], "an equipped StarGift still resolves, to slot 7")
	end
)

T.test("Treats: twelve foods named after their models, every slot's numbers kept", function()
	-- the list before the change: Price, DocPrice, DistanceMultiplier, Luck, Grade by slot (PR #34 table)
	-- stylua: ignore
	local before = {
		{ 0, 0, 1.00, 1.0, 1 }, { 100, 30, 1.03, 1.1, 1 }, { 600, 150, 1.06, 1.2, 1 },
		-- prices of slots 4-12 x2 (the game was beaten too fast); every other number kept
		-- economy v2 (2026-11-27): slots 5-12 x2 again with a rising late step, luck 1 -> 2.5 (was 1 -> 7.5)
		{ 12000, 4000, 1.09, 1.3, 2 }, { 120000, 20000, 1.12, 1.4, 2 }, { 480000, 200000, 1.15, 1.5, 3 },
		{ 1600000, 1000000, 1.18, 1.65, 3 }, { 4800000, 12000000, 1.21, 1.8, 4 }, { 12000000, 60000000, 1.24, 1.95, 4 },
		{ 46000000, 650000000, 1.27, 2.1, 5 }, { 110000000, 3200000000, 1.30, 2.3, 5 },
		{ 210000000, 30000000000, 1.34, 2.5, 6 },
	}
	-- stylua: ignore
	local ids = {
		"Carrot", "Apple", "Banana", "Corn", "Cheese", "WatermelonSlice",
		"GingerbreadMan", "CandyCane", "HotCocoa", "FrostedDonut", "ChristmasPudding", "GoldenStarCookie",
	}
	local names = {
		WatermelonSlice = "Watermelon Slice",
		GingerbreadMan = "Gingerbread Man",
		GoldenStarCookie = "Golden Star Cookie",
	}
	T.ok(#Treats.List >= 12, "the twelve foods stay first")
	local rarities: { [string]: number } = {}
	for index = 1, 12 do
		local treat = Treats.List[index]
		local was = before[index]
		T.eq(treat.Id, ids[index], "slot " .. index .. " is the owner's model name")
		T.eq(treat.Price, was[1], treat.Id .. ": price kept")
		T.eq(treat.DocPrice, was[2], treat.Id .. ": doc price kept")
		T.eq(treat.DistanceMultiplier, was[3], treat.Id .. ": distance kept")
		T.eq(treat.Luck, was[4], treat.Id .. ": luck kept")
		T.eq(treat.Grade, was[5], treat.Id .. ": tier kept")
		T.ok(
			string.match(treat.Id, "^%u%a+$") ~= nil and not string.find(treat.Name, "  ", 1, true),
			treat.Id .. ": id and name shape"
		)
		-- the name is the id with spaces between its words
		T.eq((string.gsub(treat.Name, " ", "")), treat.Id, treat.Id .. ": the name is the spaced id")
		if names[treat.Id] then
			T.eq(treat.Name, names[treat.Id], treat.Id .. ": the owner's spelling")
		end
		rarities[treat.Rarity] = (rarities[treat.Rarity] or 0) + 1
		T.eq(Treats.Tier[treat.Id], index, treat.Id .. ": order = index")
	end
	T.eq(Treats.Default, "Carrot", "the free first one")
	T.eq(Treats.List[1].Price, 0, "the first one is free")
	T.eq(rarities.Common, 3, "Common x3")
	T.eq(rarities.Uncommon, 2, "Uncommon x2")
	T.eq(rarities.Rare, 2, "Rare x2")
	T.eq(rarities.Epic, 2, "Epic x2")
	T.eq(rarities.Legendary, 2, "Legendary x2")
	T.eq(rarities.Mythic, 1, "Mythic x1")
	-- the rarity never goes down along the list, and one tier is one rarity
	for index = 2, #Treats.List do
		local a, b = Treats.List[index - 1], Treats.List[index]
		T.ok(Rarities.Order[b.Rarity] >= Rarities.Order[a.Rarity], b.Id .. ": rarity does not go down")
		T.eq(a.Grade == b.Grade, a.Rarity == b.Rarity, b.Id .. ": a tier is a rarity")
	end
	-- every pet's favourite is a real treat of today's list
	for _, pet in Pets.List do
		if pet.FavouriteTreat then
			local treat = Treats.ById[pet.FavouriteTreat]
			T.ok(
				treat ~= nil and treat.Id == pet.FavouriteTreat,
				pet.Id .. ": favourite " .. pet.FavouriteTreat .. " is a current id"
			)
		end
	end
	T.eq(#Treats.Legacy, 12, "the old list is kept for the migration")
	for index, old in Treats.Legacy do
		T.eq(Treats.LegacySlot[old], index, old .. ": old slot")
		T.ok(Treats.ById[old] ~= nil, old .. ": still resolves to a treat")
	end
	T.eq(Treats.LegacySlot.StarGift, 7, "the overnight id maps to slot 7")
	T.eq(Treats.Retired.CandyCane, nil, "CandyCane is a current id, never an alias")
	T.eq(Treats.Retired.FrostedDonut, nil, "FrostedDonut is a current id, never an alias")
	T.eq(Treats.Retired.Cookie, "Carrot", "an old id that is free resolves to its slot")
end)

T.test("Treats (task 04): the owner's 20 lost foods follow the 12, additive, named after their models", function()
	-- ReplicatedStorage.Assets.Food models with attribute Order 13-32 (in the place since 2026-11-25)
	-- stylua: ignore
	local ids = {
		"SnowCone", "CaramelApple", "PeppermintLollipop", "FrostCupcake", "BerryPie", "MacaronTower",
		"GingerbreadHouse", "AuroraJelly", "CrystalCandy", "RoyalWinterCake", "FrostSundae", "HoneyPancakes",
		"CottonCandyCloud", "GummyBearJar", "SnowMochi", "ChocoFountain", "LavaCake", "CometCookie", "FeastPlatter",
		"GalaxyCake",
	}
	T.eq(#Treats.List, 12 + #ids, "12 + 20 foods")
	local legacy: { [string]: boolean } = {}
	for _, old in Treats.Legacy do
		legacy[old] = true
	end
	for older in Treats.LegacyAlias do
		legacy[older] = true
	end
	for offset, id in ids do
		local index = 12 + offset
		local treat = Treats.List[index]
		T.eq(treat.Id, id, "slot " .. index .. " is the model with Order " .. index)
		T.eq(Treats.Tier[id], index, id .. ": order = index")
		T.eq(legacy[id], nil, id .. ": never an id of an old list (the migration owns those)")
		T.eq(Treats.Retired[id], nil, id .. ": not an alias")
		T.eq((string.gsub(treat.Name, " ", "")), id, id .. ": the name is the spaced id")
		T.ok(treat.Rarity == "Mythic" or treat.Rarity == "Secret", id .. ": past the Mythic top")
		T.ok(treat.Grade >= Treats.List[12].Grade, id .. ": tier does not go down")
		T.ok(string.match(treat.Color, "^#%x%x%x%x%x%x$") ~= nil, id .. ": hex colour")
	end
	-- the throw-distance gain of the new foods stays small: zone 5 remains a many-session goal (Pacing.spec)
	T.ok(Treats.List[#Treats.List].DistanceMultiplier <= 1.5, "top food distance <= x1.5")
end)
T.test(
	"EggIncome: best rate ignores egg pets and unknown ids; an egg pet earns its fixed $/s x own mutation",
	function()
		local pets = {
			a = { Id = "FrostFox", Mutation = "None" }, -- 25
			b = { Id = "Robin", Mutation = "Rainbow" }, -- 2 x20 = 40
			c = { Id = "WinterWisp", Mutation = "Rainbow", Income = 1e9 }, -- egg pet: never "best"; old saved Income ignored
			d = { Id = "Retired???", Mutation = "None" },
		}
		T.eq(EggIncome.BestRate(pets), 25, "best non-egg pet by BASE income: the Rainbow Robin (2 x20) does not win")
		-- egg pets earn a FIXED $/s, whatever the player's best pet
		T.eq(EggIncome.Rate("SnowglobeCat", "None", 40), 1000000000, "fixed premium")
		T.eq(EggIncome.Rate("SnowglobeCat", "None", 1e12), 1000000000, "the best pet does not matter")
		T.eq(EggIncome.Rate("WinterWisp", "None", 40), 100000000000, "secret")
		T.eq(EggIncome.Rate("GlacierTurtle", "None", 40), 1500000000, "regular top")
		T.eq(
			EggIncome.Rate("SnowglobeCat", "Golden", 40),
			1000000000 * Mutations.ById.Golden.IncomeMultiplier,
			"own mutation on top"
		)
		T.eq(
			EggIncome.Rate("FrostFox", "Frost", 40),
			25 * Mutations.ById.Frost.IncomeMultiplier,
			"throw pet ignores best"
		)
		T.eq(Eggs.MinBestRate, Pets.ByZone[1][1].IncomePerSec, "floor = zone 1 rank 1")
		T.eq(
			EggIncome.Rate("JingleReindeer", "None", 0),
			2.5 * Eggs.MinBestRate,
			"the calendar pet keeps its % (floored)"
		)
		T.eq(EggIncome.Rate("SnowglobeCat", "None"), 1000000000, "no best given: still fixed")
		T.eq(EggIncome.Rate("Unknown", "None", 40), 0, "unknown pet")
		for _, egg in Eggs.List do
			for _, entry in egg.Odds do
				local pet = Pets.ById[entry.PetId]
				T.eq(EggIncome.Rate(entry.PetId, "None", 1e6), pet.IncomePerSec, entry.PetId)
			end
		end
	end
)

T.test("EggIncome: an egg pet's income is fixed - a better throw pet does not change it", function()
	local pets: { [string]: any } = {
		["1"] = { Uid = "1", Id = "PolarGriffin", Mutation = "None" }, -- 500%
		["2"] = { Uid = "2", Id = "SnowMouse", Mutation = "None" }, -- 1
	}
	local plot = { ["1"] = "1" }
	local fixed = Pets.ById.PolarGriffin.IncomePerSec
	T.eq(PetEconomy.PlotRate(plot, pets), fixed, "fixed $/s")
	pets["3"] = { Uid = "3", Id = "FrostFox", Mutation = "None" } -- 25, in the inventory (not on the plot)
	T.eq(PetEconomy.PlotRate(plot, pets), fixed, "a better best pet does not change it")
	pets["4"] = { Uid = "4", Id = "Otter", Mutation = "Rainbow" }
	T.eq(PetEconomy.PlotRate(plot, pets), fixed, "still fixed")
	T.eq(Packs.IncomePerSec(pets, plot), PetEconomy.PlotRate(plot, pets), "packs use the same rate")
	local offline = PetEconomy.Offline(PetEconomy.PlotRate(plot, pets), 1000, 1000 + 7200)
	T.eq(offline, math.floor(fixed * 7200 * Income.OfflineMultiplier), "offline uses it too")
end)

T.test("EggIncome: no compounding - more and better egg pets never raise the best rate", function()
	local pets: { [string]: any } = { ["1"] = { Uid = "1", Id = "FrostFox", Mutation = "None" } }
	local plot: { [string]: string } = {}
	for i = 2, 7 do
		local uid = tostring(i)
		pets[uid] = { Uid = uid, Id = "WinterWisp", Mutation = "Rainbow" }
		plot[uid] = uid
	end
	T.eq(EggIncome.BestRate(pets), 25, "egg pets are never the best")
	T.eq(
		PetEconomy.PlotRate(plot, pets),
		6 * Pets.ById.WinterWisp.IncomePerSec * 20,
		"each = fixed x Rainbow, linear in count"
	)
end)

T.test(
	"EggIncome: an old save's egg pet (stored Income, or none) earns the live rate; unknown ids never error",
	function()
		local pets: { [string]: any } = {
			["1"] = { Uid = "1", Id = "PolarGriffin", Mutation = "Crystal", Income = 123 },
			["2"] = { Uid = "2", Id = "CometDragon", Mutation = "None" },
			["3"] = { Uid = "3", Id = "FrostFox", Mutation = "None" },
			["4"] = { Uid = "4", Id = "Bogus", Mutation = "Bogus" },
		}
		local plot = { ["1"] = "1", ["2"] = "2", ["3"] = "3", ["4"] = "4" }
		local expected = Pets.ById.PolarGriffin.IncomePerSec * Mutations.ById.Crystal.IncomeMultiplier
			+ Pets.ById.CometDragon.IncomePerSec
			+ 25
		T.eq(PetEconomy.PlotRate(plot, pets), expected, "saved Income ignored")
		T.eq(PetEconomy.PetRate("FrostFox", "None"), 25, "throw pet uses Config")
		T.eq(PetEconomy.PetRate("IceOtter", "None"), Pets.ById.Otter.IncomePerSec, "retired id")
		T.eq(PetEconomy.PetRate("Unknown", "Unknown"), 0, "unknown pet")
		T.eq(PetEconomy.PetRate("FrostFox", "Unknown"), 25, "unknown mutation = x1")
	end
)

T.test("EggIncome: cash price = max(floor, minutes of the best pet); no egg is sold for cash", function()
	local regular = Eggs.DailyFullInventoryCash :: any
	T.eq(EggIncome.CashPrice(regular, 0), regular.CashPrice, "floor for a new player")
	T.eq(EggIncome.CashPrice(regular, 1000), (regular.CashBestMinutes :: number) * 60 * 1000, "grows with the best pet")
	T.ok((EggIncome.CashPrice(regular, 1e6) :: number) > (EggIncome.CashPrice(regular, 1e3) :: number), "monotonic")
	T.eq(EggIncome.CashPrice(Eggs.ById.Premium, 1e6), nil, "Robux only")
	T.eq(EggIncome.CashPrice(Eggs.ById.Regular, 1e6), nil, "Regular is Robux only")
end)

-- (2026-11-25): a player placed an egg / pass pet and the plot income jumped ~7x, because the best pet's
-- mutation multiplied the egg pet too. Every mutation now multiplies only its own pet, and the pet's $/s is the same
-- in the hand, on the plot and after a rejoin (saved data round trip).
T.test("Income: an egg / special pet earns the same $/s held, placed and after a rejoin; each mutation once", function()
	local pets: { [string]: any } = {
		["1"] = { Uid = "1", Id = "SealPup", Mutation = "Crystal" }, -- 7500 x10 on the plot
		["2"] = { Uid = "2", Id = "Otter", Mutation = "None" }, -- 12000, the best BASE income, in the backpack
		["3"] = { Uid = "3", Id = "StarlightSeal", Mutation = "Golden" }, -- Premium 700%, held
		["4"] = { Uid = "4", Id = "JingleReindeer", Mutation = "None" }, -- special 250%, held
	}
	local plot: { [string]: string } = { ["1"] = "1" }
	local base = PetEconomy.PlotRate(plot, pets)
	T.eq(base, 7500 * Mutations.ById.Crystal.IncomeMultiplier, "only the Crystal pet on the plot")
	local best = EggIncome.BestRate(pets)
	T.eq(best, 12000, "best = base income; the Crystal x10 stays on its own pet")

	local heldSeal = PetEconomy.PetRate("StarlightSeal", "Golden", best)
	local heldDeer = PetEconomy.PetRate("JingleReindeer", "None", best)
	T.eq(
		heldSeal,
		Pets.ById.StarlightSeal.IncomePerSec * Mutations.ById.Golden.IncomeMultiplier,
		"fixed x its own Golden, once"
	)
	T.eq(heldDeer, 2.5 * 12000, "250% x best base")

	plot["2"] = "3"
	local placed = PetEconomy.PlotRate(plot, pets)
	T.eq(placed - base, heldSeal, "placing adds exactly the held card's rate")
	T.eq(EggIncome.BestRate(pets), best, "a placed egg pet never feeds the best rate")
	plot["3"] = "4"
	T.eq(PetEconomy.PlotRate(plot, pets) - placed, heldDeer, "the special pet adds exactly its card rate")

	-- Rejoin: the saved tables come back as fresh copies (no shared state, string keys).
	local savedPets: { [string]: any } = {}
	for uid, pet in pets do
		savedPets[uid] = table.clone(pet)
	end
	local savedPlot = table.clone(plot)
	T.eq(PetEconomy.PlotRate(savedPlot, savedPets), PetEconomy.PlotRate(plot, pets), "same rate after a rejoin")
	T.eq(
		PetEconomy.PetRate("StarlightSeal", "Golden", EggIncome.BestRate(savedPets)),
		heldSeal,
		"same card rate after a rejoin"
	)
	-- the best pet's mutation never reaches the egg pet (WS1); since
	T.eq(heldDeer, 2.5 * 12000, "the % pet uses the best BASE income, not the Crystal x10")
end)
