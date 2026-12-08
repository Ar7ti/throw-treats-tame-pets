--!strict
-- Cash never grows past Config/Income.MaxCash (2^53 - 1: the last whole number a double holds exactly). Above it a
-- sum rounds (5.8e16 + 1 = 5.8e16) and every price ends far below it ($9Qa is the most expensive item), so the cap
-- only stops the counter running away. A balance already above the cap (old saves, 2026-11-27: the owner's $58.1Qa)
-- is kept as it is: income does not raise it, spending lowers it, nothing is ever taken.
-- CashCap.Add(balance, amount) -> the new balance (amount <= 0 just adds: refunds / costs are not capped)
local Income = require("../Config/Income")

local CashCap = {}

function CashCap.Add(balance: number, amount: number): number
	if amount <= 0 then
		return balance + amount
	end
	local max = Income.MaxCash
	if balance >= max then
		return balance
	end
	return math.min(balance + amount, max)
end

return CashCap
