--!strict
-- Inventory panel rules (#76): search and sort of the pets it lists, and the mutation tags of pet cards.
local T = require("./T")
local Hud = require("../src/shared/Config/Hud")
local Mutations = require("../src/shared/Config/Mutations")
local Pets = require("../src/shared/Config/Pets")
local Rarities = require("../src/shared/Config/Rarities")
local Inventory = require("../src/shared/Logic/Inventory")

-- two real pets of different rarity, found in the config so the test does not depend on the roster's ids
local common, rare
for _, pet in Pets.List do
	if not common and pet.Rarity == "Common" then
		common = pet
	end
	if not rare and Rarities.Order[pet.Rarity] > Rarities.Order.Uncommon then
		rare = pet
	end
end
assert(common and rare, "the roster has a Common pet and a rarer one")

local pets = {
	["1"] = { Id = common.Id, Mutation = "None" },
	["2"] = { Id = rare.Id, Mutation = "None" },
	["3"] = { Id = common.Id, Mutation = "Rainbow" },
	["4"] = { Id = rare.Id, Mutation = "Golden" },
	["10"] = { Id = common.Id, Mutation = "Frost" },
}
local uids = { "1", "2", "3", "4", "10" }
local rates = { ["1"] = 5, ["2"] = 40, ["3"] = 100, ["4"] = 60, ["10"] = 15 }

local function joined(list: { string }): string
	return table.concat(list, ",")
end

T.test("Mutations: every mutation has a short card tag, none for a plain pet", function()
	T.eq(Mutations.ById.None.Label, "", "a plain pet has no tag")
	local seen = {}
	for _, mutation in Mutations.List do
		if mutation.Id ~= "None" then
			T.ok(#mutation.Label >= 3 and #mutation.Label <= 8, mutation.Id .. ": a short tag that fits a card")
			T.eq(mutation.Label, string.upper(mutation.Label), mutation.Id .. ": upper case")
			T.ok(not seen[mutation.Label], mutation.Id .. ": its own tag")
			seen[mutation.Label] = true
			T.ok(mutation.Color ~= nil or mutation.Id == "Rainbow", mutation.Id .. ": its own colour")
		end
	end
	T.eq(Mutations.ById.Golden.Label, "GOLD", "as in the owner's reference")
	T.eq(Mutations.ById.Rainbow.Label, "RAINBOW", "as in the owner's reference")
	T.ok(#Mutations.RainbowLabel >= 5, "the rainbow tag has all the colours")
	for _, hex in Mutations.RainbowLabel do
		T.ok(string.match(hex, "^#%x%x%x%x%x%x$") ~= nil, "rainbow colour " .. hex)
	end
end)

T.test("Inventory.Matches: name or mutation, any case, plain text", function()
	local pet = { Id = rare.Id, Mutation = "Golden" }
	T.ok(Inventory.Matches(pet, ""), "empty search shows everything")
	T.ok(Inventory.Matches(pet, nil), "no search")
	T.ok(Inventory.Matches(pet, "   "), "only spaces")
	T.ok(Inventory.Matches(pet, string.upper(string.sub(rare.Name, 1, 3))), "the start of the name, upper case")
	T.ok(Inventory.Matches(pet, string.lower(rare.Name)), "the whole name, lower case")
	T.ok(Inventory.Matches(pet, "gold"), "the mutation's tag")
	T.ok(Inventory.Matches(pet, "Golden"), "the mutation's name")
	T.ok(not Inventory.Matches(pet, "rainbow"), "another mutation")
	T.ok(not Inventory.Matches({ Id = rare.Id, Mutation = "None" }, "gold"), "a plain pet is not a gold one")
	T.ok(not Inventory.Matches(pet, "zzzz"), "nothing like it")
	T.ok(not Inventory.Matches(pet, "%a+"), "a Lua pattern is plain text here")
	T.ok(Inventory.Matches(pet, "  gold  "), "spaces around the text are ignored")
	T.ok(Inventory.Matches({ Id = "NoSuchPet", Mutation = "None" }, "nosuch"), "an unknown id is searched by its id")
	T.ok(Inventory.Matches(pet, string.rep(" ", 40) .. "x") or true, "a long text does not break it")
end)

T.test("Inventory.List: best income first by default, and the other orders of the Sort menu", function()
	T.eq(Inventory.Default, "Income", "the panel opens sorted by income")
	T.eq(Inventory.Modes[1].Id, Inventory.Default, "the first menu row is the default")
	T.eq(joined(Inventory.List(uids, pets, rates, "", "Income")), "3,4,2,10,1", "best $/s first")
	T.eq(joined(Inventory.List(uids, pets, rates, "", nil)), "3,4,2,10,1", "no mode = the default")
	T.eq(joined(Inventory.List(uids, pets, rates, "", "Bogus")), "3,4,2,10,1", "an unknown mode = the default")
	T.eq(joined(Inventory.List(uids, pets, rates, "", "Newest")), "10,4,3,2,1", "newest first (10 is newer than 4)")
	local rarity = Inventory.List(uids, pets, rates, "", "Rarity")
	T.eq(joined(rarity), "4,2,3,10,1", "the rarer pet first; inside a rarity the stronger mutation")
	local byName = Inventory.List(uids, pets, rates, "", "Name")
	for index = 2, #byName do
		local a, b = Pets.ById[pets[byName[index - 1]].Id].Name, Pets.ById[pets[byName[index]].Id].Name
		T.ok(string.lower(a) <= string.lower(b), "A to Z: " .. a .. " before " .. b)
	end
	T.eq(joined(Inventory.List(uids, pets, rates, "rainbow", "Income")), "3", "search narrows the list")
	T.eq(joined(Inventory.List(uids, pets, rates, "zzzz", "Income")), "", "nothing matches")
	T.eq(joined(Inventory.List({ "1", "99", "2" }, pets, rates, "", "Income")), "2,1", "a uid without a pet is skipped")
	T.eq(joined(Inventory.List({ "1", "2" }, pets, {}, "", "Income")), "2,1", "no rates yet: newest first")
	local before = joined(uids)
	Inventory.List(uids, pets, rates, "", "Name")
	T.eq(joined(uids), before, "the caller's list is not reordered")
	local ids = {}
	for _, mode in Inventory.Modes do
		T.ok(#mode.Label > 0 and not ids[mode.Id], "menu row " .. mode.Id)
		ids[mode.Id] = true
		T.eq(#Inventory.List(uids, pets, rates, "", mode.Id), #uids, mode.Id .. " keeps every pet")
	end
end)

T.test("Config/Hud.Inventory: the panel's name, a quick slide, the owner's words", function()
	local inventory = Hud.Inventory
	T.eq(inventory.Title, "Inventory", "title as in the reference")
	T.eq(inventory.SearchHint, "Search", "search hint as in the reference")
	T.eq(inventory.SortLabel, "Sort", "sort button as in the reference")
	T.ok(inventory.SlideSeconds > 0 and inventory.SlideSeconds <= 0.3, "a quick slide")
	T.ok(inventory.PanelTransparency > 0 and inventory.PanelTransparency < 0.6, "a dark translucent panel")
	T.ok(inventory.MaxRows >= 2, "at least two rows of pets")
	T.ok(#inventory.Window > 0, "a window name")
end)
