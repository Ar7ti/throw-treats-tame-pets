--!strict
-- First-time tutorial: one action at a time, a guide beam to the
-- exact world spot or a glow on the exact button, 2-5 words per step, and every step pays off at once (a small server cash gift,
-- confetti, a sound). The server owns the step (Services/Tutorial/Tutorial) and advances it only on what it sees
-- itself; the pure rules are Logic/Tutorial (tests/Tutorial.spec). Saved: data.Tutorial (Template, additive);
-- players who already played before the tutorial existed never see it (DataService/Migrations 4 -> 5).
--
-- A step:
-- Id published as the player attribute TutorialStep ("" = no tutorial)
-- Kind what the server waits for (Logic/Tutorial.Complete):
-- "Throw" a new pet found since the step began (Stats.PetsFound > the saved Mark: the pet LANDED)
-- "Place" a pet on the own plot "Earn" the plot pays (IncomeRate > 0) for `Seconds`
-- "Train" `Reps` dumbbell reps (TrainReps) "Buy" a second treat owned (bought at the Food stall)
-- "Ack" the client says it opened the target (Net "TutorialAck") or `AutoSeconds` passed
-- Text the card's words (kids do not read: 2-5 words)
-- Done the payoff word shown with the cash
-- Cash server-granted cash for doing it (once per profile)
-- TopUpNextTreat also give what is missing for the next treat in the Food Shop (so "Buy" is always affordable)
-- World where the guide beam leads (Controllers/TutorialGuide): "ThrowLine" | "Plot" | "Station" | "FoodStall"
-- Gui path under PlayerGui.React of the button that glows (Screens/Tutorial/TutorialGlow)
-- Presentation numbers below are look only; the cash numbers are the tutorial's own gifts (not the economy tables).

local Tutorial = {}

-- The first throw of a tutorial player always finds this pet (a scripted gift, said so on the card). The roll, the
-- shown "1 in N" and every ODDS table stay the real ones: only that one landing picks this id. It must be a pet of
-- zone 1 (a first throw lands there; tests/Tutorial.spec) with a real model.
Tutorial.FirstPet = "ScarfPenguin"

-- stylua: ignore
Tutorial.Steps = {
	{ Id = "Throw", Kind = "Throw", Text = "Walk here to THROW!", Done = "GIFT PET!", Cash = 25, World = "ThrowLine" },
	{ Id = "Place", Kind = "Place", Text = "Place your pet here!", Done = "NICE!", Cash = 25, World = "Plot", Gui = { "PetPlacement" } },
	{ Id = "Earn", Kind = "Earn", Text = "Your pet makes cash!", Done = "CHA-CHING!", Cash = 25, Seconds = 4, Gui = { "Stats", "Cash" } },
	{ Id = "Train", Kind = "Train", Text = "Stand here to get STRONG!", Done = "STRONGER!", Cash = 25, Reps = 3, TopUpNextTreat = true, World = "Station" },
	{ Id = "Buy", Kind = "Buy", Text = "Buy a better treat!", Done = "YUMMY!", Cash = 50, World = "FoodStall" },
	{ Id = "Throw2", Kind = "Throw", Text = "Now throw FARTHER!", Done = "SO FAR!", Cash = 100, World = "ThrowLine" },
	{ Id = "Index", Kind = "Ack", Text = "Find all the pets!", Done = "", Cash = 0, AutoSeconds = 20, Gui = { "MenuButtons", "Index" } },
} :: { { [string]: any } }

-- Paid once when the last step is done (on top of that step's Cash).
Tutorial.Complete = {
	Cash = 500,
	Title = "YOU'RE A PRO!",
	Line = "Throw farther, find them all!",
}

-- The card's small text on the first step: the first pet is a gift (invariant 5: honest).
Tutorial.GiftNote = "Your first pet is a gift!"

Tutorial.PollSeconds = 0.5 -- the server checks the steps of every tutorial player this often (bounded)
Tutorial.RequestsPerSecond = 2 -- TutorialAck / TutorialSkip per player
-- Studio only: NoProgress (Mock) profiles start with the tutorial off unless this ServerStorage attribute is true
-- (Services/Tutorial; the tutorial_* scenarios switch it on with Tutorial:DebugSet).
Tutorial.StudioAttribute = "StudioTutorial"
-- The upgrade sign BUY pill (Screens/UpgradeSign/UpgradeSignPill) stays hidden on every tutorial step but this one: it sat
-- mid-screen over the player on the first steps.
Tutorial.SignPillStep = "Train"

-- SKIP: two taps (kids tap by accident); the second within ConfirmSeconds.
Tutorial.Skip = {
	Text = "SKIP",
	Confirm = "SURE?",
	ConfirmSeconds = 3,
}

-- The step card (Screens/Tutorial/TutorialCard, HudLayout slot Tutorial), 1080p reference px.
Tutorial.Card = {
	Face = "#16285A",
	FaceTransparency = 0.15,
	Rim = "#FFD84A",
	Text = "#FFFFFF",
	Note = "#9FE3FF",
	Dot = "#FFD84A",
	DotOff = "#3C4F7E",
	ZIndex = 20, -- under the NEW EQUIPMENT banner (25): a banner simply draws over the card for its few seconds
	PopSeconds = 0.3, -- the card pops in on a new step
}

-- HUD-button steps (Screens/Tutorial/TutorialGlow; no arrows): a soft glow pulses around the
-- button itself (a rounded rim just outside it, never over it), plus the card text.
Tutorial.Glow = {
	Color = "#FFE45C",
	Thickness = 4, -- screen px of the rim
	Grow = 6, -- screen px the rim sits outside the button, + up to Grow more at the top of a pulse
	Period = 0.9, -- seconds per pulse
	MinTransparency = 0.05,
	MaxTransparency = 0.6,
}

-- World steps (Controllers/TutorialGuide; "a beam from the character that shows where to go",
-- no arrows): a Beam from an Attachment on the HumanoidRootPart (waist) to an Attachment just above the
-- target, bright dashes (or a texture) running toward the target over a dark under-beam, plus a subtle ground ring
-- and a Highlight on the target model.
-- Hidden during the throw cutscene and while training; one set of instances per step, destroyed on step change.
Tutorial.World = {
	-- An uploaded chevron texture (Codex / ChatGPT art per the icon rule, saved under assets/ui) goes here: the beam then
	-- scrolls it toward the target (TextureLength / TextureSpeed). While it is "" (Studio pass 2026-11-27: the built-in
	-- sparkles were invisible on snow) the beam has no texture and its Transparency is animated instead: bright dashes
	-- running toward the target (Dashes), over a wider dark under-beam for contrast on the white snow.
	Texture = "",
	TextureLength = 2.5, -- studs per texture repeat
	TextureSpeed = 1.6, -- repeats per second, toward the target
	Color = "#FFD23C",
	LightEmission = 1,
	Transparency = 0.05, -- with a texture
	Width = 2.4, -- studs
	Under = { Color = "#0B1A3A", Width = 3.4, LightEmission = 0.15, Transparency = 0.35 },
	Dashes = {
		Studs = 14, -- one bright dash + gap per this many studs of beam
		Min = 1, -- dashes on the beam, at least
		Max = 4, -- and at most (20 keypoints keep 5 per dash)
		Keypoints = 20, -- NumberSequence keypoints (Roblox max 20)
		Speed = 0.9, -- dashes per second toward the target
		Bright = 0.0, -- transparency at a dash
		Dim = 0.6, -- transparency between dashes
		Hz = 20, -- Transparency updates per second (only while the beam is on)
	},
	StartHeight = -0.6, -- studs from the HumanoidRootPart (about the waist)
	EndHeight = 2, -- studs above the target's top
	HideWithin = 8, -- studs from the target (flat): the beam goes, the ring stays
	RingStuds = 9,
	RingPulse = 0.12, -- of the ring size
	RingTransparency = 0.6,
	Period = 0.9,
	Highlight = true, -- Highlight on the target model (dumbbell station, food stall)
	PollSeconds = 0.25,
}

-- Payoff of a done step (Screens/Tutorial/TutorialCard): word + "+$N" + confetti + sound. Waits for the throw
-- cutscene to end. ReducedMotion: no confetti, no pop (sound stays).
Tutorial.Celebrate = {
	Seconds = 1.8,
	Confetti = 22,
	Colors = { "#FFD84A", "#FF6FB5", "#6FD3FF", "#7BE25A", "#FFFFFF" },
	Sound = "StarDing",
	CompleteSound = "Achievement",
	CompleteSeconds = 3.2,
	Cash = "#7BE25A",
}

return Tutorial
