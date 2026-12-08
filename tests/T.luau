--!strict
-- Tiny test helper for Lune: T.test(name, fn) collects; T.run() executes and returns the failure count.

local T = {}

type Case = { name: string, fn: () -> () }
local cases: { Case } = {}

function T.test(name: string, fn: () -> ())
	table.insert(cases, { name = name, fn = fn })
end

function T.eq(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
	end
end

function T.near(actual: number, expected: number, tolerance: number, label: string?)
	if math.abs(actual - expected) > tolerance then
		error(`{label or "value"}: expected {expected} +- {tolerance}, got {actual}`, 2)
	end
end

function T.ok(condition: any, label: string?)
	if not condition then
		error(label or "expected true", 2)
	end
end

function T.throws(fn: () -> (), label: string?)
	if pcall(fn) then
		error(`{label or "call"}: expected an error`, 2)
	end
end

function T.run(): number
	local failed = 0
	for _, case in cases do
		local ok, err = pcall(case.fn)
		if ok then
			print(`  ok   {case.name}`)
		else
			failed += 1
			print(`  FAIL {case.name}\n       {err}`)
		end
	end
	print(`{#cases - failed}/{#cases} passed`)
	table.clear(cases)
	return failed
end

return T
