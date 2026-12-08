--!strict
-- Client-only motion of the late zones (zone 14 Blizzard Realm, zone 15 Toy Factory, zone 16 Frozen Harbor, zone 17
-- North Pole Lab, zone 18 Snow Carnival, zone 19 Aurora Kingdom; tools/build/biomes/<Zone>): tagged models built into
-- workspace.Biomes.<Zone>.Props, played by
-- Controllers/Biomes/StormMotion. Nothing here touches gameplay. Per-model numbers (spin axis / speed, track length /
-- speed / phase, swing axis / angle / period) live on the models as attributes so each build script owns them. Every
-- Max below caps the NEAREST items of all zones together.
local StormMotion = {
	Tags = {
		Spin = "StormSpin", -- Model: turns around its pivot (attrs SpinAxis "X" | "Y" | "Z", SpinSpeed deg/s)
		Lightning = "StormLightning", -- Model: hidden parts named Bolt + PointLights flash now and then
		Blink = "StormBlink", -- BasePart (a Neon lamp): slow on / dim pulse
		-- Model: slides along its own front (-Z of the built pivot) and loops: attrs TrackLength (studs), TrackSpeed
		-- (studs/s), TrackPhase (studs already travelled in the built pose); the loop seam hides inside a tunnel / machine
		Track = "StormTrack",
		-- Model: rocks around its pivot: attrs SwingAxis "X" | "Y" | "Z", SwingAngle (deg), SwingSeconds (period),
		-- SwingPhase (0..1)
		Swing = "StormSwing",
		-- Model: rises and sinks along its own up axis: attrs BobHeight (studs), BobSeconds (period), BobPhase (0..1),
		-- optional BobDuty (0..1: share of the period spent leaping; the rest it waits in the built pose, e.g. a whale
		-- hidden under the ice), BobTilt (deg around X: nose up while rising, down while falling), BobTravel (studs
		-- forward along -Z over one leap)
		Bob = "StormBob",
		-- Model (zone 18): a ride. Its child Model "Hub" turns rigidly round the model's pivot axis; every OTHER child
		-- Model is a rider carried round the same axis: attrs OrbitAxis "X" | "Y" | "Z" (pivot's local axis),
		-- OrbitSpeed (deg/s), OrbitUpright (riders keep their built rotation: Ferris wheel cabins), OrbitStretch (scales
		-- the pivot's local Z: an oval path, e.g. skaters on a rink), OrbitBob (studs along the axis) + OrbitBobSeconds
		-- (carousel animals), OrbitChase (pulses/s of the parts named Bulb under it, a light chasing round the axis) +
		-- OrbitChaseWaves (lit groups round the ring)
		Orbit = "StormOrbit",
		-- BasePart (zone 18, invisible, at the burst point in the sky beside the lane): a firework now and then. Its
		-- Attachment "Launch" (below) emits the rising shell from its ParticleEmitter "Trail", then the part's
		-- ParticleEmitter "Burst" bursts in a random colour and its PointLight flashes. Emitters keep Rate 0.
		Firework = "StormFirework",
		-- Model (zone 19): an aurora curtain of Neon slabs named Ribbon. Each slab rises and sinks in a wave running
		-- along the curtain and its colour drifts through Aurora.Colors: attrs AuroraHeight (studs), AuroraSeconds
		-- (period), AuroraWave (studs per wave along the model's local X)
		Aurora = "StormAurora",
	},
	RefreshSeconds = 1, -- the near-camera lists are rebuilt this often
	Spin = {
		Studs = 1400, -- spin only within this distance of the camera (the vortex is seen from far)
		Max = 32,
	},
	Lightning = {
		Studs = 1600,
		Max = 6,
		GapMin = 2.5, -- seconds between two strikes of one cloud
		GapMax = 7,
		-- a strike = on / off / on (seconds), the light peaks at Brightness
		Pattern = { 0.07, 0.06, 0.14 },
		Brightness = 6,
	},
	Blink = {
		Studs = 600,
		Max = 40,
		Seconds = 1.6, -- one full pulse
		DimTransparency = 0.65,
	},
	Track = {
		Studs = 1200, -- the toy train is seen along the whole zone
		Max = 40,
	},
	Swing = {
		Studs = 700,
		Max = 24,
	},
	Bob = {
		Studs = 900, -- the breaching narwhals are seen from the lane across the harbour
		Max = 24,
	},
	Orbit = {
		Studs = 1400, -- the giant wheel is the Snow Carnival's landmark, seen from far down the lane
		Max = 12,
		DimTransparency = 0.75, -- a chase bulb between two lit groups
	},
	Firework = {
		Studs = 1800, -- seen from the zone before
		Max = 3,
		GapMin = 5, -- seconds between two shots of one launcher (three launchers: a burst every few seconds)
		GapMax = 12,
		RiseSeconds = 0.85, -- the shell's climb (the Trail particles' lifetime matches it)
		Trail = 2, -- particles per shell
		Burst = 90, -- particles per burst
		FlashSeconds = 0.35,
		Brightness = 7,
		Colors = { "FF5AC8", "FFD45A", "A46CFF", "6CF0FF", "FFFFFF", "7CFFB4" },
	},
	Aurora = {
		Studs = 2400, -- the Aurora Kingdom's sky curtains are seen down the whole zone
		Max = 8,
		ColorSeconds = 14, -- one drift through the colours
		Colors = { "5AFFAA", "64ECFF", "B078FF", "FF78D2", "5AFFAA" },
	},
}
return StormMotion
