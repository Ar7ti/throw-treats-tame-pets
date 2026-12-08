--!strict
-- Training progress as Level + XP, shared by the server, the HUD and
-- the Lune tests.
-- The saved `Power` stays the only source of truth: every rep adds the tier's `PowerPerRep` to it, as
-- before, so nobody's save changes, nothing is migrated and the throw (Logic/ThrowMath, exact fractional throw
-- level) flies exactly as far as before. Everything below is how that number is SHOWN:
-- * XP = Power x Config/Dumbbells.Progress.XpPerPower (a rep shows "+20 XP" instead of "+2").
-- * Exact Throw Power = Throw.Distance.StudsPerLevel x the throw level: the studs a normal throw gains
-- (30 + it). Level k starts at Start(k) studs: Start(1) = StudsPerLevel, then each level adds
-- max(MinStuds, FirstStuds x StepDecay^(k-1)) studs (Config/Dumbbells.Progress), so levels get a little finer
-- as they get more expensive and each still needs more XP than the last.
-- * The HUD's Throw Power is floor(Start(level)): whole studs, never more than the throw gives.
-- TrainLevel.Of(power) -> level, a whole number >= 1
-- TrainLevel.PowerFor(level) -> the saved Power at which `level` starts (inverse of Of)
-- TrainLevel.Progress(power) -> level, XP into this level, XP this level needs in all (XP units)
-- TrainLevel.ThrowPower(power) -> the HUD's Throw Power (whole studs)
-- TrainLevel.Gained(before, after) -> levels gained, Throw Power gained (0, 0 when the level did not change)
-- TrainLevel.Xp(power) -> XP shown for an amount of Power
local Dumbbells = require("../Config/Dumbbells")
local Throw = require("../Config/Throw")
local ThrowMath = require("./ThrowMath")

local TrainLevel = {}

local EPSILON = 1e-9 -- Of(PowerFor(n)) may come out a hair under n
local MAX_LEVEL = 1e6 -- a corrupt huge Power still gives a finite level

local function clean(power: any): number
	if type(power) ~= "number" or power ~= power or power < 0 then
		return 0
	end
	return math.min(power, 1e300)
end

-- Starts of the shrinking levels (Start[k], k = 1 .. while the step is above MinStuds), built once; after them every
-- level is MinStuds wide.
local progress = Dumbbells.Progress
local starts = { Throw.Distance.StudsPerLevel }
while progress.FirstStuds * progress.StepDecay ^ (#starts - 1) > progress.MinStuds and #starts < 100000 do
	local k = #starts
	starts[k + 1] = starts[k] + progress.FirstStuds * progress.StepDecay ^ (k - 1)
end
local lastShrinking = #starts

local function start(level: number): number
	if level <= lastShrinking then
		return starts[level]
	end
	return starts[lastShrinking] + (level - lastShrinking) * progress.MinStuds
end

local function levelAt(studs: number): number
	local top = starts[lastShrinking]
	if studs >= top then
		return lastShrinking + math.floor((studs - top) / progress.MinStuds + EPSILON)
	end
	local low, high = 1, lastShrinking -- starts[low] <= studs + EPSILON < starts[high]
	while high - low > 1 do
		local middle = (low + high) // 2
		if starts[middle] <= studs + EPSILON then
			low = middle
		else
			high = middle
		end
	end
	return low
end

function TrainLevel.Of(power: any): number
	local studs = Throw.Distance.StudsPerLevel * ThrowMath.Level(clean(power))
	return math.clamp(levelAt(studs), 1, MAX_LEVEL)
end

function TrainLevel.PowerFor(level: number): number
	return ThrowMath.PowerFor(start(math.max(1, level)) / Throw.Distance.StudsPerLevel)
end

function TrainLevel.Progress(power: any): (number, number, number)
	local xp = clean(power)
	local level = TrainLevel.Of(xp)
	local from, to = TrainLevel.PowerFor(level), TrainLevel.PowerFor(level + 1)
	local need = math.max(to - from, 1e-9)
	return level, TrainLevel.Xp(math.clamp(xp - from, 0, need)), TrainLevel.Xp(need)
end

local function shown(level: number): number
	return math.floor(start(level) + EPSILON)
end

function TrainLevel.ThrowPower(power: any): number
	return shown(TrainLevel.Of(power))
end

function TrainLevel.Gained(before: any, after: any): (number, number)
	local from, to = TrainLevel.Of(before), TrainLevel.Of(after)
	if to <= from then
		return 0, 0
	end
	return to - from, shown(to) - shown(from)
end

function TrainLevel.Xp(power: number): number
	return Dumbbells.Xp(power)
end

return TrainLevel
