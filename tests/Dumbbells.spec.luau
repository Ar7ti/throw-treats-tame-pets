--!strict
-- Config/Dumbbells (#46): tier table integrity, x2 boost and popup numbers, the saved DumbbellTier default.
local T = require("./T")
local WalkIn = require("../src/shared/Config/WalkIn")
local Dumbbells = require("../src/shared/Config/Dumbbells")
local Logic = require("../src/shared/Logic/Dumbbells")
local Template = require("../src/shared/Features/Services/DataService/Template")
local TrainLevel = require("../src/shared/Logic/TrainLevel")

T.test("Dumbbells: 20-25 tiers, first free, price / gain / speed all get better", function()
	--
	T.ok(#Dumbbells.Tiers >= 20 and #Dumbbells.Tiers <= 25, "a long ladder: " .. #Dumbbells.Tiers .. " tiers")
	T.eq(Dumbbells.Tiers[1].Price, 0, "the first tier is owned from the start")
	local ids = {}
	for index, tier in Dumbbells.Tiers do
		T.ok(not ids[tier.Id], "duplicate id " .. tier.Id)
		ids[tier.Id] = true
		T.ok(#tier.Name > 0, tier.Id .. " name")
		T.ok(string.match(tier.Color, "^#%x%x%x%x%x%x$") ~= nil, tier.Id .. " colour")
		T.ok(tier.PowerPerRep >= 1 and tier.PowerPerRep % 1 == 0, tier.Id .. " whole power per rep")
		T.ok(tier.RepInterval >= 0.5 and tier.RepInterval <= 2, tier.Id .. " rep interval is a watchable lift")
		local last = Dumbbells.Tiers[index - 1]
		if last then
			T.ok(tier.Price > last.Price, tier.Id .. " costs more")
			T.ok(tier.PowerPerRep > last.PowerPerRep, tier.Id .. " gains more per rep")
			T.ok(tier.RepInterval <= last.RepInterval, tier.Id .. " is not slower")
			T.ok(tier.PowerPerRep / tier.RepInterval > last.PowerPerRep / last.RepInterval, tier.Id .. " trains faster")
			local step = tier.Price / math.max(1, last.Price)
			-- economy v3: from Nebula on the ladder is the late-game cash
			-- gate and closes in under the 2^53 ceiling (exact cash), so its steps run x1.15-x150
			if index < Dumbbells.Index.Nebula then
				T.ok(index == 2 or (step >= 2.5 and step <= 6), tier.Id .. " a smooth price step (x2.5-x6): x" .. step)
			else
				T.ok(step >= 1.15 and step <= 150, tier.Id .. " a late price step (x1.15-x150): x" .. step)
			end
			if index < #Dumbbells.Tiers then
				local cap = tier.MaxLevel :: number
				T.ok(type(cap) == "number" and cap % 1 == 0, tier.Id .. " has a whole MaxLevel")
				if last and last.MaxLevel then
					T.ok(cap > last.MaxLevel, tier.Id .. " trains higher than the tier before")
				end
			else
				T.eq(tier.MaxLevel, nil, "the last tier has no cap (TopTier floor)")
			end
		end
		T.ok(tier.Price < 2 ^ 53 and tier.Price % 1 == 0, tier.Id .. " exact whole price")
	end
end)

-- (economy v2, 2026-11-27: tests/pacing/Sim lifts these dumbbells itself, so the old "same power per second as the
-- treadmill at the same price" anchor test is gone; the map has no treadmills.)
T.test("Dumbbells.Legacy / Index: the eight old ids stay, in their old order, at rising indexes", function()
	T.eq(#Dumbbells.Legacy, 8, "the eight tiers of 2026-11-24")
	local last = 0
	for slot, id in Dumbbells.Legacy do
		local index = Dumbbells.Index[id]
		T.ok(index ~= nil, id .. " still exists")
		T.ok(index > last, id .. " keeps its order")
		last = index
		T.eq(Dumbbells.Tiers[index].Id, id, id .. " index")
		if slot == 1 then
			T.eq(index, 1, "the free tier stays first")
		end
	end
	for index, tier in Dumbbells.Tiers do
		T.eq(Dumbbells.Index[tier.Id], index, tier.Id .. " in the index")
	end
end)

T.test("Dumbbells: every tier names its own dumbbell and stand model", function()
	local dumbbells, stands = {}, {}
	for _, tier in Dumbbells.Tiers do
		T.ok(#tier.DumbbellModel > 0 and not dumbbells[tier.DumbbellModel], tier.Id .. " dumbbell model")
		T.ok(#tier.StandModel > 0 and not stands[tier.StandModel], tier.Id .. " stand model")
		dumbbells[tier.DumbbellModel] = true
		stands[tier.StandModel] = true
	end
	local assets = Dumbbells.Assets
	T.ok(#assets.Folder > 0 and #assets.Dumbbells > 0 and #assets.Stands > 0, "asset folders")
	T.ok(assets.Dumbbells ~= assets.Stands, "separate folders")
end)

T.test(
	"Dumbbells.Stand: an anchor name, a fallback anchor and a finite offset that leaves the ring centre free",
	function()
		local stand = Dumbbells.Stand
		T.ok(#stand.Anchor > 0 and #stand.FallbackAnchor > 0 and stand.Anchor ~= stand.FallbackAnchor, "anchor names")
		for _, axis in { "X", "Y", "Z" } do
			local value = (stand.Offset :: any)[axis]
			T.ok(type(value) == "number" and value == value and math.abs(value) < 50, "offset " .. axis)
		end
		T.ok(math.sqrt(stand.Offset.X ^ 2 + stand.Offset.Z ^ 2) >= 2, "the stand is not where the player stands")
	end
)

T.test("Dumbbells.Boost: x2 for 2-3 s, next offer after 4-10 s, the button goes away by itself", function()
	local boost = Dumbbells.Boost
	T.eq(boost.Multiplier, 2, "owner plan: x2")
	T.ok(boost.DurationSeconds >= 2 and boost.DurationSeconds <= 3, "duration 2-3 s")
	T.eq(boost.CooldownMin, 4, "cooldown from 4 s")
	T.eq(boost.CooldownMax, 10, "cooldown to 10 s")
	T.ok(boost.ButtonLifetime > 0 and boost.ButtonLifetime <= boost.CooldownMin, "an untapped button expires")
	for _, tier in Dumbbells.Tiers do
		T.ok(tier.RepInterval / boost.Multiplier >= 0.25, tier.Id .. " boosted rep is still readable")
	end
end)

T.test("Dumbbells.Popup: falls and fades, bounded count", function()
	local popup = Dumbbells.Popup
	T.ok(popup.FallPixels > 0, "falls down")
	T.ok(popup.FadeSeconds > 0 and popup.FadeSeconds <= 1.5, "fades quickly")
	T.ok(popup.MaxAtOnce >= 1 and popup.MaxAtOnce <= 12, "bounded")
	-- The fastest boosted tier must not need more popups than the cap to show every rep.
	local fastest = Dumbbells.Tiers[#Dumbbells.Tiers].RepInterval / Dumbbells.Boost.Multiplier
	T.ok(popup.FadeSeconds / fastest <= popup.MaxAtOnce, "every rep gets its popup at the top speed")
	T.ok(popup.Height >= 40 and popup.JitterPixels >= 0, "readable size")
	T.ok(string.match(popup.Color, "^#%x%x%x%x%x%x$") and string.match(popup.BoostColor, "^#%x%x%x%x%x%x$"), "colours")
	T.ok(popup.Color ~= popup.BoostColor, "boosted popups look different")
end)

T.test("Dumbbells.Effect / Bump: small on purpose", function()
	local effect, bump = Dumbbells.Effect, Dumbbells.Bump
	T.ok(effect.Sparks >= 1 and effect.Sparks <= 12, "a few sparks, not a firework")
	T.ok(effect.SparkSeconds > 0 and effect.SparkSeconds <= 0.6, "sparks are gone before the next rep at any tier")
	-- two judge rounds could not see 0.32 and 0.6 stud sparks from the training camera; 1 stud is the ceiling
	T.ok(effect.SparkSize > 0 and effect.SparkSize <= 1, "small sparks")
	T.ok(
		effect.SparkWhiten >= 0 and effect.SparkWhiten <= 0.2,
		"sparks keep the tier's colour (pale ones vanish on snow)"
	)
	local fastestRep = Dumbbells.Tiers[#Dumbbells.Tiers].RepInterval / Dumbbells.Boost.Multiplier
	T.ok(
		effect.Pulse.Seconds > 0 and effect.Pulse.Seconds <= fastestRep,
		"the floor pulse is gone before the next rep at the top boosted speed (one ring at a time)"
	)
	T.ok(
		effect.Pulse.To > effect.Pulse.From and effect.Pulse.To <= Dumbbells.TrainPad.Radius * 2,
		"the pulse stays inside the blue ring"
	)
	local popups = Dumbbells.Popup
	T.ok(popups.FallPixels >= 200, "the +N really falls (the owner's words), it does not just fade")
	T.ok(popups.HoldShare >= 0.4 and popups.HoldShare < 1, "the +N is fully visible for a good part of its life")
	T.ok(bump.Scale > 1 and bump.Scale <= 1.35, "a bump, not a jump")
	local fastest = Dumbbells.Tiers[#Dumbbells.Tiers].RepInterval / Dumbbells.Boost.Multiplier
	T.ok(
		bump.Seconds > 0 and bump.Seconds <= fastest,
		"the bump ends before the next rep even at the top boosted speed"
	)
end)

T.test("Dumbbells.Get / Next: saved tier is clamped into the list, MAX has no next", function()
	local count = #Dumbbells.Tiers
	T.eq((Dumbbells.Get(1)), Dumbbells.Tiers[1], "tier 1")
	T.eq((Dumbbells.Get(count)), Dumbbells.Tiers[count], "last tier")
	T.eq(select(2, Dumbbells.Get(0)), 1, "below the list")
	T.eq(select(2, Dumbbells.Get(-3)), 1, "negative")
	T.eq(select(2, Dumbbells.Get(99)), count, "above the list")
	T.eq(select(2, Dumbbells.Get(2.7)), 2, "fraction")
	T.eq(select(2, Dumbbells.Get(0 / 0)), Dumbbells.StartTier, "NaN")
	T.eq(select(2, Dumbbells.Get(nil)), Dumbbells.StartTier, "missing")
	T.eq(select(2, Dumbbells.Get("3")), Dumbbells.StartTier, "wrong type")
	T.eq(Dumbbells.Next(1), Dumbbells.Tiers[2], "next of 1")
	T.eq(Dumbbells.Next(count), nil, "MAX")
	T.eq(Dumbbells.Next(99), nil, "MAX above the list")
end)

T.test("Data template: DumbbellTier starts at the first tier, Power stays the trained stat", function()
	local template = Template.Template :: any
	T.eq(template.DumbbellTier, Dumbbells.StartTier, "default tier")
	T.eq(Dumbbells.StartTier, 1, "starts at tier 1")
	T.eq(template.Power, 0, "Power key kept")
	T.eq(Template.New().DumbbellTier, Dumbbells.StartTier, "fresh profile")
end)

T.test("Dumbbells.BuyPad / Prompt / Banner: a hold-E prompt on the circle, a banner that hides by itself", function()
	local pad = Dumbbells.BuyPad
	T.ok(#pad.Model > 0 and #pad.Part > 0, "part names")
	T.eq((pad :: any).ServerMargin, nil, "the server's slack lives in Config/WalkIn only")
	T.eq((pad :: any).Height, nil, "and so does the height")
	T.ok(Dumbbells.RequestsPerSecond.Buy >= 1, "buy rate")
	T.eq((Dumbbells :: any).Window, nil, "there is no upgrade window")
	T.eq((Dumbbells :: any).Panel, nil, "nor its panel")
	local prompt = Dumbbells.Prompt
	T.ok(prompt.HoldSeconds >= 0.5 and prompt.HoldSeconds <= 0.8, "owner: hold E for 0.5-0.8 s")
	T.eq(prompt.TouchHoldSeconds, 0, "owner: a tap on mobile")
	T.eq(prompt.Key, "E", "the E key")
	T.eq(prompt.ActionText, "Upgrade", "action text as in the reference")
	-- the prompt is gated by the BUY cylinder (Controllers/UpgradeCircles); MaxDistance only has to
	-- reach its rim (root 1 stud past the radius + the stay margin) up to a jump (root ~Height over the pad)
	local zone, rules = WalkIn.Zones.BuyPad, WalkIn.Rules
	T.ok(
		prompt.MaxDistance >= math.sqrt((zone.Radius + 1 + rules.StayMargin) ^ 2 + zone.Height ^ 2),
		"reaches the cylinder"
	)
	T.ok(rules.StayMargin + 1.5 <= rules.ServerMargin, "where the prompt shows the server sells, with 1.5 studs of lag")
	T.eq(Dumbbells.Messages.NotEnough, "Not enough money", "the owner's words")
	local banner = Dumbbells.Banner
	T.ok(banner.Seconds >= 5 and banner.Seconds <= 15, "it hides by itself: a notification, not a menu")
	T.eq(banner.Title, "NEW EQUIPMENT!", "title as in the reference")
	T.eq(banner.Line, "YOU CAN NOW BUY", "line as in the reference")
	T.eq(banner.Button, "UPGRADE", "button as in the reference")
	local signs = Dumbbells.Signs
	T.ok(signs.Studs.X > signs.Studs.Y and signs.MaxText == "MAX", "the billboard over the circle")
end)

T.test("Logic.Offered: the banner buys only a tier the server announced", function()
	T.eq(Logic.Offered(2, 2), true, "the announced tier")
	T.eq(Logic.Offered(2, 5), true, "an earlier announced tier")
	T.eq(Logic.Offered(3, 2), false, "not announced yet")
	T.eq(Logic.Offered(2, nil), false, "nothing announced (an old save)")
	T.eq(Logic.Offered("2", 2), false, "junk")
	T.eq(Logic.Offered(0 / 0, 2), false, "NaN")
	T.eq(Logic.Offered(2, 0 / 0), false, "NaN announced")
end)

T.test("Logic.CanBuy: only the next tier, only with the cash, nothing above MAX", function()
	local second = Dumbbells.Tiers[2]
	local ok, reason, tier = Logic.CanBuy(second.Price, 1, 2)
	T.ok(ok and reason == "Ok" and tier == second, "exact price buys tier 2")
	T.eq(select(2, Logic.CanBuy(second.Price - 1, 1, 2)), "NotEnoughCash", "one short")
	T.eq(select(2, Logic.CanBuy(1e15, 1, 3)), "NotNext", "skipping a tier")
	T.eq(select(2, Logic.CanBuy(1e15, 2, 2)), "NotNext", "a doubled tap asks for the tier already owned")
	T.eq(select(2, Logic.CanBuy(1e15, 1, 1)), "NotNext", "the owned tier")
	T.eq(select(2, Logic.CanBuy(1e15, 1, 2.5)), "NotNext", "fraction")
	T.eq(select(2, Logic.CanBuy(1e15, 1, "2")), "NotNext", "wrong type")
	T.eq(select(2, Logic.CanBuy(0 / 0, 1, 2)), "NotEnoughCash", "NaN cash")
	T.eq(select(2, Logic.CanBuy("lots", 1, 2)), "NotEnoughCash", "cash of the wrong type")
	local count = #Dumbbells.Tiers
	T.eq(select(2, Logic.CanBuy(1e15, count, count + 1)), "Max", "last tier")
	T.eq(select(2, Logic.CanBuy(1e15, 99, 100)), "Max", "saved tier above the list")
	T.eq(select(3, Logic.CanBuy(0, nil, 2)), second, "a broken saved tier counts as tier 1")
	-- walking the whole ladder with exactly the listed prices
	local owned = 1
	for index = 2, count do
		T.ok((Logic.CanBuy(Dumbbells.Tiers[index].Price, owned, index)), "ladder step " .. index)
		owned = index
	end
end)

T.test("Dumbbells.TrainPad / Camera: starts within half a second, small server slack, camera behind", function()
	local pad = Dumbbells.TrainPad
	T.ok(#pad.Anchor > 0 and pad.Radius > 1, "anchor and radius")
	T.ok(pad.EnterSeconds + 2 * pad.TickSeconds <= 0.5, "owner plan: training starts within 0.5 s")
	T.ok(pad.ServerMargin >= 0 and pad.ServerMargin <= pad.Radius, "server slack")
	T.ok(pad.MaxCatchUpReps >= 1 and pad.MaxCatchUpReps <= 5, "bounded catch-up")
	T.ok(math.sqrt(pad.Snap.X ^ 2 + pad.Snap.Z ^ 2) < pad.Radius - 1, "the snap point is well inside the ring")
	local stand = Dumbbells.Stand.Offset
	T.ok(
		math.sqrt((pad.Snap.X - stand.X) ^ 2 + (pad.Snap.Z - stand.Z) ^ 2) >= 3,
		"the player does not stand inside the stand"
	)
	T.ok(
		math.sqrt((pad.Snap.X - stand.X) ^ 2 + (pad.Snap.Z - stand.Z) ^ 2) >= 5.4,
		"the biggest stand (5.6 deep) clears the 4.9 stud dumbbells in the trainer's hands"
	)
	T.ok(pad.Radius >= 5, "the ring is wider than the cramped 4.2")
	T.ok(pad.Snap.Yaw == 0 and stand.Z > pad.Snap.Z, "the trainer faces the lobby with the stand behind")
	local camera = Dumbbells.Camera
	T.ok(camera.Front > 4 and camera.Up > 0, "the camera is in FRONT of the trainer and above")
	T.ok(
		math.abs(camera.Side) > 0 and math.abs(camera.Side) < camera.Front,
		"three quarters: beside, but more in front"
	)
	local distance = math.sqrt(camera.Front ^ 2 + camera.Side ^ 2 + (camera.Up - camera.LookUp) ^ 2)
	T.ok(camera.ZoomMin <= distance and distance <= camera.ZoomMax, "the starting distance is inside the zoom range")
	T.ok(Dumbbells.RequestsPerSecond.Stop >= 1, "stop rate")
	local fade = Dumbbells.Fade
	T.ok(fade.OutSeconds > 0 and fade.OutSeconds <= 0.4, "a quick fade to black")
	T.ok(fade.InSeconds > 0 and fade.InSeconds <= 0.5 and fade.HoldSeconds >= 0, "a quick fade back")
	T.ok(
		fade.OutSeconds + fade.HoldSeconds + fade.InSeconds <= 1,
		"entering takes under a second: the reps already run"
	)
end)

T.test("Logic.InRing: a circle with slack, bounded in height", function()
	T.ok(Logic.InRing(0, 3, 0, 4.2, 0, 8), "centre")
	T.ok(Logic.InRing(4.2, 3, 0, 4.2, 0, 8), "on the ring")
	T.ok(not Logic.InRing(3.1, 3, 3.1, 4.2, 0, 8), "the corner of the square is outside the circle")
	T.ok(Logic.InRing(3.1, 3, 3.1, 4.2, 1.5, 8), "inside the server slack")
	T.ok(not Logic.InRing(0, 9, 0, 4.2, 0, 8), "far above")
	T.ok(not Logic.InRing(0, -2, 0, 4.2, 0, 8), "under the floor")
end)

T.test("Logic.Reps / RepInterval / Gain: the server clock pays one rep per interval, x2 only when boosted", function()
	local reps, left = Logic.Reps(0, 0.4, 1, 3)
	T.eq(reps, 0, "0.4 s of a 1 s rep")
	T.near(left, 0.4, 1e-9, "carried")
	reps, left = Logic.Reps(left, 0.7, 1, 3)
	T.eq(reps, 1, "1.1 s -> 1 rep")
	T.near(left, 0.1, 1e-9, "leftover")
	reps, left = Logic.Reps(0, 100, 1, 3)
	T.eq(reps, 3, "a stall pays the cap only")
	T.ok(left <= 1, "the rest of the stall is dropped")
	T.eq((Logic.Reps(0, -5, 1, 3)), 0, "negative dt")
	-- an hour of 0.1 s ticks pays exactly the reps of that hour (no drift, no extra)
	local total, clock = 0, 0
	local interval = Logic.RepInterval(1, false)
	for _ = 1, 36000 do
		local n
		n, clock = Logic.Reps(clock, 0.1, interval, 3)
		total += n
	end
	T.ok(math.abs(total - 3600 / interval) <= 1, "an hour of ticks: " .. total .. " reps")
	for index, tier in Dumbbells.Tiers do
		T.eq(Logic.RepInterval(index, false), tier.RepInterval, tier.Id .. " interval")
		T.near(Logic.RepInterval(index, true), tier.RepInterval / Dumbbells.Boost.Multiplier, 1e-9, tier.Id .. " x2")
		T.eq(Logic.Gain(index, 1, false), tier.PowerPerRep, tier.Id .. " gain")
		T.eq(Logic.Gain(index, 2, true), 2 * tier.PowerPerRep * Dumbbells.Boost.Multiplier, tier.Id .. " x2 gain")
	end
	T.eq(Logic.Gain(1, 0, true), 0, "no reps, no power")
	T.eq(Logic.Gain(1, -3, false), 0, "negative reps")
	T.eq(Logic.Gain(99, 1, false), Dumbbells.Tiers[#Dumbbells.Tiers].PowerPerRep, "a tier above the list = the last")
end)

-- ): Config/Dumbbells.TopTier. Economy v3 (same day,
-- "AFK for days must not finish the game"): every other tier trains only up to its MaxLevel (Config/Dumbbells.Cap).
T.test("Logic.Gain: the last tier keeps up with the level curve, the others train up to their MaxLevel", function()
	local top = #Dumbbells.Tiers
	local perRep = Dumbbells.Tiers[top].PowerPerRep
	local reps = Dumbbells.TopTier.RepsPerLevel
	T.ok(reps >= 300 and reps <= 1000, "a level takes 300-1000 reps at most on the top tier")
	T.eq(Logic.Gain(top, 1, false, 0), perRep, "a new save: the tier's own XP")
	T.eq(Logic.Gain(top, 1, false, 1e6), perRep, "below the floor: the tier's own XP")
	T.eq(Logic.Gain(top, 1, false, 4.7e7), perRep, "first landing in Frost Giant Ruins: still the tier's own XP")
	for _, power in { 4.5e8, 1e12, 1e30 } do
		local level = TrainLevel.Of(power)
		local need = TrainLevel.PowerFor(level + 1) - TrainLevel.PowerFor(level)
		local gain = Logic.Gain(top, 1, false, power)
		T.ok(gain > perRep and gain % 1 == 0, `Power {power}: a bigger whole rep ({gain})`)
		T.ok(math.abs(gain * reps - need) <= reps, `Power {power}: {reps} reps make the level`)
		T.eq(Logic.Gain(top, 3, true, power), 3 * gain * Dumbbells.Boost.Multiplier, "x2 boost doubles it too")
	end
	for index = 1, top - 1 do
		local tier = Dumbbells.Tiers[index]
		local cap = tier.MaxLevel :: number
		local below, at = TrainLevel.PowerFor(cap) - 1, TrainLevel.PowerFor(cap)
		T.eq(Logic.Gain(index, 1, false, below), tier.PowerPerRep, tier.Id .. " full XP below its MaxLevel")
		local trickle = math.max(1, math.floor(tier.PowerPerRep * Dumbbells.Cap.OverShare))
		T.eq(Logic.Gain(index, 1, false, at), trickle, tier.Id .. " trickles from its MaxLevel")
		T.eq(Logic.Gain(index, 2, true, 1e30), 2 * trickle * Dumbbells.Boost.Multiplier, tier.Id .. " x2 still x2")
		T.eq(Logic.Gain(index, 1, false), tier.PowerPerRep, tier.Id .. " no Power given: the tier's own XP")
	end
	T.ok(Dumbbells.Cap.OverShare > 0 and Dumbbells.Cap.OverShare < 0.1, "a maxed dumbbell is a trickle, not zero")
	T.eq(Logic.Gain(top, 1, false, 0 / 0), perRep, "a broken Power: the tier's own XP")
	T.eq(Logic.Gain(top, 1, false, "x" :: any), perRep, "junk Power: the tier's own XP")
	T.eq(Logic.Gain(1, 1, false, 0 / 0), Dumbbells.Tiers[1].PowerPerRep, "a broken Power never caps")
end)

T.test("Dumbbells.Lift: one shared biceps curl, smooth, peaking where the rep lands, clear of the head", function()
	local lift = Dumbbells.Lift
	local curl = lift.Curl
	T.ok(lift.TopAt > 0.2 and lift.TopAt < 0.8, "the top is inside the rep")
	T.near(Logic.LiftAmount(0), 0, 1e-9, "starts at rest")
	T.near(Logic.LiftAmount(lift.TopAt), 1, 1e-9, "top at TopAt")
	T.near(Logic.LiftAmount(0.999999), 0, 1e-4, "ends at rest")
	T.near(Logic.LiftAmount(1 + lift.TopAt), 1, 1e-9, "loops")
	local last = 0
	for i = 1, 20 do
		local value = Logic.LiftAmount(lift.TopAt * i / 20)
		T.ok(value >= last, "rises all the way up")
		last = value
	end
	T.ok(#Dumbbells.Hands.Right > 0 and #Dumbbells.Hands.Left > 0, "hand part names")
	T.eq(Dumbbells.Hands.GripYaw, 90, "hammer grip: the bar lies front-to-back beside the body")
	T.ok(lift.AnimateWithinStuds > 20, "animation range")
	T.ok(curl.ElbowRest >= 0 and curl.ElbowRest < 30, "the arm hangs at the bottom")
	T.ok(curl.ElbowTop >= 80 and curl.ElbowTop <= 100, "bent to the horizontal at the top, the bar not on the shoulder")
	T.eq(Logic.CurlFlex(0), curl.ElbowRest, "elbow at rest")
	T.eq(Logic.CurlFlex(1), curl.ElbowTop, "elbow at the top")
	T.eq(Logic.CurlFlex(7), curl.ElbowTop, "clamped at the top")
	T.eq(Logic.CurlFlex(-1), curl.ElbowRest, "clamped at the bottom")

	-- The owner's avatar measured in the place (2026-11-24): the arm's line 1.35 studs from the middle, shoulder ->
	-- elbow 0.78, elbow -> fist 0.95, the head 0.56 wide from the middle; and the five approved hand models:
	-- half their width across the bar and half their length along it.
	local ARM_X, UPPER, FORE, HEAD = 1.35, 0.78, 0.95, 0.56
	local bells = {
		Wooden = { 0.34, 0.96 },
		Candy = { 0.83, 1.2 },
		Crystal = { 0.76, 2.19 },
		Sun = { 1.23, 1.75 },
		Cosmic = { 1.17, 2.46 },
		Placeholder = { 0.7, 1.6 },
	}
	for name, bell in bells do
		local radius, half = bell[1], bell[2]
		local yaw = Logic.CurlYaw(ARM_X, UPPER, FORE, radius, half)
		T.ok(yaw >= curl.MinYaw and yaw <= curl.MaxYaw, name .. ": the arm is turned out inside its limits")
		local previous = -math.huge
		for i = 0, 20 do
			local x, y, forward = Logic.CurlFist(i / 20, ARM_X, UPPER, FORE, radius, half)
			T.ok(forward > 0, name .. ": the fist stays in front of the body")
			T.ok(x >= ARM_X - 1e-6, name .. ": the fist never moves in towards the body")
			T.ok(y >= previous, name .. ": the fist only rises on the way up")
			T.ok(y < 0.1, name .. ": the fist stays below the chin")
			previous = y
		end
		local _, restY = Logic.CurlFist(0, ARM_X, UPPER, FORE, radius, half)
		local x, topY, forward, bx, by, bf = Logic.CurlFist(1, ARM_X, UPPER, FORE, radius, half)
		T.ok(topY - restY >= 1, name .. ": the same big travel for every tier (one animation)")
		T.near(bx * bx + by * by + bf * bf, 1, 1e-6, name .. ": the bar direction is a unit vector")
		T.ok(by > 0.8, name .. ": at the top the bar stands almost upright in the fist")
		-- the upper end of the dumbbell at the top: beside the head, never in it, and not behind the shoulders
		local endX, endForward = x + bx * half, forward + bf * half
		T.ok(endX - radius >= HEAD, name .. ": the upper end of the dumbbell is clear of the head")
		T.ok(endForward > 0, name .. ": the upper end stays in front of the shoulder line")
	end
	T.eq(Logic.CurlYaw(ARM_X, UPPER, FORE, 0.34, 0.96), curl.MinYaw, "a small dumbbell keeps the arms beside the body")
	T.ok(
		Logic.CurlYaw(ARM_X, UPPER, FORE, 1.23, 1.75) > Logic.CurlYaw(ARM_X, UPPER, FORE, 0.83, 1.2),
		"a wider one turns them out more"
	)
	T.eq(Logic.CurlYaw(ARM_X, UPPER, FORE, 50, 2), curl.MaxYaw, "a huge model is capped")
	T.eq(Logic.CurlYaw(ARM_X, 0, 0, 0.3, 1), curl.MinYaw, "no arm to speak of: no NaN, the least turn")
end)

T.test("Logic.OfferCooldown / TapValid: 4-10 s between offers, a tap counts only for the live offer id", function()
	local boost = Dumbbells.Boost
	T.eq(Logic.OfferCooldown(0), boost.CooldownMin, "shortest")
	T.near(Logic.OfferCooldown(0.999999), boost.CooldownMax, 1e-4, "longest")
	T.eq(Logic.OfferCooldown(-3), boost.CooldownMin, "clamped low")
	T.eq(Logic.OfferCooldown(7), boost.CooldownMax, "clamped high")
	for i = 0, 20 do
		local seconds = Logic.OfferCooldown(i / 20)
		T.ok(seconds >= 4 and seconds <= 10, "owner plan: 4-10 s")
	end
	local id, expires = 777, 100
	T.ok(Logic.TapValid(id, expires, 777, 99), "the live offer")
	T.ok(Logic.TapValid(id, expires, 777, expires + boost.TapGraceSeconds), "inside the grace")
	T.ok(not Logic.TapValid(id, expires, 777, expires + boost.TapGraceSeconds + 0.01), "too late")
	T.ok(not Logic.TapValid(id, expires, 778, 99), "another id")
	T.ok(not Logic.TapValid(0, expires, 0, 99), "no offer: id 0 never counts")
	T.ok(not Logic.TapValid(id, expires, "777", 99), "a string id")
	T.ok(not Logic.TapValid(id, expires, nil, 99), "no id")
	T.ok(not Logic.TapValid(id, expires, 0 / 0, 99), "NaN")
	T.ok(boost.TapGraceSeconds >= 0 and boost.TapGraceSeconds <= 0.5, "small grace")
	T.ok(boost.MaxTapsPerSecond >= 2, "tap rate")
	T.ok(boost.ButtonSize >= 120, "a big button")
end)

T.test("Dumbbells.StandPop / Sounds: the pop ends at exactly the stand's size; sounds are optional names", function()
	local pop = Dumbbells.StandPop
	T.ok(pop.From > 0 and pop.From < 1 and pop.Over > 1 and pop.Over <= 1.3, "grows in with a small overshoot")
	T.ok(pop.Seconds > 0 and pop.Seconds <= 0.6, "short")
	T.near(Logic.PopScale(0), pop.From, 1e-9, "starts small")
	T.eq(Logic.PopScale(1), 1, "ends at exactly 1: the stand is never left at a wrong size")
	T.eq(Logic.PopScale(7), 1, "clamped after the end")
	T.near(Logic.PopScale(-1), pop.From, 1e-9, "clamped before the start")
	local peak = 0
	for i = 0, 100 do
		local scale = Logic.PopScale(i / 100)
		T.ok(scale >= pop.From - 1e-9 and scale <= pop.Over + 1e-9, "inside From..Over")
		peak = math.max(peak, scale)
	end
	T.near(peak, pop.Over, 0.01, "reaches the overshoot")
	local sfx = (require("../src/shared/Source/Game/AssetsIds/Sounds") :: any).SFX
	for _, name in { "Purchase", "OfferAppears", "BoostStarts" } do
		local sound = (Dumbbells.Sounds :: any)[name]
		T.ok(type(sound) == "string", "sound " .. name)
		T.ok(sound == "" or sfx[sound] ~= nil, name .. " is a known SFX name (" .. sound .. ")")
	end
end)

T.test("Logic.ShouldAnnounce: one toast per tier, the first time the cash covers it", function()
	local second, third = Dumbbells.Tiers[2], Dumbbells.Tiers[3]
	T.eq(Logic.ShouldAnnounce(second.Price - 1, 1, 1), nil, "not affordable yet")
	T.eq(Logic.ShouldAnnounce(second.Price, 1, 1), 2, "the moment the cash reaches the price")
	T.eq(Logic.ShouldAnnounce(second.Price * 5, 1, 2), nil, "already told: never again, also after a rejoin")
	T.eq(Logic.ShouldAnnounce(third.Price, 2, 2), 3, "the next tier after buying")
	T.eq(Logic.ShouldAnnounce(1e15, #Dumbbells.Tiers, 1), nil, "nothing above the last tier")
	T.eq(Logic.ShouldAnnounce(second.Price, 1, nil), 2, "an old save without the key")
	T.eq(Logic.ShouldAnnounce(second.Price, 1, 0 / 0), 2, "a broken value")
	T.eq(Logic.ShouldAnnounce("lots", 1, 1), nil, "cash of the wrong type")
	T.eq(Logic.ShouldAnnounce(1e15, 1, 1), 2, "rich: only the NEXT tier is announced, not all of them")
	T.eq((Template.Template :: any).DumbbellAnnounced, Dumbbells.StartTier, "saved default")
end)

T.test(
	"Logic.CardState / Dumbbells.Rack: every tier on the rack, green next, red when short, the rest locked",
	function()
		local count = #Dumbbells.Tiers
		for saved = 1, count do
			for index = 1, count do
				local state = Logic.CardState(index, saved, 1e300)
				local want = if index < saved
					then "Owned"
					elseif index == saved then "Current"
					elseif index == saved + 1 then "Buy"
					else "Locked"
				T.eq(state, want, `tier {index} for a player at {saved}`)
			end
		end
		local nextTier = Dumbbells.Tiers[4]
		T.eq(Logic.CardState(4, 3, nextTier.Price), "Buy", "exact cash buys")
		T.eq(Logic.CardState(4, 3, nextTier.Price - 1), "Short", "one short: red")
		T.eq(Logic.CardState(4, 3, nil), "Buy", "cash unknown: not red")
		T.eq(Logic.CardState(4, 3, 0 / 0), "Buy", "NaN cash: not red")
		T.eq(Logic.CardState(5, 3, 1e300), "Locked", "two ahead stays locked however rich")
		T.eq(Logic.CardState(1, nil, 0), "Current", "no saved tier = the start tier")
		T.eq(Logic.CardState(count, 999, 0), "Current", "a broken saved tier is clamped")
		-- the button of every card agrees with the sale the server makes (Logic.CanBuy)
		for saved = 1, count - 1 do
			local price = Dumbbells.Tiers[saved + 1].Price
			T.eq(
				Logic.CardState(saved + 1, saved, price) == "Buy",
				(Logic.CanBuy(price, saved, saved + 1)),
				`buy {saved + 1}`
			)
			T.eq(
				Logic.CardState(saved + 1, saved, price - 1) == "Short",
				select(2, Logic.CanBuy(price - 1, saved, saved + 1)) == "NotEnoughCash",
				`short {saved + 1}`
			)
		end
		local rack = Dumbbells.Rack
		T.ok(#rack.Window > 0 and #rack.Remote > 0 and rack.Remote ~= "BuyDumbbells", "own window and remote")
		T.ok(rack.CardWidth * 3 + rack.CardGap * 2 <= rack.Width, "at least three cards in view")
		T.ok(rack.PollSeconds > 0 and rack.PollSeconds <= 0.5, "bounded, responsive poll")
		for _, key in { "NeedText", "LockedText", "Bought", "GainText", "TierText" } do
			T.ok(string.find((rack :: any)[key], "%", 1, true) ~= nil, key .. " has its number")
		end
	end
)

T.test("Logic.LockedFirst: a locked rack card asks for the player's NEXT tier, not the tier before the card", function()
	for saved = 1, #Dumbbells.Tiers - 1 do
		local first = Logic.LockedFirst(saved)
		T.eq(first and first.Id, Dumbbells.Tiers[saved + 1].Id, `saved {saved}: buy tier {saved + 1} first`)
		for card = saved + 2, #Dumbbells.Tiers do
			T.eq(Logic.CardState(card, saved, 1e300), "Locked", `saved {saved}: card {card} locked`)
		end
	end
	T.eq(Logic.LockedFirst(#Dumbbells.Tiers), nil, "nothing after the last tier")
	T.eq(Logic.LockedFirst("junk") and Logic.LockedFirst("junk").Id, Dumbbells.Tiers[2].Id, "junk = the start tier")
end)

T.test("Logic.CapState / CapText / HudLevel: the dumbbell's MaxLevel on the rack card and the level bar", function()
	local moon = Dumbbells.Index.Moon
	local cap = Dumbbells.Tiers[moon].MaxLevel :: number
	local below, at = TrainLevel.PowerFor(cap - 5), TrainLevel.PowerFor(cap)
	local c, maxed, level = Logic.CapState(moon, below)
	T.eq(c, cap, "Moon's cap")
	T.eq(maxed, false, "below the cap")
	T.eq(level, cap - 5, "the training level")
	T.eq(select(2, Logic.CapState(moon, at)), true, "at the cap = maxed")
	T.eq(Logic.CapText(moon, below), string.format(Dumbbells.Cap.RackText, moon, cap), "rack: up to Lv N")
	T.eq(Logic.CapText(moon, at), string.format(Dumbbells.Cap.RackMaxed, moon), "rack: MAXED")
	T.eq(select(2, Logic.CapText(moon, at)), true, "rack: maxed flag")
	local top = #Dumbbells.Tiers
	T.eq(Logic.CapText(top, 1e30), string.format(Dumbbells.Cap.RackNoCap, top), "the last tier has no max")
	T.eq(Logic.HudLevel(moon, below), `Level {cap - 5} / {cap}`, "bar: level / cap")
	T.eq(Logic.HudLevel(moon, at), `Level {cap} MAX`, "bar: MAX")
	T.eq(Logic.HudLevel(top, 0), "Level 1", "bar: plain on the last tier")
	T.eq(Logic.HudLevel(nil, 0), `Level 1 / {Dumbbells.Tiers[1].MaxLevel}`, "no tier attribute yet: the start tier")
	T.ok(#Logic.CapText(23, 0) <= 24, "short enough for the card")
end)
