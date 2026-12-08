--!strict
-- Treadmills: tiers from Config/Treadmills at Map.Treadmills/Treadmill<t> (attr Tier,
-- part Belt). Bought with cash (OwnedTreadmills; check + spend in one step, no yield). The server counts steps
-- itself: every Detect.TickSeconds it looks at who stands on an owned belt and grants PowerPerStep every
-- 1 / StepsPerSecond s (x Dash.Multiplier while dashing; Stats.Steps). Taps while running (Net "TreadmillTap",
-- capped at Dash.MaxTapsPerSecond) start an X2 dash for Dash.DurationSeconds. No STOP minigame.
-- Published player attributes (HUD / visuals, invariant 5): OnTreadmill (Treadmill id or ""), TreadmillOwned (bool),
-- Dashing (bool). Studio: Treadmill:DebugState / DebugTap / DebugBuy on the DebugBridge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Notify = require(Shared.Features.Services.Notify.Notify)
local Audio = require(Shared.Config.Audio)
local soundController = require(Shared.Features.Services.SoundController.soundController)
local Net = require(Shared.Net.Net)
local Treadmills = require(Shared.Config.Treadmills)
local Format = require(Shared.Logic.Format)
local Training = require(Shared.Logic.Training)
local Passes = require(script.Parent.Parent.Monetization.Passes)
local Boosts = require(script.Parent.Parent.Parent.Lib.Boosts)

type State = {
	Tier: number?, -- belt the player stands on (owned or not)
	StepClock: number, -- seconds accumulated toward the next step
	DashUntil: number,
}

local Treadmill = { Priority = 55 }

local states: { [Player]: State } = {}

local function stateOf(player: Player): State
	local state = states[player]
	if not state then
		state = { Tier = nil, StepClock = 0, DashUntil = 0 }
		states[player] = state
	end
	return state
end

-- Belts by tier, from the Map contract (re-read when the map changes).
local function belts(): { [number]: BasePart }
	local found = {}
	local map = workspace:FindFirstChild("Map")
	local folder = map and map:FindFirstChild("Treadmills")
	if not folder then
		return found
	end
	for _, model in folder:GetChildren() do
		local tier = model:GetAttribute("Tier")
		local belt = model:FindFirstChild("Belt")
		if type(tier) == "number" and belt and belt:IsA("BasePart") then
			found[tier] = belt
		end
	end
	return found
end

local function tierUnder(player: Player, list: { [number]: BasePart }): number?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local detect = Treadmills.Detect
	for tier, belt in list do
		local localPos = belt.CFrame:PointToObjectSpace(root.Position)
		local half = belt.Size / 2
		if
			math.abs(localPos.X) <= half.X + detect.BeltMargin
			and math.abs(localPos.Z) <= half.Z + detect.BeltMargin
			and localPos.Y >= 0
			and localPos.Y <= half.Y + detect.MaxHeight
		then
			return tier
		end
	end
	return nil
end

local function owns(player: Player, tier: number): boolean
	local data = Data[player]
	local treadmill = Treadmills.List[tier]
	return data ~= nil and treadmill ~= nil and data.OwnedTreadmills()[treadmill.Id] == true
end

local function publish(player: Player, state: State)
	local treadmill = state.Tier and Treadmills.List[state.Tier]
	player:SetAttribute("OnTreadmill", if treadmill then treadmill.Id else "")
	player:SetAttribute("TreadmillOwned", state.Tier ~= nil and owns(player, state.Tier))
	player:SetAttribute("Dashing", os.clock() < state.DashUntil)
end

local function tick(dt: number)
	local list = belts()
	for _, player in Players:GetPlayers() do
		local data = Data[player]
		if data then
			local state = stateOf(player)
			local tier = tierUnder(player, list)
			if tier ~= state.Tier then
				state.Tier = tier
				state.StepClock = 0
			end
			if tier and owns(player, tier) then
				local treadmill = Treadmills.List[tier]
				local steps
				steps, state.StepClock =
					Training.Steps(state.StepClock, dt, treadmill.StepsPerSecond, Treadmills.Detect.MaxCatchUpSteps)
				if steps > 0 then
					local gain = Training.Gain(treadmill.Id, steps, os.clock() < state.DashUntil)
						* Passes:Multiplier(player, "DoubleTraining")
						* Boosts.Xp(player) -- XP Potion (Config/Boosts)
					data.Power(data.Power() + gain)
					data.Stats.Steps(data.Stats.Steps() + steps)
				end
			end
			publish(player, state)
		end
	end
end

-- X2 dash: only while running on an owned treadmill (the Net rate cap drops spam).
function Treadmill:Tap(player: Player): boolean
	local state = states[player]
	if not state or not state.Tier or not owns(player, state.Tier) then
		return false
	end
	state.DashUntil = os.clock() + Treadmills.Dash.DurationSeconds
	player:SetAttribute("Dashing", true)
	return true
end

-- Buy a tier: validate, then check + spend + grant in one step (no yield between).
function Treadmill:Buy(player: Player, id: any): (boolean, string)
	local data = Data[player]
	if not data or type(id) ~= "string" then
		return false, "BadRequest"
	end
	local cash = data.Cash()
	local ok, reason = Training.CanBuy(cash, data.OwnedTreadmills(), id)
	local treadmill = Treadmills.ById[id]
	if not ok or not treadmill then
		if reason == "NotEnoughCash" then
			Notify:ShowError(`Not enough cash! {treadmill.Name} costs {Format.Cash(treadmill.Price)}`, player)
		end
		return false, reason
	end
	data.Cash(cash - treadmill.Price)
	data.OwnedTreadmills[id](true)
	Notify:ShowSuccess(`{treadmill.Name} unlocked! Step on it to train.`, player)
	soundController:PlaySFX(Audio.Server.TreadmillUnlock, player)
	local state = states[player]
	if state then
		publish(player, state)
	end
	return true, "Bought"
end

function Treadmill:DebugState(player: Player)
	local state = states[player]
	return {
		Tier = state and state.Tier,
		Owned = state ~= nil and state.Tier ~= nil and owns(player, state.Tier),
		Dashing = state ~= nil and os.clock() < state.DashUntil,
	}
end

function Treadmill:DebugTap(player: Player)
	return self:Tap(player)
end

function Treadmill:DebugBuy(player: Player, id: string)
	return self:Buy(player, id)
end

function Treadmill:Init()
	Net.Connect("TreadmillTap", function(player: Player)
		self:Tap(player)
	end, Treadmills.Dash.MaxTapsPerSecond)
	Net.Handle("BuyTreadmill", function(player: Player, id: any)
		return self:Buy(player, id)
	end, Treadmills.RequestsPerSecond.Buy)
end

function Treadmill:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= Treadmills.Detect.TickSeconds then
			local elapsed = math.min(acc, 1)
			acc = 0
			tick(elapsed)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return Treadmill
