--!strict
-- The Sell place (#105, ): the owner's Workspace.SellPlace opens the Sell window.
-- the zone is a visible cylinder rising
-- from its ZonePad (Config/WalkIn.Zones.Sell, Shared/Zones/WalkIn): touch it and the window opens, step out of it and
-- it closes (WalkIn.Rules.StayMargin of slack so it does not flicker on the line). Same rules as the Food Shop
-- (Logic/StallZone.Step): one open per entry that waits until the HUD can show it, the X keeps it closed until the
-- player leaves and comes back, a respawn starts fresh. One bounded check per PollSeconds; without the model on the
-- map nothing happens. The server never trusts this: it only opens a window (Services/PetInventory checks the
-- cylinder itself).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Animals).SellPlace
local Stall = require(Shared.Pets.SellStall)
local StallZone = require(Shared.Logic.StallZone)
local WalkIn = require(Shared.Zones.WalkIn)
local WalkInConfig = require(Shared.Config.WalkIn)
local Hud = require(Shared.Source.Features.App.Common.Hud)
local State = require(Shared.Source.Features.App.Screens.Shop._State)

local Controller = { Priority = 80 }

local function canShow(player: Player): boolean
	return Hud.ThrowPhase() == "Idle"
		and player:GetAttribute("Training") ~= true
		and not Hud.HasOverlay("Offline")
		and not Hud.HasOverlay("Egg")
end

function Controller:Start()
	local player = Players.LocalPlayer
	local state = StallZone.new()
	player.CharacterAdded:Connect(function()
		if StallZone.Reset(state, State.Current, Config.Window) == "Close" then
			State.Close(Config.Window)
		end
	end)
	local function poll()
		local zone = Stall.Zone()
		local now = false
		if zone then
			WalkIn.Draw(zone, WalkInConfig.Zones.Sell)
			now = Stall.Contains(player, if state.Within then WalkInConfig.Rules.StayMargin else 0)
			WalkIn.SetActive(zone, now)
		end
		local action = StallZone.Step(state, now, canShow(player), State.Current, Config.Window)
		if action == "Open" then
			State.Open(Config.Window)
		elseif action == "Close" then
			State.Close(Config.Window)
		end
		if player:GetAttribute("SellStallWithin") ~= state.Within then
			player:SetAttribute("SellStallWithin", state.Within) -- read by the Studio scenario walkin_*
		end
	end
	while true do
		task.wait(Config.PollSeconds)
		local ok, err = pcall(poll)
		if not ok then
			warn(`[SellStall] check failed: {err}`)
		end
	end
end

return Controller
