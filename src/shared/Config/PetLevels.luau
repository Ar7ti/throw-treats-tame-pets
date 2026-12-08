--!strict
-- Pet levels at Frosty the Pet Wizard. Rules in Logic/PetLevel.
-- * A pet is Lv 1 .. Max. Saved per pet as the optional OwnedPet.Level (missing = 1: every old save loads as Lv 1).
-- * Income: x (1 + BonusPerLevel x (level - 1)) on top of the mutation, inside Logic/EggIncome.Rate, so every
-- $/s shown or paid (cards, pet tags, IncomeService, offline, selling) agrees. Lv 10 = x2.35.
-- * Price of the next level = the pet's CURRENT $/s (level and mutation included) x PriceSeconds x
-- PriceGrowth ^ (level - 1), at least PriceMin, whole dollars. A level pays itself back in ~10 min at Lv 1 and
-- ~1.6 h at Lv 9, so it stays a meaningful sink for a new player and a late one alike.

local PetLevels = {
	Max = 10,
	BonusPerLevel = 0.15,
	PriceSeconds = 90,
	PriceGrowth = 1.2,
	PriceMin = 50,
	PerSecond = 6, -- Net rate limit of PetLevelUp
	Messages = {
		NotNear = "Walk up to Frosty first",
		Max = "This pet is at the max level",
		Changed = "Price changed. Try again.",
		NotEnoughCash = "Not enough money",
		Unknown = "That pet is gone",
	},
}

return PetLevels
