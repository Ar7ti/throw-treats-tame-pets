--!strict
-- Name tags over plot pets + rising "+$N" income popups (references
-- nametag_02_income_popups.webp). Looks and budgets only: the $/s
-- on a tag and the popup amounts come from the server-published per-pet Rate in the plot's PetsJson
-- (Services/PlotService). Maths in Logic/PetTags; drawn by Controllers/_PetTags for Controllers/PlotPets.
-- Sizes start in studs (a tag reads like a sign in the world and grows with the pet), then the client turns them into
-- pixels clamped to a min / max (fix round 2026-11-26: near the camera stud-sized tags grew huge, piled on top of each
-- other and covered the HUD on a 667x330 phone).

local PetTags = {
	-- Tag: three lines (rarity in its colour, name with the mutation, "$9.5K/s" in green) above the pet's top.
	Tag = {
		-- Height of the whole tag in studs = clamp(BaseStuds + PerPetStud x VisibleHeight, MinStuds, MaxStuds).
		BaseStuds = 3,
		PerPetStud = 0.15,
		MinStuds = 4.2, -- a Snow Mouse (2.5 studs tall) still gets a readable tag at plot distance
		MaxStuds = 40,
		WidthPerHeight = 5, -- box width = height x this ("Golden Scarf Penguin" fits; text is not wrapped)
		GapStuds = 0.4, -- between the pet's top and the tag's bottom, x the tag height
		-- The tag centre never goes above TallTagStuds over the feet: a giant's tag sits on its chest where the owner
		-- looks (not 288 studs up, off screen). A tag pulled down into its pet is drawn over the body (AlwaysOnTop).
		TallTagStuds = 42,
		-- On-screen size: tag height in px = its stud height seen from the camera distance, clamped to
		-- [MinPixels, min(MaxPixels, MaxViewportShare x viewport height)]. Phone 667x330 (310 px): at most ~52 px.
		MinPixels = 46, -- release fix 2026-11-26 (#150): 40 left the name line ~12 px on a phone
		MaxPixels = 96,
		MaxViewportShare = 0.17,
		ResizeStepPixels = 2, -- the size is only rewritten when it moved by this much (each write lays the text out)
		UpdateSeconds = 0.15, -- the client re-checks camera distance / size this often, not every frame
		HideWithinStuds = 8, -- a tag this close to the camera hides (keeps the HUD clear with the camera in a pen)
		-- Tags that cover each other on screen: the farther one hides while more than OverlapHide of the smaller is
		-- covered (pets standing close show the nearest tags readable, not one block). Text is ~TextWidthShare of the box.
		OverlapHide = 0.3,
		OverlapHideTouch = 0, -- release fix (#150): on touch screens ANY overlap hides the farther tag
		-- release fix (#150): a tag whose text box touches a HUD slot (Logic/HudLayout: Menu, Pets, Stats, Hotbar,
		-- Weather, BAG) or the Roblox top bar hides until it moves clear
		HudSlots = { "Menu", "Pets", "Stats", "Hotbar", "Weather", "BackpackButton" },
		TextWidthShare = 0.6,
		DeclutterMax = 40, -- at most this many on-screen tags are compared per update (bounded work)
		-- One RichText TextLabel per tag (one layout, one stroke); rarity and rate lines a bit bigger than the name.
		LineScale = { Rarity = 1.1, Name = 1, Rate = 1.15 },
		Font = "FredokaOne", -- Enum.Font name; with the heavy stroke it reads like the reference's bold outlined text
		-- Hidden beyond this many studs from the camera ...
		MaxDistanceStuds = 120,
		OthersMaxDistanceStuds = 60, -- ... other players' tags: a tighter range (LOD) ...
		-- ... plus this much per stud of pet height, so a giant's tag is seen from farther.
		MaxDistancePerPetStud = 2,
		NameColor = "#FFFFFF",
		RateColor = "#3DFF4E",
		StrokeColor = "#0A0A0A",
		StrokeThickness = 2.75, -- px
		RateSuffix = "/s",
		-- Held pets (in front of the chest) get NO tag: they earn nothing, they sit right under the player's own
		-- name, and a tag there would cover the screen centre while walking.
		Held = false,
	},

	-- Popups: every EverySeconds each earning plot pet near the camera shows "+$N" = its Rate x EverySeconds (what
	-- the server really paid for it in that time), from its middle: scales in, rises, then fades out at the top.
	Popups = {
		Enabled = true,
		EverySeconds = 2, -- the server pays every Config/Income.TickSeconds; one popup sums EverySeconds of them
		LifeSeconds = 1.3,
		RiseStuds = 3, -- for a normal pet; scaled with the tag height for bigger pets (RiseStuds x tag / MinStuds)
		MaxRiseStuds = 12,
		ScaleInSeconds = 0.18, -- grows from ScaleFrom to ScalePeak, then settles to 1
		ScaleFrom = 0.3,
		ScalePeak = 1.25,
		ScaleEnd = 0.85, -- shrinks a little while it fades
		FadeFrom = 0.7, -- fraction of the life where the fade to transparent starts (fully opaque before it)
		-- Text size in px grows with log10(amount): +$8 is small, +$576K big, +$2.4B the biggest (the payoff you feel).
		MinPixels = 18, -- at an amount of 10^LogFrom or less
		MaxPixels = 56, -- at 10^LogTo or more
		LogFrom = 0,
		LogTo = 9,
		-- x viewport height / RefViewportPixels (clamped): a phone (310 px) gets ~0.6 of the desktop size ...
		RefViewportPixels = 540,
		MinViewportFactor = 0.6,
		MaxViewportFactor = 1.3,
		-- ... and x RefDistanceStuds / camera distance (clamped to [MinDistanceFactor, 1]): far pets pop smaller.
		RefDistanceStuds = 40,
		MinDistanceFactor = 0.55,
		WidthPerHeight = 5, -- popup box width = text px x this
		AlwaysOnTop = true, -- drawn over the pet's own body (a giant never swallows its popup), like the reference
		MiddleOfPet = 0.5, -- spawns at this fraction of the pet's visible height ...
		MaxSpawnStuds = 30, -- ... but never higher than this above the feet (just under a giant's chest tag)
		JitterStuds = 1.2, -- random sideways spread in studs so popups of one pet don't stack
		Font = "FredokaOne",
		Color = "#3DFF4E",
		StrokeColor = "#03200A", -- near-black green: reads on white snowmen and ice-blue pets
		StrokeThickness = 4.5,
		MinAmount = 1, -- smaller amounts show no popup
		WithinStuds = 100, -- only pets this close to the camera (plus MaxDistancePerPetStud x height) pop
		MaxPerPet = 2, -- bounded pool: at most this many live popups per pet ...
		MaxTotal = 24, -- ... and on the whole screen (the pool never grows past this)
		-- Other players' plots: lighter (fewer, slower), or off.
		Others = { Enabled = true, EverySeconds = 4, MaxTotal = 8 },
	},
}

return PetTags
