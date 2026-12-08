--!strict
-- Logic/Hotbar: ten slots, keys 1-9 and 0, the rest in the backpack.
local T = require("./T")
local Hotbar = require("../src/shared/Logic/Hotbar")

local function pets(n: number): { [string]: any }
	local out = {}
	for i = 1, n do
		out[tostring(i)] = { Uid = tostring(i), Id = "FrostFox", Mutation = "None" }
	end
	return out
end

T.test("Hotbar: ten slots, keys 1-9 and 0", function()
	T.eq(Hotbar.Count, 10, "slots")
	T.eq(Hotbar.KeySlot("One"), 1, "1")
	T.eq(Hotbar.KeySlot("Nine"), 9, "9")
	T.eq(Hotbar.KeySlot("Zero"), 10, "0 = tenth")
	T.eq(Hotbar.KeySlot("Q"), nil, "other keys")
	T.eq(Hotbar.KeyLabel(10), "0", "tenth label")
	T.eq(Hotbar.KeyLabel(3), "3", "label")
end)

T.test(
	"Hotbar.Assign: first free slot, swap inside the bar, replace from the backpack, back to the backpack",
	function()
		local bar = { ["1"] = "a", ["3"] = "b" }
		local c = Hotbar.Assign(bar, "c", nil) :: any
		T.eq(c["2"], "c", "first free")
		local moved = Hotbar.Apply(bar, Hotbar.Assign(bar, "a", "3") :: any)
		T.eq(moved["3"], "a", "a moved to 3")
		T.eq(moved["1"], "b", "b swapped to 1")
		local replaced = Hotbar.Apply(bar, Hotbar.Assign(bar, "z", "1") :: any)
		T.eq(replaced["1"], "z", "z from the backpack")
		T.eq(Hotbar.SlotOf(replaced, "a"), nil, "a went to the backpack")
		local away = Hotbar.Apply(bar, Hotbar.Assign(bar, "b", "") :: any)
		T.eq(away["3"], nil, "b to the backpack")
		T.eq(next(Hotbar.Assign(bar, "a", "1") :: any), nil, "same slot = no change")
		T.eq(Hotbar.Assign(bar, "a", "11"), nil, "junk slot refused")
		T.eq(Hotbar.Assign(bar, "a", "0"), nil, 'slot 0 refused (the tenth is "10")')
		local full = {}
		for i = 1, 10 do
			full[tostring(i)] = "p" .. i
		end
		T.eq(Hotbar.Assign(full, "new", nil), nil, "full bar")
	end
)

T.test("Hotbar.Clean: drops sold, plotted, duplicated and junk slots", function()
	local owned = pets(3)
	local bar = { ["1"] = "1", ["2"] = "9", ["3"] = "2", ["4"] = "1", ["12"] = "3" }
	local clean = Hotbar.Apply(bar, Hotbar.Clean(bar, owned, { ["2"] = true }))
	T.eq(clean["1"], "1", "kept")
	T.eq(clean["2"], nil, "sold pet")
	T.eq(clean["3"], nil, "plotted pet")
	T.eq(clean["4"], nil, "duplicate")
	T.eq(clean["12"], nil, "junk slot")
end)

T.test("Hotbar.Seed: newest free pets fill the empty slots, never the plotted or already-barred ones", function()
	local owned = pets(14)
	local bar = { ["2"] = "5" }
	local seeded = Hotbar.Apply(bar, Hotbar.Seed(bar, owned, { ["14"] = true }))
	T.eq(seeded["1"], "13", "newest free first (14 is plotted)")
	T.eq(seeded["2"], "5", "kept")
	T.eq(seeded["3"], "12", "next")
	local count = 0
	for _ in seeded do
		count += 1
	end
	T.eq(count, 10, "bar filled")
	T.eq(next(Hotbar.Seed(seeded, owned, {})), nil, "full bar: nothing")
end)
