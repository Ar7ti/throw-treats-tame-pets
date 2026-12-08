--!strict
-- Pure throw math (server decides with it, Lune tests pin it). Every number comes from Config:
-- ThrowMath.Level(power) throw power level (Config/Throw.Level; ECONOMY.md §3 column)
-- ThrowMath.Distance(power, meter, treatId) studs along the lane (Config/Throw formula, treat multiplier)
-- ThrowMath.ZoneAt(distance) Config/Zones entry the treat lands in
-- ThrowMath.BonusLimit(distance) how far SUPER / sky boosters may push it (Config/Throw.Bonus)
-- ThrowMath.Odds(zoneIndex, luck, treatId?) the zone's 8 pets with their chances (sum 1)
-- ThrowMath.RollPet(rng, zoneIndex, luck, treatId?) petId, rarity (pet size is per pet in Config/Pets)
-- ThrowMath.Flight(distance) flight seconds, apex height
-- ThrowMath.Arc(s, distance, apex) along, height at flight fraction s in [0, 1] (a boosted
-- flight: Logic/SkyBoost.Point)
-- ThrowMath.Pickups(rng, distance, apex, seconds, options) golden snowflakes + gifts of one flight (#96)
-- ThrowMath.FlakeLuck(caught) / GiftCash(incomeRate) / PickupRadius(kind) / SnowflakeAppearChance()
-- ThrowMath.GiftChance(eventId?) chance that a throw shows its one gift (weather event aware)
local Pets = require("../Config/Pets")
local Pickups = require("../Config/Pickups")
local Snowflakes = require("../Config/Snowflakes")
local Steer = require("../Config/Steer")
local Throw = require("../Config/Throw")
local Treats = require("../Config/Treats")
local Zones = require("../Config/Zones")
local Meter = require("./Meter")
local SkyBoost = require("./SkyBoost")
local Weighted = require("./Weighted")

local ThrowMath = {}

-- Level = 1 + ln(1 + power / LevelPower) / LevelGrowth (Config/Throw.Level).
function ThrowMath.Level(power: number): number
	local l = Throw.Level
	return 1 + math.log(1 + math.max(0, power) / l.LevelPower) / l.LevelGrowth
end

-- Power needed for a level (inverse of Level): the treadmill / pack HUD can show "next zone at ...".
function ThrowMath.PowerFor(level: number): number
	local l = Throw.Level
	return l.LevelPower * (math.exp(l.LevelGrowth * math.max(0, level - 1)) - 1)
end

function ThrowMath.Distance(power: number, meter: number, treatId: string): number
	local d = Throw.Distance
	local treat = Treats.ById[treatId] or Treats.ById[Treats.Default]
	local position = math.clamp(meter, 0, 1)
	local raw = (d.BaseDistance + d.StudsPerLevel * ThrowMath.Level(power))
		* Meter.Multiplier(position)
		* treat.DistanceMultiplier
	-- zones 7-12 (2026-11-27): the part past StretchFrom flies StretchFactor x farther (Config/Throw.Distance)
	local from = d.StretchFrom
	if from and raw > from then
		raw = from + (raw - from) * (d.StretchFactor :: number)
	end
	return math.clamp(raw, 0, d.MaxDistance)
end

-- The farthest a bonus (SUPER PERFECT, sky booster rings) may push a throw that lands at `distance` without it
-- (Config/Throw.Bonus): the end of that zone minus EdgeStuds when StayInZone, never past MaxDistance, never short of
-- the throw itself.
function ThrowMath.BonusLimit(distance: number): number
	local max = Throw.Distance.MaxDistance
	local bonus = (Throw :: any).Bonus
	if not bonus or not bonus.StayInZone then
		return max
	end
	local zone = ThrowMath.ZoneAt(distance)
	return math.max(distance, math.min(max, zone.To - bonus.EdgeStuds))
end

-- Luck from the distance flown (Config/Throw.DistanceLuck), >= 1, grows with distance, capped.
function ThrowMath.DistanceLuck(distance: number): number
	local cfg = (Throw :: any).DistanceLuck
	if not cfg then
		return 1
	end
	local d = math.max(0, distance)
	local far = cfg.FarFrom
	if far and d > far then
		return math.min(1 + far / cfg.StudsPerX + (d - far) / cfg.FarStudsPerX, cfg.Max)
	end
	return math.min(1 + d / cfg.StudsPerX, cfg.Max)
end

function ThrowMath.ZoneAt(distance: number): Zones.Zone
	for _, zone in Zones.List do
		if distance < zone.To then
			return zone
		end
	end
	return Zones.List[#Zones.List]
end

-- The zone's 8 pets by rank with Pets.RankOdds; luck multiplies the weight of ranks >= Pets.LuckFromRank, the
-- equipped treat doubles the weight of the pets whose FavouriteTreat it is (Pets.FavouriteMultiplier); then the
-- odds are normalized. Fixed rank order, so seeded rolls are deterministic.
function ThrowMath.Odds(zoneIndex: number, luck: number?, treatId: string?): { Weighted.Entry<string> }
	local pool = Pets.ByZone[zoneIndex]
	assert(pool, `ThrowMath.Odds: no zone {zoneIndex}`)
	local boost = math.max(1, luck or 1)
	local treat = if treatId then Treats.ById[treatId] else nil
	local entries: { Weighted.Entry<string> } = {}
	for rank, pet in pool do
		local weight = (Pets.RankOdds[rank] or 0) * (Pets.RarityWeight[pet.Rarity] or 1)
		if rank >= Pets.LuckFromRank then
			weight *= boost
		end
		if treat and pet.FavouriteTreat == treat.Id then
			weight *= Pets.FavouriteMultiplier
		end
		table.insert(entries, { Value = pet.Id, Weight = weight })
	end
	return ThrowMath.CapOdds(ThrowMath.CommonFloor(Weighted.Normalize(entries)))
end

-- Pets.CommonShare on normalized odds by rank: the common ranks' total share is kept on the soft floor, both groups
-- keep their inner proportions. Still sums to 1.
function ThrowMath.CommonFloor(entries: { Weighted.Entry<string> }): { Weighted.Entry<string> }
	local floor, knee = Pets.CommonShare.Floor, Pets.CommonShare.Knee
	local common = 0
	for rank, entry in entries do
		if rank < Pets.LuckFromRank then
			common += entry.Weight
		end
	end
	if common >= knee or common <= 0 or common >= 1 then
		return entries
	end
	local target = floor + common * (knee - floor) / knee
	local up, down = target / common, (1 - target) / (1 - common)
	for rank, entry in entries do
		entry.Weight *= if rank < Pets.LuckFromRank then up else down
	end
	return entries
end

-- Pets.RankCap on normalized odds by rank (entry i = rank i): a pet above its cap is set to the cap and the rest of
-- the chance is shared by the uncapped pets in proportion to their odds, repeated until nothing is over its cap (at
-- most one round per rank). Still sums to 1.
function ThrowMath.CapOdds(entries: { Weighted.Entry<string> }): { Weighted.Entry<string> }
	local capped: { [number]: boolean } = {}
	for _ = 1, #entries do
		local fixed, free = 0, 0
		for i, entry in entries do
			if capped[i] then
				fixed += entry.Weight
			else
				free += entry.Weight
			end
		end
		local scale = if free > 0 then (1 - fixed) / free else 1
		local over = false
		for i, entry in entries do
			if not capped[i] then
				entry.Weight *= scale
				local cap = Pets.RankCap[i]
				if cap and entry.Weight > cap + 1e-12 then
					entry.Weight = cap
					capped[i] = true
					over = true
				end
			end
		end
		if not over then
			break
		end
	end
	return entries
end

function ThrowMath.RollPet(rng: () -> number, zoneIndex: number, luck: number?, treatId: string?): (string, string)
	local petId = Weighted.Pick(ThrowMath.Odds(zoneIndex, luck, treatId), rng)
	return petId, Pets.ById[petId].Rarity
end

function ThrowMath.Flight(distance: number): (number, number)
	local f = Throw.Flight
	local seconds = math.clamp(f.MinSeconds + distance * f.SecondsPerStud, f.MinSeconds, f.MaxSeconds)
	local apex = math.min(distance * f.ApexRatio, f.ApexMax)
	return seconds, apex
end

-- A parabola from (0, 0) to (distance, 0) with its top at apex.
function ThrowMath.Arc(s: number, distance: number, apex: number): (number, number)
	local t = math.clamp(s, 0, 1)
	return distance * t, 4 * apex * t * (1 - t)
end

export type Pickup = {
	Kind: "Flake" | "Gift",
	S: number, -- flight fraction where it hangs
	Along: number, -- studs along the lane from the launch point
	Height: number, -- studs above the launch point
	Lateral: number, -- studs right of the straight path (never 0 for a golden snowflake: it must be steered into)
	Assist: boolean?, -- the guaranteed first-throw flake: always caught (Logic/Steer.Caught)
}

export type PickupOptions = {
	Guaranteed: boolean?, -- first throw: one golden snowflake for sure (Config/Steer.Assist)
	Limit: number?, -- the throw's steering limit (Logic/Steer.Limit); default Config/Steer.MaxOffset
	FlakeRate: number?, -- multiplies Snowflakes.SpawnChance (weather events), default 1
	GiftChance: number?, -- chance this throw shows its one gift (ThrowMath.GiftChance), default the calm chance
	Boost: SkyBoost.Boost?, -- the throw's sky booster rings (Logic/SkyBoost.Roll): pickups hang on the boosted path
}

-- A pickup at flight time t is never further from the path than a player can steer by then (Config/Steer.Reach).
local function reach(radius: number, t: number, limit: number): number
	local r = Steer.Reach
	local studs = radius + Steer.MaxSpeed * r.ReachShare * math.max(0, t - r.ReactionSeconds)
	return math.min(studs, limit + radius)
end

-- Everything the treat can catch in one flight, sorted by S (#96). Golden snowflakes: candidates at
-- i/(PerThrow+1) of the flight window (+- Jitter; the window opens Steer.Reach.LeadSeconds after the release); each appears with SpawnChance,
-- on the path with OnPathChance, otherwise beside it at MissOffset (pulled in to what is reachable). Gifts:
-- at most ONE per throw, with options.GiftChance (Config/Pickups.Gift.ThrowChance), at one of the Gift.Slots,
-- closer to the path. `Guaranteed` (first throw) puts the
-- assisted flake of Config/Steer.Assist in place of the middle candidate. Who catches what is decided later from
-- the steering path (Logic/Steer.Caught); nothing here is "hit" yet.
function ThrowMath.Pickups(
	rng: () -> number,
	distance: number,
	apex: number,
	seconds: number,
	options: PickupOptions?
): { Pickup }
	local cfg = Snowflakes
	local gift = Pickups.Gift
	local limit = if options and options.Limit then options.Limit else Steer.MaxOffset
	local flakeRate = if options and options.FlakeRate then options.FlakeRate else 1
	local appearance = ThrowMath.SnowflakeAppearChance(flakeRate)
	local candidateChance = 1 - (1 - appearance) ^ (1 / cfg.PerThrow)
	local guaranteed = options ~= nil and options.Guaranteed == true
	-- Spots are fractions of the window [lead time, 95%] of the flight, so a short throw keeps them apart too.
	local minS = math.clamp(Steer.Reach.LeadSeconds / math.max(0.1, seconds), 0.05, 0.8)
	local function spot(fraction: number): number
		return minS + (0.95 - minS) * math.clamp(fraction, 0, 1)
	end
	local list: { Pickup } = {}
	local boost = if options then options.Boost else nil

	local function add(kind: "Flake" | "Gift", s: number, lateral: number, assist: boolean?)
		local along, height = SkyBoost.Point(s, distance, apex, boost)
		table.insert(list, { Kind = kind, S = s, Along = along, Height = height, Lateral = lateral, Assist = assist })
	end

	local middle = math.ceil(cfg.PerThrow / 2)
	for i = 1, cfg.PerThrow do
		-- the same five rolls per candidate whatever happens, so a seed gives the same throw
		local s = spot(i / (cfg.PerThrow + 1) + (rng() * 2 - 1) * cfg.Jitter)
		local appears = rng() < candidateChance
		local onPath = rng() < cfg.OnPathChance
		local side = if rng() < 0.5 then -1 else 1
		local offset = cfg.MissOffset.Min + rng() * (cfg.MissOffset.Max - cfg.MissOffset.Min)
		if guaranteed and i == middle then
			local a = Steer.Assist
			add("Flake", spot(a.S), side * math.min(a.OffsetStuds, limit), true)
		elseif appears then
			local lateral = if onPath then 0 else side * math.min(offset, reach(cfg.RadiusStuds, s * seconds, limit))
			add("Flake", s, lateral)
		end
	end
	-- One gift at most (WS1), the same five rolls whatever happens, so a seed always gives the same throw.
	local giftChance = if options and options.GiftChance then options.GiftChance else ThrowMath.GiftChance()
	local appears = rng() < giftChance
	local slot = gift.Slots[math.clamp(math.floor(rng() * #gift.Slots) + 1, 1, #gift.Slots)]
	local giftS = spot(slot + (rng() * 2 - 1) * gift.Jitter)
	local side = if rng() < 0.5 then -1 else 1
	local offset = gift.Offset.Min + rng() * (gift.Offset.Max - gift.Offset.Min)
	if appears then
		add("Gift", giftS, side * math.min(offset, reach(gift.RadiusStuds, giftS * seconds, limit)))
	end
	table.sort(list, function(a, b)
		return a.S < b.S
	end)
	return list
end

-- Chance that one throw shows its gift (Config/Pickups.Gift): ThrowChance x the running weather event's EventChance
-- (Gift Snowfall), clamped to [0, 1]. nil / "" = calm.
function ThrowMath.GiftChance(eventId: string?): number
	local gift = Pickups.Gift
	local boost = if eventId then gift.EventChance[eventId] or 1 else 1
	return math.clamp(gift.ThrowChance * boost, 0, 1)
end

function ThrowMath.PickupRadius(kind: string): number
	return if kind == "Gift" then Pickups.Gift.RadiusStuds else Snowflakes.RadiusStuds
end

-- Luck from the golden snowflakes caught in one throw: LuckMultiplier ^ min(caught, MaxStack).
function ThrowMath.FlakeLuck(caught: number): number
	return Snowflakes.LuckMultiplier ^ math.clamp(caught, 0, Snowflakes.MaxStack)
end

-- Chance that a normal (not guaranteed) throw SHOWS at least one golden snowflake (each of PerThrow candidates
-- appears independently). Whether it is caught is the player's steering; tests/Pacing.spec pins the outcome.
function ThrowMath.SnowflakeAppearChance(flakeRate: number?): number
	local base = 1 - (1 - Snowflakes.SpawnChance) ^ Snowflakes.PerThrow
	return math.clamp(base * (flakeRate or 1), 0, 1)
end

-- Cash of one gift for a player earning `incomeRate` $/s (Config/Pickups.Gift).
function ThrowMath.GiftCash(incomeRate: number): number
	local gift = Pickups.Gift
	return math.max(gift.MinCash, math.floor(math.max(0, incomeRate) * gift.IncomeSeconds))
end

-- Which mutation table a throw rolls on (Logic/Mutation.Roll's `snowflake`): the snowflake table only when a golden
-- snowflake was passed, EXCEPT on the guaranteed first throw when Snowflakes.FirstThrowNormalMutation is on (the
-- onboarding flake still gives x2 pet luck, but the first pet is not almost surely mutated).
function ThrowMath.SnowflakeMutation(flakeLuck: number, firstThrow: boolean): boolean
	if firstThrow and Snowflakes.FirstThrowGuaranteed and Snowflakes.FirstThrowNormalMutation then
		return false
	end
	return flakeLuck > 1
end

return ThrowMath
