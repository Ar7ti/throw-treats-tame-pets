-- Roblox image IDs of the winter HUD icons (block D, 2026-11-21). Source art: assets/ui/winter-hud-icons.png (the
-- owner's approved sheet), cut into assets/ui/<name>.png (alpha < 96 dropped; transparent edge pixels take the
-- neighbouring colour so no dark fringe bleeds in when Roblox scales them) and uploaded to the owner's account from
-- Studio. An empty ID falls back to the built-in shape (Common/MenuIcon) or a red "X" button (Common/IconButton).
return {
	Pets = "rbxassetid://100311201378865", -- assets/ui/animals.png (paw from the sheet; pets.png stays as the old art)
	Index = "rbxassetid://82191109211037",
	Shop = "rbxassetid://137888707951103",
	Power = "rbxassetid://70865668841341",
	MeterFlask = "", -- assets/ui/meter/flask.png, pending Roblox upload
	Cash = "rbxassetid://91252611913411",
	Gear = "rbxassetid://99818602357746",
	Close = "rbxassetid://122481129225497",
	Backpack = "rbxassetid://96161438612563", -- assets/ui/backpack.png from Codex
	TapFinger = "rbxassetid://117786612360662", -- assets/ui/owner-2026-11-25/winter-tap-icon.png
	-- Advent door rewards (#97), one per Config/Advent reward Kind.
	AdventCash = "rbxassetid://128472175941100", -- assets/ui/owner-2026-11-25/golden-snowflake-coin-reward.png
	-- Daily streak top-bar icon: assets/ui/daily-streak.png (Codex image generator); "" = the word
	-- "Daily" in the icon until the owner uploads it from Studio.
	DailyStreak = "rbxassetid://101591220688967", -- assets/ui/daily-streak.png (Codex, 2026-11-27)
	AdventLuck = "rbxassetid://98496072920221", -- assets/ui/luck-potion.png
	AdventTreat = "rbxassetid://74376442968904", -- assets/ui/owner-2026-11-25/snowy-winter-treat-basket.png
	AdventEgg = "rbxassetid://115055453802461", -- assets/ui/owner-2026-11-25/snowy-golden-ribbon-gift-box.png
	AdventPet = "rbxassetid://80869377166994", -- assets/ui/owner-2026-11-25/icy-paw-star-badge.png
	-- Advent window art: assets/ui/advent/<name>.png.
	AdventPanel = "rbxassetid://112720962843020", -- panel.png (9-sliced board, Config/Advent.Look.Slice)
	AdventBanner = "rbxassetid://78974694379240", -- banner.png
	AdventDoorClosed = "rbxassetid://139378518970653", -- door_closed.png
	AdventDoorToday = "rbxassetid://84059888434456", -- door_today.png
	AdventDoorLocked = "rbxassetid://114419392941709", -- door_locked.png
	AdventDoorOpen = "rbxassetid://120993984711097", -- door_open.png
	AdventDoor24 = "rbxassetid://114675584613164", -- door_24.png
	-- Weather events (#98), keyed by Config/Events.ById[id].Icon.
	EventSnowfall = "rbxassetid://106515556275763", -- assets/ui/owner-2026-11-25/snowfall.png
	EventWind = "rbxassetid://80056782482090", -- assets/ui/owner-2026-11-25/snowy-gusts-with-drifting-snowflakes.png
	EventBlizzard = "rbxassetid://134388071912937", -- assets/ui/owner-2026-11-25/icy-blizzard-vortex.png
	EventAuroraNight = "rbxassetid://129847086524369", -- assets/ui/owner-2026-11-25/aurora-winter-icon.png
	EventGiftSnowfall = "rbxassetid://115055453802461", -- assets/ui/owner-2026-11-25/snowy-golden-ribbon-gift-box.png
	EventGoldenHour = "rbxassetid://94568493749609", -- assets/ui/golden-hour-sun.png
	-- Daily Lucky Hour tile + banner: assets/ui/lucky-hour.png (Codex image generator); "" = the green
	-- "x2 LUCK" disc until the owner uploads it from Studio.
	LuckyHour = "rbxassetid://79314642667307", -- assets/ui/lucky-hour.png (Codex, 2026-11-27)
	-- Training LEVEL UP banner picture.
	LevelUp = "rbxassetid://124377432619494", -- assets/ui/owner-2026-11-25/icy-dumbbell-with-golden-up-arrow.png
	-- Zone mastery pill: assets/ui/mastery.png (Codex image generator); "" = the pill without an icon
	-- until the owner uploads it from Studio.
	Mastery = "rbxassetid://95145173694005", -- assets/ui/mastery.png (Codex, 2026-11-27)
	-- Codex panel art: 9-slice backgrounds, assets/ui/panels/*.png; "" = a plain navy card
	PanelEventInfo = "rbxassetid://127863210095856", -- assets/ui/panels/event-info.png
	PanelMastery = "rbxassetid://99484597507097", -- assets/ui/panels/mastery-bar.png
	PanelDaily = "rbxassetid://118291958326135", -- assets/ui/panels/daily-window.png (the Daily Streak window)
	DailyTile = "rbxassetid://126103844688669", -- assets/ui/panels/daily-tile.png (a day card)
	DailyTileToday = "rbxassetid://99410874636535", -- assets/ui/panels/daily-tile-today.png (today's golden card)
	DailyClaimed = "rbxassetid://124099500291499", -- assets/ui/claimed-check.png (a claimed day)
	-- Shown next to the Icy mutation label on pet cards (Common/MutationLabel).
	-- Robux shop art.
	-- Keys: a Config/Products key (its card picture), Pass<Key> (game pass cards), Shop<Section> (rail / tabs).
	ShopLuck = "rbxassetid://111508789295206", -- assets/ui/shop/serverluck.png (the owner's clover)
	CashPack1 = "rbxassetid://107224636323442", -- cash-pile.png
	CashPack2 = "rbxassetid://136088076724270", -- cash-sack.png
	CashPack3 = "rbxassetid://76979204178132", -- cash-chest.png
	CashPack4 = "rbxassetid://125454750083389", -- cash-vault.png
	PowerPack1 = "rbxassetid://76073668107669", -- power-snack.png
	PowerPack2 = "rbxassetid://103063083393313", -- power-meal.png
	PowerPack3 = "rbxassetid://77155068354118", -- power-feast.png
	PassDoubleCash = "rbxassetid://137984857233735", -- pass-x2cash.png
	PassDoubleTraining = "rbxassetid://117029968267902", -- pass-x2training.png
	PassExtraSlots = "rbxassetid://85750458067420", -- pass-slots.png
	PassVIP = "rbxassetid://112599480258692", -- pass-vip.png
	-- Egg card art:
	EggArtRegular = "rbxassetid://75803553669618", -- assets/ui/eggs/art/egg-regular.png
	EggArtPremium = "rbxassetid://104672379618114", -- assets/ui/eggs/art/egg-premium.png
	EggCardBgRegular = "rbxassetid://127587780813423", -- assets/ui/eggs/art/card-regular.png
	EggCardBgPremium = "rbxassetid://99770560213375", -- assets/ui/eggs/art/card-premium.png
	ShopEggs = "rbxassetid://104672379618114", -- the Eggs rail / tab: the owner's dragon egg art
	ShopFeatured = "rbxassetid://78391789128370", -- rail-featured.png
	ShopPacks = "rbxassetid://135225557848669", -- rail-packs.png
	ShopPasses = "rbxassetid://122584309086635", -- rail-passes.png
	ShopGift = "rbxassetid://108894347711017", -- gift-button.png
	-- the spin-throw ring: drawn under the GREAT / PERFECT arcs, "" = the stroke ring
	SpinRing = "rbxassetid://133010884189949", -- assets/ui/spin/ring.png
	-- Boost items + zone complete (Codex, 2026-11-27, uploaded from Studio; with an id "" the code draws a coloured disc
	-- with the multiplier meanwhile; the Luck Potion reuses AdventLuck = assets/ui/luck-potion.png)
	CashPotion = "rbxassetid://95706548296451", -- assets/ui/cash-potion.png
	XpPotion = "rbxassetid://130083466221428", -- assets/ui/xp-potion.png
	SuperLuckPotion = "rbxassetid://76317313202190", -- assets/ui/super-luck-potion.png
	ZoneComplete = "rbxassetid://96066908950116", -- assets/ui/zone-complete.png (Index zone complete banner)
	MutationIcy = "rbxassetid://100483746811663", -- assets/ui/owner-2026-11-25/icy-crystal-shard-with-frost-sparkles.png
	-- Frosty the Pet Wizard. "" = the dialogue shows a
	-- live 3D Frosty in a viewport, the code panel and plain titles.
	WizardPortrait = "rbxassetid://124785625706209", -- assets/ui/wizard-portrait.png
	WizardDialogue = "rbxassetid://125731135184346", -- assets/ui/panels/wizard-dialogue.png (9-slice, Config/PetWizard.Look.Slice)
	Fusion = "rbxassetid://83954534110545", -- assets/ui/fusion.png
	PetLevel = "rbxassetid://136393680654500", -- assets/ui/pet-level.png
}
