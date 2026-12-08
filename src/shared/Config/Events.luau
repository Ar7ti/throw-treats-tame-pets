--!strict
-- Server-wide weather events (#98; workstream D 2026-11-25: a back-to-back rotation). Every number of the events
-- lives here: the rotation, each event's modifiers, its event mutation (chance + income multiplier + look) and the
-- client effects. Pure schedule maths: Logic/EventRotation; server: Services/Events/Events; client:
-- Controllers/Weather (world) and Screens/WeatherStatus (the bottom-left event tray).
local Events = {}
export type Event = {
	Name: string,
	Icon: string, -- key in Source/Game/AssetsIds/Ui (an image; no emoji or text icons)
	Color: string,
	Effect: string, -- one short sentence for the widget's description (what the event does besides its mutation)
	Distance: number?, -- throw distance multiplier
	Mutation: number?, -- luck on the normal mutation table
	Snowflake: number?, -- golden snowflake appearance multiplier
	EventMutation: string?, -- id in Events.Mutations rolled only during this event
}

-- events are NOT always on. A period is one event (EventSeconds) then a calm with no event
-- (CalmSeconds), repeating on the server clock (Unix time): period n = floor(t / (EventSeconds + CalmSeconds)) plays
-- Rotation[n % #Rotation + 1] for its first EventSeconds, then nothing until the next period. Every server shows the
-- same event (or calm) at the same moment. The four weather events play twice per cycle; Gift Snowfall and Golden
-- Hour join it as rare slots (once per cycle each). Cycle = 10 x 90 min = 15 h, which does not divide a day: the order
-- drifts by 9 h a day so every time zone gets every event.
Events.EventSeconds = 1800 -- 30 min event
Events.CalmSeconds = 3600 -- then 60 min calm (no event, no event mutations, no modifiers)
-- stylua: ignore
Events.Rotation = {
	"Snowfall", "Blizzard", "Wind", "AuroraNight", "GiftSnowfall",
	"Snowfall", "Wind", "Blizzard", "AuroraNight", "GoldenHour",
}
Events.Order = { "Snowfall", "Blizzard", "Wind", "AuroraNight", "GiftSnowfall", "GoldenHour" }
Events.ById = {
	Snowfall = {
		Name = "Snowfall",
		Icon = "EventSnowfall",
		Color = "#CFEFFF",
		Effect = "Calm snow falls.",
		EventMutation = "Icy",
	},
	Blizzard = {
		Name = "Blizzard",
		Icon = "EventBlizzard",
		Color = "#76C8FF",
		Effect = "Treats fly 12.5% farther.",
		Distance = 1.125, -- 2026-11-25 halved (was 1.25)
		EventMutation = "Stormy",
	},
	Wind = {
		Name = "Wind",
		Icon = "EventWind",
		Color = "#B8F27A",
		Effect = "Snow blows across the map.",
		EventMutation = "Breezy",
	},
	AuroraNight = {
		Name = "Aurora Night",
		Icon = "EventAuroraNight",
		Color = "#7DECCC",
		Effect = "Mutations are 1.5x more likely.",
		Mutation = 1.5, -- 2026-11-25 halved bonus (was 2)
		EventMutation = "Borealis",
	},
	GiftSnowfall = {
		Name = "Gift Snowfall",
		Icon = "EventGiftSnowfall",
		Color = "#FA8498",
		Effect = "Gifts fall near the plots: walk into them for cash.",
	},
	GoldenHour = {
		Name = "Golden Hour",
		Icon = "EventGoldenHour",
		Color = "#FFD87C",
		Effect = "Golden snowflakes appear 2x more often.",
		Snowflake = 2, -- 2026-11-25 halved bonus (was 3)
	},
} :: { [string]: Event }

-- Event mutations (workstream D; chances 2026-11-25: Icy 1%, Breezy 1%, Stormy 0.7%, Borealis 0.3%, were 4 / 4 / 3
-- / 2 %): rolled by the SERVER on a throw landing, only while their event runs (never during the calm). The chance is
-- per throw and is taken from the "no mutation" share of the normal roll (Logic/Mutation.Odds), so it never replaces
-- a better mutation; a throw through a golden snowflake always gets its snowflake mutation instead.
-- Added to Config/Mutations.ById (saved pets keep the id); look = tint + reflectance through Shared/Pets/PetModels.
export type EventMutation = {
	Id: string,
	Name: string,
	Label: string,
	Event: string,
	Chance: number,
	IncomeMultiplier: number,
	Color: string,
	Tint: number, -- Config/Mutations.Visuals.TintStrength
	Reflectance: number,
}
-- stylua: ignore
Events.Mutations = {
	{ Id = "Icy", Name = "Icy", Label = "ICY", Event = "Snowfall", Chance = 0.01, IncomeMultiplier = 2, Color = "#7FD8FF", Tint = 0.65, Reflectance = 0.35 },
	{ Id = "Stormy", Name = "Stormy", Label = "STORMY", Event = "Blizzard", Chance = 0.007, IncomeMultiplier = 3, Color = "#5B6A8F", Tint = 0.6, Reflectance = 0 },
	{ Id = "Breezy", Name = "Breezy", Label = "BREEZY", Event = "Wind", Chance = 0.01, IncomeMultiplier = 2.5, Color = "#C4F56B", Tint = 0.5, Reflectance = 0.05 },
	{ Id = "Borealis", Name = "Borealis", Label = "BOREALIS", Event = "AuroraNight", Chance = 0.003, IncomeMultiplier = 4, Color = "#B57CFF", Tint = 0.6, Reflectance = 0.2 },
} :: { EventMutation }
Events.MutationById = {} :: { [string]: EventMutation }
for _, mutation in Events.Mutations do
	Events.MutationById[mutation.Id] = mutation
end

Events.TickSeconds = 0.2
Events.Folder = "WeatherGifts"
Events.Gift = {
	SpawnSeconds = 4,
	FallSeconds = 1.7,
	LifeSeconds = 20,
	FallHeight = 30,
	GroundHeight = 1.5,
	Radius = 5,
	Scatter = 12,
	PerPlayer = 5,
	MaxActive = 8,
	IncomeSeconds = 4, -- 2026-11-25 halved (was 8)
	MinCash = 15, -- 2026-11-25 halved (was 30)
}
-- Server Luck ladder: x1 -> x2 -> x4 -> ... -> x128, one doubling step per purchase; each step is
-- its own developer product (prices in Config/Products). A purchase sets the next level and restarts the timer at
-- Seconds; when it runs out with no new step the server drops straight back to x1. Rules: Logic/ServerLuck.
Events.ServerLuck = {
	Seconds = 1800, -- 30 min after every step
	Steps = { -- in order; Level = the server luck after buying that step
		{ Level = 2, ProductKey = "ServerLuck2" },
		{ Level = 4, ProductKey = "ServerLuck4" },
		{ Level = 8, ProductKey = "ServerLuck8" },
		{ Level = 16, ProductKey = "ServerLuck16" },
		{ Level = 32, ProductKey = "ServerLuck32" },
		{ Level = 64, ProductKey = "ServerLuck64" },
		{ Level = 128, ProductKey = "ServerLuck128" },
	},
}

-- Daily Lucky Hour: x Multiplier pet luck for EVERY player on every server for one hour a day,
-- free. The start hour (UTC) rotates by the UTC day: day d starts at Hours[d % #Hours + 1], so over three days every
-- part of the world gets an evening hour (18:00 UTC = 20:00 Tallinn, 00:00 UTC = 19:00 New York, 12:00 UTC = 20:00
-- Singapore). It multiplies with Server Luck (x128 x 2 = x256) and the pet odds stay bounded by Config/Pets.RankCap +
-- CommonShare (Logic/ThrowMath.Odds) at any luck. Rules: Logic/LuckyHour; server: Services/Events/Events publishes
-- workspace LuckyHourMultiplier (1 = off) / LuckyHourStartsAt / LuckyHourEndsAt (the running hour or the next one);
-- client: a tile in the event tray (Screens/WeatherStatus) + a banner when it starts (Screens/LuckyHour/LuckyHourBanner).
Events.LuckyHour = {
	Multiplier = 2,
	Seconds = 3600,
	Hours = { 18, 0, 12 }, -- UTC start hour by UTC day index % 3
	Icon = "LuckyHour", -- AssetsIds/Ui key ("" id = the tile shows its colour disc + x2 only)
	Color = "#5FE08A",
	Word = "LUCK", -- under "x2" on the tile while it runs
	Name = "Lucky Hour", -- the description card title
	Info = "x2 pet luck for everyone, on top of Server Luck.", -- the description card body
	Effect = "Lucky Hour: x2 pet luck for everyone, on top of Server Luck.",
	Soon = "Lucky Hour: x2 pet luck for everyone for 1 hour, starts in %s.",
	Banner = {
		Title = "LUCKY HOUR!",
		Text = "x2 pet luck for everyone for 1 hour",
		Seconds = 5,
		Sound = "EventStart",
		W = 640, -- 1080p reference px (HudLayout slot Banner keeps it in the top centre)
		H = 170,
	},
}

-- The event tray (Screens/WeatherStatus, slot Weather of Logic/HudLayout; ): one fixed bottom-left
-- cell; each event is a tile, its icon with the time under it; calm: the next icon greyed + CalmTag + the time until it.
-- Tap (touch) or hover (mouse) on the weather tile shows the description (name + effect) up-right of the tray; a
-- tap-opened description hides itself after InfoSeconds. Look only: colours and corners come from Theme.Style.
Events.Widget = {
	CalmPrefix = "next in", -- the calm line in the description texts (Logic/EventRotation.Widget)
	CalmTag = "NEXT", -- the event tray: the tag on the greyed next-event icon, the clock under it
	PollSeconds = 0.25,
	InfoSeconds = 6,
	InfoW = 400, -- 1080p reference px
	InfoH = 200,
	InfoMinW = 250, -- screen px
	InfoMinH = 128,
	-- the description card: Codex panel art
	-- (AssetsIds/Ui.PanelEventInfo, assets/ui/panels/event-info.png, 1024x512) drawn as a 9-slice
	InfoSlice = { 180, 180, 844, 400 }, -- Rect (min x, min y, max x, max y): the flat centre of the 1024x512 panel
	InfoSliceScale = 1,
	InfoStarts = "STARTS IN %s",
	InfoEnds = "ENDS IN %s",
	InfoThen = "Then %d min calm, next: %s",
	InfoMuted = "#A9C4F0",
	SlideRef = 14, -- 1080p reference px the new state's content slides up from while it fades in
	IconBackTransparency = 0.55, -- the event colour disc behind the event icon
	-- calm: the NEXT event's icon, greyed and faded, on a faint disc; no event colour on the card
	CalmIconTint = "#AFC0DA",
	CalmIconTransparency = 0.35,
	CalmIconBackTransparency = 0.85,
	CalmRimTransparency = 0.45,
}

Events.Visual = {
	TweenSeconds = 1.4,
	PollSeconds = 0.25,
	-- Sounds: the wind loops of the Blizzard and the
	-- Wind event, the sting when any event begins (not for the one already running when the player joins) and the
	-- Aurora Night chime.
	BlizzardWindSound = "BlizzardWind",
	BreezeWindSound = "BreezeWind",
	StartSound = "EventStart",
	StartStingAfterJoin = 3, -- seconds after joining before an event start plays its sting
	AuroraSound = "AuroraSting",
	SnowTexture = "rbxasset://textures/particles/sparkles_main.dds",
	-- Blizzard (lead run 2026-11-25, round 3: unmistakably heavier than the place's normal snow). Client only, two
	-- emitters that follow the camera + a light haze and a wind slant, all restored when the Blizzard ends.
	-- Alive particles <= SnowRate x SnowLifetime.Max + Near.Rate x Near.Lifetime.Max = 1260 + 280 = 1540.
	SnowRate = 900, -- per second (round 2: 480, before: 95)
	SnowSize = { Start = 1.6, End = 1.0 }, -- studs over a particle's life (was the default 1)
	SnowHeight = 20,
	SnowArea = 56, -- studs square (was 42)
	SnowLifetime = { Min = 0.65, Max = 1.4 },
	SnowSpeed = { Min = 28, Max = 48 },
	SnowDrag = 3,
	-- Wind slant (studs/s^2): flakes blow sideways and away instead of falling straight (was 44, -12, -28).
	SnowWind = { X = 110, Y = -24, Z = -60 },
	-- A second, denser streak layer right around the camera: flakes rush past the lens.
	Near = {
		Rate = 350,
		Area = 20, -- studs square
		Height = 8, -- above the camera
		Size = { Start = 0.45, End = 0.25 },
		Lifetime = { Min = 0.4, Max = 0.8 },
		Speed = { Min = 45, Max = 70 },
	},
	-- Haze (the Blizzard must never hurt visibility; the lane to the far zones and the landing spot
	-- stay clearly visible). Only a small lift of the place Atmosphere's Density / Haze, capped; no fog, no colour
	-- wash, no screen overlay. The snow particles above carry the blizzard look.
	BlizzardHaze = { DensityAdd = 0.08, MaxDensity = 0.4, HazeAdd = 0.5, MaxHaze = 2 },
	AuroraClock = 0,
	AuroraBrightness = 1.25,
	AuroraFog = "#576E9E",
	AuroraAtmosphere = "#93AAEF",
	AuroraTint = "#BBCBFF",
	Ribbons = {
		{ Height = 108, Width = 12, Color = "#78FFD9" },
		{ Height = 124, Width = 18, Color = "#6A8BFF" },
		{ Height = 139, Width = 14, Color = "#D48CFF" },
	},
	RibbonHalfWidth = 240,
	RibbonDepth = 180,
	RibbonCurve = 90,
	-- Snowfall (and Gift Snowfall): calm, slow flakes around the camera. Alive <= Rate x Lifetime.Max = 360.
	Calm = {
		Rate = 60,
		Area = 70,
		Height = 30,
		Size = { Start = 0.7, End = 0.5 },
		Lifetime = { Min = 4, Max = 6 },
		Speed = { Min = 5, Max = 9 },
		Wind = { X = 3, Y = -2, Z = 1 },
	},
	-- Wind: thin streaks of blowing snow along a gusting direction + calm snow. Alive <= 220 x 1.3 = 286.
	-- ReducedMotion: no gust sway (fixed direction) and no swaying props.
	Wind = {
		Rate = 220,
		Area = 60,
		Height = 6,
		Size = { Start = 0.35, End = 0.2 },
		Squash = -2.5, -- negative = long along the velocity (streaks)
		Lifetime = { Min = 0.7, Max = 1.3 },
		Speed = { Min = 55, Max = 80 },
		Yaw = 35, -- degrees: base wind direction around Y (0 = +X)
		GustDegrees = 25, -- the direction sways this far either side
		GustSeconds = 7, -- one full sway
		-- Parts or models tagged SwayTag (the owner can tag trees / flags) lean with the wind near the camera.
		SwayTag = "WindSway",
		SwayDegrees = 4,
		SwaySeconds = 2.4,
		SwayMax = 40,
		SwayStuds = 160,
	},
	-- Golden Hour: a warm colour wash, restored after.
	GoldenTint = "#FFE2A8",
	GoldenBrightness = 0.05,
}
return Events
