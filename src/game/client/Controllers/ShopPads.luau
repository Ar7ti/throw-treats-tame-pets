--!strict
-- Opens the shop windows when the player steps onto a shop pad of the Map contract: workspace.Map.Shops.<Model>
-- (attr Shop = "TreatShop" | "EggShop", part Pad). One polling loop (bounded work: the pads of one folder), entering
-- a pad opens its window once; leaving the pad closes it. Works with the owner's real map as long as it keeps the
-- contract names/attributes. a pad is the cylinder Config/WalkIn.Zones.ShopPad standing on it, drawn
-- and tested by Shared/Zones/WalkIn exactly like the Food Shop and Sell stalls.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local State = require(ReplicatedStorage.Shared.Source.Features.App.Screens.Shop._State)
local WalkIn = require(ReplicatedStorage.Shared.Zones.WalkIn)
local WalkInConfig = require(ReplicatedStorage.Shared.Config.WalkIn)

local ShopPads = { Priority = 80 }

local POLL_SECONDS = 0.25
local ZONE = WalkInConfig.Zones.ShopPad
local WINDOW_BY_SHOP = { TreatShop = "Treats", EggShop = "Eggs" }

function ShopPads:Start()
	local player = Players.LocalPlayer
	local inside: string? = nil
	while true do
		task.wait(POLL_SECONDS)
		local map = Workspace:FindFirstChild("Map")
		local shops = map and map:FindFirstChild("Shops")
		local found: string? = nil
		if shops then
			for _, model in shops:GetChildren() do
				local window = WINDOW_BY_SHOP[model:GetAttribute("Shop") :: any]
				local pad = model:FindFirstChild("Pad")
				if window and pad and pad:IsA("BasePart") then
					WalkIn.Draw(pad, ZONE)
					local margin = if inside == window then WalkInConfig.Rules.StayMargin else 0
					local on = found == nil and WalkIn.Contains(player, pad, ZONE, margin)
					WalkIn.SetActive(pad, on)
					if on then
						found = window
					end
				end
			end
		end
		if found ~= inside then
			if inside then
				State.Close(inside)
			end
			if found then
				State.Open(found)
			end
			inside = found
		end
	end
end

return ShopPads
