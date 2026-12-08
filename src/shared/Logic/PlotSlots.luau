--!strict
-- Pure pet-slot rules (B2, Lune-tested). Saved `PlotSlots` = slots the player has from cash (StartSlots..MaxSlots);
-- the ExtraSlots pass adds Config/Plot.PassSlots on top (past MaxSlots). The server (Services/PlotSlots) is the only
-- writer; Services/PetInventory asks `FreeKey` before placing a pet.
local Plot = require("../Config/Plot")

local PlotSlots = {}

export type Reason = "Ok" | "Max" | "NotEnoughCash"

-- A saved value read safely: whole number in StartSlots..MaxSlots (nil / junk = StartSlots).
function PlotSlots.Owned(saved: any): number
	if type(saved) ~= "number" or saved ~= saved then
		return Plot.StartSlots
	end
	return math.clamp(math.floor(saved), Plot.StartSlots, Plot.MaxSlots)
end

-- Price of the next cash slot for a player who owns `owned`, nil at MaxSlots.
function PlotSlots.NextPrice(owned: number): number?
	return Plot.SlotPrices[PlotSlots.Owned(owned) - Plot.StartSlots + 1]
end

-- May a player with `cash` and `owned` cash slots buy one more? (ok, reason, price).
function PlotSlots.CanBuy(cash: number, owned: any): (boolean, Reason, number?)
	local price = PlotSlots.NextPrice(PlotSlots.Owned(owned))
	if not price then
		return false, "Max", nil
	end
	if type(cash) ~= "number" or not (cash >= price) then -- NaN never buys
		return false, "NotEnoughCash", price
	end
	return true, "Ok", price
end

-- Slots the plot holds: cash slots + the pass bonus.
function PlotSlots.Total(owned: any, hasPass: boolean?): number
	return PlotSlots.Owned(owned) + (if hasPass then Plot.PassSlots else 0)
end

-- The most slots a player can reach (the "M" of "PETS N/M").
function PlotSlots.Cap(hasPass: boolean?): number
	return Plot.MaxSlots + (if hasPass then Plot.PassSlots else 0)
end

-- Pets on the plot now.
function PlotSlots.Placed(plot: { [string]: string }): number
	local n = 0
	for _ in plot do
		n += 1
	end
	return n
end

-- Load rule (nobody loses a placed pet): cash slots = max(saved or StartSlots, placed - pass bonus), within
-- StartSlots..MaxSlots. An old save (6 start slots before B2) with 6 pets placed keeps 6.
function PlotSlots.Migrate(saved: any, placed: number, hasPass: boolean?): number
	local bonus = if hasPass then Plot.PassSlots else 0
	return math.clamp(math.max(PlotSlots.Owned(saved), placed - bonus), Plot.StartSlots, Plot.MaxSlots)
end

-- The slot key for one more pet, or nil when `total` pets are already placed. Counts pets, not indexes, so a
-- plot saved with gaps ("1", "2", "6") never holds more than `total`.
function PlotSlots.FreeKey(plot: { [string]: string }, total: number): string?
	if PlotSlots.Placed(plot) >= total then
		return nil
	end
	for index = 1, PlotSlots.Cap(true) + PlotSlots.Placed(plot) do
		local key = tostring(index)
		if plot[key] == nil then
			return key
		end
	end
	return nil
end

return PlotSlots
