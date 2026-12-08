--!strict
-- Spin-throw, server side (invariant 1: the server decides everything). Flow per player:
-- client Net.Function("ThrowStart") -> checks (data, idle, cooldown, at Map.ThrowOrigin, inventory room),
-- stamps the server clock: the meter is open
-- client Net.Event("ThrowRelease")(meter) -> Logic/Meter.Validate against that clock (forged -> clamped),
-- first throw = PERFECT + an assisted golden snowflake (GDD §5),
-- SUPER PERFECT from the VALIDATED value (Logic/SuperThrow: farther +
-- x2 luck sharing the flake's stack), sky booster rings rolled now
-- (Logic/SkyBoost.Roll: Distance / zone / To are already the final
-- boosted landing, the flight time is unchanged),
-- distance = f(Power, meter, equipped treat), zone, flight, the
-- pickups of this flight (Logic/ThrowMath.Pickups: golden snowflakes
-- and gifts beside the path); Stats.Throws / BestDistance saved now
-- server -> each client Net.Event("ThrowLaunched") -> clients draw the arc, pickups and follow camera; the
-- payload is Logic/ThrowPayload.Launch: flight only (+ the meter
-- outcome for the thrower), never the roll (#26)
-- client Net.Event("ThrowSteer")(t, offset) -> #96: steering samples of the flight (at Config/Steer.SampleHz,
-- including the landing). Logic/Steer.Accept rebuilds the
-- lateral path on the server clock and clamps impossible speed /
-- offset / time: the client never says what it caught
-- landing (the landing sample, or the deadline when it never comes): the server decides every pickup from ITS
-- path, luck = treat luck x snowflake luck x distance luck, pet +
-- mutation roll, gifts (paid at each catch: Logic/FlightRewards rolls
-- coins / food money / luck potion, task D), landing = distance + lateral
-- offset; PetGrant:Grant, then -> all Net.Event("ThrowRevealed")
-- (ThrowPayload.Reveal: pet at the landing spot + card). A failed
-- grant still frees the player: ThrowCancelled("RevealFailed") (#22)
-- server -> player Net.Event("ThrowCancelled")(reason) when an open meter expires or is refused
-- Throw:Open(player) / Throw:Release(player, meter) are the entry points (the remotes call them).
-- Studio scenarios drive it through DebugBridge: Throw:DebugStart / DebugRelease / DebugSteer / DebugFlight /
-- DebugLast / DebugReset / DebugGift / DebugGiftChance / DebugBoostChance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Notify = require(Shared.Features.Services.Notify.Notify)
local Net = require(Shared.Net.Net)
local ThrowConfig = require(Shared.Config.Throw)
local Treats = require(Shared.Config.Treats)
local Snowflakes = require(Shared.Config.Snowflakes)
local SkyBoosters = require(Shared.Config.SkyBoosters)
local SteerConfig = require(Shared.Config.Steer)
local AdventConfig = require(Shared.Config.Advent)
local FlightRewardsConfig = require(Shared.Config.FlightRewards)
local ChosenPower = require(Shared.Logic.ChosenPower)
local FlightRewards = require(Shared.Logic.FlightRewards)
local TreatOrder = require(Shared.Logic.TreatOrder)
local Meter = require(Shared.Logic.Meter)
local Mutation = require(Shared.Logic.Mutation)
local SkyBoost = require(Shared.Logic.SkyBoost)
local SuperThrow = require(Shared.Logic.SuperThrow)
local Steer = require(Shared.Logic.Steer)
local ThrowMath = require(Shared.Logic.ThrowMath)
local ThrowPayload = require(Shared.Logic.ThrowPayload)
local PetGrant = require(ServerScriptService.Game.Lib.PetGrant)
local Boosts = require(ServerScriptService.Game.Lib.Boosts)
local PetInventory = require(ServerScriptService.Game.Services.PetInventory)
local Events = require(ServerScriptService.Game.Services.Events.Events)
local IncomeService = require(ServerScriptService.Game.Services.IncomeService)
local Mastery = require(ServerScriptService.Game.Services.Mastery)
local Tutorial = require(ServerScriptService.Game.Services.Tutorial.Tutorial)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)

-- One flight between the release and the landing (#96): what the server placed and the path it rebuilt.
type Flight = {
	Id: number,
	StartedAt: number,
	Resolve: (number) -> (),
	Seconds: number,
	Path: Steer.Path,
	Pickups: { ThrowMath.Pickup },
	GiftCash: number, -- cash of one gift (fixed at the release)
	Rewards: { { Kind: string, Cash: number } }, -- task D: what each caught gift was (server roll)
	Landed: boolean,
	Result: { [string]: any },
	Land: () -> (),
}

type State = {
	Phase: "Idle" | "Meter" | "Flying",
	OpenedAt: number,
	BusyUntil: number,
	Lateral: number,
	Flight: Flight?,
	Last: { [string]: any }?,
}

local Throw = { Priority = 50 }

local states: { [Player]: State } = {}
-- Studio only (Throw:DebugGiftChance): the gift chance of this player's next throws, for scenario gift_catch_server.
local debugGiftChance: { [Player]: number } = {}
-- Studio only (Throw:DebugBoostChance): the sky booster ring chance of this player's next throws (scenario sky_boost_*).
local debugBoostChance: { [Player]: number } = {}
local rng = Random.new()
local nextFlightId = 0

local function rand(): number
	return rng:NextNumber()
end

local function stateOf(player: Player): State
	local state = states[player]
	if not state then
		state = { Phase = "Idle", OpenedAt = 0, BusyUntil = 0, Lateral = 0, Flight = nil, Last = nil }
		states[player] = state
	end
	return state
end

-- Player attribute Throwing = true from the open meter to the landing: other clients hide that avatar-- 2026-11-21, like the reference: a thrower is in a cutscene and disappears for everyone else).
local function setIdle(player: Player, state: State)
	state.Phase = "Idle"
	player:SetAttribute("Throwing", false)
end

local function origin(): BasePart?
	local map = workspace:FindFirstChild("Map")
	local part = map and map:FindFirstChild("ThrowOrigin")
	return if part and part:IsA("BasePart") then part else nil
end

local floorRaycast: RaycastParams? = nil
local function floorParams(): RaycastParams
	if not floorRaycast then
		local floors = {}
		local biomes = workspace:FindFirstChild("Biomes")
		if biomes then
			for _, biome in biomes:GetChildren() do
				local f = biome:FindFirstChild("FloorSegments")
				if f then
					table.insert(floors, f)
				end
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = floors
		floorRaycast = params
	end
	return floorRaycast :: RaycastParams
end

local function root(player: Player): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

-- Offset of the character from the throw line: along (LookVector), lateral (RightVector).
local function lineOffset(player: Player, line: BasePart): (number?, number?)
	local hrp = root(player)
	if not hrp then
		return nil, nil
	end
	local delta = hrp.Position - line.Position
	return delta:Dot(line.CFrame.LookVector), delta:Dot(line.CFrame.RightVector)
end

local function refuse(player: Player, reason: string, text: string): { Ok: boolean, Reason: string }
	Notify:ShowError(text, player)
	return { Ok = false, Reason = reason }
end

function Throw:Open(player: Player): { [string]: any }
	local data = Data[player]
	if not data then
		return { Ok = false, Reason = "NoData" }
	end
	local state = stateOf(player)
	local now = os.clock()
	if state.Phase == "Meter" and now - state.OpenedAt > ThrowConfig.Accept.MaxHoldSeconds then
		setIdle(player, state) -- an abandoned meter expires
	end
	if state.Phase ~= "Idle" then
		return { Ok = false, Reason = "Busy" }
	end
	if now < state.BusyUntil then
		return refuse(player, "Cooldown", "Catch your breath... throw again in a moment!")
	end
	local line = origin()
	if not line then
		return { Ok = false, Reason = "NoMap" }
	end
	local along, lateral = lineOffset(player, line)
	local halfWidth = line.Size.X / 2 - ThrowConfig.Start.LaneMargin
	if not along or not lateral or math.abs(along) > ThrowConfig.Start.MaxAlongStuds then
		return refuse(player, "NotAtLine", "Stand on the throw line to throw!")
	end
	if not PetGrant:HasRoom(player, 1) then
		return refuse(player, "InventoryFull", "Your inventory is full! Place or sell pets first.")
	end
	state.Phase = "Meter"
	state.OpenedAt = now
	player:SetAttribute("Throwing", true)
	task.delay(ThrowConfig.Accept.MaxHoldSeconds + 0.5, function() -- bounded: an abandoned meter expires
		if states[player] == state and state.Phase == "Meter" and state.OpenedAt == now then
			setIdle(player, state)
			Net.Event("ThrowCancelled"):FireClient(player, "Expired")
		end
	end)
	state.Lateral = math.clamp(lateral, -halfWidth, halfWidth)
	return { Ok = true, FirstThrow = data.Stats.Throws() == 0 }
end

function Throw:Release(player: Player, value: any): { [string]: any }
	local data = Data[player]
	local state = stateOf(player)
	if not data or state.Phase ~= "Meter" then
		return { Ok = false, Reason = "NotOpen" }
	end
	local elapsed = os.clock() - state.OpenedAt
	if elapsed < ThrowConfig.Accept.MinHoldSeconds then
		return { Ok = false, Reason = "TooFast" } -- the meter stays open
	end
	if elapsed > ThrowConfig.Accept.MaxHoldSeconds then
		setIdle(player, state)
		Net.Event("ThrowCancelled"):FireClient(player, "Expired")
		return { Ok = false, Reason = "Expired" }
	end
	local position, clamped = Meter.Validate(value, elapsed)
	if not position then
		return { Ok = false, Reason = "BadValue" } -- the meter stays open
	end
	local line = origin()
	if not line then
		setIdle(player, state)
		return { Ok = false, Reason = "NoMap" }
	end
	if not PetGrant:HasRoom(player, 1) then -- filled (egg, reward) while the meter ran
		setIdle(player, state)
		Net.Event("ThrowCancelled"):FireClient(player, "InventoryFull")
		return refuse(player, "InventoryFull", "Your inventory is full! Place or sell pets first.")
	end

	local firstThrow = data.Stats.Throws() == 0
	if firstThrow and ThrowConfig.FirstThrowPerfect then
		position = 1
	end
	local treatId = data.EquippedTreat()
	local treat = Treats.ById[treatId] or Treats.ById[Treats.Default]
	local adventLuck = if data.AdventLuckUntil() > os.time() then AdventConfig.LuckMultiplier else 1
	local distanceBoost, mutationBoost, flakeRate, serverLuck, eventId = Events:Modifiers()
	-- Task D: a luck potion caught in an earlier flight (Config/FlightRewards.Potion), while its os.time lasts; boost
	-- items (Config/Boosts): the strongest running potion, Luck x1.5 (the same LuckPotionUntil) or Super Luck x3.
	local potionLuck = Boosts.PotionLuck(player)
	local luckBoost = adventLuck * serverLuck * potionLuck
	local band = Meter.Band(position)
	local baseDistance =
		ThrowMath.Distance(ChosenPower.Effective(data.Power(), player:GetAttribute("ChosenPower")), position, treat.Id)
	local maxDistance = ThrowConfig.Distance.MaxDistance
	-- SUPER PERFECT: decided here from the server-validated meter value only (the client never says it)
	local super = SuperThrow.Is(position, firstThrow)
	local plain = math.min(baseDistance * distanceBoost, maxDistance)
	local bonusLimit = ThrowMath.BonusLimit(plain) -- bonuses stay inside the zone the plain throw reaches
	local thrown = SuperThrow.Distance(plain, super, bonusLimit)
	-- The flight's time and height come from the unboosted throw; sky booster rings (rolled now, before anything is
	-- shown) only make the treat cover more ground after each ring, so `distance` is the final landing.
	local seconds, apex = ThrowMath.Flight(thrown)
	local boost = if firstThrow
		then nil
		else SkyBoost.Roll(rand, thrown, apex, bonusLimit, debugBoostChance[player] or SkyBoosters.Chance)
	local distance = if boost then boost.Distance else thrown
	local zone = ThrowMath.ZoneAt(distance)

	-- World geometry along the throw line (Map contract): the arc starts LaunchHeight above the lane top.
	local look, right, up = line.CFrame.LookVector, line.CFrame.RightVector, Vector3.yAxis
	local ground = line.Position + right * state.Lateral - up * (line.Size.Y / 2)
	local launch = ThrowConfig.Start.LaunchHeight
	local from = ground + up * launch
	-- Stepped lane: every biome floor is lower than the last, so the treat lands on the real floor under the end
	-- of the arc (raycast against Biomes/*/FloorSegments only; decor has CanQuery off anyway).
	local function landingPoint(lateral: number): Vector3
		local point = ground + look * distance + right * lateral
		local hit = workspace:Raycast(point + up * 200, -up * 400, floorParams())
		return if hit then hit.Position else point
	end

	-- #96: what this flight can catch. Beside the path, inside the lane, reachable by steering; the first throw gets
	-- its guaranteed (assisted) golden snowflake.
	local straightTo = landingPoint(0)
	local limit = Steer.Limit(line.Size.X / 2, state.Lateral)
	local pickups = ThrowMath.Pickups(rand, distance, apex, seconds, {
		Guaranteed = firstThrow and Snowflakes.FirstThrowGuaranteed,
		Limit = limit,
		FlakeRate = flakeRate,
		GiftChance = debugGiftChance[player] or ThrowMath.GiftChance(eventId), -- ~1 throw in 6, more in Gift Snowfall
		Boost = boost,
	})
	local giftCash = ThrowMath.GiftCash(IncomeService:Rate(player))
	local pickupList = {}
	for _, pickup in pickups do
		table.insert(pickupList, {
			Kind = pickup.Kind,
			S = pickup.S,
			Lateral = pickup.Lateral,
			Assist = pickup.Assist,
			Position = from:Lerp(straightTo, pickup.Along / math.max(distance, 1e-6))
				+ right * pickup.Lateral
				+ up * pickup.Height,
		})
	end
	-- The rings for the clients (Logic/SkyBoost.Point is the path; Position = the ring on the straight path, the
	-- client lets it drift onto the steered treat before it is passed).
	local boostPayload = nil
	if boost then
		local rings = {}
		for _, ring in boost.Rings do
			table.insert(rings, {
				S = ring.S,
				Along = ring.Along,
				Height = ring.Height,
				Aim = ring.Aim,
				Position = from:Lerp(straightTo, ring.Along / math.max(distance, 1e-6)) + up * ring.Height,
			})
		end
		boostPayload = { Base = boost.Base, Distance = boost.Distance, Lift = boost.Lift, Rings = rings }
	end

	-- Saved before anything is shown (invariant 1: the distance and the zone are fixed now).
	data.Stats.Throws(data.Stats.Throws() + 1)
	if distance > data.BestDistance() then
		data.BestDistance(math.floor(distance))
	end
	state.Phase = "Flying"

	nextFlightId += 1
	local result = {
		Ok = true,
		ThrowCount = data.Stats.Throws(),
		FlightId = nextFlightId,
		UserId = player.UserId,
		Clamped = clamped,
		FirstThrow = firstThrow,
		Meter = position,
		Band = band.Id,
		Multiplier = Meter.Multiplier(position),
		Distance = distance,
		ZoneIndex = zone.Index,
		ZoneName = zone.Name,
		TreatId = treat.Id,
		Seconds = seconds,
		Apex = apex,
		From = from,
		To = straightTo, -- the straight landing; the reveal carries the steered one
		Right = right,
		SteerLimit = limit,
		Pickups = pickupList,
		Super = super,
		Boost = boostPayload,
		-- decided at the landing:
		Caught = nil :: { boolean }?,
		Lateral = 0,
		GiftCash = 0,
		Luck = treat.Luck * luckBoost,
		LuckBoost = luckBoost,
		SnowflakeLuck = 1,
		PetId = nil :: string?,
		Rarity = nil :: string?,
		Mutation = nil :: string?,
		Odds = 1,
		New = false,
		Uid = nil :: string?,
	}
	local flight: Flight = {
		Id = nextFlightId,
		StartedAt = os.clock() + ThrowConfig.Cutscene.ReleaseAt,
		Resolve = function() end,
		Seconds = seconds,
		Path = Steer.NewPath(limit, seconds),
		Pickups = pickups,
		GiftCash = giftCash,
		Rewards = {},
		Landed = false,
		Result = result,
		Land = function() end,
	}

	local caught: { boolean } = {}
	local flakesCaught = 0
	local nextPickup = 1
	flight.Resolve = function(t: number)
		while nextPickup <= #flight.Pickups do
			local pickup = flight.Pickups[nextPickup]
			if pickup.S * seconds > t then
				break
			end
			local got = Steer.Caught(flight.Path, pickup, ThrowMath.PickupRadius(pickup.Kind))
			caught[nextPickup] = got
			local cash = 0
			if got and pickup.Kind == "Flake" then
				flakesCaught += 1
			elseif got then
				-- Task D: what this gift is, rolled here on the server (Config/FlightRewards.Gift). Every kind pays
				-- cash (the "+$N" catch popup stays true); a potion also starts the saved luck potion.
				local kind = FlightRewards.RollGift(rand)
				local nextTreat = TreatOrder.Next(data.OwnedTreats())
				cash = FlightRewards.GiftCash(kind, flight.GiftCash, if nextTreat then nextTreat.Price else nil)
				local potionUntil = 0
				if kind == "Potion" then
					potionUntil = FlightRewards.PotionUntil(os.time(), data.LuckPotionUntil())
					data.LuckPotionUntil(potionUntil)
					player:SetAttribute(FlightRewardsConfig.Potion.Attribute, potionUntil)
				end
				table.insert(flight.Rewards, { Kind = kind, Cash = cash })
				Net.Event("FlightReward"):FireClient(player, {
					FlightId = flight.Id,
					Kind = kind,
					Cash = cash,
					Treat = if kind == "Food" and nextTreat then nextTreat.Name else nil,
					PotionUntil = if kind == "Potion" then potionUntil else nil,
				})
				result.GiftCash += cash
				data.Cash(function(balance: number)
					return CashCap.Add(balance, cash)
				end)
				data.Stats.CashEarned(function(total: number)
					return total + cash
				end)
			end
			Net.Event("ThrowPickup"):FireAllClients(player.UserId, flight.Id, nextPickup, got, cash)
			nextPickup += 1
		end
	end

	-- The landing: everything that depends on the steering is decided here, from the server's own path.
	flight.Land = function()
		if flight.Landed then
			return
		end
		flight.Landed = true
		if states[player] ~= state or state.Flight ~= flight then
			return
		end
		state.Flight = nil
		if player.Parent ~= Players or not Data[player] then
			states[player] = nil
			return
		end
		flight.Resolve(seconds)
		local flakeLuck = ThrowMath.FlakeLuck(flakesCaught)
		-- SUPER PERFECT's x2 shares the golden snowflake's single x2 (Logic/SuperThrow.Luck); odds stay capped
		local luck = treat.Luck * luckBoost * SuperThrow.Luck(flakeLuck, super) * ThrowMath.DistanceLuck(distance)
		local petId, rarity = ThrowMath.RollPet(rand, zone.Index, luck, treat.Id)
		-- First-time tutorial: the first throw of a tutorial player finds its scripted gift pet (Config/Tutorial.FirstPet,
		-- said so on the tutorial card). The odds below and every ODDS table stay the real ones.
		if firstThrow then
			local giftId, giftRarity = Tutorial:FirstPet(player, zone.Index)
			if giftId and giftRarity then
				petId, rarity = giftId, giftRarity
			end
		end
		-- "1 in N" for the reveal: the real chance of this pet with this throw's luck and treat (invariant 5).
		local chance = 0
		for _, entry in ThrowMath.Odds(zone.Index, luck, treat.Id) do
			if entry.Value == petId then
				chance = entry.Weight
			end
		end
		-- Golden snowflake = its own odds table (ECONOMY.md §6), except the onboarding flake of the first throw.
		-- + the running weather event's own mutation (Config/Events.Mutations), out of the "None" share only.
		local mutation = Mutation.Roll(rand, mutationBoost, ThrowMath.SnowflakeMutation(flakeLuck, firstThrow), eventId)
		local lateral = Steer.OffsetAt(flight.Path, seconds)
		result.Caught = caught
		result.Lateral = lateral
		result.To = landingPoint(lateral)
		result.Luck = luck
		result.SnowflakeLuck = flakeLuck
		result.PetId = petId
		result.Rarity = rarity
		result.Mutation = mutation
		result.Odds = if chance > 0 then math.max(1, math.floor(1 / chance + 0.5)) else 1
		result.New = data.Index()[petId] ~= true -- first time this pet is found (reveal shows NEW!)

		local ok, uid = pcall(PetGrant.Grant, PetGrant, player, petId, mutation) -- room was checked at Start
		setIdle(player, state)
		state.BusyUntil = os.clock() + ThrowConfig.CooldownSeconds
		if not ok then
			warn(`[Throw] grant failed for {player.Name}: {uid}`)
			Net.Event("ThrowCancelled"):FireClient(player, "RevealFailed")
			return
		end
		result.Uid = uid
		pcall(function() -- the new pet goes straight into the hands
			PetInventory:Hold(player, uid)
		end)
		Net.Event("ThrowRevealed"):FireAllClients(ThrowPayload.Reveal(result))
		local okMastery, mastery = pcall(Mastery.Landed, Mastery, player, zone.Index) -- zone mastery (Config/Mastery)
		if not okMastery then
			warn(`[Throw] mastery failed for {player.Name}: {mastery}`)
		end
	end

	state.Flight = flight
	state.Last = result
	local launched = Net.Event("ThrowLaunched")
	for _, other in Players:GetPlayers() do
		launched:FireClient(other, ThrowPayload.Launch(result, other == player))
	end

	-- Bounded: the client's treat leaves the hand after the throw animation and lands `seconds` later, then sends
	-- the landing sample. If that never arrives the treat lands here with the last offset the server has.
	local deadline = seconds
		+ (ThrowConfig :: any).Cutscene.ReleaseAt
		+ ThrowConfig.Accept.MaxLatencySeconds
		+ SteerConfig.LandGraceSeconds
	task.delay(deadline, flight.Land)
	return result
end

-- #96: one steering sample of the flying treat. Everything is checked against the server clock and the speed /
-- offset limits (Logic/Steer.Accept); the landing sample (t = the flight's length) lands the treat.
function Throw:Steer(player: Player, id: any, t: any, lateral: any): boolean
	local state = states[player]
	local flight = state and state.Flight
	if not state or not flight or state.Phase ~= "Flying" or flight.Landed or id ~= flight.Id or not Data[player] then
		return false
	end
	local path = flight.Path
	if not Steer.Accept(path, t, lateral, os.clock() - flight.StartedAt) then
		return false
	end
	local at = path.T[#path.T]
	Net.Event("ThrowPath"):FireAllClients(player.UserId, flight.Id, path.X[#path.X])
	flight.Resolve(at)
	if at >= flight.Seconds then
		flight.Land()
	end
	return true
end

-- Studio-only hooks for tools/studio/scenarios (DebugBridge `call`).
function Throw:DebugStart(player: Player)
	return self:Open(player)
end

function Throw:DebugRelease(player: Player, value: any)
	return self:Release(player, value)
end

function Throw:DebugLast(player: Player)
	local state = states[player]
	return { Phase = state and state.Phase, Last = state and state.Last }
end

function Throw:DebugSteer(player: Player, t: any, lateral: any)
	local state = states[player]
	return self:Steer(player, state and state.Flight and state.Flight.Id, t, lateral)
end

-- The running flight as the server sees it (nil when the treat is not in the air).
function Throw:DebugFlight(player: Player)
	local state = states[player]
	local flight = state and state.Flight
	if not flight then
		return nil
	end
	local path = flight.Path
	return {
		Elapsed = os.clock() - flight.StartedAt,
		Seconds = flight.Seconds,
		Limit = path.Limit,
		Samples = #path.T,
		LastT = path.T[#path.T],
		LastX = path.X[#path.X],
		Clamped = path.Clamped,
		Refused = path.Refused,
		Pickups = flight.Pickups,
		GiftCash = flight.GiftCash,
		Rewards = flight.Rewards,
	}
end

-- Studio: force the gift chance of this player's throws (0..1), nil = back to Config. Ignored outside Studio.
function Throw:DebugGiftChance(player: Player, chance: any)
	if not game:GetService("RunService"):IsStudio() then
		return false
	end
	debugGiftChance[player] = if type(chance) == "number" then math.clamp(chance, 0, 1) else nil
	return true
end

-- Studio: force the sky booster ring chance of this player's throws (0..1), nil = back to Config. Ignored outside
-- Studio.
function Throw:DebugBoostChance(player: Player, chance: any)
	if not game:GetService("RunService"):IsStudio() then
		return false
	end
	debugBoostChance[player] = if type(chance) == "number" then math.clamp(chance, 0, 1) else nil
	return true
end

function Throw:DebugReset(player: Player)
	local state = stateOf(player)
	if state.Phase ~= "Flying" then
		setIdle(player, state)
	end
	state.BusyUntil = 0
	return state.Phase
end

function Throw:Init()
	-- Server -> client events exist before any client waits for them.
	Net.Event("ThrowLaunched")
	Net.Event("ThrowRevealed")
	Net.Event("ThrowCancelled")
	Net.Event("ThrowPath")
	Net.Event("ThrowPickup")
	Net.Event("FlightReward") -- task D: what a caught gift was, to its thrower only
	Net.Handle("ThrowStart", function(player: Player)
		return self:Open(player)
	end, ThrowConfig.RequestsPerSecond.Start)
	Net.Connect("ThrowRelease", function(player: Player, value: any)
		local result = self:Release(player, value)
		if not result.Ok and result.Reason == "NotOpen" then
			Net.Event("ThrowCancelled"):FireClient(player, "NotOpen")
		end
	end, ThrowConfig.RequestsPerSecond.Release)
	Net.Connect("ThrowSteer", function(player: Player, id: any, t: any, lateral: any)
		self:Steer(player, id, t, lateral)
	end, SteerConfig.RequestsPerSecond)
end

-- Task D: the luck potion's saved expiry as a player attribute (os.time; the client counts it down).
local function publishPotion(player: Player)
	Data.Service:waitForData(player)
	local data = Data[player]
	if data and player.Parent == Players then
		player:SetAttribute(FlightRewardsConfig.Potion.Attribute, data.LuckPotionUntil())
	end
end

function Throw:Start()
	Players.PlayerAdded:Connect(publishPotion)
	for _, player in Players:GetPlayers() do
		task.spawn(publishPotion, player)
	end
end

-- Studio: what a caught gift of `kind` would pay this player now, and (grant = true) grant it through the same
-- rules as a catch in flight, without a flight (scenario flight_rewards_server).
function Throw:DebugGift(player: Player, kind: any, grant: any)
	local data = Data[player]
	if not data or (kind ~= "Coins" and kind ~= "Food" and kind ~= "Potion") then
		return nil
	end
	local coin = ThrowMath.GiftCash(IncomeService:Rate(player))
	local nextTreat = TreatOrder.Next(data.OwnedTreats())
	local cash = FlightRewards.GiftCash(kind, coin, if nextTreat then nextTreat.Price else nil)
	local potionUntil = data.LuckPotionUntil()
	if grant == true then
		data.Cash(CashCap.Add(data.Cash(), cash))
		data.Stats.CashEarned(data.Stats.CashEarned() + cash)
		if kind == "Potion" then
			potionUntil = FlightRewards.PotionUntil(os.time(), potionUntil)
			data.LuckPotionUntil(potionUntil)
			player:SetAttribute(FlightRewardsConfig.Potion.Attribute, potionUntil)
		end
		Net.Event("FlightReward"):FireClient(player, {
			FlightId = 0,
			Kind = kind,
			Cash = cash,
			Treat = if kind == "Food" and nextTreat then nextTreat.Name else nil,
			PotionUntil = if kind == "Potion" then potionUntil else nil,
		})
	end
	return {
		Coin = coin,
		Cash = cash,
		Next = if nextTreat then nextTreat.Id else nil,
		PotionUntil = potionUntil,
		PotionLuck = FlightRewards.PotionLuck(potionUntil, os.time()),
	}
end

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil -- a flight in the air ends with its player (flight.Land sees the state is gone)
	debugGiftChance[player] = nil
	debugBoostChance[player] = nil
end)

return Throw
