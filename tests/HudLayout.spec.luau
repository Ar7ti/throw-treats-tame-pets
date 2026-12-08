--!strict
-- Logic/HudLayout (#28): no HUD slot overlaps another on phones, tablets and desktops; touch targets >= 44 px;
-- nothing under the jump button or in the top-left. Plus the HUD rules (#20).
local T = require("./T")
local HudLayout = require("../src/shared/Logic/HudLayout")
local Hud = require("../src/shared/Config/Hud")
local Animals = require("../src/shared/Config/Animals")
local EventsConfig = require("../src/shared/Config/Events")

-- The UI scale (Logic/HudLayout.Scale, the one App/Common/UiScale uses), default "Interface size".
local function uiScale(width: number, height: number, touch: boolean): number
	return HudLayout.Scale(width, height, touch)
end

-- Safe-area sizes (the ScreenGui ignores the top bar inset since 2026-11-22, DeviceSafeInsets only).
local devices = {
	{ Name = "phone 844x390", W = 844, H = 390, Touch = true },
	{ Name = "small phone 667x375", W = 667, H = 375, Touch = true },
	{ Name = "notched phone 724x354 (device safe area)", W = 724, H = 354, Touch = true },
	{ Name = "big phone 932x430", W = 932, H = 430, Touch = true },
	{ Name = "tablet 1024x768", W = 1024, H = 768, Touch = true },
	{ Name = "tablet 1366x1024", W = 1366, H = 1024, Touch = true },
	{ Name = "desktop 1920x1080", W = 1920, H = 1080, Touch = false },
	{ Name = "studio 1592x1080", W = 1592, H = 1080, Touch = false },
	{ Name = "laptop 1366x768", W = 1366, H = 768, Touch = false },
	{ Name = "window 1280x720", W = 1280, H = 720, Touch = false },
}

-- The dumbbell training HUD (STOP, x2 spot, docked upgrade panel) is also checked on a 667x330 phone (QA list
-- 2026-11-23). That size is not in `devices`: there the throw meter overlaps the jump button (older HUD, issue filed),
-- which would fail the general overlap test for a reason outside the training HUD.
local trainingDevices = table.clone(devices)
table.insert(trainingDevices, { Name = "short phone 667x330", W = 667, H = 330, Touch = true })

local function checkHotbar(slots: HudLayout.Slots, width: number, height: number, device: string, touch: boolean)
	local bar, pack = slots.Hotbar, slots.BackpackButton
	T.near(pack.X + (bar.X + bar.W - pack.X) / 2, width / 2, 0.01, device .. ": backpack + hotbar centered")
	T.ok(bar.H >= HudLayout.MinTouch and bar.Y + bar.H <= height, device .. ": hotbar fits")
	T.eq(pack.W, bar.H, device .. ": backpack button = slot size")
	T.ok(pack.X + pack.W <= bar.X, device .. ": backpack button left of the slots")
	T.eq(
		bar.W,
		slots.HotbarSide * slots.HotbarCount + HudLayout.HotbarGap * (slots.HotbarCount - 1),
		device .. ": width = slots"
	)
	T.ok(slots.HotbarCount >= HudLayout.HotbarMinCount, device .. ": at least 3 slots")
	if not touch then
		T.eq(slots.HotbarCount, 10, device .. ": all ten slots with a mouse")
	end
	for _, rect in { slots.Menu, slots.Pets, slots.Stats, slots.Jump, slots.Thumbstick } do
		if rect then
			T.ok(not HudLayout.Overlaps(bar, rect), device .. ": hotbar clears side controls and jump")
			T.ok(not HudLayout.Overlaps(pack, rect), device .. ": backpack button clears side controls and jump")
		end
	end
end

-- ONE factor (Config/Hud.UiScale.Factor) shrinks the scale every
-- screen uses; touch keeps a floor so a 112 px (1080p) button stays a 44 px target; nothing ever grows.
local function oldScale(width: number, height: number, touch: boolean): number
	local wide = if touch then 1 else math.clamp(width / height / (16 / 9), 1, 1.15)
	local byHeight = height
		/ 1080
		* (if touch then 1.2 else wide)
		* (if not touch then 1.35 elseif math.min(width, height) <= 500 then 1.15 else 1)
	return math.clamp(math.min(byHeight, width / 1100), 0.3, 1.8)
end

T.test("HudLayout.Scale: the whole UI ~20% smaller with one factor, 112 px buttons still 44 px on touch", function()
	T.near(Hud.UiScale.Factor, 0.8, 0.05, "about 20% smaller")
	T.near(uiScale(1920, 1080, false), oldScale(1920, 1080, false) * Hud.UiScale.Factor, 1e-9, "desktop: x Factor")
	T.near(uiScale(1470, 956, false), oldScale(1470, 956, false) * Hud.UiScale.Factor, 1e-9, "Mac: x Factor")
	for _, d in trainingDevices do
		local s, old = uiScale(d.W, d.H, d.Touch), oldScale(d.W, d.H, d.Touch)
		print(string.format("  Scale %s: %.3f (was %.3f, %.0f%%)", d.Name, s, old, s / old * 100))
		T.ok(s <= old + 1e-9, d.Name .. ": never bigger than before")
		if d.Touch then
			T.ok(112 * s >= HudLayout.MinTouch, `{d.Name}: a 112 px button is {112 * s} px`)
		else
			T.near(s, old * Hud.UiScale.Factor, 1e-9, d.Name .. ": the full shrink with a mouse")
		end
	end
	T.ok(uiScale(1024, 768, true) < oldScale(1024, 768, true), "tablets shrink too")
end)

T.test("HudLayout: ten hotbar slots, same count as Config/Animals", function()
	T.eq(HudLayout.HotbarCount, Animals.HotbarSlots, "layout vs config")
	T.eq(HudLayout.HotbarCount, 10, "ten")
end)

T.test("HudLayout: touch placement clears the hotbar and side controls with a 56 px target", function()
	for _, d in devices do
		local slots = HudLayout.Compute(d.W, d.H, uiScale(d.W, d.H, d.Touch), d.Touch)
		local place = slots.Placement
		T.eq(place ~= nil, d.Touch, d.Name .. ": placement is touch-only")
		if place then
			T.ok(place.W >= 56 and place.H >= 56 and place.Y >= 0, d.Name .. ": placement fits")
			T.ok(place.Y + place.H < slots.Hotbar.Y, d.Name .. ": placement above hotbar")
			for _, rect in { slots.Menu, slots.Pets, slots.Stats, slots.Jump } do
				T.ok(not HudLayout.Overlaps(place, rect), d.Name .. ": placement clears side controls")
			end
		end
	end
end)

-- What is on screen together (block C, 2026-11-21). The legacy column and pills (ShopColumn, Power, Income) are
-- hidden while Config/Hud.LegacyHud is false.
local always = { "Menu", "Pets", "Stats", "Action", "Jump", "Thumbstick" }

T.test("HudLayout: slots stay on screen and never overlap (phones, tablets, desktops)", function()
	for _, d in devices do
		local slots = HudLayout.Compute(d.W, d.H, uiScale(d.W, d.H, d.Touch), d.Touch) :: any
		for _, name in always do
			local r = slots[name]
			if r then
				T.ok(
					r.X >= 0 and r.Y >= 0 and r.X + r.W <= d.W + 0.01 and r.Y + r.H <= d.H + 0.01,
					`{d.Name}: {name} on screen`
				)
			end
		end
		for i, a in always do
			for j = i + 1, #always do
				local b = always[j]
				if slots[a] and slots[b] then
					T.ok(not HudLayout.Overlaps(slots[a], slots[b]), `{d.Name}: {a} vs {b}`)
				end
			end
		end
		-- The meter only shares the screen with what stays visible while it is up (the right column hides).
		for _, name in { "Menu", "Stats", "MeterHint", "Jump" } do
			if slots[name] then
				T.ok(not HudLayout.Overlaps(slots.Meter, slots[name]), `{d.Name}: Meter vs {name}`)
			end
		end
	end
end)

T.test("HudLayout: training shows a big STOP over a wide level bar at the bottom centre, clear of the HUD", function()
	for _, device in trainingDevices do
		local slots = HudLayout.Compute(device.W, device.H, uiScale(device.W, device.H, device.Touch), device.Touch)
		local stop, level, whole = slots.TrainingStop, slots.TrainingLevel, slots.Training
		T.ok(stop.H >= HudLayout.MinTouch and stop.W >= 2 * HudLayout.MinTouch, device.Name .. ": STOP is a tap target")
		T.near(stop.X + stop.W / 2, device.W / 2, 0.01, device.Name .. ": STOP is centred")
		T.near(level.X + level.W / 2, device.W / 2, 0.01, device.Name .. ": the level bar is centred")
		T.ok(whole.Y >= 0 and whole.Y + whole.H <= device.H, device.Name .. ": training slot is on screen")
		T.ok(stop.Y + stop.H < level.Y, device.Name .. ": STOP sits above the level bar")
		T.ok(level.Y + level.H <= device.H - HudLayout.Gutter + 0.01, device.Name .. ": the bar is at the bottom")
		T.ok(level.W >= stop.W and level.W >= 5 * level.H, device.Name .. ": the bar is wide (it carries two texts)")
		T.ok(level.H >= 30, device.Name .. ": the level text is readable")
		for _, part in { stop, level } do
			T.ok(
				whole.X <= part.X + 0.01
					and whole.Y <= part.Y + 0.01
					and whole.X + whole.W >= part.X + part.W - 0.01
					and whole.Y + whole.H >= part.Y + part.H - 0.01,
				device.Name .. ": the training slot holds STOP and the bar"
			)
		end
		-- the hotbar, PLACE and the touch controls are hidden while training; these stay on screen
		local others: { [string]: HudLayout.Rect? } = {
			Menu = slots.Menu,
			Pets = slots.Pets,
			Stats = slots.Stats,
		}
		for name, rect in others do
			T.ok(not HudLayout.Overlaps(stop, rect :: HudLayout.Rect), device.Name .. ": STOP clears " .. name)
			T.ok(
				not HudLayout.Overlaps(level, rect :: HudLayout.Rect),
				device.Name .. ": the level bar clears " .. name
			)
		end
	end
end)

T.test("HudLayout: the NEW EQUIPMENT banner sits at the top centre, clear of the HUD, with a 44 px button", function()
	for _, device in trainingDevices do
		local slots = HudLayout.Compute(device.W, device.H, uiScale(device.W, device.H, device.Touch), device.Touch)
		local banner = slots.Banner
		-- centred, or (short phones) moved right just enough to clear the stats and the "+N" pop
		local centred = math.abs(banner.X + banner.W / 2 - device.W / 2) < 0.01
		local rightOfStats = banner.X >= slots.Stats.X + slots.Stats.W
			and banner.X >= slots.PowerPop.X + slots.PowerPop.W
		T.ok(centred or rightOfStats, device.Name .. ": centred or right of the stats")
		T.ok(banner.X >= 0 and banner.X + banner.W <= device.W, device.Name .. ": on screen")
		T.ok(
			banner.Y >= HudLayout.Gutter and banner.Y + banner.H <= device.H * 0.55,
			device.Name .. ": in the top half"
		)
		-- / 2026-11-26: below the top-bar icons (the TopbarPlus Settings gear): a 44 px icon centred in
		-- Roblox's 58 px bar ends at y = 51
		T.ok(banner.Y >= (58 + 44) / 2, device.Name .. ": the banner clears the top-bar icons")
		-- Screens/Training/NewEquipment: the button is at least a third of the banner's height
		T.ok(banner.H * 0.34 >= HudLayout.MinTouch - 0.6, device.Name .. ": the UPGRADE button is a tap target")
		for name, rect in { Menu = slots.Menu, Pets = slots.Pets, Stats = slots.Stats, Hotbar = slots.Hotbar } do
			T.ok(not HudLayout.Overlaps(banner, rect), device.Name .. ": the banner clears " .. name)
		end
	end
end)

-- fix round (judges 2026-11-26): the POWER bar is a real bar on a phone (stats >= 190 px, the bar
-- >= 140 px), and its "+N" pop is never hidden under the NEW EQUIPMENT banner (phones show both often).
T.test("HudLayout: the POWER bar is wide enough and its +N pop clears the banner", function()
	for _, device in trainingDevices do
		local slots = HudLayout.Compute(device.W, device.H, uiScale(device.W, device.H, device.Touch), device.Touch)
		local pop, stats = slots.PowerPop, slots.Stats
		T.ok(not device.Touch or stats.W >= HudLayout.Ref.StatsMinW, `{device.Name}: stats {stats.W} px wide`)
		-- #149 release fix: the touch power row is taller (its own row), so the bar's floor is 140 px there
		T.ok(
			slots.PowerBarW >= (if device.Touch then 140 else 3 * slots.StatsRow) - 0.01,
			`{device.Name}: the bar is {slots.PowerBarW} px`
		)
		T.ok(not device.Touch or slots.StatsRow >= slots.StatsGear * 1.15, `{device.Name}: the power row is taller`)
		T.ok(not device.Touch or slots.StatsGear >= HudLayout.MinTouch, `{device.Name}: gear >= 44 px`)
		T.ok(not HudLayout.Overlaps(pop, slots.Banner), device.Name .. ": the +N pop clears the banner")
		T.ok(pop.X >= 0 and pop.Y >= 0 and pop.X + pop.W <= device.W, device.Name .. ": the +N pop is on screen")
		T.ok(pop.X + pop.W / 2 <= stats.X + slots.PowerBarW, device.Name .. ": the +N pop is centred over the bar")
		T.ok(pop.Y + pop.H <= stats.Y + 0.01, device.Name .. ": the +N pop never covers the power bar")
		for name, rect in
			{ Pets = slots.Pets, Jump = slots.Jump, Hotbar = slots.Hotbar } :: { [string]: HudLayout.Rect? }
		do
			T.ok(not rect or not HudLayout.Overlaps(pop, rect), `{device.Name}: the +N pop clears {name}`)
		end
	end
end)

-- the events live in ONE fixed cell in the bottom-RIGHT corner: at the right edge, above the touch
-- jump button (mouse: the very corner). Each event is a tile (icon >= 44 px, the time under it). The tray clears the
-- stats, the thumbstick zone, the hotbar, BAG, Index / Shop, Animals, PLACE, the jump button and the Action slot (the
-- few-second NEW EQUIPMENT banner may draw over it; while the throw meter is up the right column hides).
T.test(
	"HudLayout: the event tray is one fixed bottom-right cell of icon tiles, clear of every slot (phones, tablets, desktops)",
	function()
		-- + the Studio Device emulator's 667x330 phone, whose safe area is 667x310 (#147: the description sat on the tray)
		local trayDevices = table.clone(trainingDevices)
		table.insert(trayDevices, { Name = "phone safe area 667x310", W = 667, H = 310, Touch = true })
		for _, device in trayDevices do
			local scale = uiScale(device.W, device.H, device.Touch)
			local slots = HudLayout.Compute(device.W, device.H, scale, device.Touch)
			local widget = slots.Weather
			print(
				string.format(
					"  Events %s: X=%.1f Y=%.1f W=%.1f H=%.1f tile=%.1f underMeter=%s underTraining=%s",
					device.Name,
					widget.X,
					widget.Y,
					widget.W,
					widget.H,
					slots.EventTile,
					tostring(slots.WeatherUnderMeter),
					tostring(slots.WeatherUnderTraining)
				)
			)
			T.ok(slots.EventTile >= HudLayout.MinTouch, device.Name .. ": each tile is a 44 px tap target")
			T.ok(
				slots.EventSlots >= HudLayout.Ref.EventSlotsMin and slots.EventSlots <= HudLayout.Ref.EventSlots,
				device.Name .. ": room for 3 or 4 tiles"
			)
			T.near(
				widget.W,
				2 * slots.EventPad + slots.EventSlots * slots.EventTile + (slots.EventSlots - 1) * slots.EventGap,
				0.01,
				device.Name .. ": room for every event tile"
			)
			T.near(
				widget.H,
				2 * slots.EventPad + slots.EventTile + slots.EventTimeH,
				0.01,
				device.Name .. ": icon + time line"
			)
			T.ok(
				widget.X >= device.W / 2 - 0.01
					and widget.Y >= HudLayout.Ref.MenuTop
					and widget.X + widget.W <= device.W - HudLayout.Gutter + 0.01
					and widget.Y + widget.H <= device.H - HudLayout.Gutter + 0.01,
				device.Name .. ": on screen, in the right half, below the top bar"
			)
			T.ok(widget.Y + widget.H >= device.H / 2, device.Name .. ": in the bottom half")
			if device.Touch then
				local jump = slots.Jump :: HudLayout.Rect
				T.ok(
					widget.Y + widget.H <= jump.Y or widget.X + widget.W <= jump.X,
					device.Name .. ": above or left of the jump button"
				)
			else
				T.near(widget.X + widget.W, device.W - HudLayout.Gutter, 0.01, device.Name .. ": at the right edge")
			end
			T.eq(slots.WeatherUnderTraining, false, device.Name .. ": stays on screen while training")
			T.eq(
				slots.WeatherUnderMeter,
				HudLayout.Overlaps(widget, slots.Meter),
				device.Name .. ": shares the throw meter's spot only as part of the right column (hidden meanwhile)"
			)
			local others: { [string]: HudLayout.Rect? } = {
				Menu = slots.Menu,
				Pets = slots.Pets,
				Stats = slots.Stats,
				Hotbar = slots.Hotbar,
				Backpack = slots.BackpackButton,
				Placement = slots.Placement,
				Action = slots.Action,
				MeterHint = slots.MeterHint,
				Jump = slots.Jump,
				Thumbstick = slots.Thumbstick,
				Training = slots.Training,
			}
			for name, rect in others do
				T.ok(
					not HudLayout.Overlaps(widget, rect :: HudLayout.Rect),
					device.Name .. ": event tray clears " .. name
				)
			end
			-- the description (Screens/WeatherStatus size: Config/Events.Widget x scale) opens up-right from the pill, never
			-- covers it and stays on screen
			local infoW = math.max(EventsConfig.Widget.InfoMinW, EventsConfig.Widget.InfoW * scale)
			local infoH = math.max(EventsConfig.Widget.InfoMinH, EventsConfig.Widget.InfoH * scale)
			local info = HudLayout.WeatherInfo(slots, infoW, infoH)
			T.ok(
				info.X >= HudLayout.Gutter - 0.01
					and info.Y >= HudLayout.Ref.MenuTop - 0.01
					and info.X + info.W <= device.W - HudLayout.Gutter + 0.01
					and info.Y + info.H <= device.H - HudLayout.Gutter + 0.01,
				device.Name .. ": the description stays on screen"
			)
			T.ok(not HudLayout.Overlaps(info, widget), device.Name .. ": the description never covers the tray")
			T.ok(
				math.abs((info.X + info.W) - (widget.X + widget.W)) <= 0.01 or info.X + info.W <= widget.X + 0.01,
				device.Name .. ": it opens to the left (right edges lined up, or beside the tray)"
			)
		end
	end
)

-- at the new, smaller scale every touch target is still >= 44 px and nothing that is on
-- screen together overlaps, including the event pill, on 667x330 .. 932x430, tablets and desktops.
T.test("HudLayout: at the new scale tap targets stay >= 44 px and the HUD slots never overlap", function()
	for _, d in trainingDevices do
		local slots = HudLayout.Compute(d.W, d.H, uiScale(d.W, d.H, d.Touch), d.Touch) :: any
		local targets = { "Hotbar", "BackpackButton", "Pets", "Weather", "TrainingStop" }
		if d.Touch then
			table.insert(targets, "Placement")
		end
		for _, name in targets do
			T.ok(slots[name].H >= HudLayout.MinTouch, `{d.Name}: {name} {slots[name].H} px high`)
		end
		T.ok(math.min(slots.Menu.W, slots.Menu.H) >= HudLayout.Ref.MinMenu, d.Name .. ": Index / Shop >= MinMenu")
		T.ok(not d.Touch or slots.StatsRow >= HudLayout.MinTouch, d.Name .. ": the gear row >= 44 px")
		local together =
			{ "Menu", "Pets", "Stats", "Hotbar", "BackpackButton", "Placement", "Weather", "Jump", "Thumbstick" }
		for i, a in together do
			for j = i + 1, #together do
				local b = together[j]
				if slots[a] and slots[b] then
					T.ok(not HudLayout.Overlaps(slots[a], slots[b]), `{d.Name}: {a} vs {b}`)
				end
			end
		end
	end
end)

T.test(
	"HudLayout.BoostSpot: the x2 button lands on a random free spot, never under the HUD, on every screen",
	function()
		for _, device in trainingDevices do
			local scale = uiScale(device.W, device.H, device.Touch)
			local slots = HudLayout.Compute(device.W, device.H, scale, device.Touch)
			local size = math.max(64, 150 * scale)
			local others: { [string]: HudLayout.Rect? } = {
				Menu = slots.Menu,
				Pets = slots.Pets,
				Stats = slots.Stats,
				Hotbar = slots.Hotbar,
				Backpack = slots.BackpackButton,
				Placement = slots.Placement,
				Training = slots.Training,
				Jump = slots.Jump,
				Thumbstick = slots.Thumbstick,
			}
			local seed = 12345
			local function rng(): number
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end
			local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
			local distinct, count = {}, 0
			for _ = 1, 400 do
				local spot = HudLayout.BoostSpot(slots, device.W, device.H, size, rng(), rng())
				T.ok(spot.W >= HudLayout.MinTouch and spot.H == spot.W, device.Name .. ": a square tap target")
				T.ok(
					spot.X >= 0
						and spot.Y >= HudLayout.Ref.MenuTop
						and spot.X + spot.W <= device.W
						and spot.Y + spot.H <= device.H,
					device.Name .. ": on screen, under the top bar"
				)
				for name, rect in others do
					T.ok(not HudLayout.Overlaps(spot, rect :: HudLayout.Rect), device.Name .. ": x2 clears " .. name)
				end
				minX, maxX = math.min(minX, spot.X), math.max(maxX, spot.X)
				minY, maxY = math.min(minY, spot.Y), math.max(maxY, spot.Y)
				local key = math.floor(spot.X / 8) .. ":" .. math.floor(spot.Y / 8)
				if not distinct[key] then
					distinct[key] = true
					count += 1
				end
			end
			T.ok(count >= 60, device.Name .. ": many different spots (" .. count .. ")")
			T.ok(maxX - minX >= device.W * 0.35, device.Name .. ": spots spread across the width")
			T.ok(maxY - minY >= device.H * 0.12, device.Name .. ": spots spread in height")
		end
	end
)

T.test("HudLayout: touch targets >= 44 px, nothing in the top-left corner, jump button only on touch", function()
	for _, d in devices do
		local s = uiScale(d.W, d.H, d.Touch)
		local slots = HudLayout.Compute(d.W, d.H, s, d.Touch)
		checkHotbar(slots, d.W, d.H, d.Name, d.Touch)
		T.ok(
			not Hud.LegacyHud or HudLayout.Ref.ShopButton * s >= HudLayout.MinTouch,
			`{d.Name}: legacy shop buttons {HudLayout.Ref.ShopButton * s} px`
		)
		T.ok(slots.Pets.H >= HudLayout.MinTouch, `{d.Name}: PETS {slots.Pets.H} px`)
		local menuSide = math.min(slots.Menu.W, slots.Menu.H)
		T.ok(menuSide >= HudLayout.Ref.MinMenu, `{d.Name}: menu buttons {menuSide} px (>= MinMenu)`)
		T.ok(slots.Menu.Y >= 40, `{d.Name}: menu starts below the top-left Roblox menu ({slots.Menu.Y})`)
		T.ok(not d.Touch or slots.StatsRow >= HudLayout.MinTouch, `{d.Name}: gear button row {slots.StatsRow} px`)
		T.ok(not HudLayout.Overlaps(slots.Menu, slots.Stats), `{d.Name}: menu clears the stats`)
		T.eq(slots.Jump ~= nil, d.Touch, `{d.Name}: jump reserve`)
	end
	local small = HudLayout.Jump(844, 390, true) :: HudLayout.Rect
	T.eq(small.W, 70, "small screen jump 70 px")
	local big = HudLayout.Jump(1024, 768, true) :: HudLayout.Rect
	T.eq(big.W, 120, "big screen jump 120 px")
end)

T.test("HudLayout rules: right column hides only under the meter; calm; daily auto-open once after a throw", function()
	T.ok(HudLayout.RightColumnHidden("Meter") and HudLayout.RightColumnHidden("Waiting"), "meter phases")
	for _, phase in { "Idle", "Flying", "Reveal" } do
		T.ok(not HudLayout.RightColumnHidden(phase), phase)
	end
	local calm = { Window = nil, Overlay = false, ThrowPhase = "Idle", OnThrowLine = false, OnTreadmill = false }
	T.ok(HudLayout.IsCalm(calm), "calm")
	for key, value in
		{ Window = "Treats", Overlay = true, ThrowPhase = "Reveal", OnThrowLine = true, OnTreadmill = true } :: { [string]: any }
	do
		local busy = table.clone(calm) :: any
		busy[key] = value
		T.ok(not HudLayout.IsCalm(busy), `busy: {key}`)
	end
	local rule = Hud.DailyAutoOpen
	T.ok(HudLayout.ShouldAutoOpenDaily(true, false, rule.AfterThrows, rule.CalmSeconds, rule), "opens")
	T.ok(not HudLayout.ShouldAutoOpenDaily(true, false, rule.AfterThrows - 1, 99, rule), "not before the first throw")
	T.ok(not HudLayout.ShouldAutoOpenDaily(true, false, 5, rule.CalmSeconds - 0.1, rule), "not before calm")
	T.ok(not HudLayout.ShouldAutoOpenDaily(true, true, 5, 99, rule), "once per session")
	T.ok(not HudLayout.ShouldAutoOpenDaily(false, false, 5, 99, rule), "only when claimable")
	T.ok(rule.AfterThrows >= 1 and rule.CalmSeconds > 0 and rule.CheckSeconds > 0, "config sane")
end)

-- the Inventory always has an on-screen BAG button in front of the hotbar (Macs and phones have no
-- backquote key). It is a 44 px target on screen and clears the hotbar cards, the stats, the event widget, the
-- Index / Shop column, Animals, PLACE, the thumbstick and the jump button, on the owner's three QA sizes.
T.test(
	"HudLayout: the BAG button is an on-screen 44 px target clear of the HUD (667x330, 1470x956, 1920x1080)",
	function()
		local screens = {
			{ Name = "phone 667x330", W = 667, H = 330, Touch = true },
			{ Name = "mac 1470x956", W = 1470, H = 956, Touch = false },
			{ Name = "desktop 1920x1080", W = 1920, H = 1080, Touch = false },
		}
		for _, d in screens do
			local slots = HudLayout.Compute(d.W, d.H, uiScale(d.W, d.H, d.Touch), d.Touch)
			local bag = slots.BackpackButton
			print(string.format("  BAG %s: X=%.1f Y=%.1f W=%.1f H=%.1f", d.Name, bag.X, bag.Y, bag.W, bag.H))
			T.ok(bag.W >= HudLayout.MinTouch and bag.H >= HudLayout.MinTouch, d.Name .. ": a 44 px target")
			T.ok(
				bag.X >= HudLayout.Gutter - 0.01 and bag.Y >= 0 and bag.X + bag.W <= d.W and bag.Y + bag.H <= d.H,
				d.Name .. ": on screen"
			)
			T.ok(bag.X + bag.W <= slots.Hotbar.X, d.Name .. ": in front of the hotbar cards")
			local others: { [string]: HudLayout.Rect? } = {
				Hotbar = slots.Hotbar,
				Menu = slots.Menu,
				Pets = slots.Pets,
				Stats = slots.Stats,
				Weather = slots.Weather,
				Placement = slots.Placement,
				Thumbstick = slots.Thumbstick,
				Jump = slots.Jump,
			}
			for name, rect in others do
				T.ok(not HudLayout.Overlaps(bag, rect :: HudLayout.Rect), d.Name .. ": BAG clears " .. name)
			end
		end
	end
)

-- UI review pass (2026-11-25, item 16): shop windows stay on a short phone and keep 44 px tap targets after the WS5
-- shrink. Mirrors the window maths of Screens/Shop/_Kit.Window (HudLayout.WindowFit under the top bar row since #219,
-- X 24 px over the top edge), EggShopWindow (columns, rows) and the self-fitting Food Shop / Sell windows.
local Eggs = require("../src/shared/Config/Eggs")
local EggRoll = require("../src/shared/Logic/EggRoll")
local Treats = require("../src/shared/Config/Treats")

T.test("HudLayout.TouchRef: a button grows only when its window shrinks below the 44 px scale", function()
	T.eq(HudLayout.TouchRef(112, 0.96), 112, "desktop keeps its size")
	T.eq(HudLayout.TouchRef(112, 0.4), 112, "112 x 0.4 = 44.8 px is enough")
	for _, s in { 0.3, 0.337, 0.36, 0.378 } do
		T.ok(HudLayout.TouchRef(104, s) * s >= HudLayout.MinTouch, `scale {s}: >= 44 px`)
	end
end)

T.test("UI review: Daily / Eggs / Packs windows fit a 667x330 phone with the X on screen", function()
	local eggWidth = 680 * #Eggs.List + 40 * (#Eggs.List - 1) + 60
	local windows = {
		{ Name = "Daily", W = Hud.Windows.Daily.Width, H = Hud.Windows.Daily.Height },
		{ Name = "Eggs", W = eggWidth, H = Hud.Windows.Eggs.Height },
		{ Name = "Packs", W = Hud.Windows.Packs.Width, H = Hud.Windows.Packs.Height },
	}
	for _, d in trainingDevices do
		local s = uiScale(d.W, d.H, d.Touch)
		for _, w in windows do
			local placed = HudLayout.WindowFit(d.W, d.H, w.W, w.H, s, nil, Hud.WindowTop)
			local top, bottom = placed.CentreY - w.H * s / 2, placed.CentreY + w.H * s / 2
			T.ok(top - 24 * s >= 0 and bottom <= d.H + 0.01, `{d.Name}: {w.Name} {top} .. {bottom} on screen`)
			T.ok(w.H * s > placed.Room or top >= Hud.WindowTop, `{d.Name}: {w.Name} below the top bar when it fits`)
			T.ok(w.W * s <= d.W, `{d.Name}: {w.Name} {w.W * s} px wide fits`)
		end
	end
	-- Every egg column still fits its content (Kit.Window content = height - 110): buy view and ODDS view.
	local content = Hud.Windows.Eggs.Height - 110
	T.ok(58 + 190 + 3 * 112 + 4 * 10 <= content, "egg buy column fits")
	for _, egg in Eggs.List do
		local n = #EggRoll.OddsRows(egg)
		local odds = 50 + 56 * n + 44 + 112 + 6 * (n + 2)
		T.ok(odds <= content, `{egg.Id}: ODDS list {odds} <= {content}`)
	end
end)

T.test("UI review: Food Shop and Sell close / SELL buttons stay >= 44 px when the window fits itself", function()
	local looks = {
		{ Name = "Food Shop", W = Treats.Shop.Width, H = Treats.Shop.Height, Share = 0.92 },
		{ Name = "Sell", W = Animals.SellWindow.Width, H = Animals.SellWindow.Height, Share = 0.94 },
	}
	for _, d in trainingDevices do
		if d.Touch then
			local s = uiScale(d.W, d.H, d.Touch)
			for _, look in looks do
				local drawn = HudLayout.WindowFit(d.W, d.H, look.W, look.H, s, look.Share, Hud.WindowTop, 24).Scale
				T.ok(HudLayout.TouchRef(112, drawn) * drawn >= HudLayout.MinTouch, `{d.Name}: {look.Name} X`)
			end
			local sell = Animals.SellWindow
			local fit = HudLayout.WindowFit(d.W, d.H, sell.Width, sell.Height, s, 0.94, Hud.WindowTop, 24).Scale / s
			local button = HudLayout.TouchRef(Animals.SellWindow.ButtonHeight, s * fit)
			T.ok(button * s * fit >= HudLayout.MinTouch, `{d.Name}: a SELL row button is {button * s * fit} px`)
			T.ok(
				math.max(Animals.SellWindow.RowHeight, button + 66) - 12 - button >= 48,
				d.Name .. ": clears the price"
			)
		end
	end
end)

-- fix round (invariant 6): the on-screen BUY pill of the nearest own upgrade sign is a >= 56 px button
-- above the hotbar on every screen, inside the safe area, clear of the side controls, the thumbstick and the jump
-- button. It may share a spot with the event pill only where that pill already steps aside (WeatherUnderTraining:
-- Screens/WeatherStatus hides it while the BUY pill is up).
T.test("HudLayout: the sign BUY pill is >= 56 px, above the hotbar and clear of the controls", function()
	for _, d in trainingDevices do
		local slots = HudLayout.Compute(d.W, d.H, uiScale(d.W, d.H, d.Touch), d.Touch)
		local pill = slots.SignBuy
		T.ok(
			slots.SignBuyButtonH >= 56 and slots.SignBuyButtonH >= HudLayout.MinTouch,
			`{d.Name}: BUY {slots.SignBuyButtonH} px`
		)
		T.ok(pill.X >= 0 and pill.Y >= 0 and pill.X + pill.W <= d.W, d.Name .. ": the pill is on screen")
		T.ok(pill.Y + pill.H < slots.Hotbar.Y, d.Name .. ": above the hotbar")
		for _, name in { "Menu", "Pets", "Stats", "Jump", "Thumbstick", "BackpackButton" } do
			local rect = (slots :: any)[name]
			if rect then
				T.ok(not HudLayout.Overlaps(pill, rect), `{d.Name}: pill vs {name}`)
			end
		end
		T.ok(
			not HudLayout.Overlaps(pill, slots.Weather) or slots.WeatherUnderTraining,
			d.Name .. ": the event pill is clear or steps aside"
		)
	end
end)

-- Phone pass #219 (2026-11-26) -------------------------------------------------------------------------------------
local ShopConfig = require("../src/shared/Config/Shop")
local IndexRewards = require("../src/shared/Config/IndexRewards")
local Dumbbells = require("../src/shared/Config/Dumbbells")

-- The phone pass screens: the Studio Device Emulator's safe areas (667x375 -> 667x355, 844x390 -> 844x370,
-- 1024x768 -> 1024x748) and the sizes the spec already knows.
local passDevices = table.clone(trainingDevices)
for _, d in
	{
		{ Name = "emulator 667x375 (safe 667x355)", W = 667, H = 355, Touch = true },
		{ Name = "emulator 844x390 (safe 844x370)", W = 844, H = 370, Touch = true },
		{ Name = "emulator 1024x768 (safe 1024x748)", W = 1024, H = 748, Touch = true },
	}
do
	table.insert(passDevices, d)
end

-- Bug: every centred window was centred on the whole screen, so on phones its title bar went under the Roblox top bar
-- row, where the TopbarPlus Settings gear drew over it ("My Animals", "Sell Pets", "Food Shop" on 667x375 / 844x390).
T.test("#219: every centred window keeps below the top bar row and fits the screen", function()
	local windows = {
		{
			Name = "Shop",
			W = ShopConfig.Window.Width,
			H = ShopConfig.Window.Height,
			Share = ShopConfig.Window.MaxScreen,
		},
		{ Name = "Pet Index", W = IndexRewards.Window.Width, H = IndexRewards.Window.Height, Share = 0.96 },
		{ Name = "Food Shop", W = Treats.Shop.Width, H = Treats.Shop.Height, Share = 0.92, MarginX = 24 },
		{ Name = "Sell", W = Animals.SellWindow.Width, H = Animals.SellWindow.Height, Share = 0.94, MarginX = 24 },
		{ Name = "Dumbbells", W = Dumbbells.Rack.Width, H = Dumbbells.Rack.Height, Share = 0.92, MarginX = 24 },
		{ Name = "Daily", W = Hud.Windows.Daily.Width, H = Hud.Windows.Daily.Height },
	}
	T.ok(Hud.WindowTop >= 58, "the reserve covers Roblox's 58 px top bar row")
	for _, d in passDevices do
		local s = uiScale(d.W, d.H, d.Touch)
		for _, w in windows do
			local placed = HudLayout.WindowFit(d.W, d.H, w.W, w.H, s, w.Share, Hud.WindowTop, w.MarginX)
			local half = w.H * placed.Scale / 2
			local top, bottom = placed.CentreY - half, placed.CentreY + half
			T.ok(top >= Hud.WindowTop - 0.01, `{d.Name}: {w.Name} top {top} below the top bar`)
			T.ok(bottom <= d.H + 0.01, `{d.Name}: {w.Name} bottom {bottom} on screen`)
			T.ok(w.W * placed.Scale <= d.W, `{d.Name}: {w.Name} fits the width`)
			T.ok(placed.Scale <= s, `{d.Name}: {w.Name} never grows past the HUD scale`)
		end
	end
	-- the old maths (centre of the whole screen) put the Shop's title bar under the gear on a phone
	local s = uiScale(667, 355, true)
	local old = math.min(s, 0.96 * 667 / ShopConfig.Window.Width, 0.96 * 355 / ShopConfig.Window.Height)
	T.ok(355 / 2 - ShopConfig.Window.Height * old / 2 < Hud.WindowTop, "the old centring reached into the top bar")
end)

-- Bug: the tablet thumbstick reserve (140 px at (40, H-190)) ended 26 px short of the measured rest spot (148 px at
-- (58, H-186) on 1024x748), so the hotbar never moved aside and the BAG button sat on the stick's rim.
T.test("#219: the tablet thumbstick reserve is the measured rest spot and the hotbar clears it", function()
	local stick = HudLayout.Thumbstick(1024, 748, true) :: HudLayout.Rect
	T.eq(stick.X, 58, "x")
	T.eq(stick.Y, 748 - 186, "y")
	T.eq(stick.W, 148, "size")
	local phone = HudLayout.Thumbstick(667, 355, true) :: HudLayout.Rect
	T.eq(phone.Y, 355 - 93, "phones unchanged (measured 74 px at (29, H-93))")
	for _, d in passDevices do
		if d.Touch then
			local slots = HudLayout.Compute(d.W, d.H, uiScale(d.W, d.H, true), true)
			local thumb = slots.Thumbstick :: HudLayout.Rect
			T.ok(not HudLayout.Overlaps(slots.BackpackButton, thumb), `{d.Name}: BAG clears the thumbstick`)
			T.ok(not HudLayout.Overlaps(slots.Hotbar, thumb), `{d.Name}: hotbar clears the thumbstick`)
			T.ok(not HudLayout.Overlaps(slots.Stats, thumb), `{d.Name}: stats clear the thumbstick`)
			T.ok(slots.HotbarSide >= HudLayout.MinTouch, `{d.Name}: hotbar slots {slots.HotbarSide} px`)
		end
	end
end)

-- Bug: the HUD ScreenGui and Roblox's TouchGui both had DisplayOrder 0, so the jump button drew over open windows and
-- took their taps (Food Shop third price, Pet Index CLAIM), and drags on lists in the bottom-left moved the character.
T.test("#219: the HUD draws over Roblox's touch controls and under the flight / egg / fade overlays", function()
	T.ok(Hud.DisplayOrder > 0, "above TouchGui (0)")
	T.ok(Hud.DisplayOrder < 20, "under the flight controls (20), the egg reel (30) and the screen fade (1000)")
end)

-- Bug found on the #219 re-run: under the top bar row the self-fitting windows shrink further on a phone, and their
-- card buttons fell to 39-42 px (Food Shop buy / equip 118 ref px, dumbbell rack 112, Sell's SELL ALL 126).
T.test("#219: card buttons of the self-fitting windows stay >= 44 px under the top bar row", function()
	local looks = {
		{ Name = "Food Shop", W = Treats.Shop.Width, H = Treats.Shop.Height, Share = 0.92, Button = 118 },
		{ Name = "Dumbbells", W = Dumbbells.Rack.Width, H = Dumbbells.Rack.Height, Share = 0.92, Button = 112 },
		{
			Name = "Sell (SELL ALL)",
			W = Animals.SellWindow.Width,
			H = Animals.SellWindow.Height,
			Share = 0.94,
			Button = Animals.SellWindow.ValueHeight - 44,
			Max = Animals.SellWindow.ValueHeight - 8,
		},
	}
	for _, d in passDevices do
		if d.Touch then
			local s = uiScale(d.W, d.H, true)
			for _, look in looks do
				local drawn = HudLayout.WindowFit(d.W, d.H, look.W, look.H, s, look.Share, Hud.WindowTop, 24).Scale
				local ref = HudLayout.TouchRef(look.Button, drawn)
				if look.Max then
					ref = math.min(look.Max, ref)
				end
				T.ok(ref * drawn >= HudLayout.MinTouch, `{d.Name}: {look.Name} button {ref * drawn} px`)
				T.ok(look.Button * drawn < HudLayout.MinTouch or ref == look.Button, `{d.Name}: unchanged when big`)
			end
		end
	end
end)

-- ), after the first #219 pass:
-- (1) under the top bar a phone window had become ~16% smaller: it may now fill WindowRoomShare of the room;
-- (2) card text never draws below Config/Hud.MinTextPx; a mutation tag too wide at that size uses its Short form.
local Mutations = require("../src/shared/Config/Mutations")

T.test("#219: a phone window fills the room under the top bar (no longer ~16% smaller)", function()
	local s = uiScale(667, 355, true)
	local w = ShopConfig.Window
	local placed = HudLayout.WindowFit(667, 355, w.Width, w.Height, s, w.MaxScreen, Hud.WindowTop)
	T.ok(w.Height * placed.Scale >= placed.Room * 0.97, `Shop {w.Height * placed.Scale} px of {placed.Room} px`)
	T.ok(placed.CentreY - w.Height * placed.Scale / 2 >= Hud.WindowTop, "still below the top bar")
	T.ok(HudLayout.WindowRoomShare <= 0.99, "a hair of room stays free")
end)

T.test("#219: card text floor and short mutation tags that fit a 44 px hotbar slot", function()
	T.ok(Hud.MinTextPx >= 9, "readable floor")
	-- FredokaOne caps are about 0.62 em wide; the hotbar tag box is 0.62 of the slot
	local box = 0.62 * HudLayout.MinTouch
	for _, m in Mutations.List do
		if m.Label ~= "" then
			local short = m.Short or string.sub(m.Label, 1, 3)
			T.ok(#short <= 3, `{m.Id}: short tag {short}`)
			T.ok(#short * 0.62 * Hud.MinTextPx <= box, `{m.Id}: {short} fits {box} px at {Hud.MinTextPx} px`)
		end
	end
	for _, m in Mutations.Event do
		T.ok(#string.sub(m.Label, 1, 3) <= 3, `{m.Id}: event tag falls back to 3 letters`)
	end
end)

-- Zone mastery: the "Mastery 3/8" pill sits centred in Roblox's top bar row, clear of the
-- top-left buttons (and our TopbarPlus gear), above the NEW EQUIPMENT banner and clear of every HUD slot.
T.test("HudLayout: the zone mastery pill is centred in the top bar row, clear of the HUD and the banner", function()
	local Mastery = require("../src/shared/Config/Mastery")
	for _, d in trainingDevices do
		local slots = HudLayout.Compute(d.W, d.H, uiScale(d.W, d.H, d.Touch), d.Touch) :: any
		local pill = slots.Mastery
		T.near(pill.X + pill.W / 2, d.W / 2, 0.01, `{d.Name}: centred`)
		T.ok(pill.Y >= 0 and pill.Y + pill.H <= Mastery.Pill.TopBar, `{d.Name}: inside the top bar row`)
		T.ok(pill.X >= Mastery.Pill.ClearLeft, `{d.Name}: clear of the top-left buttons ({pill.X})`)
		T.ok(pill.W >= Mastery.Pill.MinW - 0.01 or pill.W >= d.W - 2 * Mastery.Pill.ClearLeft - 0.01, `{d.Name}: wide`)
		for _, name in { "Banner", "Menu", "Pets", "Stats", "Weather", "Hotbar", "PowerPop", "Action", "SignBuy" } do
			T.ok(not HudLayout.Overlaps(pill, slots[name]), `{d.Name}: mastery pill clears {name}`)
		end
	end
end)
T.test(
	"HudLayout: a tiny or transient viewport (200x150, 1x1) never errors; the tutorial card stays on its gutter",
	function()
		for _, size in { { 200, 150 }, { 120, 90 }, { 1, 1 } } do
			for _, touch in { true, false } do
				local w, h = size[1], size[2]
				local ok, slots = pcall(HudLayout.Compute, w, h, HudLayout.Scale(w, h, touch), touch)
				T.ok(ok, `{w}x{h} touch={touch}: Compute runs ({if ok then "" else tostring(slots)})`)
				if ok then
					T.ok(slots.Tutorial.X >= HudLayout.Gutter - 0.01, `{w}x{h}: the card starts at the gutter`)
				end
			end
		end
	end
)
