--!strict
-- "While you were away" (#77, ): the look and words of the window live in Config/Income; the rule
-- that pays the offline income is tested in tests/PetEconomy.spec.luau.
local T = require("./T")
local Income = require("../src/shared/Config/Income")

T.test("Config/Income.OfflineWindow: the owner's words, green money, one short bright window", function()
	local look = Income.OfflineWindow
	T.ok(string.find(look.Title, "While you were away", 1, true) == 1, "title: " .. look.Title)
	T.eq(look.Button, "COLLECT", "one button to collect")
	T.ok(string.find(look.Detail, "%s", 1, true) ~= nil, "the detail line carries the time counted")
	T.ok(string.find(string.format(look.Detail, "2h 14m"), "2h 14m", 1, true) ~= nil, "and formats")
	T.ok(#look.DetailShort > 0, "a line for a grant without a time")
	local r, g, b = string.match(look.MoneyColor, "^#(%x%x)(%x%x)(%x%x)$")
	T.ok(r ~= nil, "money colour is a hex colour")
	T.ok(tonumber(g, 16) > 200 and tonumber(r, 16) < 140 and tonumber(b, 16) < 140, "the money is green")
	T.ok(look.BackTransparency > 0 and look.BackTransparency < 0.7, "a translucent dark plate behind the text")
	T.ok(look.Width > look.Height and look.Height <= 480, "short and wide")
	T.ok(look.MinWidth <= 330 and look.MinHeight <= 240, "fits a 667 x 330 phone")
	T.ok(look.ButtonHeight >= 80, "a big button")
	T.ok(look.PopSeconds > 0 and look.PopSeconds <= 0.5, "a quick pop")
	T.ok(look.CentreY > 0.3 and look.CentreY < 0.6, "in the middle of the screen")
	T.ok(Income.OfflineMinSeconds >= 30, "short absences still show no window")
end)
