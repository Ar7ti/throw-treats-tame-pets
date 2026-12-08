--!strict
-- Sky boosters: glowing aurora rings hang in the
-- sky on the treat's path; the treat flies through one and is boosted: it pops up again and flies farther, faster.
-- Server authority (invariant 1) with a landing that never moves: the server decides BEFORE the launch whether this
-- throw has rings, where on the flight they hang and how far each one pushes (Logic/SkyBoost.Roll); the launch
-- payload's Distance / zone / To are already the FINAL boosted landing. The flight keeps its length in seconds
-- (Logic/ThrowMath.Flight of the unboosted distance); after a ring the treat simply covers more ground per second
-- (Logic/SkyBoost.Point = the one path the server's pickups and every client's treat follow). Steering only moves the
-- treat sideways (Config/Steer: it never changes the distance), so a ring is always passed: on the client each ring
-- drifts sideways onto the treat during its last MagnetSeconds (an aurora ring that "catches" the treat).
-- Pacing: a ring adds Share of the unboosted throw (MinStuds .. MaxStuds, well under a zone); tests/pacing/Sim rolls
-- them like the server. FlightRewards.Boost (the old mid-flight snowflake push) stays off: rings replace it.

local SkyBoosters = {
	Chance = 0.18, -- a throw shows its first ring (~1 throw in 5-6)
	ExtraChance = 0.3, -- with one ring, chance of another (up to MaxPerThrow)
	MaxPerThrow = 2,
	-- rings hang between these flight fractions (time), at least MinGap apart
	Window = { From = 0.28, To = 0.7 },
	MinGap = 0.2,
	Share = 0.2, -- each ring adds this share of the unboosted distance ...
	MinStuds = 25, -- ... at least this ...
	MaxStuds = 160, -- ... and at most this (zones are 170-340 studs wide)
	MinBaseStuds = 60, -- shorter throws never get a ring (the flight is too short to see one)
	Lift = 0.55, -- after a ring the treat rises again by this share of the flight's apex

	-- Client look (Controllers/Throw/_SkyRing; presentation only).
	Look = {
		RadiusStuds = 7, -- ring radius (the treat is 2.4 studs)
		TubeStuds = 1.2, -- thickness of the glowing band
		Segments = 18, -- the ring is this many neon blocks
		Colors = { "#5CFFC8", "#46C8FF", "#9B6BFF", "#FF6BD5" }, -- aurora hues around the ring (cycling)
		HueSeconds = 2.4, -- one full colour turn
		SpinSeconds = 3, -- one turn of the ring about its axis
		PulseHz = 1.6, -- breathing glow (not under ReducedMotion)
		LightRange = 18,
		LightBrightness = 3,
		Outline = "#14213D", -- dark outline (Highlight) so the pale aurora reads on white snow (Studio review)
		MagnetSeconds = 0.9, -- the ring drifts onto the treat's sideways offset this long before it is passed
		Burst = { Seconds = 0.45, Scale = 2.2, Particles = 26 }, -- the ring flares and widens as the treat passes
		Trail = { Seconds = 1.1, Colors = { "#5CFFC8", "#9B6BFF" } }, -- the treat's trail turns aurora for this long
		SpeedLinesSeconds = 0.7, -- speed lines on the own screen after a pass (not under ReducedMotion)
		Popup = {
			Text = "BOOST!",
			Color = "#5CFFC8",
			Stroke = "#0E1A33",
			Seconds = 1.1,
			RisePixels = 0, -- no rise: a rising popup ran into the "123 m" counter above the horizon line
			W = 190,
			H = 46,
		},
		Sound = "ThrowWhoosh", -- whoosh at the pass ...
		SoundPitch = 1.35,
		ChimeSound = "MaxUpgrade", -- ... + a magic sprinkle on the thrower's own screen
	},
}

return SkyBoosters
