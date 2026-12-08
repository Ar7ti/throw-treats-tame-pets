--!strict
-- Dumbbell upgrades (#48, #75; no upgrade window). The server sells the NEXT tier only
-- (Logic/Dumbbells.CanBuy: wanted must be saved tier + 1, so a doubled request never buys two tiers) and checks +
-- spends + raises DumbbellTier in one step with no yield (invariant 1). Two ways in, the same sale:
-- "Pad" the hold-E prompt on the yellow circle (Services/Training/DumbbellPrompts): only for a player the
-- server sees standing over the BUY pad of their own plot;
-- The rack window is the same
-- "Pad" sale: the window only opens on the pad, and the server checks the pad again here;
-- "Banner" Function "BuyDumbbells"(wantedTier) -> (ok, reason), the UPGRADE button of the NEW EQUIPMENT banner:
-- only for a tier the server has announced to that player (saved DumbbellAnnounced).
-- Enough cash: bought at once, the stand on the plot follows the saved tier by itself and pops
-- (Services/Training/DumbbellStands), the purchase sound plays. Not enough: a "Not enough money" toast.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Notify = require(Shared.Features.Services.Notify.Notify)
local Net = require(Shared.Net.Net)
local Config = require(Shared.Config.Dumbbells)
local Logic = require(Shared.Logic.Dumbbells)
local Signs = require(Shared.Logic.UpgradeSigns)
local soundController = require(Shared.Features.Services.SoundController.soundController)
local Plot = require(script.Parent._DumbbellPlot)

local DumbbellShop = { Priority = 58 }

-- "Sign" = a tap on the BUY sign's button: Services/UpgradeSigns has checked the owner and the reach.
export type Source = "Pad" | "Banner" | "Sign"

function DumbbellShop:Buy(player: Player, wanted: any, source: Source): (boolean, string)
	local data = Data[player]
	if not data or type(wanted) ~= "number" then
		return false, "BadRequest"
	end
	if source == "Pad" then
		if not Plot.OnBuyPad(player) then
			Notify:ShowError(Config.Messages.NotOnPad, player)
			return false, "NotOnPad"
		end
	elseif source == "Banner" and not Logic.Offered(wanted, data.DumbbellAnnounced()) then
		return false, "NotOffered"
	end
	local cash = data.Cash()
	local ok, reason, nextTier = Logic.CanBuy(cash, data.DumbbellTier(), wanted)
	if not ok or not nextTier then
		if reason == "NotEnoughCash" then
			local text = if source == "Sign" and nextTier
				then Signs.ShortText(cash, nextTier.Price)
				else Config.Messages.NotEnough
			Notify:ShowError(text, player)
		end
		return false, reason
	end
	data.Cash(cash - nextTier.Price)
	data.DumbbellTier(wanted)
	if Config.Sounds.Purchase ~= "" then
		soundController:PlaySFX(Config.Sounds.Purchase, player)
	end
	return true, "Bought"
end

-- The next tier for the player through the prompt on the circle or the sign's button (the server picks the tier,
-- not the client).
function DumbbellShop:BuyNext(player: Player, source: Source?): (boolean, string)
	local data = Data[player]
	if not data then
		return false, "BadRequest"
	end
	local _, index = Config.Get(data.DumbbellTier())
	return self:Buy(player, index + 1, source or "Pad")
end

-- Studio scenarios (DebugBridge): what the server sees right now.
function DumbbellShop:DebugOnPad(player: Player): boolean
	return Plot.OnBuyPad(player)
end

function DumbbellShop:DebugBuy(player: Player, wanted: any, source: any)
	local ok, reason = self:Buy(player, wanted, if source == "Banner" then "Banner" else "Pad")
	return { Ok = ok, Reason = reason }
end

function DumbbellShop:Init()
	Net.Handle("BuyDumbbells", function(player: Player, wanted: any)
		return self:Buy(player, wanted, "Banner")
	end, Config.RequestsPerSecond.Buy)
	Net.Handle(Config.Rack.Remote, function(player: Player, wanted: any)
		return self:Buy(player, wanted, "Pad")
	end, Config.RequestsPerSecond.Buy)
end

return DumbbellShop
