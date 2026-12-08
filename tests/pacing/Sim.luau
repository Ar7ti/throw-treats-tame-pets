--!strict
-- Pacing simulation: a simulated player plays with the REAL Config + Logic (ThrowMath distance,
-- zone, snowflakes, rank roll with luck + favourite treat, mutation tables, PetEconomy rates, Training gains,
-- TreatOrder). Deterministic per seed. Only the player's behaviour below is assumed (not balance, so not Config):
-- * alternates one throw with training time so that TrainShare of the session is lifting its best owned dumbbells
-- (Config/Dumbbells, the real Logic/Dumbbells rep timer and gain), tapping BoostTapShare of the x2 offers (an
-- offer every Boost.CooldownMin..Max s, tapped after BoostReactSeconds; a boost doubles rep speed AND gain);
-- * claims every Index reward (Logic/IndexRewards: cash + power) as soon as the pet is found, and a zone's ZONE
-- COMPLETE reward (Logic/ZoneComplete: cash + the permanent income bonus) as soon as its 8th pet is found;
-- * never buys boost items (Config/Boosts: optional consumables, out of the sim);
-- * meter skill: the tap lands uniformly in [MeterLow, 1] (first throw PERFECT, as the server forces); a tap at or
-- above Config/Throw.Super.From is SUPER PERFECT (Logic/SuperThrow, like the server: farther + x2 luck sharing the
-- flake's stack); sky booster rings are rolled like the server (Logic/SkyBoost.Roll, own random stream);
-- * one throw takes MeterSeconds + flight + Throw.RevealSeconds + Throw.CooldownSeconds + OverheadSeconds;
-- * keeps its best pets on the plot, as many as its slots (Plot.StartSlots + bought; income drips every second);
-- * buys whatever is affordable, cheapest first: the next treat (strictly in order), the next dumbbell tier or the
-- next plot slot (Logic/PlotSlots, B2);
-- * steers the treat in flight (#96) like one of Sim.Players: "Average" (the default), "Skilled" or "Idle".
-- The bot flies with the real Logic/Steer movement and is judged by the real Logic/Steer.Caught; only what it
-- goes for, how late it reacts and how well it aims are assumed.
-- * the daily Lucky Hour (Logic/LuckyHour) on the sim clock (t = 0 is a UTC midnight), x2 luck like the server.
-- * zone mastery (Config/Mastery, Logic/Mastery): every landing in the best zone counts, a milestone pays at once
-- (cash, luck potion, power) like Services/Mastery; Sim.Options.Mastery = false runs the game without it.
-- "Something new" = a new pet species, the first pet with a mutation, a new treat, a new dumbbell tier, a new zone or
-- a zone mastery milestone.
local Daily = require("../../src/shared/Logic/Daily")
local DumbbellLogic = require("../../src/shared/Logic/Dumbbells")
local Dumbbells = require("../../src/shared/Config/Dumbbells")
local FlightRewards = require("../../src/shared/Logic/FlightRewards")
local IndexRewards = require("../../src/shared/Logic/IndexRewards")
local LuckyHour = require("../../src/shared/Logic/LuckyHour")
local Mastery = require("../../src/shared/Logic/Mastery")
local ZoneComplete = require("../../src/shared/Logic/ZoneComplete")
local Mutation = require("../../src/shared/Logic/Mutation")
local Mutations = require("../../src/shared/Config/Mutations")
local PetEconomy = require("../../src/shared/Logic/PetEconomy")
local Pets = require("../../src/shared/Config/Pets")
local Plot = require("../../src/shared/Config/Plot")
local PlotSlots = require("../../src/shared/Logic/PlotSlots")
local Snowflakes = require("../../src/shared/Config/Snowflakes")
local SkyBoost = require("../../src/shared/Logic/SkyBoost")
local SuperThrow = require("../../src/shared/Logic/SuperThrow")
local Steer = require("../../src/shared/Logic/Steer")
local SteerConfig = require("../../src/shared/Config/Steer")
local Throw = require("../../src/shared/Config/Throw")
local ThrowMath = require("../../src/shared/Logic/ThrowMath")
local TreatOrder = require("../../src/shared/Logic/TreatOrder")
local Treats = require("../../src/shared/Config/Treats")
local Zones = require("../../src/shared/Config/Zones")

local Sim = {}

-- Features the sim can switch off to compare (tests/pacing/gaps prints both).
Sim.Options = { Mastery = true }

Sim.Behaviour = {
	TrainShare = 0.4,
	BoostTapShare = 0.7, -- share of the x2 offers the player taps
	BoostReactSeconds = 1.0, -- an offer is tapped this long after it shows
	MeterLow = 0.55,
	MeterSeconds = 1.0,
	OverheadSeconds = 2.0,
	Steer = "Average", -- which of Sim.Players throws
}

-- Steering players. Notice = chance to go for a pickup at all, ReactionSeconds = delay before steering towards the
-- next one, AimError = the bot aims at the pickup +- this many studs (uniform). A golden snowflake is 6 studs wide
-- either way, so +-7 misses ~1 in 7 that it reaches.
export type Player = { Notice: number, ReactionSeconds: number, AimError: number }
Sim.Players = {
	Idle = { Notice = 0, ReactionSeconds = 0, AimError = 0 }, -- never touches the controls
	Average = { Notice = 0.7, ReactionSeconds = 0.6, AimError = 7 },
	Skilled = { Notice = 1, ReactionSeconds = 0.25, AimError = 1.5 },
} :: { [string]: Player }

-- Day profiles (economy v3, "a player who AFKs for days must not finish in 3 days"). nil = the
-- classic sim: always active (the hours to each zone are hours of ACTIVE play). With a profile the sim clock is the
-- WALL clock: each day starts with ActiveHours of the active loop above, the rest of the day is `Rest`:
-- "Offline" - logged out: when the next day starts the real Logic/PetEconomy.Offline pays (8 h cap, x0.5);
-- "Afk" - standing on the training ring (anti-AFK #227 keeps them on the server): lifts the best owned dumbbell
-- all the time (AfkTapShare of the x2 offers; 0 = really away), plot income live; every
-- AfkThrowEveryHours it comes back for AfkThrows throws (MeterLow) and buys what it can afford, nothing
-- in between (buying needs a walk to the shop).
-- Passes = the Robux passes: x2 Cash (plot + offline income), x2 Training (every rep), +4 plot slots; ServerLuck =
-- the Server Luck multiplier kept on during active play (a whale re-buying it).
-- Every profile claims the daily login streak (Logic/Daily, Config/Rewards) once a day when the day starts, at the
-- income and training level it has then (Sim.DailyStreak = false: without it). Not a "new thing" in the gaps.
Sim.DailyStreak = true
export type Profile = {
	ActiveHours: number,
	Rest: string,
	AfkTapShare: number?,
	AfkThrowEveryHours: number?,
	AfkThrows: number?,
	MeterLow: number?,
	Passes: boolean?,
	ServerLuck: number?,
}
Sim.Profiles = {
	-- the hard rule: never really plays, trains 24/7; ~a minute of throws every hour and buys then
	Afk = { ActiveHours = 0, Rest = "Afk", AfkTapShare = 0, AfkThrowEveryHours = 1, AfkThrows = 4 },
	-- 2.5 h of good play a day (PERFECT-heavy meter, the Sim's taps), logged out the rest of the day
	Normal = { ActiveHours = 2.5, Rest = "Offline", MeterLow = 0.7 },
	-- the same player who leaves the character training on the ring instead of logging out (the strongest free one)
	NormalAfk = {
		ActiveHours = 2.5,
		Rest = "Afk",
		MeterLow = 0.7,
		AfkTapShare = 0,
		AfkThrowEveryHours = 1,
		AfkThrows = 4,
	},
	-- NormalAfk with every Robux boost: x2 Cash, x2 Training, +4 slots and Server Luck x8 while playing
	Whale = {
		ActiveHours = 2.5,
		Rest = "Afk",
		MeterLow = 0.7,
		AfkTapShare = 0,
		AfkThrowEveryHours = 1,
		AfkThrows = 4,
		Passes = true,
		ServerLuck = 8,
	},
} :: { [string]: Profile }

local LANE_HALF_WIDTH = 40 -- the lane of the place (Map.ThrowOrigin.Size.X / 2); the bot starts on the centre line

-- One flight of a bot: which pickups it catches (by index), judged like the server judges a real player.
function Sim.Fly(rng: () -> number, pickups: { ThrowMath.Pickup }, seconds: number, player: Player): { boolean }
	local limit = Steer.Limit(LANE_HALF_WIDTH, 0)
	local path = Steer.NewPath(limit, seconds)
	local aims: { number? } = {}
	for index, pickup in pickups do
		local wanted = rng() < player.Notice
		local aim = pickup.Lateral + (rng() * 2 - 1) * player.AimError
		aims[index] = if wanted then aim else nil
	end
	local dt = 1 / (SteerConfig.SampleHz * 2)
	local offset, velocity = 0, 0
	local target = 1
	local readyAt = player.ReactionSeconds
	local t = 0
	while t < seconds do
		t = math.min(seconds, t + dt)
		while pickups[target] and pickups[target].S * seconds < t do
			target += 1
			readyAt = t + player.ReactionSeconds -- looks for the next one only after this one went by
		end
		local chase = target
		while pickups[chase] and aims[chase] == nil do
			chase += 1
		end
		local aim = aims[chase]
		local input = if aim and t >= readyAt then Steer.Seek(offset, velocity, aim, limit) else 0
		offset, velocity = Steer.Step(offset, velocity, input, dt, limit)
		Steer.Accept(path, t, offset, math.huge)
	end
	local caught = {}
	for index, pickup in pickups do
		caught[index] = Steer.Caught(path, pickup, ThrowMath.PickupRadius(pickup.Kind))
	end
	return caught
end

export type Event = { T: number, Kind: string, Name: string, A: number } -- A = seconds of ACTIVE play by then
export type TreatStat = {
	Id: string,
	Price: number,
	NextAt: number,
	IncomeAtNext: number,
	BoughtAt: number?,
	IncomeAtBuy: number?,
}
export type Result = {
	ZoneAt: { [number]: number }, -- zone index -> first landing time (s)
	Events: { Event },
	Treats: { TreatStat },
	Throws: number,
	FlakeThrows: number, -- throws after the first that caught a golden snowflake
	FlakeShown: number, -- throws after the first that showed at least one
	GiftCash: number, -- cash from gifts caught in flight
	Earned: number, -- all cash earned (plot income + gifts)
	Mutations: { [string]: number }, -- mutation id -> throws that rolled it
	Power: number,
	Income: number,
	Cash: number,
	IndexCash: number, -- cash from Index rewards
	MasteryCash: number, -- cash from zone mastery milestones
	Rolls: { { Zone: number, Rank: number } }, -- every throw's pet, in order (tests/pacing/rarity)
	-- after every throw + training round: time (s), saved Power, the dumbbell tier Id lifted (tests/pacing/levels)
	Timeline: { { T: number, Power: number, Mill: string, Income: number, Cash: number } },
	IndexAt: number?, -- all 8 pets of the last zone found (earlier zones: the THROW POWER slider brings them back)
	Tier: number, -- dumbbell tier index owned at the end
	Treat: string, -- treat equipped at the end
	Slots: number, -- plot slots at the end
}

local function lcg(seed: number): () -> number
	local state = seed % 2147483648
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

function Sim.Run(seed: number, seconds: number, playerName: string?, profile: Profile?): Result
	local b = Sim.Behaviour
	local steering = Sim.Players[playerName or b.Steer]
	assert(steering, "sim: unknown steering player")
	local rng = lcg(seed * 7919 + 17)
	-- the gift roll draws from its own stream, so adding it left every other seeded roll where it was
	local giftRng = lcg(seed * 104729 + 3)
	-- sky booster rings too (2026-11-27)
	local boostRng = lcg(seed * 15485863 + 11)
	local t = 0
	local away = 0 -- seconds outside active play (offline or AFK on the ring), for Event.A
	local cash = 0
	local power = 0
	local owned: { [string]: boolean } = { [Treats.Default] = true }
	local equipped = Treats.Default
	local tier = Dumbbells.StartTier -- saved DumbbellTier (list index)
	local repClock = 0
	local plot: { number } = {} -- best rates, descending, at most `slots`
	local bench: { number } = {} -- pets that did not fit (they go on when a slot is bought)
	local slots = Plot.StartSlots -- cash slots (saved PlotSlots); the plot holds slots + passSlots
	local passSlots = if profile and profile.Passes then Plot.PassSlots else 0
	local cashMultiplier = if profile and profile.Passes then 2 else 1 -- Products.Passes.DoubleCash
	local trainMultiplier = if profile and profile.Passes then 2 else 1 -- Products.Passes.DoubleTraining
	local serverLuck = if profile then profile.ServerLuck or 1 else 1
	local meterLow = if profile and profile.MeterLow then profile.MeterLow else b.MeterLow
	local indexAt: number? = nil -- all 8 pets of the last zone found
	local lastZone = #Zones.List
	local lastFound = 0
	local index: { [string]: boolean } = {}
	local zoneAt: { [number]: number } = {}
	local events: { Event } = {}
	local treats: { TreatStat } = {}
	local throws = 0
	local flakeThrows = 0
	local flakeShown = 0
	local giftCash = 0
	local indexCash = 0
	local potionUntil = 0 -- luck potion from a gift (Logic/FlightRewards), on the sim clock
	local bestDistance = 0 -- saved BestDistance
	local mastery: Mastery.Saved = {} -- saved Mastery
	local masteryCash = 0
	local mutations: { [string]: number } = {}
	local rolls: { { Zone: number, Rank: number } } = {}
	local carry = 0
	local earned = 0
	local zonesClaimed: { [string]: boolean } = {} -- saved ZoneComplete
	local timeline: { { T: number, Power: number, Mill: string, Income: number, Cash: number } } = {}

	local function income(): number
		local total = 0
		for _, rate in plot do
			total += rate
		end
		return total * cashMultiplier * ZoneComplete.Multiplier(zonesClaimed)
	end

	local function event(kind: string, name: string)
		table.insert(events, { T = t, Kind = kind, Name = name, A = t - away })
	end

	local function markNext()
		local nextTreat = TreatOrder.Next(owned)
		if nextTreat then
			table.insert(treats, { Id = nextTreat.Id, Price = nextTreat.Price, NextAt = t, IncomeAtNext = income() })
		end
	end

	local function advance(dt: number)
		local paid
		paid, carry = PetEconomy.Drip(income(), dt, carry)
		cash += paid
		earned += paid
		t += dt
	end

	local function shop()
		while true do
			local nextTreat = TreatOrder.Next(owned)
			local nextMill = Dumbbells.Next(tier)
			local pick: string? = nil
			local price = math.huge
			if nextTreat and nextTreat.Price <= cash then
				pick, price = "Treat", nextTreat.Price
			end
			if nextMill and nextMill.Price <= cash and nextMill.Price < price then
				pick, price = "Mill", nextMill.Price
			end
			local slotOk, _, slotPrice = PlotSlots.CanBuy(cash, slots)
			if slotOk and slotPrice and slotPrice < price then
				pick, price = "Slot", slotPrice
			end
			if pick == "Treat" and nextTreat then
				local ok = TreatOrder.CanBuy(cash, owned, nextTreat.Id)
				assert(ok, "sim: treat order")
				cash -= nextTreat.Price
				owned[nextTreat.Id] = true
				equipped = nextTreat.Id
				treats[#treats].BoughtAt = t
				treats[#treats].IncomeAtBuy = income()
				event("Treat", nextTreat.Id)
				markNext()
			elseif pick == "Slot" then
				cash -= price
				slots += 1
				event("Slot", tostring(slots))
				local best = table.remove(bench, 1)
				if best then
					table.insert(plot, best)
					table.sort(plot, function(x, y)
						return x > y
					end)
				end
			elseif pick == "Mill" and nextMill then
				local ok = DumbbellLogic.CanBuy(cash, tier, tier + 1)
				assert(ok, "sim: dumbbell order")
				cash -= nextMill.Price
				tier += 1
				event("Dumbbell", nextMill.Id)
			else
				return
			end
		end
	end

	local function throwOnce()
		local first = throws == 0
		local meter = if first then 1 else meterLow + rng() * (1 - meterLow)
		local super = SuperThrow.Is(meter, first)
		local plain = ThrowMath.Distance(power, meter, equipped)
		local bonusLimit = ThrowMath.BonusLimit(plain)
		local thrown = SuperThrow.Distance(plain, super, bonusLimit)
		local flight, apex = ThrowMath.Flight(thrown)
		local boost = if first then nil else SkyBoost.Roll(boostRng, thrown, apex, bonusLimit)
		local distance = if boost then boost.Distance else thrown
		local zone = ThrowMath.ZoneAt(distance)
		bestDistance = math.max(bestDistance, math.floor(distance)) -- saved at the release, as the server
		local pickups = ThrowMath.Pickups(rng, distance, apex, flight, {
			Guaranteed = first and Snowflakes.FirstThrowGuaranteed,
			Limit = Steer.Limit(LANE_HALF_WIDTH, 0),
			Boost = boost,
		})
		local caught = Sim.Fly(rng, pickups, flight, steering)
		local potionLuck = FlightRewards.PotionLuck(potionUntil, t) -- the server reads it at the release
		local flakes, shown = 0, false
		for i, pickup in pickups do
			if pickup.Kind == "Flake" then
				shown = true
				if caught[i] then
					flakes += 1
				end
			elseif caught[i] then
				-- the server's gift roll (task D): coins / food money / luck potion
				local kind = FlightRewards.RollGift(giftRng)
				local nextTreat = TreatOrder.Next(owned)
				local coin = ThrowMath.GiftCash(income())
				local gift = FlightRewards.GiftCash(kind, coin, if nextTreat then nextTreat.Price else nil)
				if kind == "Potion" then
					potionUntil = FlightRewards.PotionUntil(t, potionUntil)
				end
				cash += gift
				giftCash += gift
				earned += gift
			end
		end
		local flakeLuck = ThrowMath.FlakeLuck(flakes)
		local luck = Treats.ById[equipped].Luck
			* serverLuck
			* LuckyHour.Multiplier(t)
			* SuperThrow.Luck(flakeLuck, super)
			* potionLuck
			* ThrowMath.DistanceLuck(distance) -- as the server
		local petId = ThrowMath.RollPet(rng, zone.Index, luck, equipped)
		table.insert(rolls, { Zone = zone.Index, Rank = Pets.ById[petId].Rank })
		local mutation = Mutation.Roll(rng, 1, ThrowMath.SnowflakeMutation(flakeLuck, first))
		throws += 1
		if flakeLuck > 1 and not first then
			flakeThrows += 1
		end
		if shown and not first then
			flakeShown += 1
		end
		mutations[mutation] = (mutations[mutation] or 0) + 1
		advance(b.MeterSeconds + flight + Throw.RevealSeconds + Throw.CooldownSeconds + b.OverheadSeconds)
		if not zoneAt[zone.Index] then
			zoneAt[zone.Index] = t
			if zone.Index > 1 then
				event("Zone", zone.Id)
			end
		end
		if not index[petId] then
			index[petId] = true
			event("Pet", petId)
			if Pets.ById[petId].Zone == lastZone then
				lastFound += 1
				if lastFound == #Pets.ByZone[lastZone] then
					indexAt = t
				end
			end
			local reward = IndexRewards.Reward(petId) -- claimed at once (the red badge on the Index button)
			if reward then
				cash += reward.Cash
				earned += reward.Cash
				indexCash += reward.Cash
				power += reward.Power
			end
			local petZone = Zones.List[Pets.ById[petId].Zone]
			if petZone and ZoneComplete.CanClaim(index, zonesClaimed, petZone.Id) == "Ok" then
				zonesClaimed[petZone.Id] = true -- claimed at once, like the Index pet rewards
				local zoneCash = ZoneComplete.Reward(petZone.Index)
				cash += zoneCash
				earned += zoneCash
				indexCash += zoneCash
			end
		elseif mutation ~= "None" and not index[mutation] then
			event("Mutation", mutation) -- the first pet with this mutation (a new look in the reveal)
		end
		if mutation ~= "None" then
			index[mutation] = true
		end
		local rate = PetEconomy.PetRate(petId, mutation)
		if Sim.Options.Mastery and Mastery.Counts(zone.Index, bestDistance) then
			local entry, milestone = Mastery.Land(mastery, zone.Id)
			mastery[zone.Id] = entry
			if milestone then
				local reward = Mastery.Reward(milestone, income(), power)
				cash += reward.Cash
				earned += reward.Cash
				masteryCash += reward.Cash
				power += reward.Power
				if reward.Potion then
					potionUntil = FlightRewards.PotionUntil(t, potionUntil)
				end
				event("Mastery", zone.Id)
			end
		end
		table.insert(plot, rate)
		table.sort(plot, function(x, y)
			return x > y
		end)
		if #plot > slots + passSlots then
			table.insert(bench, table.remove(plot) :: number)
			table.sort(bench, function(x, y)
				return x > y
			end)
			if #bench > Plot.MaxSlots then
				table.remove(bench) -- bounded: only the best few could ever go back on the plot
			end
		end
	end

	-- Lifting for dt seconds on the real rep timer. An x2 offer comes every Boost cooldown; the player taps
	-- BoostTapShare of them BoostReactSeconds after they show (an untapped one goes after its lifetime).
	local boostRng = lcg(seed * 15485863 + 7)
	local nextOffer = DumbbellLogic.OfferCooldown(boostRng())
	local function lift(dt: number, boosted: boolean)
		local reps
		reps, repClock = DumbbellLogic.Reps(repClock, dt, DumbbellLogic.RepInterval(tier, boosted), 1000000)
		power += DumbbellLogic.Gain(tier, reps, boosted, power) * trainMultiplier
		advance(dt)
	end
	local function train(dt: number, tapShare: number)
		local boost = Dumbbells.Boost
		local left = dt
		while left > 1e-9 do
			if nextOffer > 0 then
				local step = math.min(left, nextOffer)
				lift(step, false)
				nextOffer -= step
				left -= step
			else
				local tapped = boostRng() < tapShare
				local wait = math.min(left, if tapped then b.BoostReactSeconds else boost.ButtonLifetime)
				lift(wait, false)
				left -= wait
				if tapped and left > 0 then
					local run = math.min(left, boost.DurationSeconds)
					lift(run, true)
					left -= run
				end
				nextOffer = DumbbellLogic.OfferCooldown(boostRng())
			end
		end
	end

	local function activeRound()
		local before = t
		throwOnce()
		shop()
		local spent = t - before
		train(spent * b.TrainShare / (1 - b.TrainShare), b.BoostTapShare)
		shop()
		table.insert(
			timeline,
			{ T = t, Power = power, Mill = Dumbbells.Tiers[tier].Id, Income = income(), Cash = cash }
		)
	end

	markNext()
	if not profile then
		while t < seconds do
			activeRound()
		end
	else
		local day = 24 * 3600
		local active = profile.ActiveHours * 3600
		local every = (profile.AfkThrowEveryHours or 1) * 3600
		local streak: Daily.State = { Streak = 0, LastClaimDay = -10 }
		while t < seconds do
			local dayStart = math.floor(t / day + 1e-9) * day
			local dayEnd = dayStart + day
			local today = math.floor(dayStart / day + 0.5)
			local claimed = if Sim.DailyStreak then Daily.Claim(streak, today) else nil
			if claimed then
				streak = claimed
				local paid = Daily.Reward(claimed.Streak, income(), power)
				cash += paid.Cash
				earned += paid.Cash
				power += paid.Power
				if paid.LuckSeconds > 0 then
					potionUntil = math.max(potionUntil, t) + paid.LuckSeconds
				end
				shop()
			end
			if t < dayStart + active then
				activeRound()
			elseif profile.Rest == "Offline" then
				-- logged out until the next day's session; the join pays the real offline earnings
				local paid = PetEconomy.Offline(income(), 1, 1 + (dayEnd - t))
				away += dayEnd - t
				t = dayEnd
				cash += paid
				earned += paid
				shop()
			else
				-- AFK on the training ring: lifts until the next short throw visit, then throws and buys
				local afkFrom = t
				local stop = math.min(dayEnd, t + every)
				train(stop - t, profile.AfkTapShare or 0)
				if dayEnd - t < 1 then
					t = dayEnd
				else
					for _ = 1, profile.AfkThrows or 0 do
						throwOnce()
						shop()
					end
					shop()
				end
				table.insert(
					timeline,
					{ T = t, Power = power, Mill = Dumbbells.Tiers[tier].Id, Income = income(), Cash = cash }
				)
				away += t - afkFrom
			end
		end
	end

	return {
		ZoneAt = zoneAt,
		Events = events,
		Treats = treats,
		Throws = throws,
		FlakeThrows = flakeThrows,
		FlakeShown = flakeShown,
		GiftCash = giftCash,
		IndexCash = indexCash,
		MasteryCash = masteryCash,
		Rolls = rolls,
		Earned = earned,
		Mutations = mutations,
		Power = power,
		Income = income(),
		Cash = cash,
		Timeline = timeline,
		IndexAt = indexAt,
		Tier = tier,
		Treat = equipped,
		Slots = slots + passSlots,
	}
end

-- Economy v3 ("slower but still fun"): minutes of ACTIVE play (Event.A) between "new things" (a new pet species =
-- an Index reward, the first pet with a mutation, a treat, a dumbbell, a slot, a zone), grouped by the zone the
-- player had reached when the wait started. Up to the last zone's Index (or the end of the run).
function Sim.StageGaps(result: Result): { [number]: { number } }
	local stages: { [number]: { number } } = {}
	local stage, last = 1, 0
	local stop = result.IndexAt or math.huge
	for _, e in result.Events do
		if e.T > stop then
			break
		end
		stages[stage] = stages[stage] or {}
		table.insert(stages[stage], (e.A - last) / 60)
		last = e.A
		if e.Kind == "Zone" then
			for index, zone in Zones.List do
				if zone.Id == e.Name then
					stage = math.max(stage, index)
				end
			end
		end
	end
	return stages
end

-- Median of a list (nil-safe: missing values count as +inf, so a run that never got there pushes it up).
function Sim.Median(values: { number }): number
	local copy = table.clone(values)
	table.sort(copy)
	if #copy == 0 then
		return math.huge
	end
	return copy[math.floor((#copy + 1) / 2)]
end

function Sim.Percentile(values: { number }, p: number): number
	local copy = table.clone(values)
	table.sort(copy)
	if #copy == 0 then
		return math.huge
	end
	return copy[math.clamp(math.ceil(#copy * p), 1, #copy)]
end

-- Gaps (s) between consecutive "something new" events from t = 0 up to `untilSeconds`, plus the open gap at the end.
function Sim.Gaps(result: Result, untilSeconds: number): { number }
	local gaps = {}
	local last = 0
	for _, e in result.Events do
		if e.T > untilSeconds then
			break
		end
		table.insert(gaps, e.T - last)
		last = e.T
	end
	table.insert(gaps, untilSeconds - last)
	return gaps
end

export type Report = {
	Runs: number,
	ZoneMedian: { [number]: number }, -- minutes to first land in zone i (math.huge = not reached in time)
	ZoneP10: { [number]: number },
	ZoneP90: { [number]: number },
	GapMedian: number, -- minutes
	GapP90: number,
	GapMax: number,
	TreatMinutes: {
		{
			Id: string,
			Price: number,
			DocPrice: number,
			PriceMinutes: number, -- price / income when bought
			NextMinutes: number, -- price / income when it became the next treat (= when the previous was bought)
			WaitMinutes: number,
			Reached: number,
		}
	},
	FlakeRate: number, -- share of throws (after the first) that caught a golden snowflake
	FlakeShownRate: number, -- share of throws (after the first) that showed one
	GiftShare: number, -- gift cash / all cash earned (plot income + gifts)
	MutationRate: { [string]: number }, -- mutation id -> share of all throws
}

-- Many seeded runs: zone times, gaps between new things (first `gapUntil` s), per treat: its price in minutes of the
-- plot income the player had when it BECAME the next treat (= when the previous one was bought; the doc's "next treat
-- ~ 2-5 min of income", linear in the price so a pricier treat always shows up) and when buying it, plus the real
-- wait in between; and the golden-snowflake / mutation share of throws.
function Sim.Report(runs: number, seconds: number, gapUntil: number, playerName: string?): Report
	local zoneTimes: { [number]: { number } } = {}
	for i in Zones.List do
		zoneTimes[i] = {}
	end
	local gaps: { number } = {}
	local perTreat: { [string]: { minutes: { number }, next: { number }, waits: { number } } } = {}
	local throws, flakeThrows, flakeShown = 0, 0, 0
	local giftCash, earned = 0, 0
	local mutations: { [string]: number } = {}
	for seed = 1, runs do
		local r = Sim.Run(seed, seconds, playerName)
		for i in Zones.List do
			table.insert(zoneTimes[i], r.ZoneAt[i] or math.huge)
		end
		throws += r.Throws
		flakeThrows += r.FlakeThrows
		flakeShown += r.FlakeShown
		giftCash += r.GiftCash
		earned += r.Earned
		for id, n in r.Mutations do
			mutations[id] = (mutations[id] or 0) + n
		end
		for _, gap in Sim.Gaps(r, gapUntil) do
			table.insert(gaps, gap)
		end
		for _, stat in r.Treats do
			local entry = perTreat[stat.Id] or { minutes = {}, next = {}, waits = {} }
			perTreat[stat.Id] = entry
			table.insert(entry.next, stat.Price / math.max(1e-9, stat.IncomeAtNext * 60))
			if stat.IncomeAtBuy then
				table.insert(entry.minutes, stat.Price / math.max(1e-9, stat.IncomeAtBuy * 60))
			end
			table.insert(entry.waits, if stat.BoughtAt then stat.BoughtAt - stat.NextAt else math.huge)
		end
	end
	local report: Report = {
		Runs = runs,
		ZoneMedian = {},
		ZoneP10 = {},
		ZoneP90 = {},
		GapMedian = Sim.Median(gaps) / 60,
		GapP90 = Sim.Percentile(gaps, 0.9) / 60,
		GapMax = Sim.Percentile(gaps, 1) / 60,
		TreatMinutes = {},
		FlakeRate = flakeThrows / math.max(1, throws),
		FlakeShownRate = flakeShown / math.max(1, throws),
		GiftShare = giftCash / math.max(1, earned),
		MutationRate = {},
	}
	for _, mutation in Mutations.List do
		report.MutationRate[mutation.Id] = (mutations[mutation.Id] or 0) / math.max(1, throws)
	end
	for i in Zones.List do
		report.ZoneMedian[i] = Sim.Median(zoneTimes[i]) / 60
		report.ZoneP10[i] = Sim.Percentile(zoneTimes[i], 0.1) / 60
		report.ZoneP90[i] = Sim.Percentile(zoneTimes[i], 0.9) / 60
	end
	for _, treat in Treats.List do
		local entry = perTreat[treat.Id]
		if entry and treat.Price > 0 then
			local bought = 0
			for _, w in entry.waits do
				if w < math.huge then
					bought += 1
				end
			end
			table.insert(report.TreatMinutes, {
				Id = treat.Id,
				Price = treat.Price,
				DocPrice = treat.DocPrice,
				PriceMinutes = Sim.Median(entry.minutes),
				NextMinutes = Sim.Median(entry.next),
				WaitMinutes = Sim.Median(entry.waits) / 60,
				Reached = bought / runs,
			})
		end
	end
	return report
end

return Sim
