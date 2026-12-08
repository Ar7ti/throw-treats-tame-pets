--!strict
-- Pure rules of the fall guard (Config/FallGuard).
-- FallGuard.Below(y) -> is a root at height y under the map (rescue it)?
-- FallGuard.StandY(floorTop, rootOffset) -> the root height that stands exactly on a floor whose top is floorTop
-- FallGuard.Due(now, last) -> may this player be rescued again (cooldown)?
local Config = require("../Config/FallGuard")

local FallGuard = {}

function FallGuard.Below(y: number): boolean
	return y ~= y or y < Config.MinY
end

-- rootOffset = Humanoid.HipHeight + HumanoidRootPart.Size.Y / 2 (R15: feet to root centre)
function FallGuard.StandY(floorTop: number, rootOffset: number): number
	return floorTop + math.max(0, rootOffset)
end

function FallGuard.Due(now: number, last: number?): boolean
	return last == nil or now - last >= Config.CooldownSeconds
end

return FallGuard
