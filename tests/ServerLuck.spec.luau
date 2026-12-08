--!strict
-- Server Luck ladder: Config/Events.ServerLuck + Config/Products prices, Logic/ServerLuck rules,
-- and the pet odds cap (Config/Pets.RankCap in Logic/ThrowMath.Odds) that keeps x128 bounded.
local T = require("./T")
local Events = require("../src/shared/Config/Events")
local Packs = require("../src/shared/Logic/Packs")
local Pets = require("../src/shared/Config/Pets")
local Products = require("../src/shared/Config/Products")
local ServerLuck = require("../src/shared/Logic/ServerLuck")
local ThrowMath = require("../src/shared/Logic/ThrowMath")
local Zones = require("../src/shared/Config/Zones")

local SECONDS = Events.ServerLuck.Seconds

T.test("ServerLuck: x1 -> x2 -> ... -> x128, one doubling step each, owner prices, 30 min", function()
	local prices = { 49, 99, 179, 299, 499, 799, 1299 }
	T.eq(#Events.ServerLuck.Steps, 7, "7 steps")
	for i, step in Events.ServerLuck.Steps do
		T.eq(step.Level, 2 ^ i, `step {i} = x{2 ^ i}`)
		T.eq(step.ProductKey, `ServerLuck{2 ^ i}`, "key")
		local product = Products.Products[step.ProductKey]
		T.ok(product ~= nil, `{step.ProductKey} exists`)
		T.eq(product and product.Robux, prices[i], `{step.ProductKey} price`)
		T.eq(Packs.Kind(step.ProductKey), "ServerLuck", "kind")
	end
	T.eq(Products.Products.ServerLuck, nil, "the single old product is gone")
	T.eq(SECONDS, 1800, "30 minutes")
	T.eq(ServerLuck.Max(), 128, "max x128")
end)

T.test("ServerLuck: next step, card, MAX", function()
	T.eq((ServerLuck.NextStep(1) :: any).ProductKey, "ServerLuck2", "x1 -> x2")
	T.eq((ServerLuck.NextStep(8) :: any).Level, 16, "x8 -> x16")
	T.eq(ServerLuck.NextStep(128), nil, "nothing above x128")
	local card = ServerLuck.Card(4)
	T.eq(card.Now, 4, "now")
	T.eq((card.Next :: any).Level, 8, "offers x8")
	T.ok(not card.Max, "not max")
	local top = ServerLuck.Card(128)
	T.ok(top.Max and top.Next == nil, "x128: MAX, no step")
end)

T.test("ServerLuck: a purchase steps once and restarts the timer; expiry drops straight to x1", function()
	local level, ends = 1, 0
	local now = 1000
	for i, step in Events.ServerLuck.Steps do
		local newLevel, newEnds = ServerLuck.Purchase(level, ends, now, step.ProductKey)
		T.eq(newLevel, 2 ^ i, `buy {step.ProductKey}`)
		T.eq(newEnds, now + SECONDS, "timer restarts at 30 min")
		level, ends = newLevel :: number, newEnds
		now += 60
	end
	T.eq(ServerLuck.Current(level, ends, ends - 1), 128, "still x128 a second before the end")
	T.eq(ServerLuck.Current(level, ends, ends), 1, "straight back to x1, not one level down")
	T.eq(ServerLuck.Current(64, 0, 5), 1, "no timer = x1")
	T.eq(ServerLuck.Purchase(1, 0, 0, "CashPack1"), nil, "not a luck step")
end)

T.test("ServerLuck: a raced receipt is still honoured (never less than paid)", function()
	-- someone else bought x8 first: my x8 receipt advances one step from x8
	T.eq((ServerLuck.Purchase(8, 2000, 1000, "ServerLuck8")), 16, "behind -> one step up from now")
	-- the luck expired between my prompt (x4 -> x8) and my receipt: I still get the x8 I paid for
	T.eq((ServerLuck.Purchase(4, 900, 1000, "ServerLuck8")), 8, "expired -> the level paid for")
	-- at the max: stays x128, the timer restarts
	local level, ends = ServerLuck.Purchase(128, 1100, 1000, "ServerLuck128")
	T.eq(level, 128, "max stays")
	T.eq(ends, 1000 + SECONDS, "max: timer restarts")
end)

T.test("Pet odds stay bounded at x128: no rank above Pets.RankCap, odds sum to 1", function()
	for zone = 1, #Zones.List do
		for _, luck in { 1, 8, 128, 128 * 17.5 * 2 * 1.5 * 2 } do
			local sum = 0
			for rank, entry in ThrowMath.Odds(zone, luck) do
				sum += entry.Weight
				local cap = Pets.RankCap[rank]
				T.ok(cap == nil or entry.Weight <= cap + 1e-9, `zone {zone} x{luck} rank {rank} {entry.Weight}`)
			end
			T.near(sum, 1, 1e-9, `zone {zone} x{luck} sums to 1`)
		end
	end
	-- every step still helps: the top rank keeps growing up the ladder
	local last = 0
	for _, luck in { 1, 2, 4, 8, 16, 32, 64, 128 } do
		local odds = ThrowMath.Odds(1, luck)
		T.ok(odds[8].Weight > last, `x{luck} raises the rarest pet's chance`)
		last = odds[8].Weight
	end
	T.ok(last <= 0.08, "the rarest pet stays under 8% at x128")
	-- x1 is the untouched base table
	for rank, entry in ThrowMath.Odds(1, 1) do
		T.near(entry.Weight, Pets.RankOdds[rank], 1e-9, `x1 rank {rank}`)
	end
end)

T.test("Pet odds cap: a favourite-treat pet at huge luck is held at its rank cap", function()
	local entries = {
		{ Value = "a", Weight = 0.001 },
		{ Value = "b", Weight = 0.001 },
		{ Value = "c", Weight = 0.001 },
		{ Value = "d", Weight = 0.001 },
		{ Value = "e", Weight = 0.4 },
		{ Value = "f", Weight = 0.3 },
		{ Value = "g", Weight = 0.096 },
		{ Value = "h", Weight = 0.2 },
	}
	local capped = ThrowMath.CapOdds(entries)
	local sum = 0
	for rank, entry in capped do
		sum += entry.Weight
		local cap = Pets.RankCap[rank]
		T.ok(cap == nil or entry.Weight <= cap + 1e-9, `rank {rank} under its cap`)
	end
	T.near(sum, 1, 1e-9, "sums to 1")
	T.near(capped[8].Weight, Pets.RankCap[8] :: number, 1e-9, "rank 8 held at its cap")
end)

T.test("ServerLuck: the card's ODDS rows are the real throw odds now and after the next step", function()
	local rows = ServerLuck.OddsRows(4)
	T.eq(#rows, 8, "8 ranks")
	local now, after = ThrowMath.Odds(1, 4), ThrowMath.Odds(1, 8)
	for rank, row in rows do
		T.near(row.Now, now[rank].Weight, 1e-12, `rank {rank} now`)
		T.near(row.After :: number, after[rank].Weight, 1e-12, `rank {rank} after`)
	end
	T.eq(ServerLuck.OddsRows(128)[8].After, nil, "no after at the max")
end)

T.test("Soft common floor: commons >= Floor at every level, rare share rises per step", function()
	local floor = Pets.CommonShare.Floor
	for zone = 1, #Zones.List do
		local lastRare = -1
		for _, luck in { 1, 2, 4, 8, 16, 32, 64, 128, 128 * 17.5 * 6 } do
			local odds = ThrowMath.Odds(zone, luck)
			local common, sum = 0, 0
			for rank, entry in odds do
				sum += entry.Weight
				if rank < Pets.LuckFromRank then
					common += entry.Weight
				end
			end
			T.near(sum, 1, 1e-9, `zone {zone} x{luck} sums to 1`)
			T.ok(common >= floor - 1e-9, `zone {zone} x{luck}: commons {common} >= {floor}`)
			T.ok(1 - common > lastRare, `zone {zone} x{luck}: rare share rises`)
			lastRare = 1 - common
		end
	end
	local x128 = ThrowMath.Odds(1, 128)
	local common = x128[1].Weight + x128[2].Weight + x128[3].Weight + x128[4].Weight
	T.ok(common >= 0.15, string.format("x128: commons %.1f%% >= 15%%", common * 100))
	-- nothing changes while the natural common share is above the knee (x1, x2)
	local total = 0
	for rank, odds in Pets.RankOdds do
		total += odds * (if rank >= Pets.LuckFromRank then 2 else 1)
	end
	for rank, entry in ThrowMath.Odds(1, 2) do
		local base = Pets.RankOdds[rank] * (if rank >= Pets.LuckFromRank then 2 else 1)
		T.near(entry.Weight, base / total, 1e-9, `x2 rank {rank} untouched`)
	end
end)

-- ): Mythic / Secret throw pets are rare again (Pets.RarityWeight).
T.test(
	"Mythic and Secret throw pets are cut: Santa's Village x1 any Mythic under 3%, each Secret under 0.5%",
	function()
		local mythic = 0
		for _, entry in ThrowMath.Odds(6, 1) do
			if Pets.ById[entry.Value].Rarity == "Mythic" then
				mythic += entry.Weight
			end
		end
		T.ok(mythic > 0 and mythic < 0.03, `zone 6 x1 Mythic total {mythic}`)
		for zone in Pets.ByZone do
			for _, entry in ThrowMath.Odds(zone, 1) do
				if Pets.ById[entry.Value].Rarity == "Secret" then
					T.ok(entry.Weight < 0.005, `zone {zone} Secret {entry.Value} {entry.Weight}`)
				end
			end
		end
	end
)
