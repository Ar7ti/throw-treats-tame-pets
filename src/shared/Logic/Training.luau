--!strict
-- Pure treadmill math (Config/Treadmills), used by Services/Training/Treadmill and pinned by Lune tests:
-- Training.Steps(clock, dt, stepsPerSecond, maxSteps) -> steps due now, leftover clock
-- Training.Gain(treadmillId, steps, dashing) -> power earned (x Dash.Multiplier while dashing)
-- Training.CanBuy(cash, owned, treadmillId) -> ok, reason ("Unknown" | "Owned" | "NotEnoughCash" | "Ok")
local Treadmills = require("../Config/Treadmills")

local Training = {}

function Training.Steps(clock: number, dt: number, stepsPerSecond: number, maxSteps: number): (number, number)
	local interval = 1 / stepsPerSecond
	local total = clock + math.max(0, dt)
	local steps = math.min(math.floor(total / interval), maxSteps)
	local leftover = total - steps * interval
	if steps == maxSteps then
		leftover = math.min(leftover, interval) -- bounded catch-up: drop a long stall
	end
	return steps, leftover
end

function Training.Gain(treadmillId: string, steps: number, dashing: boolean): number
	local treadmill = Treadmills.ById[treadmillId]
	if not treadmill or steps <= 0 then
		return 0
	end
	return steps * treadmill.PowerPerStep * (if dashing then Treadmills.Dash.Multiplier else 1)
end

function Training.CanBuy(cash: number, owned: { [string]: boolean }, treadmillId: string): (boolean, string)
	local treadmill = Treadmills.ById[treadmillId]
	if not treadmill then
		return false, "Unknown"
	end
	if owned[treadmillId] then
		return false, "Owned"
	end
	if cash < treadmill.Price then
		return false, "NotEnoughCash"
	end
	return true, "Ok"
end

return Training
