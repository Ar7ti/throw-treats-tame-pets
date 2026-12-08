--!strict
-- Logic/GiftReveal + Config/Throw.Gift (v2): shakes and build-up by rarity, seam glow, rainbow hue, zoom pulse, the
-- landing bounce and the total length of the gift opening.
local T = require("./T")
local GiftReveal = require("../src/shared/Logic/GiftReveal")
local Throw = require("../src/shared/Config/Throw")
local Rarities = require("../src/shared/Config/Rarities")
local Treats = require("../src/shared/Config/Treats")

local Gift = (Throw :: any).Gift
local Cut = (Throw :: any).Cutscene

T.test("Gift shakes: 2 to 7, rarer = more shakes and a longer build-up, Rainbow always the most", function()
	local lastCount, lastBuild = 0, 0
	for rank = 1, #Rarities.List do
		local rule = GiftReveal.ShakeRule(Gift, rank, "None")
		T.eq(rule.Count >= 2 and rule.Count <= 7, true, `rank {rank} shakes {rule.Count}`)
		T.eq(rule.Count >= lastCount, true, `rank {rank} not fewer shakes than the rank below`)
		T.eq(rule.BuildSeconds >= lastBuild, true, `rank {rank} not a shorter build-up than the rank below`)
		lastCount, lastBuild = rule.Count, rule.BuildSeconds
	end
	T.eq(GiftReveal.ShakeCount(Gift, Rarities.Order.Common, "None"), 2, "Common shakes twice")
	T.eq(GiftReveal.ShakeCount(Gift, Rarities.Order.Rare, "None"), 3, "Rare shakes 3 times")
	T.eq(GiftReveal.ShakeCount(Gift, Rarities.Order.Epic, "None"), 4, "Epic shakes 4 times")
	T.eq(GiftReveal.ShakeCount(Gift, Rarities.Order.Legendary, "None"), 5, "Legendary shakes 5 times")
	T.eq(GiftReveal.ShakeCount(Gift, Rarities.Order.Mythic, "None"), 6, "Mythic shakes 6 times")
	T.eq(GiftReveal.ShakeCount(Gift, Rarities.Order.Common, Gift.TopMutation), 7, "Rainbow shakes 7 times")
	T.eq(GiftReveal.ShakeCount(Gift, nil, nil), 2, "unknown rarity = the smallest rule")
	local common = GiftReveal.ShakeRule(Gift, Rarities.Order.Common, nil).BuildSeconds
	local legendary = GiftReveal.ShakeRule(Gift, Rarities.Order.Legendary, nil).BuildSeconds
	T.eq(legendary > common, true, "a Legendary builds up longer than a Common")
end)

T.test("Gift shakes fit the build-up, do not overlap and come faster toward the pop", function()
	local rules = table.clone(Gift.Shakes)
	table.insert(rules, Gift.TopShake)
	for _, rule in rules do
		local starts = GiftReveal.ShakeStarts(rule.Count, rule.BuildSeconds, Gift.ShakeSeconds, Gift.ShakeEase)
		T.eq(#starts, rule.Count, "one start per shake")
		T.eq(starts[1], 0, "the first shake starts at once")
		local last = starts[#starts] + Gift.ShakeSeconds
		T.eq(math.abs(last - rule.BuildSeconds) < 1e-9, true, "the last shake ends with the build-up")
		for i, s in starts do
			if i > 1 then
				T.eq(s - starts[i - 1] >= Gift.ShakeSeconds, true, `{rule.Count} shakes: shake {i} after {i - 1}`)
			end
			if i > 2 then
				T.eq(s - starts[i - 1] <= starts[i - 1] - starts[i - 2] + 1e-9, true, `gap {i} not longer`)
			end
		end
	end
	T.eq(GiftReveal.ShakeStarts(1, 1, 0.3)[1], 0.7, "a single shake ends at the window's end")
end)

T.test("Gift shake tilt dies out and grows shake by shake; the hop stays on the ground outside", function()
	local seconds, degrees, wobbles = Gift.ShakeSeconds, Gift.ShakeDegrees, Gift.ShakeWobbles
	T.eq(GiftReveal.ShakeTilt(0, seconds, degrees, wobbles), 0, "0 at the start")
	T.eq(GiftReveal.ShakeTilt(seconds, seconds, degrees, wobbles), 0, "0 at the end")
	T.eq(GiftReveal.ShakeTilt(-1, seconds, degrees, wobbles), 0, "0 before")
	local peak = 0
	for i = 1, 99 do
		peak = math.max(peak, math.abs(GiftReveal.ShakeTilt(seconds * i / 100, seconds, degrees, wobbles)))
	end
	T.eq(peak > degrees * 0.5 and peak <= degrees, true, `peak {peak}`)
	T.eq(GiftReveal.ShakeDegrees(1, 3, 16, 0.5), 8, "first shake softest")
	T.eq(GiftReveal.ShakeDegrees(3, 3, 16, 0.5), 16, "last shake strongest")
	T.eq(GiftReveal.ShakeDegrees(1, 1, 16, 0.5), 16, "a single shake is full")
	T.eq(GiftReveal.ShakeHop(0, 0.3, 1), 0, "hop starts on the ground")
	T.eq(GiftReveal.ShakeHop(0.3, 0.3, 1), 0, "hop ends on the ground")
	T.eq(math.abs(GiftReveal.ShakeHop(0.15, 0.3, 1) - 1) < 1e-9, true, "hop top")
end)

T.test("Gift seam glow steps up shake by shake to full", function()
	local starts = GiftReveal.ShakeStarts(4, 1.8, Gift.ShakeSeconds, Gift.ShakeEase)
	T.eq(GiftReveal.GlowLevel(-0.1, starts, Gift.ShakeSeconds), 0, "dark before the first shake")
	T.eq(GiftReveal.GlowLevel(1.8, starts, Gift.ShakeSeconds), 1, "full when the last shake ends")
	local last = 0
	for i = 0, 36 do
		local level = GiftReveal.GlowLevel(i * 0.05, starts, Gift.ShakeSeconds)
		T.eq(level >= last - 1e-9 and level <= 1, true, `never dims (t {i * 0.05})`)
		last = level
	end
	T.eq(GiftReveal.GlowLevel(1, {}, 0.3), 0, "no shakes = no glow")
end)

T.test("Gift glow colours: rarity colours from Config, Rainbow cycles", function()
	local colors = Gift.Glow.Colors
	for _, rarity in Rarities.List do
		T.eq(type(colors[rarity.Id]), "string", `glow colour for {rarity.Id}`)
		T.eq(GiftReveal.GlowColor(Gift, rarity.Id, "None", "#000000"), colors[rarity.Id], rarity.Id)
	end
	T.eq(GiftReveal.GlowColor(Gift, "Common", Gift.TopMutation, "#000000"), "Rainbow", "Rainbow mutation")
	T.eq(GiftReveal.GlowColor(Gift, "Nope", nil, "#123456"), "#123456", "unknown rarity = fallback")
	T.eq(GiftReveal.Hue(0, 1.1), 0, "hue starts at 0")
	T.eq(math.abs(GiftReveal.Hue(0.55, 1.1) - 0.5) < 1e-9, true, "half a turn")
	T.eq(GiftReveal.Hue(2.2, 1.1) < 1e-9, true, "wraps every cycle")
end)

T.test("Gift zoom pulse returns to the FOV it started from", function()
	T.eq(GiftReveal.FovPulse(0, 7), -0, "starts at 0")
	T.eq(math.abs(GiftReveal.FovPulse(1, 7)) < 1e-9, true, "ends at 0")
	T.eq(math.abs(GiftReveal.FovPulse(0.5, 7) + 7) < 1e-9, true, "zoomed in at the middle")
	T.eq(GiftReveal.FovPulse(2, 7), GiftReveal.FovPulse(1, 7), "clamped")
end)

T.test("Gift bounce and arc start and end on the ground", function()
	T.eq(GiftReveal.Bounce(0, 2), 0, "bounce starts on the ground")
	T.eq(GiftReveal.Bounce(1, 2), 0, "bounce ends on the ground")
	T.eq(math.abs(GiftReveal.Bounce(0.325, 2) - 2) < 1e-9, true, "first hop peak")
	T.eq(GiftReveal.Bounce(0.825, 2) < 1, true, "second hop smaller")
	T.eq(GiftReveal.Arc(0, 5), 0, "arc start")
	T.eq(GiftReveal.Arc(1, 5), 0, "arc end")
	T.eq(GiftReveal.Arc(0.5, 5), 5, "arc top")
end)

T.test("Gift escalation: Epic < Legendary < Mythic < Rainbow in shakes, build-up, beams and sparks", function()
	local chain = {
		GiftReveal.ShakeRule(Gift, Rarities.Order.Epic, nil),
		GiftReveal.ShakeRule(Gift, Rarities.Order.Legendary, nil),
		GiftReveal.ShakeRule(Gift, Rarities.Order.Mythic, nil),
		GiftReveal.ShakeRule(Gift, Rarities.Order.Common, Gift.TopMutation),
	}
	for i = 2, #chain do
		local a, b = chain[i - 1], chain[i]
		T.ok(b.Count > a.Count, `step {i}: more shakes`)
		T.ok(b.BuildSeconds > a.BuildSeconds, `step {i}: longer build-up`)
		T.ok((b.Beams or 0) > (a.Beams or 0), `step {i}: more light beams`)
		T.ok((b.Sparks or 0) > (a.Sparks or 0), `step {i}: more sparks`)
	end
	local lastBeams, lastSparks = -1, -1
	for rank = 1, #Rarities.List do
		local rule = GiftReveal.ShakeRule(Gift, rank, nil)
		T.ok((rule.Beams or 0) >= lastBeams and (rule.Sparks or 0) >= lastSparks, `rank {rank}: never less`)
		T.ok((rule.Beams or 0) <= Gift.Beams.Max and (rule.Sparks or 0) <= Gift.Sparks.MaxRate, `rank {rank}: capped`)
		lastBeams, lastSparks = rule.Beams or 0, rule.Sparks or 0
	end
	T.ok((Gift.TopShake.Beams or 0) <= Gift.Beams.Max and Gift.TopShake.Sparks <= Gift.Sparks.MaxRate, "Rainbow capped")
	T.eq(GiftReveal.ShakeRule(Gift, Rarities.Order.Common, nil).Beams, 0, "a Common has no beams")
end)

T.test("Gift variants: commons get every variant by the roll, rarer pets always the rare one", function()
	local seen = {}
	for i = 0, 99 do
		local v = GiftReveal.PickVariant(Gift, Rarities.Order.Common, nil, i / 100)
		seen[v.Id] = true
	end
	T.eq(#Gift.Variants >= 2 and #Gift.Variants <= 3, true, "2-3 common variants")
	for _, v in Gift.Variants do
		T.ok(seen[v.Id], `Common can get {v.Id}`)
	end
	T.eq(GiftReveal.PickVariant(Gift, 1, nil, 1).Id, Gift.Variants[#Gift.Variants].Id, "roll 1 is clamped")
	T.eq(GiftReveal.PickVariant(Gift, 1, nil, -3).Id, Gift.Variants[1].Id, "negative roll is clamped")
	T.eq(
		GiftReveal.PickVariant(Gift, 1, nil, 0.5).Id,
		GiftReveal.PickVariant(Gift, 1, nil, 0.5).Id,
		"same roll, same pick"
	)
	for rank = Gift.VariantsBelowRank, #Rarities.List do
		T.eq(GiftReveal.PickVariant(Gift, rank, nil, 0.1).Id, Gift.RareVariant.Id, `rank {rank}: rare variant`)
	end
	T.eq(GiftReveal.PickVariant(Gift, 1, Gift.TopMutation, 0.1).Id, Gift.RareVariant.Id, "Rainbow: rare variant")
end)

T.test("Gift celebration: new pets, Legendary+ and Rainbow; camera shake dies out", function()
	T.eq(GiftReveal.Celebrate(Gift, Rarities.Order.Common, nil, false), false, "an old Common is not celebrated")
	T.eq(GiftReveal.Celebrate(Gift, Rarities.Order.Common, nil, true), true, "a new Common is")
	T.eq(GiftReveal.Celebrate(Gift, Rarities.Order.Legendary, nil, false), true, "a Legendary is")
	T.eq(GiftReveal.Celebrate(Gift, Rarities.Order.Rare, Gift.TopMutation, nil), true, "a Rainbow is")
	local c = Gift.Celebrate
	local x0, y0 = GiftReveal.CameraShake(0, c.ShakeSeconds, c.ShakeStuds, c.ShakeHz)
	local x1, y1 = GiftReveal.CameraShake(c.ShakeSeconds, c.ShakeSeconds, c.ShakeStuds, c.ShakeHz)
	T.eq(x0 == 0 and y0 == 0 and x1 == 0 and y1 == 0, true, "no offset at both ends")
	for i = 1, 49 do
		local x, y = GiftReveal.CameraShake(c.ShakeSeconds * i / 50, c.ShakeSeconds, c.ShakeStuds, c.ShakeHz)
		T.ok(math.abs(x) <= c.ShakeStuds and math.abs(y) <= c.ShakeStuds, "within ShakeStuds")
	end
end)

T.test("Landing effect grows with the treat grade and stays capped", function()
	local L = Gift.Landing
	local last = GiftReveal.LandingFx(L, 1)
	T.eq(last.Big, false, "grade 1 is not big")
	for grade = 2, L.MaxGrade do
		local fx = GiftReveal.LandingFx(L, grade)
		T.ok(fx.Snow >= last.Snow and fx.Sparkles > last.Sparkles and fx.Ring > last.Ring, `grade {grade} bigger`)
		T.ok(fx.Bounce > last.Bounce and fx.Puffs >= last.Puffs and fx.PuffRadius > last.PuffRadius, `grade {grade}`)
		T.ok(fx.Snow <= L.MaxParticles and fx.Sparkles <= L.MaxParticles and fx.Puffs <= L.MaxParticles, "capped")
		last = fx
	end
	T.eq(last.Big, true, "the top grade is big")
	T.eq(GiftReveal.LandingFx(L, nil).Grade, 1, "no grade = 1")
	T.eq(GiftReveal.LandingFx(L, 99).Grade, L.MaxGrade, "clamped to MaxGrade")
	T.eq(GiftReveal.LandingFx(L, 1).Bounce, Gift.BounceStuds, "grade 1 bounce = the default hop")
	local maxGrade = 0
	for _, treat in Treats.List do
		maxGrade = math.max(maxGrade, treat.Grade)
	end
	T.eq(maxGrade, L.MaxGrade, "MaxGrade = the top treat grade")
end)
