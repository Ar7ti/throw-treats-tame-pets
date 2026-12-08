--!strict
-- Pure rules of the server-wide pet line (Config/PetAnnounce): which reveals are announced and the line's words.
local Config = require("../Config/PetAnnounce")
local Rarities = require("../Config/Rarities")
local Mutations = require("../Config/Mutations")
local Pets = require("../Config/Pets")
local Format = require("./Format")

local PetAnnounce = {}

-- payload = a ThrowRevealed payload; me = the local player's UserId (nil on the server / in tests)
function PetAnnounce.Should(payload: { [string]: any }?, me: number?): boolean
	if not Config.Enabled or type(payload) ~= "table" then
		return false
	end
	if me ~= nil and payload.UserId == me then
		return false
	end
	if type(payload.PetId) ~= "string" or not Pets.ById[payload.PetId] then
		return false
	end
	local order = Rarities.Order[payload.Rarity :: any]
	if order and order >= Rarities.Order[Config.MinRarity] then
		return true
	end
	return Config.Mutations[payload.Mutation :: any] == true
end

local function esc(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- RichText words: "★ Kirill found an EPIC Aurora Frost Fox! (1 in 250)" in the rarity / mutation colours
function PetAnnounce.Text(payload: { [string]: any }, name: string): string
	local pet = Pets.ById[payload.PetId]
	local rarity = Rarities.ById[payload.Rarity :: any] or Rarities.ById[pet.Rarity]
	local mut = Mutations.ById[payload.Mutation :: any]
	local mutWord = ""
	if mut and mut.Id ~= "None" and mut.Name ~= "" then
		local col = mut.Color or (mut.Gradient and mut.Gradient[1]) or "#FFFFFF"
		if mut.Id == "Rainbow" then
			mutWord = '<font color="#FF6B6B">R</font><font color="#FFB13D">a</font><font color="#FFE14D">i</font>'
				.. '<font color="#6EE07A">n</font><font color="#4FB4FF">b</font><font color="#9B6BFF">o</font>'
				.. '<font color="#FF6BD5">w</font> '
		else
			mutWord = `<font color="{col}">{esc(mut.Name)}</font> `
		end
	end
	local word = string.upper(rarity.Name)
	local article = if word:match("^[AEIOU]") then "an" else "a"
	local odds = tonumber(payload.Odds)
	local tail = if odds and odds > 1
		then ` <font transparency="0.25">(1 in {Format.Commas(math.floor(odds))})</font>`
		else ""
	return `{Config.Star} <b>{esc(name)}</b> found {article} <font color="{rarity.Color}">{word}</font> {mutWord}`
		.. `<font color="{rarity.Color}">{esc(pet.Name)}</font>!{tail}`
end

-- the queue keeps the newest Config.Queue lines
function PetAnnounce.Push(queue: { any }, item: any)
	table.insert(queue, item)
	while #queue > Config.Queue do
		table.remove(queue, 1)
	end
end

return PetAnnounce
