--!strict
-- Any current treat can be bought for its listed price. Old ids still count for ownership.
-- Next returns the lowest unowned treat for the pacing simulation's cheapest-first strategy.
local Treats = require("../Config/Treats")

local TreatOrder = {}

function TreatOrder.Owns(owned: { [string]: boolean }, treatId: string): boolean
	if owned[treatId] then
		return true
	end
	for old, new in Treats.Retired do
		if new == treatId and owned[old] then
			return true
		end
	end
	return false
end

function TreatOrder.Next(owned: { [string]: boolean }): Treats.Treat?
	for _, treat in Treats.List do
		if not TreatOrder.Owns(owned, treat.Id) then
			return treat
		end
	end
	return nil
end

function TreatOrder.CanBuy(cash: number, owned: { [string]: boolean }, treatId: string): (boolean, string)
	local treat = Treats.ById[treatId]
	if not treat or treat.Id ~= treatId then -- unknown or a retired alias
		return false, "Unknown"
	end
	if TreatOrder.Owns(owned, treatId) then
		return false, "Owned"
	end
	if cash < treat.Price then
		return false, "NotEnoughCash"
	end
	return true, "Ok"
end

-- NEW FOOD! card (Config/Treats.Banner): the Treats.List index to announce now, or nil. It is the lowest unowned
-- treat, once the cash covers it, and only past the highest index already announced (each treat once, ever).
function TreatOrder.Announce(cash: number, owned: { [string]: boolean }, announced: number): number?
	local nextTreat = TreatOrder.Next(owned)
	if not nextTreat or cash < nextTreat.Price then
		return nil
	end
	local index = table.find(Treats.List, nextTreat)
	if not index or index <= (if type(announced) == "number" then announced else 0) then
		return nil
	end
	return index
end

return TreatOrder
