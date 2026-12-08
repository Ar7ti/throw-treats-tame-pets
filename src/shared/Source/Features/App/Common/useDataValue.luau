-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (takes a key path like { "Stats", "Throws" } as well as a key)
-- Subscribes a component to one player data value (Data.client.<path>) and returns its current value.
-- A nil key returns nil, so callers can use the hook unconditionally for optional values.
-- local cash = useDataValue({ "Cash" })
-- local throws = useDataValue({ "Stats", "Throws" })
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage.Packages.React)
local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).client

local function disconnect(subscription)
	if type(subscription) == "function" then
		subscription()
	elseif typeof(subscription) == "RBXScriptConnection" then
		subscription:Disconnect()
	end
end

local function resolve(key: string | { string }): any
	if type(key) == "string" then
		return (Data :: any)[key]
	end
	local value: any = Data
	for _, part in key do
		value = value[part]
	end
	return value
end

-- Tables are mutated in place by the replicator, so hand React a fresh (shallow) copy to trigger a render.
local function snapshot(raw: any): any
	return if type(raw) == "table" then table.clone(raw) else raw
end

local function useDataValue(key: (string | { string })?): any
	local depKey = if type(key) == "table" then table.concat(key, ".") else key
	local value, setValue = React.useState(function()
		return if key then snapshot(resolve(key)()) else nil
	end)

	React.useEffect(function()
		if not key then
			return
		end
		local node = resolve(key)
		local subscription = node.Changed(function()
			setValue(snapshot(node()))
		end)
		setValue(snapshot(node()))
		return function()
			disconnect(subscription)
		end
	end, { depKey })

	return value
end

return useDataValue
