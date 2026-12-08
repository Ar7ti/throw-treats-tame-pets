--!strict
-- My Animals panel rules (block C), pure so Lune tests pin them:
-- Animals.SellPrice(rate) cash for selling a pet earning `rate` $/s
-- Animals.SizeTag(size) "HUGE" / "LARGE" / "BIG" / nil (Config/Animals.SizeTags)
-- Animals.BestPlot(rates, slots, unlocked) EQUIP BEST: which uids leave the plot and which go on it so the plot
-- holds the `unlocked` best-earning pets (nil, nil when it already does)
local Animals = require("../Config/Animals")

local Logic = {}

function Logic.SellPrice(rate: number): number
	if type(rate) ~= "number" or rate ~= rate or rate <= 0 then
		return 0
	end
	return math.floor(rate * Animals.SellIncomeSeconds)
end

function Logic.InUse(plot: { [string]: string }, hotbar: { [string]: string }, held: string): { [string]: string }
	local used: { [string]: string } = {}
	for _, uid in hotbar do
		used[uid] = "Hotbar"
	end
	for _, uid in plot do
		used[uid] = "On plot"
	end
	if held ~= "" then
		used[held] = "In hand"
	end
	return used
end

function Logic.UnusedQuote(rates: { [string]: number }, used: { [string]: string }): ({ string }, number, string)
	local uids = {}
	local total = 0
	for uid, rate in rates do
		local price = Logic.SellPrice(rate)
		if not used[uid] and price > 0 then
			table.insert(uids, uid)
			total += price
		end
	end
	table.sort(uids)
	return uids, total, table.concat(uids, ",")
end

function Logic.SizeTag(size: number): string?
	for _, tag in Animals.SizeTags do
		if size >= tag.MinSize then
			return tag.Label
		end
	end
	return nil
end

local function better(rates: { [string]: number }, a: string, b: string): boolean
	local ra, rb = rates[a] or 0, rates[b] or 0
	if ra ~= rb then
		return ra > rb
	end
	return (tonumber(a) or 0) < (tonumber(b) or 0)
end

-- rates: every owned pet's $/s by uid; slots: data.Plot (slot -> uid).
function Logic.BestPlot(
	rates: { [string]: number },
	slots: { [string]: string },
	unlocked: number
): ({ string }?, { string }?)
	local all = {}
	for uid in rates do
		table.insert(all, uid)
	end
	table.sort(all, function(a, b)
		return better(rates, a, b)
	end)
	local wanted: { [string]: boolean } = {}
	for index = 1, math.min(unlocked, #all) do
		wanted[all[index]] = true
	end
	local onPlot: { [string]: boolean } = {}
	local remove = {}
	for _, uid in slots do
		onPlot[uid] = true
		if not wanted[uid] then
			table.insert(remove, uid)
		end
	end
	local place = {}
	for index = 1, math.min(unlocked, #all) do
		if not onPlot[all[index]] then
			table.insert(place, all[index])
		end
	end
	if #place == 0 then
		return nil, nil
	end
	table.sort(remove, function(a, b)
		return better(rates, b, a)
	end)
	return remove, place
end

return Logic
