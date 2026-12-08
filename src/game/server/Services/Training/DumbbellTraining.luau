--!strict
-- AFK dumbbell training (#49, owner plan 2026-11-23). The SERVER decides everything:
-- start it sees the owner standing still inside the blue ring of their own plot (Config/Dumbbells.TrainPad:
-- Station.Equipment, Radius) for EnterSeconds;
-- reps its own clock grants tier.PowerPerRep every tier.RepInterval (Logic/Dumbbells.Reps: bounded catch-up);
-- no client message ever adds power;
-- stop the player leaves the ring, dies, leaves the game, or asks (Event "TrainStop": moving, jumping, STOP).
-- After an ASKED stop the player must step out of the ring before training starts again; leaving the
-- ring re-arms at once.
-- Published player attributes (replicated to everyone; HUD and visuals show only these, invariant 5):
-- Training (bool), TrainReps (number: reps this session, +n per grant), TrainGain (number: XP of the last
-- grant, set just before TrainReps changes), TrainBoost (bool: the x2 boost is running), TrainLevelUps (number:
-- +1 every time a grant took the player over a level, #74) with TrainLevelGain (the Throw Power those levels
-- gave, set just before it). The XP is the saved Power; levels are Logic/TrainLevel.
-- x2 boost (#52): while training and not boosted the server makes an OFFER after a random Boost.CooldownMin..Max
-- seconds: a random id and a lifetime, sent only to that player (Event "TrainOffer"(id, lifetime); id 0 = no
-- offer). Event "TrainBoostTap"(id) starts the boost only when Logic/Dumbbells.TapValid says so: the id of that
-- player's ACTIVE offer, inside its lifetime, once. A boost doubles rep speed and gain for Boost.DurationSeconds.
-- The next offer comes a new random cooldown after the boost ends, or after an untapped offer expires.
-- Studio: DumbbellTraining:DebugState(player) on the DebugBridge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WalkIn = require(ReplicatedStorage.Shared.Zones.WalkIn)
local WalkInConfig = require(ReplicatedStorage.Shared.Config.WalkIn)
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Net = require(Shared.Net.Net)
local Config = require(Shared.Config.Dumbbells)
local Logic = require(Shared.Logic.Dumbbells)
local TrainLevel = require(Shared.Logic.TrainLevel)
local Plot = require(script.Parent._DumbbellPlot)
local Passes = require(script.Parent.Parent.Monetization.Passes)
local Boosts = require(script.Parent.Parent.Parent.Lib.Boosts)

type State = {
	Training: boolean,
	Armed: boolean, -- false after a stop until the player has been seen outside the ring
	StillFor: number,
	RepClock: number,
	Reps: number,
	LevelUps: number, -- level-up moments published this session
	BoostUntil: number, -- os.clock() when the running boost ends, 0 = no boost
	OfferId: number, -- 0 = no active offer
	OfferUntil: number,
	NextOfferAt: number,
}

local DumbbellTraining = { Priority = 59 }

local states: { [Player]: State } = {}
local random = Random.new()

local function stateOf(player: Player): State
	local state = states[player]
	if not state then
		state = {
			Training = false,
			Armed = true,
			StillFor = 0,
			RepClock = 0,
			Reps = 0,
			LevelUps = 0,
			BoostUntil = 0,
			OfferId = 0,
			OfferUntil = 0,
			NextOfferAt = 0,
		}
		states[player] = state
	end
	return state
end

-- inside the ring, standing still. the ring is the walk-in cylinder of the shops
-- (Config/WalkIn.Zones.TrainRing on Station.<TrainPad.Anchor>): the whole body box counts, not only the root, with
-- WalkIn.Rules.ServerMargin of slack (the root-only 5.6 radius missed players standing on the drawn 6-stud rim).
local function ring(player: Player, _margin: number): (boolean, boolean)
	local pad = Config.TrainPad
	local anchor = Plot.Part(player, pad.Anchor)
	local root = Plot.Body(player)
	if not anchor or not root then
		return false, false
	end
	local velocity = root.AssemblyLinearVelocity
	return WalkIn.ServerContains(player, anchor, WalkInConfig.Zones.TrainRing),
		Vector3.new(velocity.X, 0, velocity.Z).Magnitude <= pad.StillSpeed
end

local function publish(player: Player, state: State)
	player:SetAttribute("Training", state.Training)
	player:SetAttribute("TrainBoost", state.Training and state.BoostUntil ~= 0)
end

local function cooldown(): number
	return Logic.OfferCooldown(random:NextNumber())
end

local function clearOffer(player: Player, state: State)
	if state.OfferId ~= 0 then
		state.OfferId = 0
		Net.Event("TrainOffer"):FireClient(player, 0, 0)
	end
end

local function start(player: Player, state: State)
	state.Training = true
	state.RepClock = 0
	state.BoostUntil = 0
	state.NextOfferAt = os.clock() + cooldown()
	publish(player, state)
end

-- armed = may training start again without leaving the ring first. True when the stop IS the player leaving the
-- ring (or dying): they are outside already. False when they asked to stop while standing in it. (Found by QA:
-- a player who stepped out and back in within one server tick was never seen outside and could not train again.)
local function stop(player: Player, state: State, armed: boolean)
	if not state.Training then
		return
	end
	state.Training = false
	state.Armed = armed
	state.StillFor = 0
	state.BoostUntil = 0
	clearOffer(player, state)
	publish(player, state)
end

-- Offer and boost clock of one training player.
local function boostTick(player: Player, state: State, now: number)
	if state.BoostUntil ~= 0 and now >= state.BoostUntil then
		state.BoostUntil = 0
		state.NextOfferAt = now + cooldown()
		publish(player, state)
	end
	if state.OfferId ~= 0 and now > state.OfferUntil + Config.Boost.TapGraceSeconds then
		clearOffer(player, state) -- nobody tapped it: the cooldown starts again
		state.NextOfferAt = now + cooldown()
	end
	if state.BoostUntil == 0 and state.OfferId == 0 and now >= state.NextOfferAt then
		state.OfferId = random:NextInteger(1, 2 ^ 31 - 1)
		state.OfferUntil = now + Config.Boost.ButtonLifetime
		Net.Event("TrainOffer"):FireClient(player, state.OfferId, Config.Boost.ButtonLifetime)
	end
end

local function tickPlayer(player: Player, dt: number)
	local pad = Config.TrainPad
	do
		local data = Data[player]
		if not data then
			return
		end
		local state = stateOf(player)
		if state.Training then
			local inside = ring(player, pad.ServerMargin)
			if not inside then
				stop(player, state, true)
				return
			end
			boostTick(player, state, os.clock())
			local tier = data.DumbbellTier()
			local boosted = state.BoostUntil ~= 0
			local reps
			reps, state.RepClock = Logic.Reps(state.RepClock, dt, Logic.RepInterval(tier, boosted), pad.MaxCatchUpReps)
			if reps > 0 then
				local before = data.Power()
				local gain = Logic.Gain(tier, reps, boosted, before)
					* Passes:Multiplier(player, "DoubleTraining")
					* Boosts.Xp(player) -- XP Potion (Config/Boosts)
				data.Power(before + gain)
				state.Reps += reps
				player:SetAttribute("TrainGain", gain)
				player:SetAttribute("TrainReps", state.Reps)
				-- #74: the XP of this grant took the player over a level (or several): the LEVEL UP moment
				local levels, throwPower = TrainLevel.Gained(before, before + gain)
				if levels > 0 then
					state.LevelUps += 1
					player:SetAttribute("TrainLevelGain", throwPower)
					player:SetAttribute("TrainLevelUps", state.LevelUps)
				end
			end
		else
			local inside, still = ring(player, 0)
			if not inside then
				state.Armed = true
				state.StillFor = 0
			elseif state.Armed and still and player:GetAttribute("Throwing") ~= true then
				state.StillFor += dt
				if state.StillFor >= pad.EnterSeconds then
					start(player, state)
				end
			else
				state.StillFor = 0
			end
		end
	end
end

-- One player's error (a character torn down mid-tick, a bad save value) must not stop the others' training.
local function tick(dt: number)
	for _, player in Players:GetPlayers() do
		local ok, problem = pcall(tickPlayer, player, dt)
		if not ok then
			warn(`[Dumbbells] training tick failed for {player.Name}: {problem}`)
		end
	end
end

-- The player asked to stop (moved, jumped or pressed STOP). Always allowed.
function DumbbellTraining:Stop(player: Player)
	local state = states[player]
	if state then
		stop(player, state, false)
	end
end

-- The player tapped an x2 button. Counts only for their own active offer id, inside its lifetime, once.
function DumbbellTraining:Tap(player: Player, id: any): boolean
	local state = states[player]
	local now = os.clock()
	if not state or not state.Training or not Logic.TapValid(state.OfferId, state.OfferUntil, id, now) then
		return false
	end
	state.OfferId = 0
	state.BoostUntil = now + Config.Boost.DurationSeconds
	Net.Event("TrainOffer"):FireClient(player, 0, 0)
	publish(player, state)
	return true
end

function DumbbellTraining:IsTraining(player: Player): boolean
	local state = states[player]
	return state ~= nil and state.Training
end

function DumbbellTraining:DebugState(player: Player)
	local state = states[player]
	local inside, still = ring(player, 0)
	return {
		Training = state ~= nil and state.Training,
		Armed = state ~= nil and state.Armed,
		Reps = if state then state.Reps else 0,
		OfferId = if state then state.OfferId else 0,
		OfferLeft = if state and state.OfferId ~= 0 then state.OfferUntil - os.clock() else 0,
		BoostLeft = if state and state.BoostUntil ~= 0 then state.BoostUntil - os.clock() else 0,
		NextOfferIn = if state then state.NextOfferAt - os.clock() else 0,
		Inside = inside,
		Still = still,
	}
end

-- Studio scenarios: make the next offer due now instead of waiting out the cooldown.
function DumbbellTraining:DebugOfferNow(player: Player)
	local state = states[player]
	if state then
		state.NextOfferAt = 0
	end
end

function DumbbellTraining:DebugTap(player: Player, id: any): boolean
	return self:Tap(player, id)
end

function DumbbellTraining:Init()
	Net.Connect("TrainStop", function(player: Player)
		self:Stop(player)
	end, Config.RequestsPerSecond.Stop)
	Net.Connect("TrainBoostTap", function(player: Player, id: any)
		self:Tap(player, id)
	end, Config.Boost.MaxTapsPerSecond)
	Net.Event("TrainOffer") -- created up front so clients can connect before the first offer
end

function DumbbellTraining:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= Config.TrainPad.TickSeconds then
			local elapsed = math.min(acc, 1)
			acc = 0
			tick(elapsed)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("Training", false)
		player:SetAttribute("TrainReps", 0)
	end)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Training", false)
		player:SetAttribute("TrainReps", 0)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return DumbbellTraining
