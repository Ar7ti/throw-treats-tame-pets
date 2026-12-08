--!strict
-- Steering the treat in flight (#96), pure (the client moves with it, the server judges with it, Lune tests pin it).
-- Steer.Limit(halfWidth, startLateral) max |offset| of one throw: Config MaxOffset, inside the lane
-- Steer.Step(offset, velocity, input, dt, limit) -> offset, velocity one movement step (input in [-1, 1])
-- Steer.Seek(offset, velocity, target, limit) -> input steer towards a lateral target, braking in time (the
-- first-throw assist and the pacing bots)
-- Steer.NewPath(limit, seconds) -> Path the server's (and the client's own) record of one flight
-- Steer.Accept(path, t, offset, elapsed) -> boolean add a client sample; impossible values are clamped, junk and
-- samples from the future are refused
-- Steer.OffsetAt(path, t) -> number lateral offset at flight time t (linear between samples, the last
-- offset afterwards)
-- Steer.Caught(path, pickup, radius) -> boolean the treat passes within radius of the pickup at its moment
-- Steer.LatestStart(offset, target, radius) -> seconds time needed to still reach a target from offset
local Config = require("../Config/Steer")

local Steer = {}

export type Path = {
	Limit: number,
	Seconds: number,
	T: { number },
	X: { number },
	Clamped: number, -- samples the server had to pull back (speed / offset)
	Refused: number, -- samples dropped (junk, out of order, from the future, over the cap)
}

export type Pickup = { S: number, Lateral: number, Assist: boolean? }

function Steer.Limit(halfWidth: number, startLateral: number): number
	local room = halfWidth - Config.LaneMargin - math.abs(startLateral)
	return math.clamp(room, 0, Config.MaxOffset)
end

-- Velocity moves towards input * MaxSpeed with Acceleration; the offset stops dead at the limit.
function Steer.Step(offset: number, velocity: number, input: number, dt: number, limit: number): (number, number)
	local wanted = math.clamp(input, -1, 1) * Config.MaxSpeed
	local change = Config.Acceleration * math.max(0, dt)
	local nextVelocity = if wanted > velocity
		then math.min(wanted, velocity + change)
		else math.max(wanted, velocity - change)
	local nextOffset = offset + nextVelocity * math.max(0, dt)
	if nextOffset > limit then
		return limit, 0
	elseif nextOffset < -limit then
		return -limit, 0
	end
	return nextOffset, nextVelocity
end

-- Bang-bang with a braking distance: full input towards the target, none once the treat would coast onto it.
function Steer.Seek(offset: number, velocity: number, target: number, limit: number): number
	local goal = math.clamp(target, -limit, limit)
	local delta = goal - offset
	local braking = velocity * velocity / (2 * Config.Acceleration)
	if math.abs(delta) <= 0.15 and math.abs(velocity) < 1 then
		return 0
	end
	local towards = if delta > 0 then 1 else -1
	if velocity * towards > 0 and math.abs(delta) <= braking then
		return 0
	end
	return towards
end

-- Seconds a treat at `offset` (standing still sideways) needs to come within `radius` of `target` at full steer.
function Steer.LatestStart(offset: number, target: number, radius: number): number
	local gap = math.max(0, math.abs(target - offset) - radius)
	if gap <= 0 then
		return 0
	end
	local rampSeconds = Config.MaxSpeed / Config.Acceleration
	local rampStuds = 0.5 * Config.MaxSpeed * rampSeconds
	if gap <= rampStuds then
		return math.sqrt(2 * gap / Config.Acceleration)
	end
	return rampSeconds + (gap - rampStuds) / Config.MaxSpeed
end

function Steer.NewPath(limit: number, seconds: number): Path
	return { Limit = math.max(0, limit), Seconds = math.max(0, seconds), T = { 0 }, X = { 0 }, Clamped = 0, Refused = 0 }
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

-- `elapsed` = seconds on the judge's own clock since the release (the client passes math.huge for its own record).
function Steer.Accept(path: Path, t: any, offset: any, elapsed: number): boolean
	local count = #path.T
	if not finite(t) or not finite(offset) or count >= Config.MaxSamples then
		path.Refused += 1
		return false
	end
	local lastT, lastX = path.T[count], path.X[count]
	local time: number = t
	if time <= lastT or time > path.Seconds or time > elapsed + Config.TimeTolerance then
		path.Refused += 1
		return false
	end
	local reach = Config.MaxSpeed * (time - lastT)
	local x: number = math.clamp(offset, lastX - reach, lastX + reach)
	x = math.clamp(x, -path.Limit, path.Limit)
	if math.abs(x - offset) > 1e-6 then
		path.Clamped += 1
	end
	table.insert(path.T, time)
	table.insert(path.X, x)
	return true
end

function Steer.OffsetAt(path: Path, t: number): number
	local times, xs = path.T, path.X
	local count = #times
	if t >= times[count] then
		return xs[count]
	end
	for i = count - 1, 1, -1 do
		if t >= times[i] then
			local span = times[i + 1] - times[i]
			local alpha = if span > 0 then (t - times[i]) / span else 0
			return xs[i] + (xs[i + 1] - xs[i]) * alpha
		end
	end
	return xs[1]
end

-- The pickup hangs in the plane the treat crosses at flight fraction S, at the arc's height: only the lateral
-- distance counts. An assisted pickup (the first-throw flake) is always caught.
function Steer.Caught(path: Path, pickup: Pickup, radius: number): boolean
	if pickup.Assist then
		return true
	end
	return math.abs(Steer.OffsetAt(path, pickup.S * path.Seconds) - pickup.Lateral) <= radius
end

return Steer
