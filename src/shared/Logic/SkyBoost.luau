--!strict
-- Sky boosters (Config/SkyBoosters), pure: the server rolls them before the launch, the server's pickups and every
-- client's treat follow the same path, so the treat lands exactly where the server landed the pet.
-- SkyBoost.Roll(rng, base, apex, maxDistance?, chance?) -> Boost? (nil = no ring this throw). Always the same
-- number of rng draws (2 x MaxPerThrow), so a seed gives one throw.
-- SkyBoost.Point(s, distance, apex, boost?) -> along, height at flight fraction s (time) in [0, 1].
-- No boost = ThrowMath.Arc exactly. With rings: the base arc to
-- the first ring, then from each ring a new arc (rising Lift) aimed
-- at the next, farther landing; the flight time never changes.
-- SkyBoost.Read(value) -> Boost? (client: a payload checked field by field)
local SkyBoosters = require("../Config/SkyBoosters")

local SkyBoost = {}

export type Ring = {
	S: number, -- flight fraction (time) where it hangs
	Along: number, -- studs along the lane from the launch point at the ring
	Height: number, -- studs above the launch-to-landing line at the ring
	Aim: number, -- the landing distance after passing it
}

export type Boost = {
	Base: number, -- the unboosted distance (the flight before the first ring aims there)
	Distance: number, -- the final landing distance (= the last ring's Aim)
	Lift: number, -- studs the treat rises again after a ring
	Rings: { Ring }, -- sorted by S
}

-- Extra studs one ring adds to an unboosted throw of `base` studs.
function SkyBoost.Extra(base: number): number
	local cfg = SkyBoosters
	return math.clamp(math.max(0, base) * cfg.Share, cfg.MinStuds, cfg.MaxStuds)
end

local function arc(s: number, distance: number, apex: number): (number, number)
	return distance * s, 4 * apex * s * (1 - s)
end

function SkyBoost.Point(s: number, distance: number, apex: number, boost: Boost?): (number, number)
	local t = math.clamp(s, 0, 1)
	if not boost or #boost.Rings == 0 then
		return arc(t, distance, apex)
	end
	local ring: Ring? = nil
	for _, r in boost.Rings do
		if r.S <= t then
			ring = r
		end
	end
	if not ring then
		return arc(t, boost.Base, apex)
	end
	local u = if ring.S >= 1 then 1 else (t - ring.S) / (1 - ring.S)
	return ring.Along + (ring.Aim - ring.Along) * u, ring.Height * (1 - u) + 4 * boost.Lift * u * (1 - u)
end

function SkyBoost.Roll(rng: () -> number, base: number, apex: number, maxDistance: number?, chance: number?): Boost?
	local cfg = SkyBoosters
	local count = math.max(1, cfg.MaxPerThrow)
	-- every draw happens whatever the outcome: appear, then (extra chance, spot) per further ring
	local appears = rng() < (chance or cfg.Chance)
	local spots = { rng() }
	local extras = {}
	for i = 2, count do
		extras[i] = rng() < cfg.ExtraChance
		spots[i] = rng()
	end
	local limit = maxDistance or math.huge
	if not appears or base < cfg.MinBaseStuds or base + cfg.MinStuds > limit then
		return nil
	end
	local window = cfg.Window
	local wanted = {}
	for i = 1, count do
		if i == 1 or extras[i] then
			table.insert(wanted, window.From + (window.To - window.From) * spots[i])
		else
			break -- no further ring after a missed extra chance
		end
	end
	table.sort(wanted)
	local boost: Boost = { Base = base, Distance = base, Lift = cfg.Lift * math.max(0, apex), Rings = {} }
	local extra = SkyBoost.Extra(base)
	local last = -math.huge
	for _, s in wanted do
		if s - last >= cfg.MinGap then
			local aim = math.min(boost.Distance + extra, limit)
			if aim - boost.Distance < math.min(cfg.MinStuds, extra) then
				break -- the zone (or lane) ends: no ring that cannot push
			end
			local along, height = SkyBoost.Point(s, boost.Distance, apex, boost)
			table.insert(boost.Rings, { S = s, Along = along, Height = height, Aim = aim })
			boost.Distance = aim
			last = s
		end
	end
	return if #boost.Rings > 0 then boost else nil
end

local function number(value: any): number?
	return if type(value) == "number" and value == value and math.abs(value) < math.huge then value else nil
end

function SkyBoost.Read(value: any): Boost?
	if type(value) ~= "table" or type(value.Rings) ~= "table" then
		return nil
	end
	local base, distance, lift = number(value.Base), number(value.Distance), number(value.Lift)
	if not base or not distance or not lift then
		return nil
	end
	local rings: { Ring } = {}
	for _, ring in value.Rings do
		if type(ring) ~= "table" then
			return nil
		end
		local s, along, height, aim = number(ring.S), number(ring.Along), number(ring.Height), number(ring.Aim)
		if not s or not along or not height or not aim or s < 0 or s > 1 then
			return nil
		end
		table.insert(rings, { S = s, Along = along, Height = height, Aim = aim })
	end
	table.sort(rings, function(a, b)
		return a.S < b.S
	end)
	if #rings == 0 then
		return nil
	end
	return { Base = base, Distance = distance, Lift = lift, Rings = rings }
end

return SkyBoost
