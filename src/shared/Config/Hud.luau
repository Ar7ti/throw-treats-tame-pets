--!strict
-- HUD rules (#20, #28). Layout sizes live with the layout (Logic/HudLayout); this holds the timing rules.

local Hud = {}

-- Block C: the screen shows only Index / Shop / Animals and the bottom-left stats. The old
-- TREATS / EGGS / SHOP / DAILY column and the POWER and $/s pills stay in the code, hidden while this is false.
Hud.LegacyHud = false

-- ): "the whole UI is too big". Every screen gets its size from Common/UiScale, which takes the
-- formula from Logic/HudLayout.Scale; Factor shrinks that result everywhere (1 = the old size). Touch screens never
-- go below TouchMin (but never above their old size): a 112 px (1080p) close / buy button stays >= 44 screen px on a
-- 667x330 phone (invariant 6; tests/HudLayout.spec.luau).
Hud.UiScale = {
	Factor = 0.8,
	TouchMin = 0.4,
}

-- Phone pass #219 (2026-11-26): screen px at the top kept free of every centred window (Roblox's top bar row with its
-- menu, chat and our TopbarPlus Settings gear; GuiService.TopbarInset is 58 px). Windows centre in the room below it
-- (Logic/HudLayout.WindowFit); Config/Settings.Window.TopReserve is the same row for the Settings window.
Hud.WindowTop = 60

-- Phone pass #219 (2026-11-26): DisplayOrder of the HUD ScreenGui (PlayerGui.React). Roblox's TouchGui (jump button,
-- thumbstick) has 0 like the HUD had, so the two drew in no set order and the jump button sat on top of an open
-- window: a tap on the Food Shop's third price or the Pet Index CLAIM under it jumped instead, and a drag on a list in
-- the bottom-left moved the character. 1 puts the HUD (whose slots never touch those controls) and its windows above;
-- still under the flight controls (20), the egg reel (30) and the screen fade / cutscene (1000).
Hud.DisplayOrder = 1

-- Phone pass #219: no card text draws below this many screen px
-- (hotbar $/s, slot number and mutation tag, the BAG caption, Pet Index card names and rarities). Labels scaled to fit
-- their box stop shrinking here (UITextSizeConstraint); a mutation tag that no longer fits uses its Short form.
Hud.MinTextPx = 9

-- UI review (2026-11-25): shop window sizes (1080p reference px, drawn x the UI scale by Screens/Shop/_Kit.Window).
-- Eggs / Packs were 840 high = 336 px on a 667x330 phone (off the screen); 780 fits with every row they draw
-- (tests/HudLayout.spec.luau). The egg window's width comes from its columns.
Hud.Windows = {
	Daily = { Width = 1440, Height = 640 },
	Eggs = { Height = 780 },
	Packs = { Width = 1460, Height = 780 },
}

-- (#20) Daily opens by itself at most once per session, only after the player's first throw
-- (first pet <= 20 s comes first) and after the HUD has been calm (no window, no meter/reveal, not on the throw line
-- or a treadmill, no offline/egg overlay) for CalmSeconds in a row. Otherwise only the DAILY "!" badge shows.
Hud.DailyAutoOpen = {
	AfterThrows = 1,
	CalmSeconds = 4,
	CheckSeconds = 0.5, -- how often the calm check runs while a reward is claimable
}

-- Inventory panel (#76, ): the window name in Screens/Shop/_State (the BAG button in front of the
-- hotbar on every device, the backquote key is a shortcut), how fast the side buttons (Index /
-- Shop to the left, Animals to the right) slide off while it is open and back when it closes, and the panel's look.
Hud.Inventory = {
	Window = "Inventory",
	SlideSeconds = 0.16,
	PanelColor = "#0C1220",
	PanelTransparency = 0.22,
	MaxRows = 3, -- grid rows visible at once at most (the rest scrolls)
	Title = "Inventory",
	SearchHint = "Search",
	SortLabel = "Sort",
	Empty = "Empty! Pets that don't fit on the hotbar go here.",
	NoMatch = "No pets match your search.",
}

-- POWER bar: Screens/Stats draws the
-- power row as a glossy pill bar: the owner's fist icon over its left end, the Throw Power number, a small "LV N"
-- chip (when the row is LevelMinRows row heights wide or more) and a gradient fill = XP into the current training
-- level / XP it needs (Logic/PowerBar from the server attribute Power). The fill tweens over FillSeconds (and wraps
-- across a level-up, at most MaxLaps levels drawn), a "+N" pops above the bar when Throw Power rises. Built from
-- UIGradient / UIStroke / UICorner only (no image art). Lengths are in power-row heights. Look only.
Hud.PowerBar = {
	Rim = "#0B1630", -- the dark outline around the bar
	Frame = "#EAF7FF", -- the light inner frame (a thin snow-white ring)
	Track = "#1A2E5C", -- the empty part
	TrackTransparency = 0.1,
	FillTop = "#9BF0FF",
	FillBottom = "#2C86F5",
	ChosenTop = "#E9C4FF", -- fill colours while the player throws with a lowered THROW POWER (gear popup)
	ChosenBottom = "#9A55E8",
	ShineTransparency = 0.55, -- the white gloss band over the top half of the fill
	LevelColor = "#CFEFFF",
	PopColor = "#FFE23D",
	-- fix round (judges 2026-11-26): the bar is the main stat, ~1.3x as thick as before (0.66 row)
	BarHeight = 0.86, -- of the row
	BarLeft = 0.6, -- where the bar starts (the icon overlaps its left end)
	IconSize = 1.2,
	ValueLeft = 1.08, -- the number starts here, left-aligned right of the fist (the fill stays visible beside it)
	ValueHeight = 0.66,
	ValueMaxRows = 1.5, -- the number box is at most this wide, so most of the fill shows beside it
	LevelHeight = 0.36,
	LevelMinRows = 3.3,
	FillSeconds = 0.45,
	MaxLaps = 1,
	-- release fix 2026-11-26: on a level-up the fill runs to 100 %, stays full this long (with the flash), then wraps
	WrapHoldSeconds = 0.3,
	-- release fix 2026-11-26: on touch screens the power row is this much taller than the cash row (its own row); the
	-- gear keeps the plain row size (>= 44 px), so the bar gains the height without losing width. 1.2: at 1.3 the
	-- event pill beside Index / Shop leaves the bottom half of a 667x375 phone.
	TouchRowScale = 1.2,
	PopGap = 0.06, -- rows between the top of the power row and the bottom of the "+N" (it never covers the bar)
	Flash = { Seconds = 0.35, Transparency = 0.35 }, -- the white flash over the bar on a level-up
	-- on every gain (each rep): a white band sweeps along the fill (an animated UIGradient offset)...
	Shimmer = { Seconds = 0.6, Transparency = 0.25, Band = 0.18 },
	-- ...and a glow on the fill's end swells and fades (Size in rows; Transparency at its brightest)
	EndGlow = { Seconds = 0.45, Size = 1.25, Transparency = 0.2 },
	-- "+N" (row heights) over the bar's right end, rising into the gap above the row (Logic/HudLayout slot PowerPop,
	-- checked against the NEW EQUIPMENT banner in tests/HudLayout.spec): fades after FadeFrom of its time, bounces
	-- from BounceFrom up to BouncePeak and settles at 1.
	Pop = {
		Seconds = 1.4,
		Rise = 0.6,
		Height = 1.1,
		Width = 2.2,
		FromEnd = 1.0, -- the pop's centre is this many rows left of the bar's right end
		FadeFrom = 0.65,
		BounceFrom = 0.4,
		BouncePeak = 1.3,
	},
}

return Hud
