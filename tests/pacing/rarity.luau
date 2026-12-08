--!strict
-- What a player sees in each zone: `lune run tests/pacing/rarity [runs] [minutes]`. Per zone (median over runs):
-- the share of its throws that were commons (ranks below Pets.LuckFromRank), the throws until the first pet of
-- Legendary rarity or rarer, and in how many runs that pet came before all four of the zone's commons were found.
local process = require("@lune/process")
local Pets = require("../../src/shared/Config/Pets")
local Sim = require("./Sim")
local Zones = require("../../src/shared/Config/Zones")

local runs = tonumber(process.args[1]) or 40
local minutes = tonumber(process.args[2]) or 360
local top = { Legendary = true, Mythic = true, Secret = true }

local shares: { [number]: { number } } = {}
local firsts: { [number]: { number } } = {}
local early: { [number]: number } = {}
local visited: { [number]: number } = {}
for zone in Zones.List do
	shares[zone], firsts[zone], early[zone], visited[zone] = {}, {}, 0, 0
end
for seed = 1, runs do
	local r = Sim.Run(seed, minutes * 60)
	local throws, commons, first, found, legendaryEarly = {}, {}, {}, {}, {}
	for _, roll in r.Rolls do
		local z = roll.Zone
		throws[z] = (throws[z] or 0) + 1
		local pet = Pets.ByZone[z][roll.Rank]
		if roll.Rank < Pets.LuckFromRank then
			commons[z] = (commons[z] or 0) + 1
			found[z] = found[z] or {}
			found[z][roll.Rank] = true
		end
		if top[pet.Rarity] and not first[z] then
			first[z] = throws[z]
			local all = found[z] and found[z][1] and found[z][2] and found[z][3] and found[z][4]
			legendaryEarly[z] = not all
		end
	end
	for zone in Zones.List do
		if (throws[zone] or 0) >= 20 then
			visited[zone] += 1
			table.insert(shares[zone], (commons[zone] or 0) / throws[zone])
			table.insert(firsts[zone], first[zone] or math.huge)
			if legendaryEarly[zone] then
				early[zone] += 1
			end
		end
	end
end
print(string.format("%d runs x %d min", runs, minutes))
print("zone            | runs | commons of throws | throws to 1st Legendary+ | Legendary+ before all 4 commons")
for i, zone in Zones.List do
	if visited[i] > 0 then
		local f = Sim.Median(firsts[i])
		print(
			string.format(
				"%-15s | %4d | %16.0f%% | %24s | %d%%",
				zone.Name,
				visited[i],
				Sim.Median(shares[i]) * 100,
				if f == math.huge then "none" else tostring(f),
				math.floor(early[i] / visited[i] * 100 + 0.5)
			)
		)
	end
end
