--!strict
-- Steering the treat in flight (#96, ): from the release to the landing the player drifts the treat
-- sideways off the straight arc to catch pickups (golden snowflakes, gifts). Steering never changes the distance or
-- the zone. The client moves the treat with Logic/Steer.Step and reports samples (t, offset); the server rebuilds the
-- path from them (Logic/Steer.Accept clamps anything impossible) and decides every pickup with it.

local Steer = {}

Steer.MaxOffset = 18 -- studs either side of the straight arc
-- The treat also stays this far inside the lane edge (lane width = Map.ThrowOrigin.Size.X, the throw may start off
-- the centre): limit = min(MaxOffset, halfWidth - LaneMargin - |start lateral|).
Steer.LaneMargin = 4
Steer.MaxSpeed = 16 -- lateral studs per second
Steer.Acceleration = 60 -- studs per second^2 towards the wanted speed (smoothing)

-- Client -> server samples.
Steer.SampleHz = 10 -- including the landing sample
-- 2x SampleHz. Net.Allow is a fixed 1 s window, so at exactly SampleHz a jittery second (11 samples) dropped the
-- extra one, sometimes the sample that decides a gift catch or the landing sample.
Steer.RequestsPerSecond = 20
Steer.MaxSamples = 110 -- per throw (longest flight 6 s x 10 Hz + pickups + slack)

-- Server validation (Logic/Steer.Accept).
Steer.TimeTolerance = 0.25 -- a sample may be this far ahead of the server clock (seconds since the release)
-- The server waits for the landing sample this long after the latest honest landing (release + the throw animation
-- + the flight), then lands the treat with the last offset it has.
Steer.LandGraceSeconds = 0.75

-- Pickups are placed to be CAUGHT: a pickup at flight time t sits no further from the path than its catch radius +
-- MaxSpeed * ReachShare * (t - ReactionSeconds), and never earlier than LeadSeconds after the release.
Steer.Reach = {
	LeadSeconds = 0.9,
	ReactionSeconds = 0.45,
	ReachShare = 0.8,
}

-- First throw (GDD §5): the guaranteed golden snowflake sits a little off the path. If the player does not steer,
-- the client steers into it; if they steer away, it takes over at the last moment the flake is still reachable
-- (+ MarginSeconds). The server counts that flake as caught whatever the samples say.
Steer.Assist = {
	S = 0.6, -- flight fraction of the guaranteed flake
	OffsetStuds = 9, -- its distance from the path (> Snowflakes.RadiusStuds: it is NOT on the path)
	MarginSeconds = 0.3,
	IdleSeconds = 0.35, -- no input for this long = "the player does nothing"
}

-- Client look.
Steer.TreatBankDegrees = 24 -- the treat rolls into the turn at full speed
Steer.CameraRollDegrees = 4 -- so does the camera, a little
Steer.CameraFollow = 0.7 -- share of the lateral offset the camera follows (the rest reads as the treat moving)
Steer.BankSmoothing = 8 -- 1/s

-- Input.
Steer.DragPixels = 70 -- a touch / mouse drag this far from where it began = full speed
Steer.StickDeadzone = 0.2
Steer.Hint = {
	-- The flight controls hint (Screens/Throw/_FlightHint, mounted by Controllers/Throw/_Flight on every own flight):
	-- fades in when the treat leaves the hand, fades out on the landing. The full two-line hint during the player's
	-- first Throws flights (saved Stats.Throws <= Throws while flying), then a smaller one-line hint.
	Throws = 5,
	-- Texts per input (Logic/FlightHint.Platform from UserInputService:GetLastInputType()). Keyboard: key caps Keys.
	-- Touch: the finger icon (AssetsIds/Ui.TapFinger); a drag anywhere steers (the corner buttons too).
	Keys = { "A", "D" },
	Stick = "LS", -- gamepad: the left stick label on a key cap
	Text = { Keyboard = "Steer", Touch = "Drag to steer", Gamepad = "Steer" },
	Sub = "Catch snowflakes & gifts!", -- second line of the full hint
	SubColor = "#FFD84A",
	-- Look: a navy HUD card (Theme.Style.Card) on the BOTTOM edge
	-- between the two steer buttons, inside Logic/FlightLayout.Hint (tests/FlightLayout.spec).
	FadeSeconds = 0.3, -- = Theme.Style.Tween.Normal
	SlidePixels = 24, -- rises this far while fading in (not with ReducedMotion; the fade stays)
	Height = 56, -- px, the full hint (= the FlightLayout rect height)
	SmallHeight = 44, -- px, the one-line hint (bottom-aligned inside the same rect)
	MaxWidth = 720, -- px
	Gap = 10, -- px kept from each steer button
	TextShare = 0.8, -- text size / row height
}
-- The two touch buttons (bottom corners of the flight-only overlay).
Steer.Buttons = {
	Size = 92, -- px before the HUD scale, never under 44
	Margin = 14,
	Transparency = 0.45,
	PressedTransparency = 0.15,
}
Steer.Popup = {
	Seconds = 0.9,
	RisePixels = 70,
	LuckText = "+x2 LUCK",
	LuckColor = "#FFD84A",
	CashColor = "#7CFF52",
}

return Steer
