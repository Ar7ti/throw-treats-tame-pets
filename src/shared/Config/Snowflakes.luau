--!strict
-- Golden snowflakes: the server spawns them along the throw trajectory; a treat that
-- flies through one gets x2 luck for that throw. The server decides which were passed.
-- #96: the treat is STEERED in flight, so a flake no longer sits on the path by luck: it hangs
-- beside it at a reachable offset and the player flies into it. Same keys, same meaning; only the numbers moved.

local Snowflakes = {
	PerThrow = 3, -- candidate spots along the trajectory
	-- Each candidate actually appears with this chance: a normal throw shows at least one flake ~25% of the time
	-- (ThrowMath.SnowflakeAppearChance). An average player catches about half of them, so Rainbow stays ~1.2% of
	-- throws with Config/Mutations SnowflakeChance (tests/Pacing.spec pins the average and the skilled player).
	SpawnChance = 0.09, -- 2026-11-25: was 0.11. One gift per ~6 throws (was ~70%) no longer pulls players off the
	-- flakes: more were caught (Rainbow 1.47% -> 1.92% in tests/Pacing); 0.09 restores 16.6% caught, Rainbow ~1.3%.
	-- An appearing flake sits right on the path (caught with no steering) with this chance, else beside it.
	-- 0 since #96: a golden snowflake is always earned by steering (the first throw's flake is assisted instead).
	OnPathChance = 0,
	RadiusStuds = 6, -- treat path within this distance of a flake = passed (= the model's HitRadius attribute)
	-- Lateral studs of a flake beside the path (always > RadiusStuds, never past Config/Steer.MaxOffset; pulled in
	-- to what a player can reach by then: Config/Steer.Reach).
	MissOffset = { Min = 9, Max = 16 },
	Jitter = 0.08, -- candidate spots are at i/(PerThrow+1) of the flight, +- this fraction
	SpinSeconds = 2, -- client: one turn of a flake (around the throw axis)
	LuckMultiplier = 2,
	MaxStack = 1, -- at most one x2 per throw
	FirstThrowGuaranteed = true,
	-- [decided overnight, #32 QA] the guaranteed first-throw flake keeps its x2 pet luck, but the mutation rolls on the
	-- NORMAL table (Config/Mutations Chance), so the first pet is mutated ~20% of the time, not ~100%.
	FirstThrowNormalMutation = true,
}

return Snowflakes
