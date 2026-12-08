--!strict
-- Logic/GiftReveal v3 pop-out: reveal tiers, the beat timeline, the box squash, the
-- gift's drop, the pet's jump / landing bounce / signature beat and the camera framing of giant pets.
local T = require("./T")
local GiftReveal = require("../src/shared/Logic/GiftReveal")
local Throw = require("../src/shared/Config/Throw")
local Rarities = require("../src/shared/Config/Rarities")
local Pets = require("../src/shared/Config/Pets")
local PetLook = require("../src/shared/Logic/PetLook")

local Gift = (Throw :: any).Gift
local Cut = (Throw :: any).Cutscene
local O = Rarities.Order

T.test("Pop-out tiers: Common plain, Rare+ punched with rays, Mythic / Secret / Rainbow flash and aura", function()
	local plain = GiftReveal.Tier(Gift, O.Common, nil)
	T.eq(plain.Rays, 0, "a Common has no rays")
	T.eq(plain.Punch or plain.Flash or plain.Aura, false, "a Common is not punched, flashed or aura'd")
	T.eq(GiftReveal.Tier(Gift, O.Uncommon, "None").Id, plain.Id, "Uncommon = Common tier")
	for _, id in { "Rare", "Epic", "Legendary" } do
		local tier = GiftReveal.Tier(Gift, O[id], nil)
		T.ok(tier.Punch and tier.Rays > 0, `{id}: camera punch + rays`)
		T.eq(tier.Flash, false, `{id}: no flash`)
	end
	for _, id in { "Mythic", "Secret" } do
		local tier = GiftReveal.Tier(Gift, O[id], nil)
		T.ok(tier.Punch and tier.Flash and tier.Aura, `{id}: punch + flash + aura`)
	end
	local top = GiftReveal.Tier(Gift, O.Common, Gift.TopMutation)
	T.eq(top.Id, Gift.TopTier.Id, "Rainbow gets the top tier, even on a Common")
	T.ok(top.Rays >= GiftReveal.Tier(Gift, O.Secret, nil).Rays, "Rainbow has the most rays")
	local last = -1
	for rank = 1, #Rarities.List do
		local rays = GiftReveal.Tier(Gift, rank, nil).Rays
		T.ok(rays >= last and rays <= Gift.Rays.Max, `rank {rank}: rays never fewer, capped`)
		last = rays
	end
	T.ok(Gift.TopTier.Rays <= Gift.Rays.Max, "top tier rays capped")
	T.eq(GiftReveal.Tier(Gift, nil, nil).Id, plain.Id, "unknown rarity = plain")
end)

T.test("Pop-out timeline: beats in order, the extra beat only for flash tiers, ~2.5 s for a Common", function()
	for rank = 1, #Rarities.List do
		for _, mutation in { "None", Gift.TopMutation } do
			local tl = GiftReveal.Timeline(Gift, rank, mutation)
			local order = { tl.Drop, tl.Impact, tl.Shake, tl.Anticipate, tl.Beat, tl.Pop, tl.Land, tl.Done }
			for i = 2, #order do
				T.ok(order[i] >= order[i - 1], `rank {rank} {mutation}: beat {i} not before beat {i - 1}`)
			end
			local tier = GiftReveal.Tier(Gift, rank, mutation)
			local extra = tl.Pop - tl.Beat
			T.near(extra, if tier.Flash then Gift.ExtraBeat else 0, 1e-9, `rank {rank} {mutation}: extra beat`)
			local rule = GiftReveal.ShakeRule(Gift, rank, mutation)
			T.near(tl.Anticipate - tl.Shake, rule.BuildSeconds, 1e-9, "the shakes fill the build-up")
		end
	end
	local common = GiftReveal.Timeline(Gift, O.Common, nil)
	T.ok(common.Land >= 2 and common.Land <= 2.6, `Common: gift -> pet out in {common.Land} s (~2.5 s)`)
	T.ok(common.Done - common.Land >= 0.3, "the signature beat has time to play")
	local secret = GiftReveal.Timeline(Gift, O.Secret, nil)
	T.ok(secret.Land > common.Land + 1, "a Secret builds up clearly longer")
	T.ok(GiftReveal.Total(Gift, Cut.LandPause, O.Secret, nil) <= 4.5, "even a Secret is out within 4.5 s")
	-- fix round 2026-11-26: the Config comment promises "at most 4.5 s" for every rarity AND the Rainbow TopShake
	for rank = 1, #Rarities.List do
		for _, mutation in { "None", Gift.TopMutation } do
			local total = GiftReveal.Total(Gift, Cut.LandPause, rank, mutation)
			T.ok(total <= 4.5, `rank {rank} {mutation}: land -> pet out in {total} s (<= 4.5 s)`)
		end
	end
	local rainbow = GiftReveal.Total(Gift, Cut.LandPause, O.Common, Gift.TopMutation)
	T.ok(rainbow >= GiftReveal.Total(Gift, Cut.LandPause, O.Secret, nil), "Rainbow builds up the longest")
	T.eq(Gift.SkipAfter > 0 and Gift.SkipAfter < 1, true, "a tap skips soon after the gift appears")
end)

T.test("Pop-out fix round: rarer = more stars / vignette, box opaque, giant box scaled, banner numbers", function()
	local last = -1
	for rank = 1, #Rarities.List do
		local tier = GiftReveal.Tier(Gift, rank, nil)
		local stars = tier.Stars or 0
		T.ok(stars >= last, `rank {rank}: never fewer stars`)
		last = stars
		T.eq(tier.Vignette == true, tier.Rays > 0, `rank {rank}: a vignette exactly when there are rays`)
	end
	T.eq(GiftReveal.Tier(Gift, O.Common, nil).Stars, 0, "a Common has no star burst")
	T.ok(GiftReveal.Tier(Gift, O.Legendary, nil).Stars > 0, "a Legendary bursts stars")
	T.ok(Gift.Flash.Peak <= 0.5 and Gift.Flash.In + Gift.Flash.Out <= 0.3, "the pop flash is short and capped")
	T.ok(Gift.WhiteHot.FillPeak <= 0.5, "the white-hot box stays readable")
	T.ok(Gift.BurstSeconds <= 0.25 and Gift.BurstAlpha >= 0.3, "the burst is a short, see-through flash")
	T.ok(Gift.ConfettiPieces.Count > 0 and Gift.ConfettiPieces.Count <= 40, "confetti pieces, bounded")
	T.ok(Gift.Rays.Alpha <= 0.1 and Gift.Rays.BackdropAlpha < 1, "rays solid at the base with a backdrop")
	T.ok(Gift.Unfold.OpenDegrees < 90, "walls open like petals, not a flat floor mat")
	T.eq(GiftReveal.GiftScale(Gift, 4, 4.2), Gift.Scale, "a normal pet keeps the normal gift")
	local whale = GiftReveal.GiftScale(Gift, 441, 4.2)
	T.near(whale * 4.2, 441 * Gift.Giant.BoxOfHeight, 1e-6, "a giant's box is BoxOfHeight of its height")
	T.ok(Gift.Giant.PullLerp < Gift.Frame.Lerp, "giants pull back slower (one continuous move)")
	local B = Gift.Banner
	T.ok(B.SlideSeconds > 0 and B.Width >= 300 and B.Height >= 44 and B.NameHeight > B.Height, "banner sizes")
	T.ok(B.LuckyTop > B.Top and B.Special.Secret and B.Special.Mythic, "lucky row lower, special pills for the rarest")
end)

T.test("Pop-out squash keeps the volume and springs back to rest", function()
	for _, k in { -0.3, 0, 0.1, 0.3, 0.5 } do
		local xz, y = GiftReveal.Squash(k)
		T.near(xz * xz * y, 1, 1e-9, `squash {k}: volume kept`)
	end
	local xz, y = GiftReveal.Squash(0.3)
	T.ok(y < 1 and xz > 1, "a squash is lower and wider")
	T.eq(GiftReveal.SquashSpring(0, 0.3), 0, "spring starts at rest")
	T.eq(GiftReveal.SquashSpring(1, 0.3), 0, "spring ends at rest")
	T.near(GiftReveal.SquashSpring(0.2, 0.3), 0.3, 1e-9, "the dip reaches the full squash")
	T.ok(GiftReveal.SquashSpring(0.7, 0.3) < 0, "then a smaller stretch")
	T.ok(math.abs(GiftReveal.SquashSpring(0.7, 0.3)) < 0.3, "the stretch is smaller than the squash")
	T.eq(GiftReveal.DropHeight(0, Gift.Drop.From), Gift.Drop.From, "the gift starts high")
	T.eq(GiftReveal.DropHeight(1, Gift.Drop.From), 0, "and lands on the snow")
	T.ok(GiftReveal.DropHeight(0.5, 10) > 5, "it accelerates (falls slower at first)")
end)

T.test("Pop-out jump: leaves the box top small, overshoots full size, lands at scale 1 on the snow", function()
	local P = Gift.PopOut
	local h0, s0 = GiftReveal.PopOut(0, 4, P.Apex, P.StartScale, P.Overshoot, P.Share)
	T.eq(h0, 4, "starts at the box top")
	T.eq(s0, P.StartScale, "starts small")
	local h1, s1 = GiftReveal.PopOut(1, 4, P.Apex, P.StartScale, P.Overshoot, P.Share)
	T.near(h1, 0, 1e-9, "lands on the snow")
	T.near(s1, 1, 1e-9, "lands at full size")
	local _, peak = GiftReveal.PopOut(P.Share, 4, P.Apex, P.StartScale, P.Overshoot, P.Share)
	T.near(peak, P.Overshoot, 1e-9, "grows past full size")
	local hMid = GiftReveal.PopOut(0.5, 4, P.Apex, P.StartScale, P.Overshoot, P.Share)
	T.ok(hMid > 4 * 0.5, "flies an arc over the straight line")
	T.ok(P.Overshoot > 1 and P.StartScale > 0 and P.StartScale < 1, "config sane")
	T.eq(GiftReveal.LandBounce(0, 0.12), 1, "landing bounce starts at 1")
	T.eq(GiftReveal.LandBounce(1, 0.12), 1, "landing bounce ends at 1")
	T.ok(GiftReveal.LandBounce(0.2, 0.12) < 1, "squashes first")
	T.ok(GiftReveal.LandBounce(0.7, 0.12) > 1, "then overshoots")
	local hop0, turn0 = GiftReveal.Signature(0)
	local hop1, turn1 = GiftReveal.Signature(1)
	T.eq(hop0 + turn0, 0, "signature starts still")
	T.eq(hop1, 0, "signature ends on the ground")
	T.eq(turn1, 1, "signature ends facing the camera again (full turns)")
end)

T.test("Pop-out camera frames every pet, giants included, by VisibleHeight", function()
	local F = Gift.Frame
	local fov = 70
	local half = math.tan(math.rad(fov) / 2)
	T.eq(GiftReveal.FrameDistance(0.5, fov, F.Fill, F.MinStuds), F.MinStuds, "never closer than MinStuds")
	local tallest, shortest = 0, math.huge
	for _, pet in Pets.List do
		local h = PetLook.TargetHeight(pet.Id)
		tallest = math.max(tallest, h)
		shortest = math.min(shortest, h)
		local d = GiftReveal.FrameDistance(h, fov, F.Fill, F.MinStuds)
		-- the pet's height on screen as a share of the screen height at that distance
		local shown = h / (2 * d * half)
		T.ok(shown <= F.Fill + 1e-9, `{pet.Id} ({h} studs) fits the frame ({shown})`)
		if d > F.MinStuds then
			T.near(shown, F.Fill, 1e-6, `{pet.Id} fills {F.Fill} of the screen`)
		end
	end
	T.ok(tallest >= 300, `a giant pet is in the list ({tallest} studs)`)
	T.ok(GiftReveal.FrameDistance(tallest, fov, F.Fill, F.MinStuds) > 300, "a giant gets a far shot")
	T.ok(
		GiftReveal.FrameDistance(tallest, fov, F.Fill, F.MinStuds) > GiftReveal.FrameDistance(shortest, fov, F.Fill, 0),
		"bigger pet = farther camera"
	)
end)
