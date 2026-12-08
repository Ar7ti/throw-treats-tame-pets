--!strict
-- Lune test runner: `lune run tests/run`. Exits 1 when any test fails.
-- Every *.spec.luau in tests/ runs automatically (sorted): adding a spec = adding a file, no list to edit.
local fs = require("@lune/fs")
local process = require("@lune/process")
local T = require("./T")

local specs = {}
for _, name in fs.readDir("tests") do
	local spec = string.match(name, "^(.+)%.spec%.luau$")
	if spec then
		table.insert(specs, spec)
	end
end
table.sort(specs)

for _, spec in specs do
	print(spec)
	require(`./{spec}.spec`)
end
-- Specs only register tests; run them all at once.
local failed = T.run()
process.exit(if failed > 0 then 1 else 0)
