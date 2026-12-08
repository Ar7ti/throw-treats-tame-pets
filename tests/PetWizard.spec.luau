--!strict
-- Frosty the Pet Wizard: fusion rules (Logic/Fusion + Config/Fusion), pet levels (Logic/PetLevel +
-- Config/PetLevels), the level inside THE $/s of a pet (Logic/EggIncome / PetEconomy), the fusion-only Shiny
-- mutation staying out of every roll table, and old saves without Level loading as Lv 1.
local T = require("./T")
local EggIncome = require("../src/shared/Logic/EggIncome")
local Fusion = require("../src/shared/Logic/Fusion")
local FusionConfig = require("../src/shared/Config/Fusion")
local Mutation = require("../src/shared/Logic/Mutation")
local Mutations = require("../src/shared/Config/Mutations")
local PetEconomy = require("../src/shared/Logic/PetEconomy")
local PetLevel = require("../src/shared/Logic/PetLevel")
local PetLevels = require("../src/shared/Config/PetLevels")
local PetTags = require("../src/shared/Logic/PetTags")
local Pets = require("../src/shared/Config/Pets")
local Template = require("../src/shared/Features/Services/DataService/Template")
local Wizard = require("../src/shared/Config/PetWizard")

local PET = Pets.List[1].Id
local OTHER = Pets.List[2].Id

local function fixture(count: number, mutation: string?, id: string?, start: number?): { [string]: any }
	local pets = {}
	for i = 1, count do
		local uid = tostring((start or 100) + i)
		pets[uid] = { Uid = uid, Id = id or PET, Mutation = mutation or "None" }
	end
	return pets
end

local function keys(pets: { [string]: any }): { string }
	local out = {}
	for uid in pets do
		table.insert(out, uid)
	end
	table.sort(out)
	return out
end

T.test("Fusion ladder: None > Golden > Frost > Aurora > Crystal > Rainbow > Shiny, then MAX", function()
	T.eq(Fusion.Next("None"), "Golden", "None")
	T.eq(Fusion.Next(nil), "Golden", "missing = None")
	T.eq(Fusion.Next("Golden"), "Frost", "Golden")
	T.eq(Fusion.Next("Frost"), "Aurora", "Frost")
	T.eq(Fusion.Next("Aurora"), "Crystal", "Aurora")
	T.eq(Fusion.Next("Crystal"), "Rainbow", "Crystal")
	T.eq(Fusion.Next("Rainbow"), "Shiny", "Rainbow")
	T.eq(Fusion.Next("Shiny"), nil, "Shiny is the top")
	T.eq(Fusion.Next("Icy"), nil, "event mutations are not on the ladder")
	T.eq(Fusion.Next("Junk"), nil, "unknown id")
	for _, id in FusionConfig.Ladder do
		T.ok(Mutations.ById[id], id .. " is a known mutation")
	end
end)

T.test("Fusion odds: next step or a small Shiny chance; Rainbow always Shiny; rolls follow the odds", function()
	local odds = Fusion.Odds("Golden") :: any
	T.eq(#odds, 2, "two outcomes")
	T.eq(odds[1].Value, "Frost", "the next step first")
	T.near(odds[1].Weight + odds[2].Weight, 1, 1e-9, "sums to 1")
	T.eq(odds[2].Value, "Shiny", "Shiny second")
	T.near(odds[2].Weight, FusionConfig.ShinyChance, 1e-9, "Shiny chance from Config")
	T.ok(FusionConfig.ShinyChance > 0 and FusionConfig.ShinyChance <= 0.1, "a SMALL chance")
	local rainbow = Fusion.Odds("Rainbow") :: any
	T.eq(#rainbow, 1, "Rainbow: one outcome")
	T.eq(rainbow[1].Value, "Shiny", "Rainbow x5 = Shiny for sure")
	T.eq(Fusion.Odds("Shiny"), nil, "Shiny cannot fuse")
	T.eq(
		Fusion.Roll("None", function()
			return 0
		end),
		"Golden",
		"low roll = next step"
	)
	T.eq(
		Fusion.Roll("None", function()
			return 0.999999
		end),
		"Shiny",
		"top roll = Shiny"
	)
	T.eq(
		Fusion.Roll("Shiny", function()
			return 0.5
		end),
		nil,
		"nothing to roll at the top"
	)
end)

T.test("Shiny: fusion-only, pays more than Rainbow, never in a throw / snowflake / egg / event roll", function()
	local shiny = Mutations.ById.Shiny
	T.ok(shiny, "Shiny is known (saved pets load)")
	T.ok(shiny.IncomeMultiplier > Mutations.ById.Rainbow.IncomeMultiplier, "above Rainbow")
	T.eq(shiny.Label, "SHINY", "card tag")
	T.ok(shiny.Short and #shiny.Short <= 3, "short tag for narrow cards")
	for _, mutation in Mutations.List do
		T.ok(mutation.Id ~= "Shiny", "not in Mutations.List")
	end
	for _, snowflake in { false, true } do
		for _, event in { nil :: string?, "Snowfall", "Blizzard", "AuroraNight" } do
			for _, entry in Mutation.Odds(3, snowflake, event) do
				T.ok(entry.Value ~= "Shiny", "no Shiny in a roll table")
			end
		end
	end
	T.eq(EggIncome.Rate(PET, "Shiny"), Pets.List[1].IncomePerSec * shiny.IncomeMultiplier, "Shiny income")
end)

T.test("Fusion.Check: 5 identical free pets ok; wrong count, mixed, plot, unknown, top and event refused", function()
	local pets = fixture(6)
	local uids = keys(pets)
	local five = { uids[1], uids[2], uids[3], uids[4], uids[5] }
	local ok, reason, id, mutation = Fusion.Check(pets, {}, five)
	T.ok(ok, "five identical pets")
	T.eq(reason, "Ok", "reason")
	T.eq(id, PET, "pet id")
	T.eq(mutation, "None", "mutation")
	T.eq(select(2, Fusion.Check(pets, {}, { uids[1], uids[2], uids[3], uids[4] })), "NotEnough", "four")
	T.eq(select(2, Fusion.Check(pets, {}, { uids[1], uids[1], uids[2], uids[3], uids[4] })), "NotEnough", "dupes")
	T.eq(select(2, Fusion.Check(pets, {}, "junk")), "NotEnough", "junk")
	T.eq(select(2, Fusion.Check(pets, {}, { uids[1], uids[2], uids[3], uids[4], "999" })), "Unknown", "not owned")
	T.eq(select(2, Fusion.Check(pets, { ["1"] = uids[3] }, five)), "OnPlot", "a plot pet is refused")
	local mixed = table.clone(pets)
	mixed[uids[5]] = { Uid = uids[5], Id = PET, Mutation = "Golden" }
	T.eq(select(2, Fusion.Check(mixed, {}, five)), "NotSame", "other mutation")
	mixed[uids[5]] = { Uid = uids[5], Id = OTHER, Mutation = "None" }
	T.eq(select(2, Fusion.Check(mixed, {}, five)), "NotSame", "other pet")
	local shiny = fixture(5, "Shiny")
	T.eq(select(2, Fusion.Check(shiny, {}, keys(shiny))), "Max", "Shiny x5 = MAX")
	local icy = fixture(5, "Icy")
	T.eq(select(2, Fusion.Check(icy, {}, keys(icy))), "EventMutation", "event pets")
end)

T.test("Fusion groups + pick: ready groups first, plot pets counted apart, highest level kept", function()
	local pets = fixture(5)
	for uid, pet in fixture(3, "Golden", nil, 200) do
		pets[uid] = pet
	end
	for uid, pet in fixture(7, "None", OTHER, 300) do
		pets[uid] = pet
	end
	pets["302"].Level = 4
	pets["305"].Level = 2
	local groups = Fusion.Groups(pets, { ["1"] = "301", ["2"] = "303" })
	T.eq(#groups, 3, "three groups")
	T.ok(groups[1].Ready and groups[2].Ready, "two ready groups first")
	T.ok(not groups[3].Ready, "three Golden pets are not ready")
	local other = if groups[1].Id == OTHER then groups[1] else groups[2]
	T.eq(other.OnPlot, 2, "two of them on the plot")
	T.eq(#other.Uids, 5, "five free")
	T.eq(other.Uids[1], "302", "best level first")
	local picked = Fusion.Pick(other.Uids, pets) :: { string }
	T.eq(#picked, FusionConfig.Count, "five picked")
	T.eq(picked[1], "302", "the Lv 4 pet is kept")
	T.ok(table.find(picked, "305") ~= nil, "five free pets: all of them")
	T.eq(Fusion.ResultLevel(pets, picked), 4, "the result keeps Lv 4")
	T.eq(Fusion.ResultLevel(fixture(5), keys(fixture(5))), 1, "no levels = Lv 1")
	T.eq(Fusion.Pick({ "1", "2" }, pets), nil, "too few")
	-- with more than five, the spent ones are the lowest levels
	local many = fixture(8)
	many["101"].Level = 3
	many["102"].Level = 2
	local chosen = Fusion.Pick(keys(many), many) :: { string }
	T.eq(chosen[1], "101", "Lv 3 kept")
	T.ok(table.find(chosen, "102") == nil, "the Lv 2 pet is not spent while Lv 1 pets remain")
end)

T.test("Fusion fee: grows with the pet's $/s, has a floor, whole dollars", function()
	T.eq(Fusion.Fee(0), FusionConfig.FeeMin, "floor")
	T.eq(Fusion.Fee(-5), FusionConfig.FeeMin, "junk")
	T.eq(Fusion.Fee(1000), 1000 * FusionConfig.FeeSeconds, "seconds of income")
	T.ok(Fusion.Fee(1e6) > Fusion.Fee(1e3), "grows")
	T.eq(Fusion.Fee(12.34) % 1, 0, "whole")
end)

T.test("PetLevel: read clamps, multiplier, price grows per level and with the rate, MAX at Lv 10", function()
	T.eq(PetLevels.Max, 10, "Lv 10 cap")
	T.eq(PetLevel.Read(nil), 1, "missing = Lv 1 (old saves)")
	T.eq(PetLevel.Read("3"), 1, "junk")
	T.eq(PetLevel.Read(0 / 0), 1, "NaN")
	T.eq(PetLevel.Read(0), 1, "floor 1")
	T.eq(PetLevel.Read(99), PetLevels.Max, "cap")
	T.eq(PetLevel.Read(3.7), 3, "whole")
	T.eq(PetLevel.Multiplier(nil), 1, "Lv 1 = x1")
	T.near(PetLevel.Multiplier(2), 1 + PetLevels.BonusPerLevel, 1e-9, "Lv 2")
	T.near(PetLevel.Multiplier(10), 1 + 9 * PetLevels.BonusPerLevel, 1e-9, "Lv 10")
	local last = 0
	for level = 1, PetLevels.Max - 1 do
		local rate = 100 * PetLevel.Multiplier(level)
		local price = PetLevel.Price(rate, level) :: number
		T.ok(price > last, `Lv {level} -> {level + 1} costs more than the step before`)
		T.eq(price % 1, 0, "whole dollars")
		-- a level is a real sink: it pays itself back in no less than 5 minutes
		local gain = 100 * PetLevels.BonusPerLevel
		T.ok(price / gain >= 300, `Lv {level} payback >= 5 min`)
		last = price
	end
	T.eq(PetLevel.Price(1000, PetLevels.Max), nil, "MAX")
	T.eq(PetLevel.Price(0, 1), PetLevels.PriceMin, "floor")
	T.ok((PetLevel.Price(1e6, 3) :: number) > (PetLevel.Price(1e3, 3) :: number), "scales with the pet's $/s")
	local price = PetLevel.Price(500, 2) :: number
	T.eq(select(2, PetLevel.CanBuy(price, 500, 2)), "Ok", "exact cash")
	T.eq(select(2, PetLevel.CanBuy(price - 1, 500, 2)), "NotEnoughCash", "one short")
	T.eq(select(3, PetLevel.CanBuy(price - 1, 500, 2)), price, "the price it shows")
	T.eq(select(2, PetLevel.CanBuy(1e300, 500, PetLevels.Max)), "Max", "nothing past MAX")
end)

T.test("Levels inside THE $/s: EggIncome / PetEconomy / plot rate agree; no Level = unchanged", function()
	local base = Pets.List[1].IncomePerSec
	T.eq(EggIncome.Rate(PET, "None"), base, "no level = old rate")
	T.eq(EggIncome.Rate(PET, "None", nil, 1), base, "Lv 1 = old rate")
	T.near(EggIncome.Rate(PET, "Golden", nil, 5), base * 1.5 * PetLevel.Multiplier(5), 1e-6, "level x mutation")
	T.eq(PetEconomy.PetRate(PET, "Frost", nil, 3), EggIncome.Rate(PET, "Frost", nil, 3), "PetRate = EggIncome")
	local pets = {
		a = { Uid = "a", Id = PET, Mutation = "None", Level = 4 },
		b = { Uid = "b", Id = PET, Mutation = "None" },
	}
	local plot = { ["1"] = "a", ["2"] = "b" }
	T.near(PetEconomy.PlotRate(plot, pets), base * PetLevel.Multiplier(4) + base, 1e-6, "plot rate counts levels")
	T.eq(EggIncome.BestRate(pets), base, "the best (base) rate ignores levels")
	local lines = PetTags.Lines(PET, "None", 10, 3)
	T.ok(string.find(lines.Rarity, "Lv 3", 1, true) ~= nil, "the plot tag shows Lv 3")
	T.ok(string.find(PetTags.Lines(PET, "None", 10).Rarity, "Lv", 1, true) == nil, "no level, no Lv")
end)

T.test("Old saves: the Template adds no key for levels; a pet record without Level reads as Lv 1", function()
	T.eq(Template.Template.Pets and next(Template.Template.Pets), nil, "Pets starts empty")
	local old = { Uid = "1", Id = PET, Mutation = "None" }
	T.eq(PetLevel.Read((old :: any).Level), 1, "Lv 1")
	T.eq(PetEconomy.PlotRate({ ["1"] = "1" }, { ["1"] = old :: any }), Pets.List[1].IncomePerSec, "same income")
end)

T.test("Frosty config: dialogue nodes and choices resolve; buttons and distances are sane", function()
	T.ok(Wizard.Nodes[Wizard.Start], "start node")
	for name, node in Wizard.Nodes do
		T.ok(#node.Choices >= 2 and #node.Choices <= 4, name .. ": 2-4 choices")
		for _, choice in node.Choices do
			local known = choice.Id == "Fuse" or choice.Id == "Levels" or choice.Id == "Bye" or Wizard.Nodes[choice.Id]
			T.ok(known, `{name}: choice {choice.Id} leads somewhere`)
		end
	end
	T.ok(Wizard.ReachStuds >= Wizard.PromptDistance, "the server reach covers the prompt")
	T.ok(Wizard.CloseStuds > Wizard.PromptDistance, "windows close only past the prompt range")
	T.ok(Wizard.Look.ChoiceHeight >= 112, "choice buttons stay >= 44 px on phones")
	T.ok(#Wizard.Spots >= 3, "spot candidates")
end)
