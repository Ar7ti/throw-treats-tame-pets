--!strict
-- Median plot income and cash-in-hand at minute marks: `lune run tests/pacing/income [runs]`.
local process = require("@lune/process")
local Format = require("../../src/shared/Logic/Format")
local Sim = require("./Sim")

local runs = tonumber(process.args[1]) or 30
for _, minute in { 1, 2, 3, 5, 8, 10, 12, 15, 20, 25, 30, 35, 40, 45, 50, 60, 75, 90, 120, 150, 180, 240 } do
	local incomes = {}
	for seed = 1, runs do
		table.insert(incomes, Sim.Run(seed, minute * 60).Income)
	end
	print(string.format("%4d min  income %s/s", minute, Format.Cash(Sim.Median(incomes))))
end
