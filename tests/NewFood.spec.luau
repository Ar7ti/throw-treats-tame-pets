--!strict
-- NEW FOOD! card: Logic/TreatOrder.Announce, the saved TreatAnnounced default.
local T = require("./T")
local Treats = require("../src/shared/Config/Treats")
local TreatOrder = require("../src/shared/Logic/TreatOrder")
local Template = require("../src/shared/Features/Services/DataService/Template")

T.test("TreatOrder.Announce: the lowest unowned treat once cash covers it, each treat once", function()
	local owned = { [Treats.Default] = true }
	local second = Treats.List[2]
	T.eq(TreatOrder.Announce(second.Price - 1, owned, 1), nil, "not yet affordable")
	T.eq(TreatOrder.Announce(second.Price, owned, 1), 2, "affordable: announce index 2")
	T.eq(TreatOrder.Announce(second.Price, owned, 2), nil, "already announced")
	owned[second.Id] = true
	T.eq(TreatOrder.Announce(1e30, owned, 2), 3, "after buying it the next one comes")
	local all = {}
	for _, t in Treats.List do
		all[t.Id] = true
	end
	T.eq(TreatOrder.Announce(1e30, all, 1), nil, "everything owned")
	T.eq(TreatOrder.Announce(second.Price, { [Treats.Default] = true }, nil :: any), 2, "junk announced = 0")
end)

T.test("TreatAnnounced is an additive saved key starting at the default treat", function()
	T.eq((Template :: any).Template.TreatAnnounced, 1, "default 1 (Carrot is owned from the start)")
	T.eq(Treats.List[1].Id, Treats.Default, "index 1 = the default treat")
end)
