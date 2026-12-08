--!strict
-- THROW POWER slider (block C, ): Net "SetChosenPower"(number) -> player attribute ChosenPower,
-- session only (never saved), clamped by Logic/ChosenPower against the player's power (nil = full power). Throw reads
-- it through ChosenPower.Effective, so a stale value can never beat the real power.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ChosenPower = require(Shared.Logic.ChosenPower)
local Data = require(Shared.Features.Services.DataService.Data).server
local Net = require(Shared.Net.Net)

local ThrowPower = { Priority = 60 }

function ThrowPower:Set(player: Player, value: any): number?
	local data = Data[player]
	if not data then
		return nil
	end
	local chosen = ChosenPower.Clamp(value, data.Power())
	player:SetAttribute("ChosenPower", chosen)
	return chosen
end

function ThrowPower:Init()
	Net.Connect("SetChosenPower", function(player, value)
		self:Set(player, value)
	end)
end

return ThrowPower
