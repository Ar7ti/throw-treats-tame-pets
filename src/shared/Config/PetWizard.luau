--!strict
-- Frosty the Pet Wizard: a talking snowman wizard on a small stand in the
-- lobby. Talk (hold-free ProximityPrompt, or tap / click the NPC) -> a dialogue box at the bottom with his portrait,
-- typewriter text and choice buttons -> Fuse pets (Config/Fusion) or Level up pets (Config/PetLevels).
-- World model: workspace.<Model>, built by tools/build/PetWizard.luau (brick style, no shadows) at the first
-- `Spots` entry whose clearance box is empty. Client Controllers/PetWizard (prompt, name tag, bubble, idle bob,
-- closing by walking away), server Services/PetWizard/PetWizard (reach check, fuse, level up). No `game` here.

export type Choice = { Id: string, Text: string }

local PetWizard = {
	Model = "PetWizard", -- a child of Workspace (tools/build/PetWizard.luau)
	Body = "Frosty", -- the snowman inside it (bobs); its PrimaryPart "Root" is at his feet
	Head = "Head", -- part inside Body: the name tag and the speech bubble sit over it
	Name = "Frosty",
	Title = "the Pet Wizard",

	-- Where the build script may stand him (lobby x, z; floor height found by a ray). The first spot whose
	-- clearance box (Size x Height above the floor, centred on the spot) holds nothing but floor wins; a spot within
	-- SpawnGap studs of a SpawnLocation is skipped. Plots stand at X 1 / -50 / 50 / 100 / -100, z 0..45, with their
	-- station, slot shop and dumbbell circle in front (z -14..-1); the walkway to the throw line is z -36..-16.
	Spots = {
		{ -25, -27 },
		{ 25, -27 },
		{ -75, -27 },
		{ 75, -27 },
		{ -115, -27 },
		{ 112, -27 },
		{ 0, 68 },
		{ -50, 68 },
		{ 50, 68 },
	} :: { { number } },
	Clearance = { Size = 16, Height = 14, Lift = 0.4 }, -- studs; Lift = the box starts this far over the floor
	SpawnGap = 14,
	IgnoreLargerThan = 250, -- studs: a part this big on any axis is a volume (lane corridor, zone box), not in the way

	-- Interaction
	PromptDistance = 12, -- studs: the "Talk" prompt and the tap on the NPC
	CloseStuds = 20, -- the dialogue / fusion / level windows close past this distance from him
	ReachStuds = 24, -- the server's own reach check (a bit more: lag); every fuse / level up needs it
	PollSeconds = 0.25,
	Windows = { Dialogue = "Wizard", Fusion = "Fusion", Levels = "PetLevels" },

	-- Idle bob (client, only within AnimateWithin studs of the camera)
	Bob = { Studs = 0.35, Seconds = 2.4, SwayDegrees = 4, AnimateWithin = 120 },
	-- Name tag + speech bubble over his head (client BillboardGui); Up = studs from the head centre to the tag's centre:
	-- the name lines sit just over the hat tip (4.6 studs up on the generated model)
	Tag = { Up = 7.8, MaxDistance = 90, Color = "#FFFFFF", TitleColor = "#9FE6FF" },
	Bubble = {
		EverySeconds = 9,
		ShowSeconds = 4.5,
		Within = 45, -- studs: only players this close see his lines
		Lines = {
			"Got 5 of the same pet? I can fuse them!",
			"Brrr... magic keeps me from melting!",
			"Level up your pets and watch the cash flow!",
			"Five Rainbows make something SHINY...",
			"Come here, little thrower!",
		},
	},

	-- Dialogue (typewriter). Each node = his text + the choices under it. Choice ids: "Fuse" / "Levels" open the
	-- windows, "Bye" closes, any other id opens that node.
	TypeCharsPerSecond = 45,
	Start = "Hello",
	Nodes = {
		Hello = {
			Text = "Ho ho! I'm Frosty, the Pet Wizard. My frosty magic can make your pets stronger. What do you need?",
			Choices = {
				{ Id = "Fuse", Text = "Fuse pets" },
				{ Id = "Levels", Text = "Level up pets" },
				{ Id = "Who", Text = "Who are you?" },
				{ Id = "Bye", Text = "Bye!" },
			},
		},
		Who = {
			Text = "I was a plain snowman until a golden snowflake hit my hat! Now I fuse 5 identical pets into one with a better mutation, and I train pets up to Lv 10.",
			Choices = {
				{ Id = "Shiny", Text = "What is Shiny?" },
				{ Id = "Fuse", Text = "Fuse pets" },
				{ Id = "Levels", Text = "Level up pets" },
				{ Id = "Bye", Text = "Bye!" },
			},
		},
		Shiny = {
			Text = "Shiny is my secret mutation! Every fusion has a small chance to make it, and 5 Rainbow pets ALWAYS do. Shiny earns more than Rainbow!",
			Choices = {
				{ Id = "Fuse", Text = "Fuse pets" },
				{ Id = "Hello", Text = "Back" },
				{ Id = "Bye", Text = "Bye!" },
			},
		},
	} :: { [string]: { Text: string, Choices: { Choice } } },

	-- SFX names (Source/Game/AssetsIds/Sounds)
	Sounds = {
		Talk = "UiClick",
		Fuse = "RevealEpic",
		Shiny = "RevealSecret",
		Flash = "MaxUpgrade",
		LevelUp = "UpgradeBuy",
	},

	-- Look of the dialogue box (1080p reference px, scaled by UiScale) and the two windows
	Look = {
		BoxWidth = 1180,
		BoxHeight = 330,
		Portrait = 250,
		ChoiceHeight = 112, -- >= 44 px on a phone after scaling (HudLayout.TouchRef)
		GapAboveHotbar = 14, -- screen px
		-- SliceCenter of Ui.WizardDialogue: Roblox stores the 1536x512 upload at 1024x341, so these are 1024-wide px
		Slice = { 267, 127, 733, 267 },
		SliceScale = 0.75,
		Face = "#1B2C55",
		Rim = "#7FD0FF",
		NameColor = "#FFE45C",
		TextColor = "#FFFFFF",
		FusionWidth = 1180,
		FusionHeight = 760,
		LevelsWidth = 1080,
		LevelsHeight = 760,
		MaxRows = 60, -- level window rows drawn (bounded); the rest as "+N more"
		Shiny = "#FFF2A8",
		Money = "#A1FF82",
	},
}

return PetWizard
