--!strict
-- Player settings, server side of TD's SettingsService (Ar7ti/Tower-Defence-Game @ 62031d0
-- src/serverShared/SettingsService.luau, moved onto Net + Logic/Settings): Net "SetSetting"(key, value) saves one
-- known key with a valid value into data.Settings (replicated to the owner, who applied it locally already). Only
-- looks: nothing on the server reads these values. NoProgress players have a Mock profile, so their choices last for
-- the session only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Settings)
local Data = require(Shared.Features.Services.DataService.Data).server
local Logic = require(Shared.Logic.Settings)
local Net = require(Shared.Net.Net)

local Settings = { Priority = 60 }

function Settings:Set(player: Player, key: any, value: any): boolean
	local ok, cleaned = Logic.Accept(key, value)
	local data = Data[player]
	if not ok or not data then
		return false
	end
	local saved = data.Settings
	if type(saved()) ~= "table" then
		-- An old profile whose Settings key was never reconciled (should not happen: Reconcile adds it).
		saved(Logic.Defaults())
	end
	saved[key](cleaned)
	return true
end

function Settings:Init()
	Net.Connect("SetSetting", function(player, key, value)
		self:Set(player, key, value)
	end, Config.RequestsPerSecond)
end

return Settings
