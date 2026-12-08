--!strict
-- Auto-loads every ModuleScript under a folder (subfolders included) as a service / controller:
-- local MyService = { Priority = 50 } -- lower runs first; default 100; ties by name
-- function MyService:Init() end -- optional; all Init calls run before any Start
-- function MyService:Start() end -- optional; runs in its own thread (may yield)
-- return MyService
-- Failures (require, Init, Start) are logged and skipped; the rest keep loading. Modules whose name starts with
-- "_" are helpers and are not loaded (require them from the service instead).

export type Loaded = { Name: string, Module: any }

local Loader = {}

local DEFAULT_PRIORITY = 100

function Loader.Load(root: Instance, tag: string): { Loaded }
	local loaded: { Loaded } = {}
	for _, instance in root:GetDescendants() do
		if instance:IsA("ModuleScript") and string.sub(instance.Name, 1, 1) ~= "_" then
			-- A ModuleScript inside another ModuleScript is that module's own child, not a service.
			if instance.Parent and instance.Parent:IsA("ModuleScript") then
				continue
			end
			local ok, result = pcall(require, instance)
			if ok and type(result) == "table" then
				table.insert(loaded, { Name = instance.Name, Module = result })
			elseif ok then
				warn(`[{tag}] {instance:GetFullName()} did not return a table; skipped`)
			else
				warn(`[{tag}] require {instance:GetFullName()} failed: {result}`)
			end
		end
	end
	table.sort(loaded, function(a, b)
		local pa = tonumber(a.Module.Priority) or DEFAULT_PRIORITY
		local pb = tonumber(b.Module.Priority) or DEFAULT_PRIORITY
		if pa ~= pb then
			return pa < pb
		end
		return a.Name < b.Name
	end)

	for _, entry in loaded do
		if type(entry.Module.Init) == "function" then
			local ok, err = pcall(entry.Module.Init, entry.Module)
			if not ok then
				warn(`[{tag}] {entry.Name}:Init failed: {err}`)
			end
		end
	end
	for _, entry in loaded do
		if type(entry.Module.Start) == "function" then
			task.spawn(function()
				local ok, err = pcall(entry.Module.Start, entry.Module)
				if not ok then
					warn(`[{tag}] {entry.Name}:Start failed: {err}`)
				end
			end)
		end
	end
	return loaded
end

return Loader
