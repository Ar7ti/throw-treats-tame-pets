--!strict
-- First-time tutorial, server side. The server owns the step
-- (invariant 1): it advances only on what it sees itself, every Config/Tutorial.PollSeconds for each tutorial player
-- (bounded): a pet landed (saved Stats.PetsFound past the step's Mark), a pet on the own plot (saved Plot), the plot
-- paying (attribute IncomeRate, for the step's Seconds), dumbbell reps (attribute TrainReps, set by
-- DumbbellTraining), a second treat owned (saved OwnedTreats, TreatShop:Buy at the stall), and for the last step the
-- client's Net function "TutorialAck"(stepId) or the step's AutoSeconds. Each done step pays its Config cash once
-- per profile (saved Paid) in the same step as the advance, no yield; the last one also pays Config.Complete.
-- Net function "TutorialSkip"() ends it (Done, no rewards). Nothing is ever blocked: the tutorial only watches.
-- Player attributes: TutorialStep (step id, "" = none), TutorialIndex (1..Count, 0 = none), TutorialCount.
-- Event "TutorialReward"(payload) to the player on every done step (the client's payoff: confetti, "+$N").
-- Each done step is also logged to Roblox's onboarding funnel (AnalyticsService, pcall: never blocks the game).
-- Throw asks Tutorial:FirstPet(player, zoneIndex) at the landing of the first throw: the scripted gift pet.
-- Studio (DebugBridge): Tutorial:DebugState(player), Tutorial:DebugSet(player, stepIndex | stepId | "done").
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Tutorial)
local Pets = require(Shared.Config.Pets)
local Data = require(Shared.Features.Services.DataService.Data).server
local Logic = require(Shared.Logic.Tutorial)
local TreatOrder = require(Shared.Logic.TreatOrder)
local Net = require(Shared.Net.Net)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)

local TutorialService = { Priority = 95 }

type Session = { Index: number, StartedAt: number, Acked: boolean }
local sessions: { [Player]: Session } = {}

local function count(map: any, truthy: boolean?): number
	local n = 0
	if type(map) == "table" then
		for _, value in map do
			if not truthy or value then
				n += 1
			end
		end
	end
	return n
end

local function stateOf(data: any): Logic.State
	return Logic.Read(data.Tutorial())
end

local function sessionOf(player: Player, index: number): Session
	local session = sessions[player]
	if not session or session.Index ~= index then
		session = { Index = index, StartedAt = os.clock(), Acked = false }
		sessions[player] = session
	end
	return session
end

local function factsOf(player: Player, data: any, session: Session): Logic.Facts
	local rate = player:GetAttribute("IncomeRate")
	local reps = player:GetAttribute("TrainReps")
	return {
		PetsFound = data.Stats.PetsFound(),
		Placed = count(data.Plot()),
		IncomeRate = if type(rate) == "number" then rate else 0,
		StepSeconds = os.clock() - session.StartedAt,
		Reps = if type(reps) == "number" then reps else 0,
		Treats = count(data.OwnedTreats(), true),
		Acked = session.Acked,
	}
end

local function publish(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	local step, index = Logic.Current(stateOf(data))
	player:SetAttribute("TutorialStep", if step then step.Id else "")
	player:SetAttribute("TutorialIndex", index)
	player:SetAttribute("TutorialCount", Logic.Count)
end

local function write(data: any, state: Logic.State)
	data.Tutorial.Step(state.Step)
	data.Tutorial.Done(state.Done)
	data.Tutorial.Mark(state.Mark)
	data.Tutorial.Paid(state.Paid)
end

-- Checks the player's current step and, when it is done, advances and pays in one step (no yield).
local function evaluate(player: Player)
	local data = Data[player]
	if not data then
		return
	end
	local state = stateOf(data)
	local step, index = Logic.Current(state)
	if not step then
		sessions[player] = nil
		return
	end
	local session = sessionOf(player, index)
	local facts = factsOf(player, data, session)
	if not Logic.Complete(step, state, facts) then
		return
	end
	local nextTreat = TreatOrder.Next(data.OwnedTreats())
	local cash = data.Cash()
	local advance = Logic.Advance(state, facts, cash, if nextTreat then nextTreat.Price else nil)
	if not advance then
		return
	end
	local paid = advance.Cash + advance.CompleteCash
	if paid > 0 then
		data.Cash(CashCap.Add(cash, paid))
	end
	write(data, advance.State)
	sessions[player] = nil
	publish(player)
	-- Roblox onboarding funnel (Creator Dashboard): step N = the Nth tutorial step done, Count + 1 = finished
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, index, step.Id)
		if advance.Finished then
			AnalyticsService:LogOnboardingFunnelStepEvent(player, index + 1, "Complete")
		end
	end)
	Net.Event("TutorialReward"):FireClient(player, {
		Step = advance.StepId,
		Word = step.Done,
		Cash = advance.Cash,
		Finished = advance.Finished,
		Complete = advance.CompleteCash,
	})
end

-- The scripted gift of the first throw: Config.FirstPet when the player is on the first "Throw" step, has found no
-- pet since it began, and the throw landed in that pet's zone; else nil (the normal roll stands).
function TutorialService:FirstPet(player: Player, zoneIndex: number): (string?, string?)
	local data = Data[player]
	if not data then
		return nil, nil
	end
	local state = stateOf(data)
	local step, index = Logic.Current(state)
	local pet = Pets.ById[Config.FirstPet]
	if not step or index ~= 1 or step.Kind ~= "Throw" or not pet or pet.Zone ~= zoneIndex then
		return nil, nil
	end
	if data.Stats.PetsFound() > state.Mark then
		return nil, nil
	end
	return pet.Id, pet.Rarity
end

function TutorialService:Ack(player: Player, stepId: any): boolean
	local data = Data[player]
	if not data or type(stepId) ~= "string" then
		return false
	end
	local step, index = Logic.Current(stateOf(data))
	if not step or step.Id ~= stepId or step.Kind ~= "Ack" then
		return false
	end
	sessionOf(player, index).Acked = true
	evaluate(player)
	return true
end

function TutorialService:Skip(player: Player): boolean
	local data = Data[player]
	if not data then
		return false
	end
	local state = stateOf(data)
	if not Logic.Current(state) then
		return false
	end
	data.Tutorial.Done(true)
	sessions[player] = nil
	publish(player)
	return true
end

function TutorialService:DebugState(player: Player): { [string]: any }?
	local data = Data[player]
	if not data then
		return nil
	end
	local state = stateOf(data)
	local step, index = Logic.Current(state)
	local facts = if step then factsOf(player, data, sessionOf(player, index)) else nil
	return {
		Step = state.Step,
		Id = if step then step.Id else "",
		Done = state.Done,
		Mark = state.Mark,
		Paid = state.Paid,
		Facts = facts,
		Attribute = player:GetAttribute("TutorialStep"),
	}
end

-- Studio: put the player on a step (index or id; "done" ends it). The rewards of the steps before it count as paid;
-- the step's Mark is taken now (a "Throw" step then needs a new landed pet).
function TutorialService:DebugSet(player: Player, step: any): { [string]: any }?
	if not RunService:IsStudio() then
		return nil
	end
	local data = Data[player]
	if not data then
		return nil
	end
	if step == "done" then
		data.Tutorial.Done(true)
	else
		local index = if type(step) == "string" then Logic.Index(step) else step
		if type(index) ~= "number" or not Config.Steps[index] then
			return nil
		end
		local session = { Index = index, StartedAt = os.clock(), Acked = false }
		local facts = factsOf(player, data, session)
		write(data, { Step = index, Done = false, Mark = Logic.MarkFor(Config.Steps[index], facts), Paid = index - 1 })
		sessions[player] = session
	end
	publish(player)
	return self:DebugState(player)
end

function TutorialService:Init()
	Net.Event("TutorialReward")
	Net.Handle("TutorialAck", function(player, stepId)
		return self:Ack(player, stepId)
	end, Config.RequestsPerSecond)
	Net.Handle("TutorialSkip", function(player)
		return self:Skip(player)
	end, Config.RequestsPerSecond)
end

-- Studio: a NoProgress (Mock, never saved) profile starts with the tutorial OFF, so the other playtest scenarios never
-- meet it (rewards would move their exact cash checks); the tutorial_* scenarios switch it on with DebugSet. To
-- play it by hand in Studio, set the ServerStorage attribute StudioTutorial = true in Edit mode before Play.
local function studioDefault(player: Player, data: any)
	if
		RunService:IsStudio()
		and player:GetAttribute("DataMock") == true
		and ServerStorage:GetAttribute(Config.StudioAttribute) ~= true
	then
		data.Tutorial.Done(true)
	end
end

local function joined(player: Player)
	Data.Service:waitForData(player)
	local data = Data[player]
	if player.Parent == Players and data then
		studioDefault(player, data)
		publish(player)
	end
end

function TutorialService:Start()
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		sessions[player] = nil
	end)
	-- one bounded check per PollSeconds for every player still in the tutorial
	while true do
		task.wait(Config.PollSeconds)
		for _, player in Players:GetPlayers() do
			local stepId = player:GetAttribute("TutorialStep") -- nil until joined() published it
			if type(stepId) == "string" and stepId ~= "" and Data[player] then
				local ok, err = pcall(evaluate, player)
				if not ok then
					warn(`[Tutorial] {player.Name}: {err}`)
				end
			end
		end
	end
end

return TutorialService
