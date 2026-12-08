--!strict
-- Logic/PetEconomy: plot income, drip carry, offline earnings, slots.
local T = require("./T")
local Income = require("../src/shared/Config/Income")
local Mutations = require("../src/shared/Config/Mutations")
local PetEconomy = require("../src/shared/Logic/PetEconomy")
local Pets = require("../src/shared/Config/Pets")
local Plot = require("../src/shared/Config/Plot")

local pets = {
	["1"] = { Uid = "1", Id = "FrostFox", Mutation = "None" },
	["2"] = { Uid = "2", Id = "ScarfPenguin", Mutation = "Rainbow" },
	["3"] = { Uid = "3", Id = "SnowHare", Mutation = "Frost" },
}

T.test("PetEconomy: plot rate = income x mutation multiplier, unknown pets/uids count 0", function()
	local fox = Pets.ById.FrostFox.IncomePerSec
	local penguin = Pets.ById.ScarfPenguin.IncomePerSec * Mutations.ById.Rainbow.IncomeMultiplier
	local hare = Pets.ById.SnowHare.IncomePerSec * Mutations.ById.Frost.IncomeMultiplier
	T.eq(PetEconomy.PlotRate({ ["1"] = "1", ["2"] = "2", ["3"] = "3" }, pets), fox + penguin + hare, "three pets")
	T.eq(PetEconomy.PlotRate({ ["1"] = "1", ["4"] = "missing" }, pets), fox, "missing uid")
	T.eq(PetEconomy.PetRate("Retired", "None"), 0, "unknown pet")
	T.eq(PetEconomy.PlotRate({}, pets), 0, "empty plot")
end)

T.test("PetEconomy: drip pays whole dollars and carries the fraction", function()
	local paid, carry = PetEconomy.Drip(1.5, 1, 0)
	T.eq(paid, 1, "first tick")
	T.near(carry, 0.5, 1e-9, "carry")
	paid, carry = PetEconomy.Drip(1.5, 1, carry)
	T.eq(paid, 2, "second tick")
	T.near(carry, 0, 1e-9, "carry spent")
end)

T.test("PetEconomy: offline = rate x min(away, cap) x multiplier; new players and short absences get 0", function()
	local now = 1_800_000_000
	T.eq(select(1, PetEconomy.Offline(10, 0, now)), 0, "new player")
	T.eq(select(1, PetEconomy.Offline(10, now - Income.OfflineMinSeconds + 1, now)), 0, "too short")
	T.eq(select(1, PetEconomy.Offline(10, now + 100, now)), 0, "clock backwards")
	local amount, counted = PetEconomy.Offline(10, now - 3600, now)
	T.eq(counted, 3600, "one hour counted")
	T.eq(amount, math.floor(10 * 3600 * Income.OfflineMultiplier), "one hour paid")
	local capped, cappedSeconds = PetEconomy.Offline(10, now - 100 * 3600, now)
	T.eq(cappedSeconds, Income.OfflineCapHours * 3600, "cap seconds")
	T.eq(capped, math.floor(10 * Income.OfflineCapHours * 3600 * Income.OfflineMultiplier), "cap amount")
end)

T.test("PetEconomy: free slot is the lowest open unlocked one; SlotOf finds a uid", function()
	T.eq(PetEconomy.FreeSlot({}), "1", "empty")
	T.eq(PetEconomy.FreeSlot({ ["1"] = "a", ["3"] = "b" }), "2", "gap")
	local full = {}
	for i = 1, Plot.StartSlots do
		full[tostring(i)] = "p" .. i
	end
	T.eq(PetEconomy.FreeSlot(full), nil, "full at StartSlots")
	T.eq(PetEconomy.FreeSlot(full, Plot.StartSlots + 1), tostring(Plot.StartSlots + 1), "more unlocked")
	T.eq(PetEconomy.SlotOf({ ["2"] = "x" }, "x"), "2", "found")
	T.eq(PetEconomy.SlotOf({ ["2"] = "x" }, "y"), nil, "absent")
end)

T.test("PetEconomy: following pets stand behind the owner in rows of 3", function()
	local x1, z1 = PetEconomy.FollowOffset(1, 4)
	local x2, z2 = PetEconomy.FollowOffset(2, 4)
	local x4, z4 = PetEconomy.FollowOffset(4, 4)
	local step = 4 + Plot.FollowSpacingStuds
	T.eq(x1, -step, "first on the left")
	T.eq(x2, 0, "second in the middle")
	T.eq(z1, Plot.FollowBehindStuds + 2, "behind by FollowBehindStuds + half size")
	T.eq(z2, z1, "same row")
	T.eq(x4, x1, "fourth starts row 2")
	T.eq(z4, z1 + step, "row 2 is one step further back")
end)
