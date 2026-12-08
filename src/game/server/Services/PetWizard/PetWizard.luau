--!strict
-- Frosty the Pet Wizard: the server half of the lobby NPC (Config/PetWizard, Config/Fusion,
-- Config/PetLevels). Server-authoritative (invariant 1): every request needs the player standing within
-- PetWizard.ReachStuds of workspace.<PetWizard.Model>; the client only asks.
-- Function PetFuse(uids, shownFee) -> (ok, message, newUid?, mutation?, level?)
-- Logic/Fusion.Check (Count owned pets, same PetId + mutation, none on the plot, a next ladder step), fee =
-- Logic/Fusion.Fee of one input pet's level-1 $/s; the shown fee must match. Pay, remove the five and grant the
-- result through Lib/PetGrant (Fused: not a "found" pet; keeps the highest level) in one step, no yields.
-- Function PetLevelUp(uid, shownPrice) -> (ok, message, newLevel?, price?)
-- Logic/PetLevel.CanBuy on the pet's CURRENT $/s (Logic/PetEconomy.PetRate); the shown price must match. Pay and
-- write OwnedPet.Level in one step. A pet on the plot may be levelled (PlotService re-publishes its Rate / Level).
-- Answers go back to the window (it toasts them); the server sends no toast of its own.
-- Studio: `PetWizard:DebugForce(player, "Shiny" | "Normal" | nil)` fixes the next fusion's roll, `:Spot()` = where he
-- stands (scenarios teleport there).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local EggIncome = require(Shared.Logic.EggIncome)
local Fusion = require(Shared.Logic.Fusion)
local FusionConfig = require(Shared.Config.Fusion)
local Net = require(Shared.Net.Net)
local PetEconomy = require(Shared.Logic.PetEconomy)
local PetLevel = require(Shared.Logic.PetLevel)
local PetLevels = require(Shared.Config.PetLevels)
local Wizard = require(Shared.Config.PetWizard)
local HotbarData = require(ServerScriptService.Game.Lib.HotbarData)
local PetGrant = require(ServerScriptService.Game.Lib.PetGrant)

local PetWizard = { Priority = 60 }

local MAX_UID_LENGTH = 16
local random = Random.new()
local forced: { [Player]: string } = {}

local REASONS: { [string]: string } = {
	NotEnough = FusionConfig.Messages.NotEnough,
	Unknown = FusionConfig.Messages.Changed,
	NotSame = FusionConfig.Messages.NotSame,
	OnPlot = FusionConfig.Messages.OnPlot,
	Max = FusionConfig.Messages.Max,
	EventMutation = FusionConfig.Messages.EventMutation,
}

local function validUid(uid: any): boolean
	return type(uid) == "string" and #uid > 0 and #uid <= MAX_UID_LENGTH
end

-- Where he stands (his model's pivot), nil while the place has no model.
function PetWizard:Spot(): Vector3?
	local model = workspace:FindFirstChild(Wizard.Model)
	return if model and model:IsA("Model") then model:GetPivot().Position else nil
end

function PetWizard:Near(player: Player): boolean
	local spot = self:Spot()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not spot or not root or not root:IsA("BasePart") then
		return false
	end
	return (root.Position - spot).Magnitude <= Wizard.ReachStuds
end

local function roll(player: Player, mutation: string): string?
	local force = forced[player]
	forced[player] = nil
	if force == "Shiny" then
		return Fusion.Roll(mutation, function()
			return 0.999999
		end)
	elseif force == "Normal" then
		return Fusion.Roll(mutation, function()
			return 0
		end)
	end
	return Fusion.Roll(mutation, function()
		return random:NextNumber()
	end)
end

-- Fee the window must show for fusing pets of this id + mutation (level 1 rate of one input pet).
function PetWizard:FeeFor(player: Player, petId: string, mutation: string): number
	local data = Data[player]
	local best = if data then EggIncome.BestRate(data.Pets()) else 0
	return Fusion.Fee(PetEconomy.PetRate(petId, mutation, best, 1))
end

function PetWizard:Fuse(player: Player, uids: any, shownFee: any): (boolean, string, string?, string?, number?)
	local data = Data[player]
	if not data then
		return false, FusionConfig.Messages.Changed
	end
	if not self:Near(player) then
		return false, FusionConfig.Messages.NotNear
	end
	if type(uids) == "table" then
		for _, uid in uids do
			if not validUid(uid) then
				return false, FusionConfig.Messages.NotEnough
			end
		end
	end
	local pets = data.Pets()
	local ok, reason, petId, mutation = Fusion.Check(pets, data.Plot(), uids)
	if not ok or not petId or not mutation then
		return false, REASONS[reason] or FusionConfig.Messages.Changed
	end
	local fee = self:FeeFor(player, petId, mutation)
	if type(shownFee) ~= "number" or shownFee ~= fee then
		return false, FusionConfig.Messages.Changed
	end
	local cash = data.Cash()
	if cash < fee then
		return false, FusionConfig.Messages.NotEnoughCash
	end
	local result = roll(player, mutation)
	if not result then
		return false, FusionConfig.Messages.Max
	end
	local level = Fusion.ResultLevel(pets, uids)

	-- pay, remove the five, grant the one: no yields from here on (invariant 1)
	data.Cash(cash - fee)
	local remaining = table.clone(pets)
	local wasHeld = false
	for _, uid in uids do
		remaining[uid] = nil
		if data.HeldPet() == uid then
			wasHeld = true
		end
	end
	data.Pets(remaining)
	if wasHeld then
		data.HeldPet("")
		player:SetAttribute("HeldPet", "")
	end
	HotbarData.Clean(player)
	local newUid = PetGrant:Grant(player, petId, result, { Level = level, Fused = true })
	return true, "Fused", newUid, result, level
end

function PetWizard:LevelUp(player: Player, uid: any, shownPrice: any): (boolean, string, number?, number?)
	local data = Data[player]
	if not data or not validUid(uid) then
		return false, PetLevels.Messages.Unknown
	end
	if not self:Near(player) then
		return false, PetLevels.Messages.NotNear
	end
	local pets = data.Pets()
	local pet = pets[uid]
	if not pet then
		return false, PetLevels.Messages.Unknown
	end
	local rate = PetEconomy.PetRate(pet.Id, pet.Mutation, EggIncome.BestRate(pets), pet.Level)
	local cash = data.Cash()
	local ok, reason, price = PetLevel.CanBuy(cash, rate, pet.Level)
	if reason == "Max" or not price then
		return false, PetLevels.Messages.Max
	end
	if type(shownPrice) ~= "number" or shownPrice ~= price then
		return false, PetLevels.Messages.Changed
	end
	if not ok then
		return false, PetLevels.Messages.NotEnoughCash
	end
	local level = PetLevel.Read(pet.Level) + 1
	-- pay and level in one step, no yields
	data.Cash(cash - price)
	local updated = table.clone(pet)
	updated.Level = level
	data.Pets[uid](updated)
	return true, "Ok", level, price
end

function PetWizard:DebugForce(player: Player, kind: string?)
	if RunService:IsStudio() then
		forced[player] = kind
	end
end

function PetWizard:Init()
	Net.Handle("PetFuse", function(player, uids, shownFee)
		return self:Fuse(player, uids, shownFee)
	end, FusionConfig.PerSecond)
	Net.Handle("PetLevelUp", function(player, uid, shownPrice)
		return self:LevelUp(player, uid, shownPrice)
	end, PetLevels.PerSecond)
end

function PetWizard:Start()
	Players.PlayerRemoving:Connect(function(player)
		forced[player] = nil
	end)
	if not workspace:FindFirstChild(Wizard.Model) then
		warn(`[PetWizard] workspace.{Wizard.Model} missing: run tools/build/PetWizard.luau in Edit mode`)
	end
end

return PetWizard
