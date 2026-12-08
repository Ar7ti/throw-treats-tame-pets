--!strict
-- Fall guard: Logic/FallGuard with Config/FallGuard.
local T = require("./T")
local Config = require("../src/shared/Config/FallGuard")
local Logic = require("../src/shared/Logic/FallGuard")

T.test("FallGuard.Below: only under every floor of the map (lowest floor top ~-68.5), NaN too", function()
	T.ok(not Logic.Below(2.5), "the throw line")
	T.ok(not Logic.Below(-68.5 + 3), "standing on the lowest biome floor")
	T.ok(Config.MinY < -68.5 - 20, "MinY well below the lowest floor")
	T.ok(Config.MinY > -500, "and above FallenPartsDestroyHeight")
	T.ok(Logic.Below(Config.MinY - 1), "under the map")
	T.ok(Logic.Below(0 / 0), "NaN")
end)

T.test("FallGuard.StandY / Due: stands on the floor top; one rescue per cooldown", function()
	T.eq(Logic.StandY(2.5, 3), 5.5, "floor top + feet-to-root")
	T.eq(Logic.StandY(2.5, -1), 2.5, "a bad offset never sinks the root")
	T.ok(Logic.Due(10, nil), "first rescue")
	T.ok(not Logic.Due(10 + Config.CooldownSeconds / 2, 10), "inside the cooldown")
	T.ok(Logic.Due(10 + Config.CooldownSeconds, 10), "after it")
end)
