--!strict
-- Pet fusion at Frosty the Pet Wizard. Rules in
-- Logic/Fusion, server Services/PetWizard/PetWizard, window Screens/PetWizard/FusionWindow.
-- * Count identical pets (same PetId AND same mutation) -> ONE pet of that PetId with the NEXT mutation of Ladder.
-- * ShinyChance: the result is instead the fusion-only mutation Shiny (Config/Mutations.Fusion: never rolled by a
-- throw, an egg or an event, so their odds tables stay exactly as they are).
-- * Rainbow x Count -> Shiny for sure (the ladder's last step). Shiny pets cannot be fused further (MAX).
-- * Event mutations (Icy, Stormy, ...) are not on the ladder and cannot be fused.
-- * Pets on the plot are refused (pick them up first, like the Sell tent); the hotbar and the held pet are fine
-- (they leave the bar / the hands).
-- * The result keeps the HIGHEST level of the fused pets (Config/PetLevels); the other levels are spent.
-- * Fee = FeeSeconds of ONE input pet's $/s (its mutation, level 1), at least FeeMin: it grows with the pet.

local Fusion = {
	Count = 5,
	-- the mutation ladder (ids of Config/Mutations), lowest first; a pet fuses to the id after its own
	Ladder = { "None", "Golden", "Frost", "Aurora", "Crystal", "Rainbow", "Shiny" },
	ShinyId = "Shiny",
	ShinyChance = 0.03,
	FeeSeconds = 60,
	FeeMin = 100,
	PerSecond = 2, -- Net rate limit of PetFuse
	Messages = {
		NotNear = "Walk up to Frosty first",
		NotEnough = "You need 5 identical pets",
		NotSame = "All 5 pets must be the same pet and mutation",
		OnPlot = "Pick these pets up from your plot first",
		Max = "This pet is already at the top of the ladder",
		EventMutation = "Event pets cannot be fused",
		Changed = "Your pets changed. Try again.",
		NotEnoughCash = "Not enough money",
	},
	-- The fusion animation (client only, skipped under ReducedMotion): the five cards fly together, a flash, then
	-- the result pops in.
	Animation = {
		GatherSeconds = 0.7,
		FlashSeconds = 0.25,
		RevealSeconds = 0.45,
		Spin = 180, -- degrees each card turns while it flies in
	},
}

return Fusion
