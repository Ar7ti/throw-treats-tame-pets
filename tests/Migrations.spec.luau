--!strict
-- Saved data migrations (#79, "saves must not break, migrate old treat ids to the same index").
local T = require("./T")
local Migrations = require("../src/shared/Features/Services/DataService/Migrations")
local Template = require("../src/shared/Features/Services/DataService/Template")
local Treats = require("../src/shared/Config/Treats")
local Dumbbells = require("../src/shared/Config/Dumbbells")

local function count(map: { [string]: boolean }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

T.test("Migrations: a new profile is already at the latest version and is left alone", function()
	T.eq(Template.Template.Version, Migrations.Latest, "the template is the latest version")
	local fresh = Template.New()
	local applied = Migrations.Run(fresh)
	T.eq(#applied, 0, "nothing to do")
	T.eq(fresh.Version, Migrations.Latest, "version kept")
	T.eq(fresh.EquippedTreat, Treats.Default, "the free treat equipped")
	T.ok(fresh.OwnedTreats[Treats.Default] == true and count(fresh.OwnedTreats) == 1, "only the free treat owned")
end)

T.test("Migrations 1 -> 2: every old treat id moves to the new id of the same slot", function()
	for slot, old in Treats.Legacy do
		local save: any = { Version = 1, OwnedTreats = { Cookie = true, [old] = true }, EquippedTreat = old, Cash = 77 }
		local applied = Migrations.Run(save)
		T.eq(applied[1], 2, old .. ": the step ran")
		T.eq(save.Version, Migrations.Latest, old .. ": stamped")
		T.eq(save.EquippedTreat, Treats.List[slot].Id, old .. ": equipped moves to slot " .. slot)
		T.ok(save.OwnedTreats[Treats.List[slot].Id] == true, old .. ": owned moves to slot " .. slot)
		T.ok(save.OwnedTreats[Treats.Default] == true, old .. ": the free treat is owned")
		T.eq(save.Cash, 77, old .. ": nothing else is touched")
		T.eq(count(save.OwnedTreats), if slot == 1 then 1 else 2, old .. ": no treat appears or disappears")
	end
end)

T.test("Migrations 1 -> 2: the ids that mean another slot today are read as OLD ids", function()
	-- an old save: the first three treats bought, the third (old "CandyCane", slot 3) equipped
	local save: any = {
		Version = 1,
		OwnedTreats = { Cookie = true, Gingerbread = true, CandyCane = true },
		EquippedTreat = "CandyCane",
	}
	Migrations.Run(save)
	T.eq(save.EquippedTreat, "Banana", "old CandyCane was slot 3: Banana, not today's Candy Cane (slot 8)")
	T.ok(save.OwnedTreats.Carrot and save.OwnedTreats.Apple and save.OwnedTreats.Banana, "slots 1-3 owned")
	T.eq(save.OwnedTreats.CandyCane, nil, "today's Candy Cane (slot 8) was not bought")
	T.eq(count(save.OwnedTreats), 3, "three treats, as before")
	-- a rich old save: all twelve
	local all: any = { Version = 1, OwnedTreats = {}, EquippedTreat = "StarPudding" }
	for _, old in Treats.Legacy do
		all.OwnedTreats[old] = true
	end
	Migrations.Run(all)
	for slot = 1, #Treats.Legacy do -- the old list had twelve slots; the foods after them (task 04) are new
		local treat = Treats.List[slot]
		T.ok(all.OwnedTreats[treat.Id] == true, treat.Id .. " owned after the migration")
	end
	T.eq(count(all.OwnedTreats), 12, "twelve, no more")
	T.eq(all.EquippedTreat, "GoldenStarCookie", "the last one stays equipped")
	-- the overnight id
	local overnight: any = { Version = 1, OwnedTreats = { Cookie = true, StarGift = true }, EquippedTreat = "StarGift" }
	Migrations.Run(overnight)
	T.eq(overnight.EquippedTreat, Treats.List[7].Id, "StarGift was slot 7")
	T.ok(overnight.OwnedTreats[Treats.List[7].Id] == true, "and stays owned")
end)

T.test("Migrations: broken or partial saves end up playable; a second run changes nothing", function()
	local cases: { any } = {
		{ Version = 1 },
		{ Version = 1, OwnedTreats = {}, EquippedTreat = "Nope" },
		{ Version = 1, OwnedTreats = { Tangerine = false }, EquippedTreat = "Tangerine" },
		{ OwnedTreats = { Cookie = true }, EquippedTreat = "Cookie" }, -- no Version at all
		{ Version = 0 / 0, OwnedTreats = { Gingerbread = true }, EquippedTreat = 42 },
		{ Version = 1, OwnedTreats = "junk", EquippedTreat = nil },
	}
	for index, save in cases do
		Migrations.Run(save)
		T.eq(save.Version, Migrations.Latest, "case " .. index .. ": stamped")
		T.ok(
			type(save.OwnedTreats) == "table" and save.OwnedTreats[Treats.Default] == true,
			"case " .. index .. ": the free treat"
		)
		T.ok(save.OwnedTreats[save.EquippedTreat] == true, "case " .. index .. ": the equipped treat is owned")
		local treat = Treats.ById[save.EquippedTreat]
		T.ok(treat ~= nil and treat.Id == save.EquippedTreat, "case " .. index .. ": and is a current id")
	end
	T.eq(cases[3].OwnedTreats.Corn, nil, "a treat saved as false is not owned afterwards")
	local done: any = {
		Version = 1,
		OwnedTreats = { Cookie = true, Gingerbread = true, CandyCane = true },
		EquippedTreat = "Gingerbread",
	}
	Migrations.Run(done)
	local owned, equipped = table.clone(done.OwnedTreats), done.EquippedTreat
	T.eq(#Migrations.Run(done), 0, "a migrated save is not migrated again")
	T.eq(done.EquippedTreat, equipped, "equipped unchanged")
	for id in owned do
		T.ok(done.OwnedTreats[id] == true, id .. " still owned")
	end
	T.eq(count(done.OwnedTreats), count(owned), "nothing added")
	-- a current save that owns today's Candy Cane keeps it (it is NOT read as the old slot 3)
	local current: any = { Version = 2, OwnedTreats = { Carrot = true, CandyCane = true }, EquippedTreat = "CandyCane" }
	Migrations.Run(current)
	T.eq(current.EquippedTreat, "CandyCane", "today's Candy Cane stays")
	T.eq(current.OwnedTreats.Banana, nil, "and is not turned into a Banana")
	T.eq(#Migrations.Run(nil), 0, "nothing to migrate in nothing")
end)

T.test("Migrations 2 -> 3: a saved dumbbell tier index moves to the same tier in the longer ladder", function()
	for slot, id in Dumbbells.Legacy do
		local save: any = { Version = 2, DumbbellTier = slot, DumbbellAnnounced = slot, Cash = 5 }
		local applied = Migrations.Run(save)
		T.eq(applied[1], 3, id .. ": the step ran")
		T.eq(save.Version, Migrations.Latest, id .. ": stamped")
		T.eq(Dumbbells.Tiers[save.DumbbellTier].Id, id, id .. ": the same tier is owned")
		T.eq(save.DumbbellAnnounced, save.DumbbellTier, id .. ": announced follows")
		T.eq(save.Cash, 5, id .. ": nothing else is touched")
	end
	-- a rainbow owner keeps rainbow (index 8 -> its new index), the tiers above it are new to buy
	local rich: any = { Version = 2, DumbbellTier = 8, DumbbellAnnounced = 8 }
	Migrations.Run(rich)
	T.eq(rich.DumbbellTier, Dumbbells.Index.Rainbow, "Rainbow kept")
	T.ok(Dumbbells.Next(rich.DumbbellTier) ~= nil, "and something new above it")
	-- broken values end up playable; a Version 1 save goes through both steps
	local cases: { any } = {
		{ Version = 2, DumbbellTier = 0 / 0, DumbbellAnnounced = "x" },
		{ Version = 2, DumbbellTier = 99, DumbbellAnnounced = -4 },
		{ Version = 1, DumbbellTier = 3, DumbbellAnnounced = 2.6 },
		{ Version = 2 },
	}
	Migrations.Run(cases[1])
	T.eq(cases[1].DumbbellTier, 1, "NaN -> the start tier")
	T.eq(cases[1].DumbbellAnnounced, 1, "junk -> the start tier")
	Migrations.Run(cases[2])
	T.eq(cases[2].DumbbellTier, Dumbbells.Index.Rainbow, "past the old list -> the last old tier")
	T.eq(cases[2].DumbbellAnnounced, 1, "below the list -> the first")
	local applied = Migrations.Run(cases[3])
	T.ok(applied[1] == 2 and applied[2] == 3 and applied[3] == 4, "1 -> 2 -> 3 -> 4")
	T.eq(cases[3].DumbbellTier, Dumbbells.Index.Steel, "old tier 3 = Steel")
	T.eq(cases[3].DumbbellAnnounced, Dumbbells.Index.Ice, "2.6 -> old tier 2 = Ice")
	Migrations.Run(cases[4])
	T.eq(cases[4].DumbbellTier, nil, "a missing key stays missing (Reconcile gives the default)")
	-- a Version 3 save is not moved again (only the 3 -> 4 cap and 4 -> 5 run, and a normal save keeps its values)
	local done: any = { Version = 3, DumbbellTier = 2, DumbbellAnnounced = 3 }
	local steps = Migrations.Run(done)
	T.ok(#steps == 2 and steps[1] == 4 and steps[2] == 5, "only 3 -> 4 (and the 4 -> 5 tutorial step)")
	T.eq(done.DumbbellTier, 2, "Iron stays Iron")
	T.eq(done.DumbbellAnnounced, 3, "the next tier told stays told")
end)

T.test("Migrations 2 -> 3 -> 4: NEW EQUIPMENT still announces the tiers inserted above the player", function()
	local Logic = require("../src/shared/Logic/Dumbbells")
	-- Wood owned, Ice (old tier 2) told: Iron was inserted between them and must be announced
	local wood: any = { Version = 2, DumbbellTier = 1, DumbbellAnnounced = 2 }
	Migrations.Run(wood)
	T.eq(wood.DumbbellTier, Dumbbells.Index.Wood, "Wood kept")
	T.eq(wood.DumbbellAnnounced, Dumbbells.Index.Wood, "told capped at the owned tier")
	T.eq(Logic.ShouldAnnounce(1e18, wood.DumbbellTier, wood.DumbbellAnnounced), Dumbbells.Index.Iron, "Iron announced")
	-- every old tier with the next old tier told: the tier right above is announced unless it is that old tier
	for slot = 1, #Dumbbells.Legacy - 1 do
		local save: any = { Version = 2, DumbbellTier = slot, DumbbellAnnounced = slot + 1 }
		Migrations.Run(save)
		local nextIndex = save.DumbbellTier + 1
		local nextIsOld = Dumbbells.Tiers[nextIndex].Id == Dumbbells.Legacy[slot + 1]
		local shown = Logic.ShouldAnnounce(1e18, save.DumbbellTier, save.DumbbellAnnounced)
		T.eq(
			shown,
			if nextIsOld then nil else nextIndex,
			`old {slot}: the next tier {nextIndex} announced unless already told`
		)
		T.ok(save.DumbbellAnnounced <= save.DumbbellTier + 1, `old {slot}: told <= tier + 1`)
	end
	-- a save the old 2 -> 3 step already moved (told jumped past the inserted tiers) is repaired by 3 -> 4
	local moved: any = { Version = 3, DumbbellTier = Dumbbells.Index.Wood, DumbbellAnnounced = Dumbbells.Index.Ice }
	Migrations.Run(moved)
	T.eq(moved.DumbbellAnnounced, Dumbbells.Index.Wood, "3 -> 4: told past the next tier -> the owned tier")
	T.eq(
		Logic.ShouldAnnounce(1e18, moved.DumbbellTier, moved.DumbbellAnnounced),
		Dumbbells.Index.Iron,
		"Iron announced"
	)
	-- junk and missing keys are left alone by the cap
	local junk: any = { Version = 3, DumbbellTier = "x", DumbbellAnnounced = 99 }
	Migrations.Run(junk)
	T.eq(junk.DumbbellAnnounced, 99, "a non-number tier: not touched (Dumbbells.Get clamps it at read)")
	T.eq(junk.Version, Migrations.Latest, "stamped")
end)
