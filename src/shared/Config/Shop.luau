--!strict
-- The Robux shop window ("the point of the shop is that the player really wants to
-- donate; it must be animated: things spin, text plays, a quick left-right wiggle"). One scrolling window
-- (Screens/Shop/ShopWindow, Shop/_State key Window.Name) with sections; a category rail on the right (mouse) or tabs
-- on top (touch) scrolls to a section. Prices and ids live in Config/Products (Id 0 = SOON, never prompts); odds in
-- Config/Eggs (Logic/EggRoll, the real table); Server Luck numbers in Config/Events.ServerLuck.
-- Motion runs only while the window is open, from one Heartbeat connection (bounded); ReducedMotion = still.

local Boosts = require("./Boosts")

local Shop = {}

Shop.Window = {
	Name = "Shop",
	Title = "Shop",
	Width = 1560,
	Height = 900,
	MaxScreen = 0.96, -- largest share of the screen width / height (phones)
	HeaderColor = "#FF9A1F",
	HeaderColor2 = "#FFC94A",
	BodyColor = "#1B2236",
	RailWidth = 190,
	TabsHeight = 96, -- touch: tabs row on top instead of the rail
}

-- Sections in scroll order; Rail = the label on the rail / tab, Icon = a key of AssetsIds/Ui ("" = drawn shape),
-- Color = the rail button face. Egg = draw this egg (Common/EggView) on the rail while Icon has no uploaded art.
-- Eggs first.
Shop.Sections = {
	{ Id = "Eggs", Title = "Eggs", Rail = "Eggs", Icon = "ShopEggs", Egg = "Premium", Color = "#FFB020" },
	{ Id = "Featured", Title = "Featured", Rail = "Featured", Icon = "ShopFeatured", Color = "#FF5FA2" },
	{ Id = "Packs", Title = "Packs", Rail = "Packs", Icon = "ShopPacks", Color = "#3FCB5A" },
	{ Id = "Passes", Title = "Gamepasses", Rail = "Passes", Icon = "ShopPasses", Color = "#4FA8FF" },
}
-- 2026-11-27: boost items bought with IN-GAME CASH (Config/Boosts, Screens/Shop/_BoostCards); the
-- shop is Robux-only, so the section exists only while Config/Boosts.Enabled is true
if Boosts.Enabled then
	table.insert(
		Shop.Sections,
		{ Id = "Boosts", Title = "Boosts (cash)", Rail = "Boosts", Icon = "AdventLuck", Color = "#9B6BFF" }
	)
end
Shop.BoostsNote = "Paid with CASH. Items go to your Inventory > Items: use them any time!"

-- Cash pack tags by position in Config/Products.CashPacks (nil = no tag). Power packs reuse them.
Shop.PackTags = { nil, "GOOD", "GREAT", "BEST VALUE" } :: { string? }
Shop.TagColors = { GOOD = "#3FCB5A", GREAT = "#4FA8FF", ["BEST VALUE"] = "#FF4F8B" }

-- Gamepass cards: one line that says what the pass does (the real effect; Services/Monetization/Passes).
Shop.PassText = {
	DoubleCash = "Double ALL pet income, forever",
	DoubleTraining = "Double power from every rep", -- #219: shorter, so it reads on a phone
	ExtraSlots = "+4 pet slots on your plot",
}
Shop.PassColors = { DoubleCash = "#3FCB5A", DoubleTraining = "#B86BFF", ExtraSlots = "#FF9A1F" }

-- Server Luck card: "SERVER LUCK x4 > x8" (the next ladder step, Logic/ServerLuck.Card; "x128 MAX" at the top), the real time left of the whole server (workspace attrs
-- ServerLuckMultiplier / ServerLuckEnds from Services/Events/Events).
Shop.ServerLuck = {
	Title = "Server Luck!",
	Boost = "BOOST", -- "BOOST Server Luck!" (BOOST in yellow)
	Text = "Doubles pet luck for EVERYONE on the server",
	TextShort = "Doubles pet luck for everyone", -- touch: short enough to stay >= 12 screen px
	Color = "#2FCB6A",
	Color2 = "#B8FF6A",
	-- the card's ODDS list (Logic/ServerLuck.OddsRows; Shop/_State odds id)
	OddsId = "ServerLuck",
	OddsNote = "Chance per throw, any zone, with no other luck",
	RankNames = {
		"Rank 1 (most common)",
		"Rank 2",
		"Rank 3",
		"Rank 4",
		"Rank 5",
		"Rank 6",
		"Rank 7",
		"Rank 8 (rarest)",
	},
}

-- Egg cards: ONE WIDE card per egg, the
-- eggs stacked (Order). A rich gradient body (Body: 3 colours, left -> right) in a coloured frame (Frame: 2 colours),
-- rays behind a BIG 3D egg on the left (Common/EggView); top-left a Badge ("" = none) + the title in big yellow caps
-- + a white subtitle (Subtitle: %s = the egg's best fixed $/s, Config/Pets IncomePerSec; ); right of it ONE row of
-- pet tiles growing from the most common (smallest) to the rarest (biggest, glowing rainbow frame + its rarity name in
-- rainbow text), each with its REAL chance (Logic/EggRoll.OddsRows = what the server rolls; invariant 5, replaces the
-- ODDS button); at the bottom one row of green Robux buttons x10, x3, x1 (largest first) with a caption under each,
-- plus the Regular egg's x1 for cash. PolicyService-restricted players get the egg's NonRandom offer instead.
Shop.EggCards = {
	Order = { "Premium", "Regular" },
	Premium = {
		Body = { "#FFB52E", "#E0309A", "#6A1FC9" },
		Frame = { "#FFE14A", "#FF4FD8" },
		Badge = "New!",
		Subtitle = "Exclusive pets: earn up to %s/s!",
	},
	Regular = {
		Body = { "#9BE6FF", "#3D9BFF", "#1E4FC8" },
		Frame = { "#E8F7FF", "#5CC8FF" },
		Badge = "",
		Subtitle = "Pets earn up to %s/s!",
	},
	Fallback = {
		Body = { "#5CC8FF", "#2F7BD9", "#1E4FC8" },
		Frame = { "#FFFFFF", "#5CC8FF" },
		Badge = "",
		Subtitle = "Pets earn up to %s/s!",
	},
	TitleColor = "#FFE14A",
	SmallestTile = 0.55, -- the most common pet's tile, as a share of the rarest's
	Captions = { [1] = "1 Egg", [3] = "3 Eggs", [10] = "10 Eggs" }, -- under the price buttons
	CashCaption = "1 Egg (cash)",
	DirectCaption = "Get", -- "Get Sled Husky" (the non-random offer)
	Rainbow = { "#FF4F4F", "#FFB52E", "#FFF36B", "#4FE07A", "#4FB4FF", "#B86BFF" }, -- the rarest tile's glow + name
	-- Art slots: EggArt<Id> = a
	-- transparent egg PNG drawn instead of the 3D egg, EggCardBg<Id> = a ~3:1 banner filling the card body (Crop).
	-- Effects run only while the shop is open (its clock) and stop under ReducedMotion.
	Effects = {
		Sparkles = 8, -- twinkling sparkles around the egg (bounded)
		SparkleSeconds = 1.6, -- one twinkle
		GlowPulse = 0.12, -- the glow behind the egg grows / shrinks by this share
		GlowPulseSeconds = 2.4,
		ShineEverySeconds = 4.5, -- a shine sweep across the whole card this often
		ShineSeconds = 0.9,
		ArtScale = 1.45, -- the 2D egg art, as a share of the 3D egg's box
		ArtLift = 0.12, -- ...and lifted by this share of the box, so the wings clear the buy row
		BottomShade = 0.55, -- darkness at the bottom of a banner background (behind the buy row)
	},
}

-- Motion (client only, while the window is open).
Shop.Motion = {
	RaysDegreesPerSecond = 28, -- rotating rays behind featured art
	RayCount = 12,
	BobStuds = 6, -- reference px the egg art / tags bob up and down
	BobSeconds = 1.6, -- one bob period
	WiggleDegrees = 6, -- tag left-right wiggle
	WiggleEverySeconds = 2.4, -- one quick wiggle this often
	WiggleSeconds = 0.35,
	ShineEverySeconds = 2.2, -- a shine sweep across every buy button this often
	ShineSeconds = 0.6,
	CardPopSeconds = 0.25, -- a card pops in when the window opens (staggered by StaggerSeconds)
	StaggerSeconds = 0.04,
	TitlePulse = 0.04, -- section titles breathe by this share of their size
}

-- Gift picker: who you can gift to (other players on this server whose data loaded).
Shop.Gift = {
	Title = "Gift to who?",
	MenuTitle = "Send a gift", -- the title-bar GIFT! menu
	Empty = "Nobody else is on this server yet",
	Button = "GIFT",
	Color = "#38B8FF",
}

-- Server Luck tile in the bottom-left event tray (Screens/WeatherStatus; ): shown while the server luck
-- is above x1, "x2" + Word on a green badge, the real time left under it.
Shop.LuckPill = {
	Color = "#2FCB6A",
	Word = "LUCK",
	PollSeconds = 0.25,
}

return Shop
