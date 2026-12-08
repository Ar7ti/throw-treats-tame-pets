--!strict
-- Things the treat can catch in flight (#96). The server places them at launch (Logic/ThrowMath.Pickups) and decides
-- every catch from the steering path (Logic/Steer). Golden snowflake numbers stay in Config/Snowflakes.
-- Models are the owner's, found BY NAME in ReplicatedStorage.Assets.Pickups and used exactly as they are (never
-- rebuilt or restyled by code); a missing model falls back to a plain brick shape.

local Pickups = {}

Pickups.Folder = "Pickups" -- under ReplicatedStorage.Assets
Pickups.Models = {
	Flake = "GoldenSnowflake", -- flat in its XY plane, PrimaryPart Core (PointLight + Sparkles), attribute HitRadius
	Gift = "GiftPickup", -- red box with a gold ribbon, PrimaryPart Box
}

-- Gift: bonus cash = IncomeSeconds of the player's plot income when the treat was thrown (never under MinCash, so
-- the first throws pay something too). Paid when the server confirms a catch.
Pickups.Gift = {
	Slots = { 0.375, 0.625 }, -- flight fractions (between the golden snowflake spots); a gift takes one at random
	Jitter = 0.04,
	-- at most ONE gift per throw, shown on ~1 throw in 6 (was 0.45
	-- per slot = ~70% of throws). The server rolls it at the release (Logic/ThrowMath.GiftChance).
	ThrowChance = 1 / 6,
	-- x this chance while that weather event runs (Config/Events ids), clamped to 1. Gift Snowfall = 1 throw in 2.
	EventChance = { GiftSnowfall = 3 } :: { [string]: number },
	Offset = { Min = 2, Max = 10 }, -- studs beside the path; under RadiusStuds = caught without steering
	RadiusStuds = 5,
	IncomeSeconds = 5,
	MinCash = 15,
	SpinSeconds = 3, -- client: one turn around the vertical axis
	BobStuds = 0.6,
}

-- Client catch effect (both kinds): parts grow and fade.
Pickups.Burst = { Seconds = 0.45, Scale = 2.2 }
-- A pickup the treat flew past without catching fades out.
Pickups.MissFadeSeconds = 0.35

return Pickups
