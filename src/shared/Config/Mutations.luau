--!strict
-- Mutations rolled on drop: 5 mutations, pet income = base x IncomeMultiplier. Two odds tables:
-- Chance for a normal throw (and eggs), SnowflakeChance for a throw that flew through a golden snowflake. Each
-- table sums to 1 including None. Rainbow is still the main one visually: it cycles all colours.
-- #96 (2026-11-24): the treat is steered into golden snowflakes, so they are caught ~3x more often than they were
-- passed by luck. SnowflakeChance moved from 10 / 20 / 28 / 25 / 17 % to 43 / 25 / 15 / 10 / 7 %: a caught flake
-- still ALWAYS gives a mutation, and Rainbow stays ~1.2% of an average player's throws (tests/Pacing.spec).
-- Luck boosts (e.g. a future "Lucky Hands" pass) multiply the non-None chances; None takes the rest.

local Events = require("./Events")

export type Mutation = {
	Id: string,
	Name: string,
	Label: string, -- short upper-case tag on pet cards (hotbar, inventory, My Animals); "" = none
	Short: string?, -- #219: the tag on a card too narrow for Label at Config/Hud.MinTextPx (nil = Label's first 3)
	Chance: number, -- normal throw / egg
	SnowflakeChance: number, -- throw through a golden snowflake
	IncomeMultiplier: number,
	Color: string?, -- nil = no tint; Rainbow cycles colours on the client
	Gradient: { string }?, -- the card tag drawn with these colours across the word (Shiny); nil = Color
}

local Mutations = {}

-- stylua: ignore
Mutations.List = {
	{ Id = "None", Name = "", Label = "", Chance = 0.795, SnowflakeChance = 0, IncomeMultiplier = 1 },
	{ Id = "Golden", Name = "Golden", Label = "GOLD", Short = "GLD", Chance = 0.13, SnowflakeChance = 0.43, IncomeMultiplier = 1.5, Color = "#FFD34D" },
	{ Id = "Frost", Name = "Frost", Label = "FROST", Short = "FRS", Chance = 0.04, SnowflakeChance = 0.25, IncomeMultiplier = 3, Color = "#BFF3FF" },
	{ Id = "Aurora", Name = "Aurora", Label = "AURORA", Short = "AUR", Chance = 0.02, SnowflakeChance = 0.15, IncomeMultiplier = 5, Color = "#6FF5C0" },
	{ Id = "Crystal", Name = "Crystal", Label = "CRYSTAL", Short = "CRY", Chance = 0.01, SnowflakeChance = 0.10, IncomeMultiplier = 10, Color = "#B8E8FF" },
	{ Id = "Rainbow", Name = "Rainbow", Label = "RAINBOW", Short = "RBW", Chance = 0.005, SnowflakeChance = 0.07, IncomeMultiplier = 20 },
} :: { Mutation }

Mutations.RainbowCycleSeconds = 3
-- The Rainbow tag on a card is drawn with these colours side by side (a mutation with a Color uses that colour).
Mutations.RainbowLabel = { "#FF5A5A", "#FFB23D", "#FFF04D", "#62F06A", "#4FC8FF", "#C07BFF" }

-- Looks (Shared/Pets/PetModels + the client rainbow loop). Face plates (SmoothPlastic) and Neon glints keep their
-- colours. Aurora = a strong mint-green tint, Crystal = pale ice-blue with high reflectance.
Mutations.Visuals = {
	TintStrength = { Golden = 0.85, Frost = 0.55, Aurora = 0.6, Crystal = 0.7, Shiny = 0.6 } :: { [string]: number }, -- 0 = own colours, 1 = flat tint
	Reflectance = { Golden = 0.25, Frost = 0.1, Aurora = 0.15, Crystal = 0.45, Shiny = 0.5 } :: { [string]: number },
	-- Shiny (fusion-only, below): ONE ParticleEmitter on the pet's PrimaryPart (Shared/Pets/PetModels), bounded rate.
	ShinySparkle = {
		Rate = 6,
		Lifetime = 1.2,
		Size = 0.5, -- studs for a 4-stud pet; grows with VisibleHeight
		Color = "#FFF2A8",
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
	},
	RainbowSaturation = 0.8,
	RainbowMinValue = 0.6, -- dark blocks are lifted so the colours read
	RainbowWaveStuds = 30, -- hue shift per this many studs of height (a wave runs up the pet)
	RainbowUpdateHz = 20, -- client colour updates per second (bounded)
	RainbowMaxPets = 40, -- at most this many rainbow pets recoloured per update (nearest first)
}

Mutations.ById = {} :: { [string]: Mutation }
for _, mutation in Mutations.List do
	Mutations.ById[mutation.Id] = mutation
end

-- Event mutations (workstream D, defined with their odds in Config/Events.Mutations): known ids with a label, colour,
-- income and look, but NOT in List, so the normal / snowflake / egg odds tables stay exactly as above. Only a throw
-- during their event rolls them (Logic/Mutation.Odds with the event id).
Mutations.Event = {} :: { Mutation }
for _, event in Events.Mutations do
	local mutation: Mutation = {
		Id = event.Id,
		Name = event.Name,
		Label = event.Label,
		Chance = 0,
		SnowflakeChance = 0,
		IncomeMultiplier = event.IncomeMultiplier,
		Color = event.Color,
	}
	table.insert(Mutations.Event, mutation)
	Mutations.ById[event.Id] = mutation
	Mutations.Visuals.TintStrength[event.Id] = event.Tint
	Mutations.Visuals.Reflectance[event.Id] = event.Reflectance
end

-- Fusion-only mutation: a known id with a label, colour,
-- income and look, but NOT in List (normal / snowflake / egg odds unchanged) and no event rolls it. Only a fusion
-- makes it (Logic/Fusion). It earns more than Rainbow; the pet gets a pearly gold tint, a shine and sparkles.
Mutations.Fusion = {
	{
		Id = "Shiny",
		Name = "Shiny",
		Label = "SHINY",
		Short = "SHN",
		Chance = 0,
		SnowflakeChance = 0,
		IncomeMultiplier = 30,
		Color = "#FFF2A8",
		Gradient = { "#FFF7C2", "#FFD34D", "#FFFFFF", "#FFB8F0", "#FFF7C2" },
	},
} :: { Mutation }
for _, mutation in Mutations.Fusion do
	Mutations.ById[mutation.Id] = mutation
end

return Mutations
