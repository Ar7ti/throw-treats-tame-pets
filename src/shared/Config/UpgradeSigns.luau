--!strict
-- Tap-to-buy upgrade signs ("the player just taps the green thing; if there isn't
-- enough money it glows red; the player understands at once whether he can upgrade"). Every upgrade sign of a plot
-- (the PET SLOTS board, Services/PlotSlots; the dumbbell BUY sign over the station, Controllers/PlotPresentation)
-- is one navy card (Controllers/_UpgradeSignCard): a white title, a green "Level N > Level N+1" line, a small line
-- of what the level gives, and a wide glossy button with an up-arrow icon and the price:
-- Buy green, a soft pulse + shine: the owner's cash covers the price, a tap buys one level;
-- Short red, still: a tap tells how much is missing ("Need $X more");
-- Max grey "MAX": nothing left to buy.
-- The tap asks the server (Net function Remote(kind) -> ok, reason, Services/UpgradeSigns); the server checks the
-- plot's owner, the reach, the price and the cap again (invariant 1). The hold-E prompts on the yellow circles stay
-- as the keyboard fallback. The words of each state come from Logic/UpgradeSigns (Lune-tested).
local UpgradeSigns = {
	Remote = "BuyUpgradeSign", -- Net function (kind: "Slots" | "Dumbbell") -> (ok, reason)
	RequestsPerSecond = 3,
	-- The server sells from a sign only to the plot's owner whose character is within ReachStuds of that sign (a
	-- tap from across the map is refused; the sign is drawn up to its MaxDistance below).
	ReachStuds = 70,
	Texts = {
		LevelLine = "Level {now} > Level {next}",
		MaxLine = "Level {now} - MAX",
		Max = "MAX",
		Short = "Need {amount} more",
		Bought = "+1 LEVEL",
		SlotsTitle = "Upgrade Pen",
		SlotsSub = "{now} > {next} pet slots",
		SlotsMaxSub = "{now} pet slots",
		DumbbellTitle = "Upgrade Dumbbells",
	},
	Colors = {
		Panel = "#16244A", -- the card face (navy, the owner's reference)
		PanelBottom = "#0C1530",
		Edge = "#070D1F",
		Title = "#FFFFFF",
		Level = "#62F04A",
		Sub = "#8FD8FF",
		Text = "#FFFFFF",
		Pop = "#FFE14D",
		-- the button: top -> bottom gradient + a dark edge
		Buy = { Top = "#8BF55C", Bottom = "#26B23A", Edge = "#0F5A1C" },
		Short = { Top = "#FF7373", Bottom = "#D02B2B", Edge = "#5E1010" },
		Max = { Top = "#C4CAD4", Bottom = "#7D8595", Edge = "#363B46" },
	},
	-- Motion (client only): the green button breathes (UIScale 1 -> 1 + Scale and back each Seconds) and a light
	-- stripe sweeps across it every ShineSeconds; a press squashes it to Squash for PressSeconds; a bought level
	-- pops "+1 LEVEL" (fix round: yellow with a thick dark outline, it was faint on the snow): it grows from
	-- PopFrom to PopScale over PopGrowSeconds (Back easing), stays PopHoldSeconds, then rises by PopRise of the
	-- card's height and fades over PopSeconds.
	Motion = {
		PulseSeconds = 1.3,
		PulseScale = 0.045,
		ShineSeconds = 1.8,
		Squash = 0.86,
		PressSeconds = 0.09,
		PopFrom = 0.3,
		PopScale = 1.25,
		PopGrowSeconds = 0.22,
		PopHoldSeconds = 0.35,
		PopSeconds = 0.7,
		PopRise = 0.3,
		PopStroke = 2.2, -- the pop's outline, x the card's stroke
	},
	-- The on-screen BUY pill (fix round, invariant 6: the in-world button is ~30 px on a 667x330 phone): while the
	-- plot's owner stands within Studs (flat distance) of one of their signs, a >= 44 px pill above the hotbar
	-- (Logic/HudLayout slot SignBuy) shows the nearest sign's title, level line and price in the same green / red /
	-- grey state and runs the same press. The nearest sign is looked up every RefreshSeconds.
	Pill = { Studs = 15, RefreshSeconds = 0.2 },
	-- Client sounds (Source/Game/AssetsIds/Sounds); the server plays the purchase sound itself.
	Sounds = { Press = "UiClick", Short = "NotEnoughMoney" },
	-- The dumbbell sign (a BillboardGui card over Station.PriceAnchor; studs).
	DumbbellCard = { X = 8, Y = 4.8, Up = 3.2 },
}

return UpgradeSigns
