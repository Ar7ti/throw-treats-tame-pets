--!strict
-- SUPER PERFECT throws (Config/Throw.Super), pure and shared by the server (decides) and the HUD (draws):
-- SuperThrow.Is(position, firstThrow?) the VALIDATED meter value is inside the SUPER band (never the client's
-- claim: the server passes Logic/Meter.Validate's result)
-- SuperThrow.Distance(distance, super, max?) the throw distance with the SUPER push (Share, at most ExtraMaxStuds)
-- SuperThrow.Luck(flakeLuck, super) flake luck x SUPER luck, sharing the golden snowflake's one x2 stack
-- SuperThrow.Half() half-width in degrees of the SUPER window on the spin ring
local Throw = require("../Config/Throw")
local Snowflakes = require("../Config/Snowflakes")

local SuperThrow = {}

function SuperThrow.Is(position: any, firstThrow: boolean?): boolean
	local cfg = Throw.Super
	if firstThrow and not cfg.FirstThrow then
		return false
	end
	return type(position) == "number" and position == position and position >= cfg.From
end

function SuperThrow.Distance(distance: number, super: boolean, maxDistance: number?): number
	if not super then
		return distance
	end
	local cfg = Throw.Super
	local d = math.max(0, distance)
	local extra = math.min(d * cfg.DistanceShare, cfg.ExtraMaxStuds)
	return math.min(d + extra, maxDistance or Throw.Distance.MaxDistance)
end

-- The golden snowflake gives x2 at most once per throw (Snowflakes.MaxStack); SUPER's x2 is the same kind of luck:
-- with a caught flake it adds nothing, without one it gives that x2. Never above the snowflake cap (or the flakes'
-- own luck, should that cap ever be raised).
function SuperThrow.Luck(flakeLuck: number, super: boolean): number
	local flakes = math.max(1, flakeLuck)
	if not super then
		return flakes
	end
	local cap = math.max(Snowflakes.LuckMultiplier ^ Snowflakes.MaxStack, flakes)
	return math.min(flakes * Throw.Super.LuckMultiplier, cap)
end

function SuperThrow.Half(): number
	return 180 * (1 - Throw.Super.From)
end

return SuperThrow
