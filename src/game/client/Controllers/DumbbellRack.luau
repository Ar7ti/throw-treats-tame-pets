--!strict
-- Opens the dumbbell rack window while the local player stands on the BUY
-- circle of their OWN plot (Map.Plots.Plot<N> with attr Owner = UserId, Station.<BuyPad.Model>.<BuyPad.Part>) and
-- closes it when they step off. the circle is the cylinder Config/WalkIn.Zones.BuyPad standing on it
-- (drawn and tested by Shared/Zones/WalkIn like every walk-in zone; WalkIn.Rules.StayMargin of slack once in, the
-- server allows WalkIn.Rules.ServerMargin). Closing it with the X keeps it closed until the player steps off and on
-- again. It waits while the HUD cannot show it (the throw cutscene, training, an egg / offline overlay). One bounded
-- check per PollSeconds; the server never trusts this: it only opens a window, every sale is checked there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dumbbells = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Hud = require(ReplicatedStorage.Shared.Source.Features.App.Common.Hud)
local State = require(ReplicatedStorage.Shared.Source.Features.App.Screens.Shop._State)
local WalkIn = require(ReplicatedStorage.Shared.Zones.WalkIn)
local WalkInConfig = require(ReplicatedStorage.Shared.Config.WalkIn)

local DumbbellRack = { Priority = 82 }

local RACK = Dumbbells.Rack
local PAD = Dumbbells.BuyPad

local function ownPad(player: Player): BasePart?
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("Owner") == player.UserId then
			local station = plot:FindFirstChild("Station")
			local model = station and station:FindFirstChild(PAD.Model)
			local part = model and model:FindFirstChild(PAD.Part)
			return if part and part:IsA("BasePart") then part else nil
		end
	end
	return nil
end

local function onPad(player: Player, margin: number): boolean
	local pad = ownPad(player)
	if not pad then
		return false
	end
	WalkIn.Draw(pad, WalkInConfig.Zones.BuyPad)
	-- the training ring's cylinder, drawn and lit the same way as the shop zones
	local station = pad:FindFirstAncestor("Station")
	local anchor = station and station:FindFirstChild(Dumbbells.TrainPad.Anchor)
	if anchor and anchor:IsA("BasePart") then
		WalkIn.Draw(anchor, WalkInConfig.Zones.TrainRing)
		-- no glow while training; it comes back when the player leaves the ring
		local training = player:GetAttribute("Training") == true
		WalkIn.SetVisible(anchor, not training)
		WalkIn.SetActive(anchor, not training and WalkIn.Contains(player, anchor, WalkInConfig.Zones.TrainRing, 0))
	end
	local on = WalkIn.Contains(player, pad, WalkInConfig.Zones.BuyPad, margin)
	WalkIn.SetActive(pad, on)
	return on
end

local function canShow(player: Player): boolean
	return Hud.ThrowPhase() == "Idle"
		and player:GetAttribute("Training") ~= true
		and not Hud.HasOverlay("Offline")
		and not Hud.HasOverlay("Egg")
end

function DumbbellRack:Start()
	local player = Players.LocalPlayer
	local within = false -- standing on the circle (with the stay margin once in)
	local spent = false -- the window was opened (or closed by the X) during this visit
	player.CharacterAdded:Connect(function()
		within, spent = false, false
		State.Close(RACK.Window)
	end)
	local function poll()
		local now = onPad(player, if within then WalkInConfig.Rules.StayMargin else 0)
		if now ~= within then
			within = now
			spent = false
			if not now then
				State.Close(RACK.Window)
			end
		end
		if within and not spent and canShow(player) then
			spent = true
			State.Open(RACK.Window)
		end
		if player:GetAttribute("DumbbellRackWithin") ~= within then
			player:SetAttribute("DumbbellRackWithin", within) -- read by the Studio scenario dumbbell_rack_*
		end
	end
	while true do
		task.wait(RACK.PollSeconds)
		local ok, err = pcall(poll)
		if not ok then
			warn(`[DumbbellRack] check failed: {err}`)
		end
	end
end

return DumbbellRack
