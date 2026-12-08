--!strict
-- Eggs, the main revenue). Premium (Robux only: 6 exclusive pets +
-- 1 secret) and Regular (Robux only too: eggs are never sold for in-game cash). Egg pets live in Config/Pets (Egg = this id);
-- their income is IncomePercent x the player's CURRENT best non-egg pet, live (Logic/EggIncome.Rate). The ODDS
-- button shows exactly Odds below (Logic/EggRoll), so shown odds = real odds (invariant 5). x1/x3/x10, simple
-- opening animation. Product ids live in Config/Products (0 = SOON). PolicyService: where paid random items are
-- restricted, the egg offers NonRandom instead (a fixed pet for a fixed price).
-- Cash price (Regular): max(CashPrice, CashBestMinutes x 60 x best pet $/s) - it grows with the player, so the egg
-- never goes stale. scaled by the best pet's income instead of a per-purchase counter (no new
-- saved key, and the egg pet itself is a % of that same best pet).

export type EggOdds = { PetId: string, Chance: number }
export type Egg = {
	Id: string,
	Name: string,
	Color: string, -- egg shell colour in the shop and the opening animation
	SpotColor: string?, -- the blocks on the shell (Common/EggView)
	CashPrice: number?, -- nil = Robux only; else the minimum cash price
	CashBestMinutes: number?, -- cash price = at least this many minutes of the best pet's $/s
	Odds: { EggOdds },
	NonRandom: { PetId: string, ProductKey: string },
	ProductKeys: { [number]: string }, -- amount (1/3/10) -> Config/Products.Products key
}

local Eggs = {}

Eggs.Amounts = { 1, 3, 10 }

-- TODO: none of the 13 egg pets below has a model in ReplicatedStorage.Assets.Pets yet, so the
-- shop tiles, the Index and the hatch reel all show the same placeholder quadruped. A model saved under the pet's id
-- (plus its Config/Pets `Model` and a Shared/Pets/PetStyles entry, skill add-modelled-pet) replaces it, no code change.
Eggs.List = {
	{
		Id = "Regular",
		Name = "Regular Egg",
		Color = "#DCEEFF",
		SpotColor = "#2E8CFF",
		Odds = {
			{ PetId = "MittenKitten", Chance = 0.40 }, -- 100%
			{ PetId = "CocoaPup", Chance = 0.27 }, -- 120%
			{ PetId = "SledHusky", Chance = 0.18 }, -- 150%
			{ PetId = "SnowmanBear", Chance = 0.10 }, -- 200%
			{ PetId = "FrostyPanda", Chance = 0.04 }, -- 300%
			{ PetId = "GlacierTurtle", Chance = 0.01 }, -- 500%
		},
		NonRandom = { PetId = "SledHusky", ProductKey = "RegularEggDirect" },
		ProductKeys = { [1] = "RegularEgg1", [3] = "RegularEgg3", [10] = "RegularEgg10" },
	},
	{
		Id = "Premium",
		Name = "Premium Egg",
		Color = "#FFC93D",
		SpotColor = "#9B30FF",
		Odds = {
			{ PetId = "SnowglobeCat", Chance = 0.40 }, -- 150%
			{ PetId = "FlurryPegasus", Chance = 0.27 }, -- 200%
			{ PetId = "AuroraKitsune", Chance = 0.18 }, -- 300%
			{ PetId = "PolarGriffin", Chance = 0.10 }, -- 500%
			{ PetId = "StarlightSeal", Chance = 0.04 }, -- 700%
			{ PetId = "CometDragon", Chance = 0.009 }, -- 900%
			{ PetId = "WinterWisp", Chance = 0.001 }, -- secret, 1500%
		},
		NonRandom = { PetId = "PolarGriffin", ProductKey = "PremiumEggDirect" },
		ProductKeys = { [1] = "PremiumEgg1", [3] = "PremiumEgg3", [10] = "PremiumEgg10" },
	},
} :: { Egg }

-- Egg pet income floor: a player without any throw pet counts as having a best pet of this $/s (= zone 1 rank 1,
-- Snow Mouse; tests pin it), so a first purchase still earns.
Eggs.MinBestRate = 1

Eggs.OpenSeconds = 2.5 -- opening animation (x3/x10 open together)
Eggs.CardSeconds = 4 -- pet cards stay this long after the crack (tap to close sooner)
Eggs.CashRequestsPerSecond = 2 -- OpenEggCash remote rate per player (no egg has a CashPrice now: always refused)
-- A daily-reward egg that does not fit the inventory pays cash instead: max(Floor, BestMinutes x 60 x best pet $/s)
-- per egg (Logic/EggIncome.CashPrice on this table).
Eggs.DailyFullInventoryCash = { CashPrice = 500, CashBestMinutes = 30 }

Eggs.ById = {} :: { [string]: Egg }
for _, egg in Eggs.List do
	Eggs.ById[egg.Id] = egg
end

return Eggs
