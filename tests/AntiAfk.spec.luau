--!strict
-- Anti-AFK rejoin rules: Logic/AntiAfk with Config/AntiAfk.
local T = require("./T")
local Config = require("../src/shared/Config/AntiAfk")
local Logic = require("../src/shared/Logic/AntiAfk")

T.test("AntiAfk.ShouldAsk: once per idle stretch, before Roblox's 20-minute kick", function()
	T.ok(Config.RejoinAfterIdleSeconds < 20 * 60 - 120, "asks at least one Idled tick (2 min) before the kick")
	T.ok(not Logic.ShouldAsk(120, false), "2 min idle: no")
	T.ok(Logic.ShouldAsk(Config.RejoinAfterIdleSeconds, false), "at the threshold: yes")
	T.ok(not Logic.ShouldAsk(Config.RejoinAfterIdleSeconds + 120, true), "already asked: no")
	T.ok(not Logic.ShouldAsk("x", false), "junk: no")
end)

T.test("AntiAfk.Eligible: training or on the own plot", function()
	T.ok(Logic.Eligible(true, false), "training")
	T.ok(Logic.Eligible(false, true), "on the own plot")
	T.ok(not Logic.Eligible(false, false), "elsewhere: Roblox's kick stays")
end)

T.test("AntiAfk.Plan: the same server only while someone stays, then any server", function()
	local busy = Logic.Plan(2, "job")
	T.eq(busy[1], "job", "others stay: this server first")
	T.eq(busy[#busy], "", "then any server")
	local alone = Logic.Plan(0, "job")
	for _, id in alone do
		T.eq(id, "", "alone: never this server (it closes)")
	end
	T.ok(#alone >= 1, "at least one try")
end)

T.test("AntiAfk.Payload / Read: only a teleport from this place resumes", function()
	local join = { SourcePlaceId = 42, TeleportData = Logic.Payload(true) }
	local r = Logic.Read(join, 42)
	T.ok(r ~= nil and r.Training == true, "training resumes")
	T.eq(Logic.Read(join, 7), nil, "another place: ignored")
	T.eq(Logic.Read({ SourcePlaceId = 42, TeleportData = "x" }, 42), nil, "junk data: ignored")
	T.eq(Logic.Read(nil, 42), nil, "no join data")
	local idle = Logic.Read({ SourcePlaceId = 42, TeleportData = Logic.Payload(false) }, 42)
	T.ok(idle ~= nil and idle.Training == false, "plot AFK: nothing to resume")
end)
