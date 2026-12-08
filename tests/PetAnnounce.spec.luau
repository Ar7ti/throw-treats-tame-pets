--!strict
-- Server-wide pet line: Logic/PetAnnounce with Config/PetAnnounce.
local T = require("./T")
local Config = require("../src/shared/Config/PetAnnounce")
local Logic = require("../src/shared/Logic/PetAnnounce")

T.test("PetAnnounce.Should: Epic or rarer, or a rare mutation; never your own throw", function()
	T.ok(Logic.Should({ UserId = 1, PetId = "FrostFox", Rarity = "Epic", Mutation = "None" }, 2), "an Epic")
	T.ok(not Logic.Should({ UserId = 1, PetId = "ScarfPenguin", Rarity = "Rare", Mutation = "None" }, 2), "a Rare")
	T.ok(not Logic.Should({ UserId = 1, PetId = "SnowMouse", Rarity = "Common", Mutation = "Golden" }, 2), "Golden")
	T.ok(Logic.Should({ UserId = 1, PetId = "SnowMouse", Rarity = "Common", Mutation = "Rainbow" }, 2), "Rainbow")
	T.ok(not Logic.Should({ UserId = 2, PetId = "FrostFox", Rarity = "Epic", Mutation = "None" }, 2), "own throw")
	T.ok(not Logic.Should({ UserId = 1, PetId = "Nope", Rarity = "Epic" }, 2), "unknown pet")
	T.ok(not Logic.Should(nil, 2), "no payload")
end)

T.test("PetAnnounce.Text: name, rarity word, mutation, pet, odds; RichText-safe", function()
	local s = Logic.Text({ PetId = "FrostFox", Rarity = "Epic", Mutation = "Aurora", Odds = 1250 }, "A<b>")
	T.ok(s:find("found an", 1, true) ~= nil, "an EPIC")
	T.ok(s:find("EPIC", 1, true) ~= nil and s:find("Aurora", 1, true) ~= nil, "rarity + mutation")
	T.ok(s:find("Frost Fox", 1, true) ~= nil and s:find("1,250", 1, true) ~= nil, "pet + odds")
	T.ok(s:find("A&lt;b&gt;", 1, true) ~= nil, "the player name is escaped")
	local c = Logic.Text({ PetId = "SnowMouse", Rarity = "Common", Mutation = "Rainbow", Odds = 1 }, "Kid")
	T.ok(c:find("found a ", 1, true) ~= nil and c:find("(1 in", 1, true) == nil, "a COMMON, no odds for 1 in 1")
end)

T.test("PetAnnounce.Push keeps the newest Queue lines", function()
	local q = {}
	for i = 1, Config.Queue + 2 do
		Logic.Push(q, i)
	end
	T.eq(#q, Config.Queue, "bounded")
	T.eq(q[#q], Config.Queue + 2, "newest kept")
end)
