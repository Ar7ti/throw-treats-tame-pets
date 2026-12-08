--!strict
-- Treats = the food the player throws: the first is free, the rest are bought with cash
-- STRICTLY IN ORDER, kept forever (infinite), one equipped. A better treat flies
-- farther AND adds luck: DistanceMultiplier = 1 + the doc's distance bonus (Config/Throw formula), Luck multiplies
-- the weight of pet ranks >= Pets.LuckFromRank. A pet whose FavouriteTreat is the equipped treat weighs x2.
-- Order = list index (Treats.Tier). Grade = the "Tier N" bar of the Food Shop card, Rarity = the card's colour.
-- DocPrice = the owner's price in ECONOMY.md; Price = the live price after the Lune pacing simulation
-- (tests/pacing/, PR #34 table). Prices strictly increase (tests). x1.5-2"):
-- slots 4-12 x2, slots 13+ x1.5; Carrot / Apple / Banana unchanged so the first minutes stay quick.
-- [decided overnight, #32 QA] §8 wins over the §1.5 "each next x5-x10" rule for treats 4-12: the next treat costs
-- ~4 min of the income the player has when it becomes the next one (tests/Pacing.spec pins 1.5-6 min each).
--
-- ): the twelve slots are the twelve foods whose models he saved in the place
-- (ReplicatedStorage.Assets.Food.<Id>, PrimaryPart "Center", attribute Order = the index here). Id = the model's
-- name. Every slot kept its Price, DocPrice, Luck, DistanceMultiplier and Grade BY INDEX; only Id, Name, Rarity and
-- Color changed. Rarities: Common x3, Uncommon x2, Rare x2, Epic x2, Legendary x2, Mythic x1.
-- ): slots 13-32 are the twenty more foods he had built in the place (models with Order
-- 13-32) whose rows were never added here. New ids only (additive): old saves and slots 1-12 are unchanged.

-- Economy v2: Luck 1 -> 2.5 over slots 1-12 and -> 4 at slot 32 (was 7.5 /
-- 17.5: with distance luck and a snowflake that stacked to ~x30 and the top pets dropped before the commons); prices
-- of slots 5-12 x2, 13-22 up to ~x12, the Secret foods narrow back to the old top (all < 2^53).

export type Treat = {
	Id: string,
	Name: string,
	Grade: number,
	Rarity: string,
	Price: number,
	DocPrice: number,
	DistanceMultiplier: number,
	Luck: number,
	Color: string,
}

local Treats = {}

-- stylua: ignore
Treats.List = {
	{ Id = "Carrot", Name = "Carrot", Grade = 1, Rarity = "Common", Price = 0, DocPrice = 0, DistanceMultiplier = 1.00, Luck = 1.0, Color = "#FF8A2E" },
	{ Id = "Apple", Name = "Apple", Grade = 1, Rarity = "Common", Price = 100, DocPrice = 30, DistanceMultiplier = 1.03, Luck = 1.1, Color = "#E8312F" },
	{ Id = "Banana", Name = "Banana", Grade = 1, Rarity = "Common", Price = 600, DocPrice = 150, DistanceMultiplier = 1.06, Luck = 1.2, Color = "#FFE04A" },
	{ Id = "Corn", Name = "Corn", Grade = 2, Rarity = "Uncommon", Price = 12000, DocPrice = 4000, DistanceMultiplier = 1.09, Luck = 1.3, Color = "#FFD23F" },
	{ Id = "Cheese", Name = "Cheese", Grade = 2, Rarity = "Uncommon", Price = 120000, DocPrice = 20000, DistanceMultiplier = 1.12, Luck = 1.4, Color = "#FFC531" },
	{ Id = "WatermelonSlice", Name = "Watermelon Slice", Grade = 3, Rarity = "Rare", Price = 480000, DocPrice = 200000, DistanceMultiplier = 1.15, Luck = 1.5, Color = "#FF5D6C" },
	{ Id = "GingerbreadMan", Name = "Gingerbread Man", Grade = 3, Rarity = "Rare", Price = 1600000, DocPrice = 1000000, DistanceMultiplier = 1.18, Luck = 1.65, Color = "#B8743A" },
	{ Id = "CandyCane", Name = "Candy Cane", Grade = 4, Rarity = "Epic", Price = 4800000, DocPrice = 12000000, DistanceMultiplier = 1.21, Luck = 1.8, Color = "#FF4D5E" },
	{ Id = "HotCocoa", Name = "Hot Cocoa", Grade = 4, Rarity = "Epic", Price = 12000000, DocPrice = 60000000, DistanceMultiplier = 1.24, Luck = 1.95, Color = "#7A4A2A" },
	{ Id = "FrostedDonut", Name = "Frosted Donut", Grade = 5, Rarity = "Legendary", Price = 46000000, DocPrice = 650000000, DistanceMultiplier = 1.27, Luck = 2.1, Color = "#FF9ECF" },
	{ Id = "ChristmasPudding", Name = "Christmas Pudding", Grade = 5, Rarity = "Legendary", Price = 110000000, DocPrice = 3200000000, DistanceMultiplier = 1.30, Luck = 2.3, Color = "#6B3A22" },
	{ Id = "GoldenStarCookie", Name = "Golden Star Cookie", Grade = 6, Rarity = "Mythic", Price = 210000000, DocPrice = 30000000000, DistanceMultiplier = 1.34, Luck = 2.5, Color = "#FFD84A" },
	-- ): the twenty foods he had built in the place (Assets.Food, Order 13-32) and whose
	-- rows never reached this list. No ECONOMY.md price: DocPrice = Price. Draft balance: price x3 a step (x2.2 from Order 23: every price stays an exact whole number of cash, < 2^53),
	-- +0.005 distance (zone 5 stays a 100-min goal) and +0.5 luck a step; Mythic up to Order 22, Secret (Grade 7) after.
	-- Economy v3: Crystal Candy .. Galaxy Cake are the late cash gate, packed
	-- under 2^53: $30T / $100T / $250T / $500T / $800T / $2Qa / $3Qa / $4Qa / $5Qa / $6Qa / $7.2Qa / $8.6Qa (were
	-- $11T / $39T / $65T / $110T / $190T / $320T / $580T / $940T / $1.7Qa / $2.7Qa / $4.8Qa / $8.2Qa).
	{ Id = "SnowCone", Name = "Snow Cone", Grade = 6, Rarity = "Mythic", Price = 520000000, DocPrice = 520000000, DistanceMultiplier = 1.345, Luck = 2.6, Color = "#6FD3FF" },
	{ Id = "CaramelApple", Name = "Caramel Apple", Grade = 6, Rarity = "Mythic", Price = 1900000000, DocPrice = 1900000000, DistanceMultiplier = 1.350, Luck = 2.65, Color = "#D9893A" },
	{ Id = "PeppermintLollipop", Name = "Peppermint Lollipop", Grade = 6, Rarity = "Mythic", Price = 6500000000, DocPrice = 6500000000, DistanceMultiplier = 1.355, Luck = 2.7, Color = "#E8263A" },
	{ Id = "FrostCupcake", Name = "Frost Cupcake", Grade = 6, Rarity = "Mythic", Price = 22000000000, DocPrice = 22000000000, DistanceMultiplier = 1.360, Luck = 2.75, Color = "#F4FBFF" },
	{ Id = "BerryPie", Name = "Berry Pie", Grade = 6, Rarity = "Mythic", Price = 78000000000, DocPrice = 78000000000, DistanceMultiplier = 1.365, Luck = 2.8, Color = "#D98E3E" },
	{ Id = "MacaronTower", Name = "Macaron Tower", Grade = 6, Rarity = "Mythic", Price = 270000000000, DocPrice = 270000000000, DistanceMultiplier = 1.370, Luck = 2.85, Color = "#FF8FB8" },
	{ Id = "GingerbreadHouse", Name = "Gingerbread House", Grade = 6, Rarity = "Mythic", Price = 930000000000, DocPrice = 930000000000, DistanceMultiplier = 1.375, Luck = 2.9, Color = "#B8743A" },
	{ Id = "AuroraJelly", Name = "Aurora Jelly", Grade = 6, Rarity = "Mythic", Price = 3200000000000, DocPrice = 3200000000000, DistanceMultiplier = 1.380, Luck = 2.95, Color = "#3EE89A" },
	{ Id = "CrystalCandy", Name = "Crystal Candy", Grade = 6, Rarity = "Mythic", Price = 30000000000000, DocPrice = 30000000000000, DistanceMultiplier = 1.385, Luck = 3.0, Color = "#7FDBFF" },
	{ Id = "RoyalWinterCake", Name = "Royal Winter Cake", Grade = 6, Rarity = "Mythic", Price = 100000000000000, DocPrice = 100000000000000, DistanceMultiplier = 1.390, Luck = 3.05, Color = "#FFFFFF" },
	{ Id = "FrostSundae", Name = "Frost Sundae", Grade = 7, Rarity = "Secret", Price = 250000000000000, DocPrice = 250000000000000, DistanceMultiplier = 1.395, Luck = 3.15, Color = "#BFE9FF" },
	{ Id = "HoneyPancakes", Name = "Honey Pancakes", Grade = 7, Rarity = "Secret", Price = 500000000000000, DocPrice = 500000000000000, DistanceMultiplier = 1.400, Luck = 3.25, Color = "#E9B565" },
	{ Id = "CottonCandyCloud", Name = "Cotton Candy Cloud", Grade = 7, Rarity = "Secret", Price = 800000000000000, DocPrice = 800000000000000, DistanceMultiplier = 1.405, Luck = 3.34, Color = "#FF8CC6" },
	{ Id = "GummyBearJar", Name = "Gummy Bear Jar", Grade = 7, Rarity = "Secret", Price = 2000000000000000, DocPrice = 2000000000000000, DistanceMultiplier = 1.410, Luck = 3.44, Color = "#FF6B3D" },
	{ Id = "SnowMochi", Name = "Snow Mochi", Grade = 7, Rarity = "Secret", Price = 3000000000000000, DocPrice = 3000000000000000, DistanceMultiplier = 1.415, Luck = 3.53, Color = "#C08850" },
	{ Id = "ChocoFountain", Name = "Choco Fountain", Grade = 7, Rarity = "Secret", Price = 4000000000000000, DocPrice = 4000000000000000, DistanceMultiplier = 1.420, Luck = 3.62, Color = "#6B3A22" },
	{ Id = "LavaCake", Name = "Lava Cake", Grade = 7, Rarity = "Secret", Price = 5000000000000000, DocPrice = 5000000000000000, DistanceMultiplier = 1.425, Luck = 3.72, Color = "#4A2416" },
	{ Id = "CometCookie", Name = "Comet Cookie", Grade = 7, Rarity = "Secret", Price = 6000000000000000, DocPrice = 6000000000000000, DistanceMultiplier = 1.430, Luck = 3.81, Color = "#E0A050" },
	{ Id = "FeastPlatter", Name = "Feast Platter", Grade = 7, Rarity = "Secret", Price = 7200000000000000, DocPrice = 7200000000000000, DistanceMultiplier = 1.435, Luck = 3.91, Color = "#FFC93C" },
	{ Id = "GalaxyCake", Name = "Galaxy Cake", Grade = 7, Rarity = "Secret", Price = 8600000000000000, DocPrice = 8600000000000000, DistanceMultiplier = 1.440, Luck = 4.0, Color = "#2B1B5A" },
} :: { Treat }

Treats.Default = "Carrot"

-- The ids these twelve slots had before 2026-11-24, in the same order (index = slot). Saved data written with them
-- (profile Version 1) is moved to the ids above BY INDEX on load (DataService/Migrations): a save never loses a
-- treat. Two old ids are also NEW ids of other slots ("CandyCane" was slot 3 and is now slot 8, "FrostedDonut" is
-- slot 10 in both lists), which is why this is a one-time migration by profile version and not a plain alias.
-- stylua: ignore
Treats.Legacy = {
	"Cookie", "Gingerbread", "CandyCane", "Tangerine", "Marshmallow", "Cocoa",
	"SugarPlum", "Fruitcake", "PeppermintBark", "FrostedDonut", "YuleLog", "StarPudding",
}
-- Ids even older than that (the overnight shop, PR #14) -> the legacy id that took their place.
Treats.LegacyAlias = { StarGift = "SugarPlum" } :: { [string]: string }

-- A safety net for an old id that still turns up somewhere (a client attribute, a stale request): it resolves to
-- the treat of the same slot. Only the legacy ids that are not ids of the new list can be aliases.
Treats.Retired = {} :: { [string]: string }

-- Rate of the BuyTreat / EquipTreat remotes per player per second.
Treats.ShopRequestsPerSecond = 4

-- The food models: ReplicatedStorage.<Folder>.<Models>.<Treat.Id>, a Model whose
-- PrimaryPart is at its centre, about 1.5-3.5 studs. Shared/Food/FoodModels clones them for the Food Shop cards,
-- the treat in the hand and the treat in flight; a treat without a model shows a neutral placeholder, and a model
-- that appears under that name later works with no code change. The models are never changed or rebuilt by code.
Treats.Models = {
	Folder = "Assets",
	Models = "Food",
	WaitSeconds = 10, -- the client waits this long, once, for the folder to replicate
	Placeholder = { Studs = 2, Color = "#C9CED8" },
	-- A model dressed onto a carrier part (the hand treat, the flying treat): its longest side is this many times
	-- the carrier's size.
	CarrierFit = 1.45,
}

-- The Food Shop (#79): the blue stall on the map. Found by name: workspace.<Folder>.<Model>.<Zone>.
-- the zone is the cylinder Config/WalkIn.Zones.Food standing on that part (touch it -> the window opens, leave it ->
-- it closes); the server sells a treat only to a character inside it (+ WalkIn.Rules.ServerMargin).
Treats.Stall = {
	Folder = "LocalPlotProps",
	Model = "FoodShop",
	Zone = "ZonePad",
	PollSeconds = 0.2,
	Window = "Treats", -- the window name in Screens/Shop/_State
	NotAtStall = "Walk into the Food Shop circle to buy food",
}

-- NEW FOOD! card: the first time cash covers the lowest unowned
-- treat the server tells the client once (Services/Shop/TreatNotice, saved TreatAnnounced) and
-- Screens/Shop/NewFood slides the card in at the top centre (HudLayout slot Banner, never over the NEW EQUIPMENT
-- banner); its BUY buys exactly that treat from anywhere (TreatShop:BuyAnnounced). Pure rule: Logic/TreatOrder.Announce.
Treats.Banner = {
	Seconds = 9,
	Title = "NEW FOOD!",
	Line = "YOU CAN NOW BUY",
	Button = "BUY",
	Bought = "YUMMY!",
	BoughtSeconds = 1.2,
	SlideSeconds = 0.25,
	Sound = "StarDing",
	PriceColor = "#7CFF52",
	GainColor = "#FFD34D",
	TimerColor = "#FFA51E",
}

-- The Food Shop window: a pink header, one long row of cards. Sizes in 1080p
-- reference pixels; the card's colour comes from Config/Rarities.
Treats.Shop = {
	Title = "Food Shop",
	HeaderTop = "#EE5BE0",
	HeaderBottom = "#D31BC4",
	Body = "#0B0D14",
	Width = 1300,
	Height = 800,
	HeaderHeight = 110,
	CardWidth = 440,
	CardGap = 26,
	SpinSeconds = 9, -- one turn of the food on a card
	Equip = "EQUIP",
	Equipped = "EQUIPPED",
	TierText = "Tier %d",
	TierColor = "#6CF04A",
	-- Release fix 2026-11-26: Secret's rarity colour is white (it glows elsewhere), so its card body gets the Secret
	-- banner's deep violet instead of a plain white card.
	CardColors = { Secret = { Top = "#5A23A8", Bottom = "#1A0F33" } },
}

Treats.ById = {} :: { [string]: Treat }
Treats.Tier = {} :: { [string]: number }
for index, treat in Treats.List do
	Treats.ById[treat.Id] = treat
	Treats.Tier[treat.Id] = index
end
-- legacy id -> its slot (also through LegacyAlias)
Treats.LegacySlot = {} :: { [string]: number }
for index, old in Treats.Legacy do
	Treats.LegacySlot[old] = index
end
for older, old in Treats.LegacyAlias do
	Treats.LegacySlot[older] = Treats.LegacySlot[old]
end
for old, index in Treats.LegacySlot do
	if not Treats.ById[old] then
		Treats.Retired[old] = Treats.List[index].Id
		Treats.ById[old] = Treats.List[index]
	end
end

return Treats
