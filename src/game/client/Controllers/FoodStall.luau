--!strict
-- The blue food stall (#79, ): walking into its zone opens the Food Shop, walking away closes it,
-- the same way the other pads of the game open their windows. The stall is the owner's model, found by name
-- (Config/Treats.Stall: workspace.LocalPlotProps.FoodShop.ZonePad). the zone is a
-- visible cylinder rising from the pad (Config/WalkIn.Zones.Food, Shared/Zones/WalkIn): touch it and the window
-- opens, step out of it and it closes (WalkIn.Rules.StayMargin of slack so it does not flicker on the line).
-- Closing the window with its X keeps it closed until the player has left the zone and come back. One bounded check per PollSeconds;
-- without the stall on the map nothing happens. The server never trusts this: it only opens a window.
-- (2026-11-25, "it sometimes does not open"): the rules are Logic/StallZone. Entering arms one open that waits
-- until the HUD can show it (an entry during a throw cutscene, training or an egg / offline overlay used to spend the
-- open on a window nobody could see); a respawn starts fresh; and one failing check no longer ends the loop for the
-- rest of the session.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Treats = require(ReplicatedStorage.Shared.Config.Treats)
local StallZone = require(ReplicatedStorage.Shared.Logic.StallZone)
local WalkIn = require(ReplicatedStorage.Shared.Zones.WalkIn)
local WalkInConfig = require(ReplicatedStorage.Shared.Config.WalkIn)
local Hud = require(ReplicatedStorage.Shared.Source.Features.App.Common.Hud)
local State = require(ReplicatedStorage.Shared.Source.Features.App.Screens.Shop._State)

local FoodStall = { Priority = 80 }

local SETTINGS = Treats.Stall
local ZONE = WalkInConfig.Zones.Food

local function zonePart(): BasePart?
	local folder = workspace:FindFirstChild(SETTINGS.Folder)
	local stall = folder and folder:FindFirstChild(SETTINGS.Model)
	local zone = stall and stall:FindFirstChild(SETTINGS.Zone)
	return if zone and zone:IsA("BasePart") then zone else nil
end

-- Is the living character inside the stall's cylinder (+ margin studs): Shared/Zones/WalkIn.
local function inside(player: Player, zone: BasePart, margin: number): boolean
	return WalkIn.Contains(player, zone, ZONE, margin)
end

-- The window is seen only on the walking HUD: not in the throw cutscene, not while training, not under an overlay.
local function canShow(player: Player): boolean
	return Hud.ThrowPhase() == "Idle"
		and player:GetAttribute("Training") ~= true
		and not Hud.HasOverlay("Offline")
		and not Hud.HasOverlay("Egg")
end

function FoodStall:Start()
	local player = Players.LocalPlayer
	local state = StallZone.new()
	player.CharacterAdded:Connect(function()
		if StallZone.Reset(state, State.Current, SETTINGS.Window) == "Close" then
			State.Close(SETTINGS.Window)
		end
	end)
	local function poll()
		local zone = zonePart()
		local now = false
		if zone then
			WalkIn.Draw(zone, ZONE)
			-- in: the cylinder itself; out: only past it plus a hair (no flicker exactly on the line)
			now = inside(player, zone, if state.Within then WalkInConfig.Rules.StayMargin else 0)
			WalkIn.SetActive(zone, now)
		end
		local action = StallZone.Step(state, now, canShow(player), State.Current, SETTINGS.Window)
		if action == "Open" then
			State.Open(SETTINGS.Window)
		elseif action == "Close" then
			State.Close(SETTINGS.Window)
		end
		if player:GetAttribute("FoodStallWithin") ~= state.Within then
			player:SetAttribute("FoodStallWithin", state.Within) -- read by Studio scenarios food_stall_*
		end
	end
	while true do
		task.wait(SETTINGS.PollSeconds)
		local ok, err = pcall(poll)
		if not ok then
			warn(`[FoodStall] check failed: {err}`)
		end
	end
end

return FoodStall
