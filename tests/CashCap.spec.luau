--!strict
-- Cash cap (2026-11-27): Logic/CashCap with Config/Income.MaxCash.
local T = require("./T")
local Income = require("../src/shared/Config/Income")
local Treats = require("../src/shared/Config/Treats")
local Dumbbells = require("../src/shared/Config/Dumbbells")
local CashCap = require("../src/shared/Logic/CashCap")

T.test("CashCap.Add: exact up to 2^53 - 1, never past it, an old balance above it is kept", function()
	local max = Income.MaxCash
	T.eq(max, 2 ^ 53 - 1, "the last exact whole number")
	T.eq(CashCap.Add(100, 50), 150, "normal income")
	T.eq(CashCap.Add(max - 10, 50), max, "stops at the cap")
	T.eq(CashCap.Add(max, 1e12), max, "at the cap")
	T.eq(CashCap.Add(5.81e16, 1e12), 5.81e16, "the owner's old $58.1Qa stays, income does not raise it")
	T.eq(CashCap.Add(5.81e16, -1e15), 5.81e16 - 1e15, "spending still lowers it")
	T.eq(CashCap.Add(500, -200), 300, "costs are not capped")
end)

T.test("CashCap: every price fits under the cap (a capped player can still buy everything)", function()
	for _, treat in Treats.List do
		T.ok(treat.Price <= Income.MaxCash, `treat {treat.Id}`)
	end
	for _, tier in Dumbbells.Tiers do
		T.ok(tier.Price <= Income.MaxCash, `dumbbell {tier.Id}`)
	end
end)
