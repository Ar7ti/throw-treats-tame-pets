--!strict
-- Pet odds by zone at a few total lucks: `lune run tests/pacing/odds`. Common = ranks below Pets.LuckFromRank.
local Pets = require("../../src/shared/Config/Pets")
local ThrowMath = require("../../src/shared/Logic/ThrowMath")
local Zones = require("../../src/shared/Config/Zones")

for _, luck in { 1, 2, 4, 8, 30, 128 } do
	local line = { string.format("luck x%-4g", luck) }
	for zone in Zones.List do
		local odds = ThrowMath.Odds(zone, luck)
		local common, top, legendary = 0, 0, 0
		for rank, entry in odds do
			if rank < Pets.LuckFromRank then
				common += entry.Weight
			end
			if rank >= 7 then
				top += entry.Weight
			end
			local r = Pets.ById[entry.Value].Rarity
			if r == "Legendary" or r == "Mythic" or r == "Secret" then
				legendary += entry.Weight
			end
		end
		table.insert(
			line,
			string.format(
				"z%d common %4.1f%% r7+8 %4.1f%% leg+ %4.1f%%",
				zone,
				common * 100,
				top * 100,
				legendary * 100
			)
		)
	end
	print(table.concat(line, " | "))
end
