--!strict
-- Fall guard. The throw line sits on
-- a 1-stud StarterArea floor at the lip of a 17-stud drop into Snowy Meadow; the cutscene snaps the avatar onto the
-- line and back off it. Two layers:
-- * the snaps put the avatar ON the floor found by a ray (Logic/FallGuard.Snap), never inside it;
-- * Services/FallGuard: a character below MinY (under every floor of the map) is put back on the spawn, alive.
local FallGuard = {
	-- The lowest walkable floor top of the place is Biomes.AuroraKingdom ~ -68.5 (2026-11-27); FallenPartsDestroyHeight
	-- is -500. Anything below MinY is under the map.
	MinY = -120,
	CheckSeconds = 0.25,
	-- after a rescue the same player is not rescued again sooner (bounded; a broken spawn cannot loop every tick)
	CooldownSeconds = 2,
	-- the snap ray: from this high above the avatar's feet down to this far below
	RayUp = 6,
	RayDown = 30,
}

return FallGuard
