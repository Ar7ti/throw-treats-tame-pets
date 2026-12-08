--!strict
-- One HUD layout for every screen (#28): pure rectangles in screen pixels (origin top-left of the safe area) from
-- the safe-area size, the UI scale (useUiScale: 1080p reference px -> screen px) and touch. Screens position
-- themselves from these slots instead of their own magic offsets, and tests/HudLayout.spec.luau checks that the
-- slots never overlap on a phone (844x390), a small phone, a tablet and desktops. Map (AGENTS.md "HUD layout"):
-- left column Menu Index + Shop icon buttons, vertically centred (never top-left: Roblox menu)
-- right edge Pets Animals icon button, vertically centred
-- bottom left Stats power row (+ gear: THROW POWER popup) and cash row
-- bottom right Weather the event tray: ONE fixed cell in the bottom-right corner (above the
-- touch jump button) that holds the event tiles (icon, time under it; the calm tile counts
-- down to the next event; Server Luck). Its description opens up-left (WeatherInfo)
-- legacy ShopColumn / Power / Income: TREATS..DAILY column and POWER / $/s pills, hidden while
-- Config/Hud.LegacyHud is false (block C, 2026-11-21); kept so they can come back
-- bottom centre Action one action at a time: THROW / meter hint / reveal card / TAP X2 + LEAVE / BUY
-- right middle Meter the vertical throw meter (Screens/Throw/ThrowHud); the right column hides meanwhile
-- bottom right Jump Roblox's touch jump button: nothing of ours there
-- top centre Mastery zone mastery pill (Config/Mastery.Pill), centred in Roblox's top bar row (its buttons
-- sit at the edges), above the NEW EQUIPMENT banner
-- centre windows shop / daily / offline / egg opening (one at a time, see Rules below)
-- Plus the shared rules: when the right column hides, when Daily may open by itself.
local HudConfig = require("../Config/Hud")
local MasteryConfig = require("../Config/Mastery")
local BoostsConfig = require("../Config/Boosts")

local HudLayout = {}

export type Rect = { X: number, Y: number, W: number, H: number }
export type Slots = {
	Hotbar: Rect,
	HotbarCount: number, -- hotbar slots that fit on this screen (all ten unless a phone is too narrow)
	HotbarSide: number,
	-- left of the hotbar: the BAG button that opens the Inventory on every device (the backquote
	-- key is only a shortcut)
	BackpackButton: Rect,
	Placement: Rect?,
	-- The on-screen BUY pill of the nearest own upgrade sign: the
	-- caption (title + level line) over a >= 56 px button, centred above the hotbar on every device. It shares the
	-- spot of the touch PLACE button and is never on screen with it (the pill hides while a pet is held).
	SignBuy: Rect,
	SignBuyButtonH: number,
	-- While training (#49, #74) the hotbar, PLACE and the touch controls are hidden, so the training HUD takes the
	-- bottom centre: the level bar at the very bottom and the STOP button above it.
	Training: Rect, -- both together
	TrainingStop: Rect, -- the STOP button
	TrainingLevel: Rect, -- the level bar (Level N ... current / needed XP)
	Weather: Rect, -- bottom-right event tray (Screens/WeatherStatus): room for EventSlots tiles, clear of every slot
	EventSlots: number, -- tiles the tray has room for: Ref.EventSlots, or Ref.EventSlotsMin where that does not fit
	EventTile: number, -- side of one event tile's icon square, screen px (>= MinTouch)
	EventTimeH: number, -- height of the time line under each icon
	EventPad: number, -- padding inside the tray
	EventGap: number, -- gap between two tiles
	-- true when no spot also clears the throw meter: the pill then steps aside while the meter is up
	-- (RightColumnHidden), so the two are never on screen together (no tested screen needs it since WS5)
	WeatherUnderMeter: boolean,
	WeatherUnderTraining: boolean, -- the same for the training HUD (STOP + level bar) on the shortest phones
	Screen: Rect, -- the safe area itself (popups clamp to it)
	Banner: Rect, -- top centre: the NEW EQUIPMENT notification (#75), on screen for a few seconds
	Mastery: Rect, -- top centre, inside Roblox's top bar row: the zone mastery pill (Screens/Mastery/MasteryPill)
	-- top centre: the first-time tutorial card (Screens/Tutorial/TutorialCard): the step words + SKIP; the same spot as the
	-- banner, shorter (a NEW EQUIPMENT banner draws over it for its few seconds)
	Tutorial: Rect,
	ShopColumn: Rect,
	Menu: Rect,
	Stats: Rect,
	StatsRow: number,
	PowerPop: Rect, -- the "+N" pop over the POWER bar's right end (its whole rise), clear of the banner
	PowerBarW: number, -- the POWER bar's width in the power row (up to the gear)
	StatsGear: number, -- the gear's side in the power row (the plain row height: the row itself is taller on touch)
	Pets: Rect,
	Power: Rect,
	Income: Rect,
	Action: Rect,
	Meter: Rect,
	MeterHint: Rect,
	Jump: Rect?,
	Thumbstick: Rect?,
}

-- The one UI scale (1080p reference px -> screen px) every screen goes through (Common/UiScale.compute is the client
-- glue around this; tests use it directly). Height drives it, width caps it; touch and the owner's HUD boosts as
-- before (2026-11-22), the player's "Interface size" factor (0.8 .. 1.2), then Config/Hud.UiScale.Factor shrinks the
-- whole UI with a touch floor that keeps 44 px buttons.
HudLayout.ScaleRef = {
	ReferenceHeight = 1080,
	MinScale = 0.3,
	MaxScale = 1.8,
	MinWidth = 1100, -- px at scale 1 the HUD needs side by side
	TouchBoost = 1.2,
	HudBoost = 1.35, -- mouse
	HudBoostPhone = 1.15, -- touch with min(W, H) <= 500
	WideAspect = 16 / 9, -- with a mouse, a window wider than this lifts the scale a little...
	MaxWideBoost = 1.15, -- ...up to this
}
function HudLayout.Scale(width: number, height: number, touch: boolean, userFactor: number?): number
	local r = HudLayout.ScaleRef
	local wideBoost = if touch then 1 else math.clamp(width / height / r.WideAspect, 1, r.MaxWideBoost)
	local byHeight = height
		/ r.ReferenceHeight
		* (if touch then r.TouchBoost else wideBoost)
		* (if not touch then r.HudBoost elseif math.min(width, height) <= 500 then r.HudBoostPhone else 1)
		* (userFactor or 1)
	local old = math.clamp(math.min(byHeight, width / r.MinWidth), r.MinScale, r.MaxScale)
	local shrunk = math.max(r.MinScale, old * HudConfig.UiScale.Factor)
	if touch then
		shrunk = math.max(shrunk, math.min(old, HudConfig.UiScale.TouchMin))
	end
	return shrunk
end

-- UI review (2026-11-25): the reference (1080p) px a tap target needs so it still draws >= MinTouch screen px at
-- `scale`. Windows that shrink themselves to fit a short phone (Food Shop, Sell) go below Config/Hud.UiScale.TouchMin.
function HudLayout.TouchRef(ref: number, scale: number): number
	return math.max(ref, math.ceil(HudLayout.MinTouch / math.max(scale, 1e-3)))
end

HudLayout.Gutter = 12 -- screen px from the safe-area edge
HudLayout.MinTouch = 44 -- screen px, invariant 6
-- ten slots (keys 1-9 and 0), the rest in the backpack. Must match Config/Animals.HotbarSlots
-- (checked in tests/HudLayout.spec.luau). A screen too narrow for ten at MinTouch shows the first ones that fit.
HudLayout.HotbarCount = 10
HudLayout.HotbarMinCount = 3
HudLayout.HotbarGap = 8

-- Reference (1080p) sizes; the screens draw at these sizes x scale.
HudLayout.Ref = {
	ShopButton = 120,
	ShopGap = 14,
	ShopCount = 4,
	PetsButton = 96, -- height; width x1.25; never below MinPets screen px
	MinPets = 64,
	PillW = 230,
	PillH = 54,
	ColumnGap = 10,
	MenuButton = 100, -- Index / Shop / Animals icon buttons (label inside, under the icon)
	MenuButtonMouse = 140, -- the side icons looked tiny on a PC; touch keeps MenuButton
	MinMenu = 56, -- screen px; short touch screens put the two buttons in a row instead of shrinking them
	MenuTop = 64, -- screen px from the top: clears the Roblox top bar (the HUD ignores its inset since 2026-11-22)
	MenuGap = 12,
	StatsW = 300, -- the POWER bar + gear (was 230)
	-- screen px (fix round 2026-11-26): the POWER bar stays a readable bar on a 667x330 phone; there the NEW
	-- EQUIPMENT banner moves right of the stats instead of overlapping them
	StatsMinW = 188, -- (190 would touch the 667-px-wide Action slot by half a pixel)
	StatsMinWMouse = 180, -- a small Studio / laptop window keeps five hotbar slots
	StatsRow = 50,
	-- Mirrors of Screens/Throw/ThrowHud and Screens/Training/TreadmillHud (owned there, checked here).
	MeterRight = 150,
	MeterW = 72,
	MeterH = 440,
	MeterLabelW = 158,
	MeterCentreY = 0.45,
	ActionBottom = 40,
	ActionW = 300 + 20 + 170 * 2, -- TAP X2 (300) centred, LEAVE (170) at -190 on its left; symmetric reserve
	ActionH = 130 + 100, -- the button plus the info line above it
	SignBuyW = 360,
	SignBuyButtonH = 84,
	SignBuyCaptionH = 36,
	RevealW = 560,
	RevealH = 330,
	RevealBottom = 24,
	HintW = 520, -- "TAP TO THROW!" under the meter phase
	HintH = 64,
	HintBottom = 60,
	-- Training HUD (Screens/Training/TrainingHud; owner reference 2026-11-24): a big STOP and a wide level bar
	TrainingW = 290,
	TrainingH = 100,
	TrainingGap = 14, -- between STOP and the level bar
	LevelW = 940,
	LevelH = 72,
	LevelMinW = 240, -- screen px
	LevelMinH = 30,
	-- NEW EQUIPMENT banner (Screens/Training/NewEquipment)
	BannerW = 640,
	BannerH = 250,
	BannerMinW = 330, -- screen px: the UPGRADE button inside stays a 44 px target
	BannerMinH = 128,
	BannerTop = 0.05, -- of the screen height
	-- the banner keeps below the Roblox top bar row (58 px) where the Settings gear sits, as far as the
	-- top half of a short phone allows.
	BannerBelowBar = 62,
	-- First-time tutorial card (Screens/Tutorial/TutorialCard): the banner's spot, shorter
	TutorialW = 620,
	TutorialH = 120,
	TutorialMinW = 300, -- screen px
	TutorialMinH = 56, -- screen px: SKIP inside stays a 44 px target
	-- Event tray ("events bottom-left, never on the right; a cell the events go into; each event is
	-- just an icon with the time under it"). Tiles: the weather event (or the calm tile counting down to the next one)
	-- and Server Luck while it runs. The icon square is the tap target (>= MinTouch).
	EventSlots = if BoostsConfig.Enabled then 4 else 3, -- weather, Server Luck, the daily Lucky Hour, the player's boosts (2026-11-27)
	-- where 4 tiles do not fit the corner spots (small phones: they would reach the hotbar) the tray keeps 3 and the
	-- tray drops its least important tile (the "next Lucky Hour" countdown) while a 4th would show
	EventSlotsMin = 3,
	EventTile = 64,
	EventTimeH = 24,
	EventTimeMinH = 16, -- screen px
	EventPad = 6,
	EventTileGap = 8,
	WeatherGap = 6, -- screen px kept between the tray and any other slot
}
HudLayout.PetsCentreY = 0.4

-- Roblox's touch jump button (TouchGui JumpButton): 70 px at (W-95, H-90) when min(W, H) <= 500, else 120 px at
-- (W-170, H-210). nil without touch.
function HudLayout.Jump(width: number, height: number, touch: boolean): Rect?
	if not touch then
		return nil
	end
	if math.min(width, height) <= 500 then
		return { X = width - 95, Y = height - 90, W = 70, H = 70 }
	end
	return { X = width - 170, Y = height - 210, W = 120, H = 120 }
end

-- Rest spot of Roblox's touch thumbstick (TouchGui DynamicThumbstickFrame.ThumbstickStart): measured 74 px at
-- (29, H-93) on a 667x317 phone (and on 667x355), 148 px at (58, H-186) on a 1024x748 tablet (phone pass #219: the
-- old 140 px reserve at (40, H-190) ended 26 px short, so the tablet BAG button sat on the stick's rim). nil without
-- touch. Block C: the stats sit above it.
function HudLayout.Thumbstick(width: number, height: number, touch: boolean): Rect?
	if not touch then
		return nil
	end
	if math.min(width, height) <= 500 then
		return { X = 29, Y = height - 93, W = 74, H = 74 }
	end
	return { X = 58, Y = height - 186, W = 148, H = 148 }
end

-- A centred window (shop, Pet Index, Food Shop, Sell, dumbbell rack, Daily, My Animals) on a `width` x `height`
-- screen: `w` x `h` reference px drawn at `scale`, shrunk to at most `share` of the room under the top bar row (`top`
-- screen px: Roblox's menu, chat and our TopbarPlus Settings gear) and of the screen width (or of the width less
-- `marginX` px), centred in that room; `share` nil = no cap, and such a window taller than the room keeps its bottom
-- on the screen instead (legacy Eggs / Packs on a 667x330 phone). Phone pass #219 (2026-11-26): windows were centred
-- on the whole screen, so on 667x375 .. 844x390 phones the gear drew over their titles (My Animals, Sell Pets).
export type WindowFit = { Scale: number, Top: number, Room: number, CentreY: number }
HudLayout.WindowRoomShare = 0.98
function HudLayout.WindowFit(
	width: number,
	height: number,
	w: number,
	h: number,
	scale: number,
	share: number?,
	top: number,
	marginX: number?
): WindowFit
	local room = math.max(1, height - top)
	local fit = scale
	if share then
		local widthCap = if marginX then (width - marginX) / w else share * width / w
		-- the room under the bar is already short on a phone: a window may fill WindowRoomShare of it (#219, owner
		-- 2026-11-27: windows had become ~16% smaller), `share` still caps the width
		fit = math.min(scale, widthCap, math.max(share, HudLayout.WindowRoomShare) * room / h)
	end
	local half = h * fit / 2
	local centre = math.max(half, math.min(top + room / 2, height - half))
	return { Scale = fit, Top = top, Room = room, CentreY = centre }
end

-- The POWER bar's width in the stats' power row (Screens/Stats): up to the gear (a `gear`-high square, default the
-- row; 0.08 row gap).
function HudLayout.PowerBarWidth(statsW: number, row: number, gear: number?): number
	return math.max(row * 2, statsW - (gear or row) * 1.08)
end

-- The "+N" pop of the POWER bar (Screens/_PowerBar), in screen px: over the bar's right end, from the bar's middle
-- up into the room above the row (Config/Hud.PowerBar.Pop, row heights), so the whole path of its rise.
function HudLayout.PowerPop(stats: Rect, row: number, gear: number?): Rect
	local pop = HudConfig.PowerBar.Pop
	local barW = HudLayout.PowerBarWidth(stats.W, row, gear)
	local w, h = row * pop.Width, row * pop.Height
	local centreX = stats.X + math.max(w / 2, barW - row * pop.FromEnd)
	-- release fix 2026-11-26: the whole rise stays above the power row (the "+N" never covers the bar)
	local bottom = stats.Y - row * HudConfig.PowerBar.PopGap
	return { X = centreX - w / 2, Y = bottom - h - row * pop.Rise, W = w, H = h + row * pop.Rise }
end

function HudLayout.Compute(width: number, height: number, scale: number, touch: boolean): Slots
	local r = HudLayout.Ref
	local g = HudLayout.Gutter
	local s = scale

	local columnH = (r.ShopCount * r.ShopButton + (r.ShopCount - 1) * r.ShopGap) * s
	local shopColumn = { X = g, Y = (height - columnH) / 2, W = r.ShopButton * s, H = columnH }

	local menuSide = math.max(r.MinMenu, (if touch then r.MenuButton else r.MenuButtonMouse) * s)
	local menuGap = math.max(6, r.MenuGap * s)
	local pets = { X = width - g - menuSide, Y = (height - menuSide) / 2, W = menuSide, H = menuSide }

	-- Stats: power row (with the gear, >= 44 px on touch) and a cash row, bottom-left, above the thumbstick on touch.
	-- the power row (POWER bar + gear): 44 px on touch, >= 34 px with a mouse so a small window still reads the bar
	local statsRow = math.max(if touch then HudLayout.MinTouch else 34, r.StatsRow * s)
	local statsGear = statsRow -- the gear stays the plain row size (>= 44 px on touch)
	if touch then
		statsRow = math.floor(statsRow * HudConfig.PowerBar.TouchRowScale + 0.5) -- its own, taller row (#149)
	end
	local cashRow = math.max(28, r.StatsRow * s)
	local statsW = math.max(if touch then r.StatsMinW else r.StatsMinWMouse, r.StatsW * s)
	local statsH = statsRow + cashRow
	local thumb = HudLayout.Thumbstick(width, height, touch)
	local statsY = height - g - statsH
	if thumb then
		statsY = math.min(statsY, thumb.Y - 6 - statsH)
	end
	local stats = { X = g, Y = statsY, W = statsW, H = statsH }

	local floor = stats.Y

	-- Index / Shop: a column centred on the screen; when a short touch screen has no room for the column at full size
	-- above the stats, a row of two full-size buttons just above them instead.
	local band = floor - menuGap - r.MenuTop
	local menu
	if menuSide * 2 + menuGap <= band then
		local menuH = menuSide * 2 + menuGap
		local menuY = math.min((height - menuH) / 2, floor - menuGap - menuH)
		menu = { X = g, Y = math.max(r.MenuTop, menuY), W = menuSide, H = menuH }
	else
		menu = { X = g, Y = math.max(r.MenuTop, floor - menuGap - menuSide), W = menuSide * 2 + menuGap, H = menuSide }
	end
	local pillW, pillH = math.max(pets.W, r.PillW * s), math.max(28, r.PillH * s)
	local gap = r.ColumnGap * s
	local power = { X = width - g - pillW, Y = pets.Y + pets.H + gap, W = pillW, H = pillH }
	local income = { X = width - g - pillW, Y = power.Y + power.H + gap, W = pillW, H = pillH }

	local actionW, actionH = r.ActionW * s, math.max(r.ActionH, r.RevealH) * s
	local action = {
		X = (width - actionW) / 2,
		Y = height - r.ActionBottom * s - actionH,
		W = actionW,
		H = actionH,
	}
	local meterW = (r.MeterW + r.MeterLabelW) * s
	local meter = {
		X = width - r.MeterRight * s - meterW,
		Y = height * r.MeterCentreY - r.MeterH * s / 2,
		W = meterW,
		H = r.MeterH * s,
	}
	local hint = {
		X = (width - r.HintW * s) / 2,
		Y = height - (r.HintBottom + r.HintH) * s,
		W = r.HintW * s,
		H = r.HintH * s,
	}
	-- Hotbar: [BACKPACK] + up to ten slots, centred at the bottom between whatever sits in the bottom corners (stats,
	-- thumbstick, jump). Slots shrink towards MinTouch to fit all ten; a phone that still has no room shows fewer.
	local gapH = HudLayout.HotbarGap
	local wanted = math.max(HudLayout.MinTouch, math.floor(80 * s))
	local function sideReserve(side: number): number
		local top, bottom = height - g - side, height - g
		local reserve = g
		for _, rect in { stats, thumb, HudLayout.Jump(width, height, touch) } do
			if rect and rect.Y < bottom and top < rect.Y + rect.H then
				local onLeft = rect.X + rect.W / 2 < width / 2
				local edge = if onLeft then rect.X + rect.W else width - rect.X
				reserve = math.max(reserve, edge + gapH)
			end
		end
		return reserve
	end
	local function fits(side: number, count: number): boolean
		local need = side * (count + 1) + gapH * count -- +1: the backpack button
		return need <= width - 2 * sideReserve(side)
	end
	local hotbarSide, hotbarCount = wanted, HudLayout.HotbarCount
	while not fits(hotbarSide, hotbarCount) and hotbarSide > HudLayout.MinTouch do
		hotbarSide -= 1
	end
	while not fits(hotbarSide, hotbarCount) and hotbarCount > HudLayout.HotbarMinCount do
		hotbarCount -= 1
	end
	local barWidth = hotbarSide * hotbarCount + gapH * (hotbarCount - 1)
	local totalW = barWidth + gapH + hotbarSide
	local left = (width - totalW) / 2
	local hotbar = { X = left + hotbarSide + gapH, Y = height - g - hotbarSide, W = barWidth, H = hotbarSide }
	local backpackButton = { X = left, Y = hotbar.Y, W = hotbarSide, H = hotbarSide }
	local placementW, placementH = math.max(144, 215 * s), math.max(56, 76 * s)
	local placement = if touch
		then { X = (width - placementW) / 2, Y = hotbar.Y - 9 - placementH, W = placementW, H = placementH }
		else nil
	local signW = math.min(width - 2 * g, math.max(230, r.SignBuyW * s))
	local signButtonH = math.max(56, r.SignBuyButtonH * s)
	local signH = math.max(20, r.SignBuyCaptionH * s) + signButtonH
	local signBuy = { X = (width - signW) / 2, Y = hotbar.Y - 9 - signH, W = signW, H = signH }

	-- Training: the level bar at the bottom centre, between whatever sits in the bottom corners (the stats), and
	-- the STOP button centred above it.
	local levelH = math.max(r.LevelMinH, r.LevelH * s)
	local levelW = math.max(r.LevelMinW, math.min(r.LevelW * s, width - 2 * sideReserve(levelH)))
	local trainingLevel = { X = (width - levelW) / 2, Y = height - g - levelH, W = levelW, H = levelH }
	local stopW = math.max(2 * HudLayout.MinTouch, r.TrainingW * s)
	local stopH = math.max(HudLayout.MinTouch, r.TrainingH * s)
	local stopGap = math.max(6, r.TrainingGap * s)
	local trainingStop = { X = (width - stopW) / 2, Y = trainingLevel.Y - stopGap - stopH, W = stopW, H = stopH }
	local trainingW = math.max(stopW, levelW)
	local training = {
		X = (width - trainingW) / 2,
		Y = trainingStop.Y,
		W = trainingW,
		H = trainingLevel.Y + levelH - trainingStop.Y,
	}

	-- The notification banner: top centre, under nothing of Roblox's (its top bar buttons are on the left).
	local bannerW = math.max(r.BannerMinW, math.min(r.BannerW * s, width - 2 * g))
	local bannerH = math.max(r.BannerMinH, r.BannerH * s)
	local bannerY = math.max(g, height * r.BannerTop, math.min(r.BannerBelowBar, height * 0.55 - bannerH))
	local banner = { X = (width - bannerW) / 2, Y = bannerY, W = bannerW, H = bannerH }
	-- Short phones (667x330, 724x354): the centred banner would reach down over the stats, so it starts right of them
	-- (and right of the "+N" pop above the power bar) instead.
	local powerPop = HudLayout.PowerPop(stats, statsRow, statsGear)
	local bannerGap = r.WeatherGap
	if
		HudLayout.Overlaps(banner, { X = 0, Y = stats.Y, W = stats.X + stats.W + bannerGap, H = stats.H })
		or HudLayout.Overlaps(banner, powerPop)
	then
		local clearX = math.max(stats.X + stats.W, powerPop.X + powerPop.W) + bannerGap
		banner.X = math.max(banner.X, math.min(clearX, width - g - bannerW))
	end

	-- The tutorial card: the banner's column and top, its own (shorter) height.
	local tutorialW = math.max(r.TutorialMinW, math.min(r.TutorialW * s, width - 2 * g))
	local tutorialH = math.max(r.TutorialMinH, r.TutorialH * s)
	local tutorial = {
		-- (a tiny or transient viewport can be narrower than TutorialMinW: the max keeps clamp's range valid)
		X = math.clamp(banner.X + (banner.W - tutorialW) / 2, g, math.max(g, width - g - tutorialW)),
		Y = banner.Y,
		W = tutorialW,
		H = tutorialH,
	}

	-- The event tray: right edge, above the touch jump button (mouse: the very
	-- corner); if that is taken, the first free one of: above the hotbar row at the right edge, left of the jump button
	-- at the bottom, then the rightmost, lowest free spot of the right half (WeatherSpot).
	local tile = math.max(HudLayout.MinTouch, r.EventTile * s)
	local timeH = math.max(r.EventTimeMinH, r.EventTimeH * s)
	local trayPad = math.max(4, r.EventPad * s)
	local tileGap = math.max(4, r.EventTileGap * s)
	local function trayWidth(n: number): number
		return 2 * trayPad + n * tile + (n - 1) * tileGap
	end
	local trayH = 2 * trayPad + tile + timeH
	local jump = HudLayout.Jump(width, height, touch)
	-- (not the NEW EQUIPMENT banner: a few-second notification drawn over the tray; not the throw meter: the tray is
	-- part of the right column, which hides while the meter is up)
	local busy: { Rect } = {}
	for _, rect in { menu, stats, pets, hotbar, backpackButton, placement, action, hint, jump, thumb } :: { Rect? } do
		if rect then
			table.insert(busy, rect)
		end
	end
	-- the corner spot first: a phone's Animals button (right edge, centred) moves up just enough to leave it free
	local cornerY = (if jump then jump.Y - r.WeatherGap else height - g) - trayH
	if pets.Y + pets.H + r.WeatherGap > cornerY then
		pets.Y = math.max(r.MenuTop, cornerY - r.WeatherGap - pets.H)
	end
	local function clear(rect: Rect): boolean
		local pad = r.WeatherGap - 0.01
		local grown = { X = rect.X - pad, Y = rect.Y - pad, W = rect.W + 2 * pad, H = rect.H + 2 * pad }
		if rect.Y < r.MenuTop - 0.01 or rect.X < width / 2 - 0.01 or rect.Y + rect.H > height - g + 0.01 then
			return false
		end
		for _, other in busy do
			if HudLayout.Overlaps(grown, other) then
				return false
			end
		end
		return true
	end
	local function candidatesFor(trayW: number): { Rect }
		local right = width - g - trayW
		local list: { Rect } = {
			{ X = right, Y = cornerY, W = trayW, H = trayH },
			{ X = right, Y = hotbar.Y - r.WeatherGap - trayH, W = trayW, H = trayH },
		}
		if jump then
			table.insert(list, { X = jump.X - r.WeatherGap - trayW, Y = height - g - trayH, W = trayW, H = trayH })
		end
		return list
	end
	-- the most tiles that fit one of the fixed spots; else the fewest, in the first free spot of the right half
	local weather: Rect? = nil
	local eventSlots = r.EventSlotsMin
	for n = r.EventSlots, r.EventSlotsMin, -1 do
		for _, rect in candidatesFor(trayWidth(n)) do
			if clear(rect) then
				weather = rect
				break
			end
		end
		if weather then
			eventSlots = n
			break
		end
	end
	local candidates = candidatesFor(trayWidth(eventSlots))
	if not weather then
		weather = HudLayout.WeatherSpot(width, height, trayWidth(eventSlots), trayH, busy)
	end
	local tray = (weather or candidates[1]) :: Rect
	local weatherUnderMeter = HudLayout.Overlaps(tray, meter)
	-- on the training HUD the tray steps aside while training (no tested screen needs it)
	local weatherUnderTraining = HudLayout.Overlaps(tray, training)

	-- Zone mastery pill: centred in the top bar row, never wider than the room between Roblox's left buttons and the
	-- same margin on the right.
	local pill = MasteryConfig.Pill
	local masteryW = math.min(pill.MaxW, math.max(pill.MinW, pill.W * s), width - 2 * pill.ClearLeft)
	local mastery = { X = (width - masteryW) / 2, Y = (pill.TopBar - pill.H) / 2, W = masteryW, H = pill.H }

	return {
		Mastery = mastery,
		Weather = tray,
		EventSlots = eventSlots,
		EventTile = tile,
		EventTimeH = timeH,
		EventPad = trayPad,
		EventGap = tileGap,
		WeatherUnderMeter = weatherUnderMeter,
		WeatherUnderTraining = weatherUnderTraining,
		Screen = { X = 0, Y = 0, W = width, H = height },
		Hotbar = hotbar,
		HotbarCount = hotbarCount,
		HotbarSide = hotbarSide,
		BackpackButton = backpackButton,
		Placement = placement,
		SignBuy = signBuy,
		SignBuyButtonH = signButtonH,
		Training = training,
		TrainingStop = trainingStop,
		TrainingLevel = trainingLevel,
		Banner = banner,
		Tutorial = tutorial,
		ShopColumn = shopColumn,
		Menu = menu,
		Stats = stats,
		StatsRow = statsRow,
		PowerPop = powerPop,
		PowerBarW = HudLayout.PowerBarWidth(stats.W, statsRow, statsGear),
		StatsGear = statsGear,
		Pets = pets,
		Power = power,
		Income = income,
		Action = action,
		Meter = meter,
		MeterHint = hint,
		Jump = HudLayout.Jump(width, height, touch),
		Thumbstick = thumb,
	}
end

-- A free spot for the event tray: a w x h rect in the right half of the screen, under the top bar, inside the gutter,
-- WeatherGap clear of every rect of `obstacles`. Of the free spots it takes the rightmost, then the lowest. A free spot,
-- if any exists, can slide right and then down until it touches the gutter, the bottom edge or an obstacle, so only
-- those edges are tried. nil when nothing is free.
function HudLayout.WeatherSpot(width: number, height: number, w: number, h: number, obstacles: { Rect }): Rect?
	local g, pad = HudLayout.Gutter, HudLayout.Ref.WeatherGap
	local xs, ys = { width - g - w }, { height - g - h }
	for _, rect in obstacles do
		table.insert(xs, rect.X - pad - w)
		table.insert(ys, rect.Y - pad - h)
	end
	local function desc(a: number, b: number): boolean
		return a > b
	end
	table.sort(xs, desc)
	table.sort(ys, desc)
	local minX, minY = width / 2, HudLayout.Ref.MenuTop
	for _, x in xs do
		if x >= minX and x + w <= width - g + 0.01 then
			for _, y in ys do
				if y >= minY and y + h <= height - g + 0.01 then
					local grown = { X = x - pad, Y = y - pad, W = w + 2 * pad, H = h + 2 * pad }
					local free = true
					for _, rect in obstacles do
						if HudLayout.Overlaps(grown, rect) then
							free = false
							break
						end
					end
					if free then
						return { X = x, Y = y, W = w, H = h }
					end
				end
			end
		end
	end
	return nil
end

-- The event description (`w` x `h` screen px): opens up-left from the tray (its bottom-right corner just above the
-- tray's top-right corner), down-left when there is no room above; on a screen too short for both (a 667x310 phone
-- safe area: the clamp pushed it back over the tray) it opens to the LEFT of the tray, bottoms lined up. Always inside
-- the screen under the top bar and never over the tray.
function HudLayout.WeatherInfo(slots: Slots, w: number, h: number): Rect
	local g, pad, top = HudLayout.Gutter, HudLayout.Ref.WeatherGap, HudLayout.Ref.MenuTop
	local widget, screen = slots.Weather, slots.Screen
	local bottom = screen.H - g
	local x = math.clamp(widget.X + widget.W - w, g, math.max(g, screen.W - g - w))
	local above = widget.Y - pad - h
	if above >= top then
		return { X = x, Y = above, W = w, H = h }
	end
	local below = widget.Y + widget.H + pad
	if below + h <= bottom then
		return { X = x, Y = below, W = w, H = h }
	end
	local y = math.clamp(widget.Y + widget.H - h, top, math.max(top, bottom - h))
	return { X = math.max(g, widget.X - pad - w), Y = y, W = w, H = h }
end

-- Where the x2 training button goes (#52): a square of `size` screen px at a RANDOM free spot. rx, ry in [0, 1) pick
-- the spot; a spot that would touch a HUD slot (menu, animals, stats, hotbar, backpack, PLACE, STOP, jump button,
-- thumbstick) or the top bar band is replaced by the next point of a fixed scatter sequence, so the result is
-- always free, still random, and never under the HUD.
-- `avoid` = more rects to stay off (the "+N" popup area, the LEVEL UP banner, the head). The second result is false
-- when no spot cleared everything (the caller can retry with fewer `avoid` rects). A miss next to STOP ends the training and a miss next to
-- the jump button jumps (which ends it too), so those two get the wider BoostMissClearance.
HudLayout.BoostClearance = 12 -- screen px kept between the x2 button and any HUD slot
HudLayout.BoostMissClearance = 28 -- screen px kept from STOP and the jump button
function HudLayout.BoostSpot(
	slots: Slots,
	width: number,
	height: number,
	size: number,
	rx: number,
	ry: number,
	avoid: { Rect }?
): (Rect, boolean)
	local g = HudLayout.Gutter
	local top = HudLayout.Ref.MenuTop
	local obstacles: { { Rect: Rect, Pad: number } } = {}
	local function add(rect: Rect?, pad: number)
		if rect then
			table.insert(obstacles, { Rect = rect, Pad = pad })
		end
	end
	for _, rect in { slots.Menu, slots.Pets, slots.Stats, slots.Hotbar, slots.BackpackButton } do
		add(rect, HudLayout.BoostClearance)
	end
	add(slots.Placement, HudLayout.BoostClearance)
	add(slots.Thumbstick, HudLayout.BoostClearance)
	add(slots.Training, HudLayout.BoostMissClearance)
	add(slots.Jump, HudLayout.BoostMissClearance)
	-- the event widget stays up while training unless it hides under the training HUD on the shortest phones
	if not slots.WeatherUnderTraining then
		add(slots.Weather, HudLayout.BoostClearance)
	end
	local trayAt = #obstacles -- the event tray's entry (the last one with the 3-tile tray, )
	for _, rect in avoid or {} do
		add(rect, HudLayout.BoostClearance)
	end
	local function free(x: number, y: number): boolean
		for _, obstacle in obstacles do
			local pad = obstacle.Pad
			local grown = { X = x - pad, Y = y - pad, W = size + 2 * pad, H = size + 2 * pad }
			if HudLayout.Overlaps(grown, obstacle.Rect) then
				return false
			end
		end
		return true
	end
	local spanX = math.max(0, width - 2 * g - size)
	local spanY = math.max(0, height - top - g - size)
	for i = 0, 63 do
		local x = g + ((rx + i * 0.6180339887) % 1) * spanX
		local y = top + ((ry + i * 0.7548776662) % 1) * spanY
		if free(x, y) then
			return { X = x, Y = y, W = size, H = size }, true
		end
	end
	-- 64 random tries all missed (a short phone with the LEVEL UP banner and the head to avoid): sweep a fixed grid;
	-- still nothing (667x330: the 3-tile event tray + the banner + the head): the x2 button may cover the tray, which
	-- is only information (it draws over it), never a control
	for pass = 1, 2 do
		if pass == 2 then
			if slots.WeatherUnderTraining then
				break
			end
			table.remove(obstacles, trayAt)
		end
		for row = 0, 7 do
			for column = 0, 9 do
				local x = g + column / 9 * spanX
				local y = top + row / 7 * spanY
				if free(x, y) then
					return { X = x, Y = y, W = size, H = size }, true
				end
			end
		end
	end
	-- top centre: free on every tested screen without extra `avoid` rects; false = no spot cleared them all
	return { X = (width - size) / 2, Y = top, W = size, H = size }, false
end

-- The lowest y a top banner (Screens/Training/LevelUp) may reach so one row of x2 buttons of `size` still fits
-- between it and STOP with every clearance BoostSpot keeps.
function HudLayout.AboveBoostRow(slots: Slots, size: number): number
	return slots.Training.Y - HudLayout.BoostMissClearance - size - 2 * HudLayout.BoostClearance
end

function HudLayout.Overlaps(a: Rect, b: Rect): boolean
	return a.X < b.X + b.W and b.X < a.X + a.W and a.Y < b.Y + b.H and b.Y < a.Y + a.H
end

-- Throw phases (Screens/Throw/_ThrowStore) while the vertical meter is on screen: the right column hides.
function HudLayout.RightColumnHidden(throwPhase: string): boolean
	return throwPhase == "Meter" or throwPhase == "Waiting"
end

export type Calm = {
	Window: string?, -- open shop/daily window (_State.Current)
	Overlay: boolean, -- offline window or egg opening on screen
	ThrowPhase: string,
	OnThrowLine: boolean,
	OnTreadmill: boolean,
}

-- Nothing on screen asks for the player's attention and no gameplay action is offered: the only moment a window
-- may open by itself (#20).
function HudLayout.IsCalm(c: Calm): boolean
	return c.Window == nil and not c.Overlay and c.ThrowPhase == "Idle" and not c.OnThrowLine and not c.OnTreadmill
end

-- (#20) Daily opens by itself at most once per session: only when a reward is claimable, the
-- player has already thrown (Config/Hud.DailyAutoOpen.AfterThrows: the first pet comes first) and the HUD has been
-- calm for CalmSeconds in a row. Otherwise the DAILY button's "!" badge is the only hint.
function HudLayout.ShouldAutoOpenDaily(
	claimable: boolean,
	alreadyOpened: boolean,
	throws: number,
	calmFor: number,
	rule: { AfterThrows: number, CalmSeconds: number }
): boolean
	return claimable and not alreadyOpened and throws >= rule.AfterThrows and calmFor >= rule.CalmSeconds
end

return HudLayout
