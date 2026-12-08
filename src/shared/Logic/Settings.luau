--!strict
-- Player settings rules, pure and Lune-tested; numbers and defaults in Config/Settings.
-- Settings.Read(saved) a full, valid settings table from whatever was saved (nil, missing keys, junk)
-- Settings.Accept(key, value) server: (true, clean value) for a known key of the right type, else (false, nil)
-- Settings.Gain(volume) 0..100 percent -> 0..1 SoundGroup volume
-- Settings.FromFraction(t) slider position 0..1 -> whole percent
-- Settings.PetsShown(settings, own) whether pets of that owner (own = the local player's) are drawn here
local Config = require("../Config/Settings")

local Settings = {}

export type Values = {
	MusicVolume: number,
	SfxVolume: number,
	ShowOtherPets: boolean,
	ShowOwnPets: boolean,
}

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function clampVolume(value: number): number
	return math.clamp(math.floor(value + 0.5), Config.Volume.Min, Config.Volume.Max)
end

function Settings.Defaults(): Values
	return table.clone(Config.Defaults) :: any
end

-- Clean value for one key, or nil when the key is unknown or the value has the wrong type.
local function clean(key: string, value: any): any
	local default = (Config.Defaults :: any)[key]
	if default == nil then
		return nil
	end
	if type(default) == "number" then
		return if finite(value) then clampVolume(value) else nil
	end
	if type(default) == "boolean" then
		return if type(value) == "boolean" then value else nil
	end
	return nil
end

function Settings.Read(saved: any): Values
	local out = Settings.Defaults() :: any
	if type(saved) ~= "table" then
		return out
	end
	for key in Config.Defaults do
		local value = clean(key, saved[key])
		if value ~= nil then
			out[key] = value
		end
	end
	return out
end

function Settings.Accept(key: any, value: any): (boolean, any)
	if type(key) ~= "string" then
		return false, nil
	end
	local cleaned = clean(key, value)
	if cleaned == nil then
		return false, nil
	end
	return true, cleaned
end

function Settings.Gain(volume: any): number
	if not finite(volume) then
		return 1
	end
	return clampVolume(volume) / Config.Volume.Max
end

function Settings.FromFraction(t: number): number
	local v = Config.Volume
	return clampVolume(v.Min + math.clamp(if finite(t) then t else 0, 0, 1) * (v.Max - v.Min))
end

function Settings.Fraction(volume: number): number
	local v = Config.Volume
	return (clampVolume(volume) - v.Min) / (v.Max - v.Min)
end

function Settings.PetsShown(values: Values, own: boolean): boolean
	return if own then values.ShowOwnPets ~= false else values.ShowOtherPets ~= false
end

return Settings
