--!strict
-- Where pets are sold (#105, ): the owner's Workspace.SellPlace, found by name
-- (Config/Animals.SellPlace) and only READ here: nothing in it is ever changed. Shared by the client (opens and
-- closes the Sell window) and the server (sells only to a player standing there).
-- SellStall.Zone() the ZonePad part, nil while the place has no SellPlace
-- SellStall.Contains(player, margin) is the living character inside the zone's cylinder (+ margin studs):
-- Config/WalkIn.Zones.Sell, Shared/Zones/WalkIn (client)
-- SellStall.ServerContains(player) the server's check (ServerMargin, a stretched body box refused)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config.Animals).SellPlace
local WalkIn = require(ReplicatedStorage.Shared.Zones.WalkIn)
local ZONE = require(ReplicatedStorage.Shared.Config.WalkIn).Zones.Sell

local SellStall = {}

function SellStall.Zone(): BasePart?
	local place = workspace:FindFirstChild(Config.Model)
	local zone = place and place:FindFirstChild(Config.Zone)
	return if zone and zone:IsA("BasePart") then zone else nil
end

function SellStall.Contains(player: Player, margin: number): boolean
	return WalkIn.Contains(player, SellStall.Zone(), ZONE, margin)
end

function SellStall.ServerContains(player: Player): boolean
	return WalkIn.ServerContains(player, SellStall.Zone(), ZONE)
end

return SellStall
