--!strict
-- Shared pure helpers: Weighted, Receipts, RateLimit, Day, Format, and the saved-data template.
local T = require("./T")
local Weighted = require("../src/shared/Logic/Weighted")
local Receipts = require("../src/shared/Logic/Receipts")
local RateLimit = require("../src/shared/Logic/RateLimit")
local Day = require("../src/shared/Logic/Day")
local Format = require("../src/shared/Logic/Format")
local Template = require("../src/shared/Features/Services/DataService/Template")
local Treats = require("../src/shared/Config/Treats")
local Treadmills = require("../src/shared/Config/Treadmills")

local function sequence(values: { number }): () -> number
	local i = 0
	return function()
		i += 1
		return values[i]
	end
end

T.test("Weighted.Pick follows cumulative weights and skips zero weights", function()
	local entries = { { Value = "a", Weight = 1 }, { Value = "z", Weight = 0 }, { Value = "b", Weight = 3 } }
	T.eq(Weighted.Pick(entries, sequence({ 0 })), "a", "0")
	T.eq(Weighted.Pick(entries, sequence({ 0.24 })), "a", "0.24")
	T.eq(Weighted.Pick(entries, sequence({ 0.25 })), "b", "0.25")
	T.eq(Weighted.Pick(entries, sequence({ 0.9999999 })), "b", "top")
	T.throws(function()
		Weighted.Pick({ { Value = "x", Weight = 0 } }, sequence({ 0.5 }))
	end, "all zero")
end)

T.test("Weighted.Normalize sums to 1 and keeps order", function()
	local out = Weighted.Normalize({ { Value = 1, Weight = 2 }, { Value = 2, Weight = 6 } })
	T.near(out[1].Weight, 0.25, 1e-12, "first")
	T.near(out[2].Weight, 0.75, 1e-12, "second")
	T.eq(out[2].Value, 2, "order")
end)

T.test("Weighted.Pick distribution is close to the weights (seeded)", function()
	math.randomseed(7)
	local counts = { a = 0, b = 0 }
	local entries = { { Value = "a", Weight = 0.2 }, { Value = "b", Weight = 0.8 } }
	for _ = 1, 20000 do
		local v = Weighted.Pick(entries, math.random)
		counts[v] += 1
	end
	T.near(counts.a / 20000, 0.2, 0.02, "share of a")
end)

T.test("Receipts: an id is granted once, history stays bounded", function()
	local history = {}
	T.ok(Receipts.Record(history, "p1", 3), "first grant")
	T.ok(not Receipts.Record(history, "p1", 3), "second grant refused")
	Receipts.Record(history, "p2", 3)
	Receipts.Record(history, "p3", 3)
	Receipts.Record(history, "p4", 3)
	T.eq(#history, 3, "bounded")
	T.ok(not Receipts.Seen(history, "p1"), "oldest dropped")
	T.ok(Receipts.Seen(history, "p4"), "newest kept")
end)

T.test("RateLimit: caps per window and resets", function()
	local limit = RateLimit.new(2, 1)
	T.ok(limit:Allow(10), "1")
	T.ok(limit:Allow(10.1), "2")
	T.ok(not limit:Allow(10.5), "3 blocked")
	T.ok(limit:Allow(11.01), "next window")
end)

T.test("Day: index and streak rules", function()
	T.eq(Day.Index(0), 0, "epoch")
	T.eq(Day.Index(86400 * 3 + 5), 3, "day 3")
	local s, ok = Day.NextStreak(9, 4, 10)
	T.ok(ok and s == 5, "next day grows")
	s, ok = Day.NextStreak(10, 5, 10)
	T.ok(not ok and s == 5, "same day refused")
	s, ok = Day.NextStreak(7, 5, 10)
	T.ok(ok and s == 1, "gap resets")
end)

T.test("Format: short numbers", function()
	T.eq(Format.Short(0), "0", "0")
	T.eq(Format.Short(999), "999", "999")
	T.eq(Format.Short(1000), "1K", "1K")
	T.eq(Format.Short(12345), "12.3K", "12.3K")
	T.eq(Format.Short(4500000), "4.5M", "4.5M")
	T.eq(Format.Short(250000), "250K", "250K")
	T.eq(Format.Cash(-1500), "$-1.5K", "negative")
end)

T.test("Data template: night keys exist with safe defaults, copies are independent", function()
	local t = Template.Template :: any
	for _, key in
		{
			"Version",
			"Cash",
			"Power",
			"Pets",
			"NextPetUid",
			"Plot",
			"HeldPet",
			"OwnedTreats",
			"EquippedTreat",
			"OwnedTreadmills",
			"BestDistance",
			"Stats",
			"LastOnline",
			"Daily",
			"ReceiptIds",
			"EggsOpened",
		}
	do
		T.ok(t[key] ~= nil, "missing key " .. key)
	end
	T.eq(t.EquippedTreat, Treats.Default, "equipped treat")
	T.ok(t.OwnedTreats[Treats.Default], "owns default treat")
	T.ok(t.OwnedTreadmills[Treadmills.Default], "owns default treadmill")
	T.eq(t.NextPetUid, 1, "uid starts at 1")
	T.ok(t.Daily.Streak == 0 and t.Daily.LastClaimDay == 0, "daily")
	local a, b = Template.New(), Template.New()
	a.Stats.Throws = 5
	T.eq(b.Stats.Throws, 0, "independent copies")
	T.eq(t.Stats.Throws, 0, "template untouched")
end)

T.test("Data template is JSON-safe (finite numbers, string map keys, no functions)", function()
	local function check(value: any, path: string)
		local kind = type(value)
		T.ok(kind ~= "function" and kind ~= "userdata", path .. " type")
		if kind == "number" then
			T.ok(value == value and value ~= math.huge and value ~= -math.huge, path .. " finite")
		elseif kind == "table" then
			for k, v in value do
				T.ok(type(k) == "string" or type(k) == "number", path .. " key")
				check(v, path .. "." .. tostring(k))
			end
		end
	end
	check(Template.Template, "Template")
end)
