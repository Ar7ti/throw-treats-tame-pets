-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (Throw-Treats template in Template.luau, own store names,
-- per-player NoProgress = Mock profile that is never saved)
-- Player data: ProfileStore (session-locked, Reconcile on load) through DataServiceTyped, which also replicates
-- every change to the owning client.
--
-- Server: local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
-- local data = Data[player] -- nil until loaded; Data.Service:waitForData(player) yields
-- data.Cash() / data.Cash(data.Cash() + 5) / data.Stats.Throws(...) / data.Pets["7"]({...})
-- Client: local Data = require(...Data).client (yields until loaded) -> Data.Cash(), Data.Cash.Changed(fn)
-- UI: useDataValue({ "Cash" }) / useDataValue({ "Stats", "Throws" })
--
-- Invariant 2 (saved data is sacred): new keys only in Template.luau; players with the server-only attribute
-- NoProgress (Studio playtests, tools/studio/studio_mcp.py {"play": true}) get a Mock profile: never saved.
-- Studio only (#21): the driver sets the attribute ServerStorage.StudioNoProgress = true in Edit mode BEFORE it
-- starts Play (the Play copy inherits it), so every player of that Play is NoProgress before any profile loads; no
-- race with the late per-player mark. The live game never reads it (RunService:IsStudio() is false there).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local DataServiceTyped = require(ReplicatedStorage.Packages.DataServiceTyped)
local Template = require(script.Parent.Template)
local Migrations = require(script.Parent.Migrations)

-- Never change these without the owner asking: a new name starts everyone over.
-- сбросить"): release wipe. Everyone starts over in PlayerData_v2; the v1 saves are kept
-- untouched in their old store (switching back to v1 restores them).
-- a second wipe before the ad campaign (after the Index / pacing fixes): PlayerData_v3.
-- The v1 and v2 saves stay in their stores (switching back restores them).
-- ): wipe 4 after the egg income / sign fixes: PlayerData_v4 (v1-v3 kept).
local LIVE_STORE = "PlayerData_v4"
local STUDIO_STORE = "Studio_PlayerData_v1" -- Studio never touches live saves
local NO_PROGRESS_WAIT = 3 -- s Studio waits for a late per-player NoProgress mark (Play without the marker)
local STUDIO_MARKER = "StudioNoProgress" -- ServerStorage attribute set by the Studio driver before Play

local options = {
	template = Template.Template,
	profileStoreIndex = if RunService:IsStudio() then STUDIO_STORE else LIVE_STORE,
	useMock = false,
}

local Data = DataServiceTyped(options)

if RunService:IsServer() then
	local service = Data.server.Service :: any
	local loadProfile = service._playerAdded

	local function isNoProgress(player: Player): boolean
		return player:GetAttribute("NoProgress") == true
	end

	-- DataServiceTyped picks Mock vs real from options.useMock synchronously, before StartSessionAsync yields,
	-- so flipping it around the call gives this one player a Mock profile and nobody else.
	function service:_playerAdded(player: Player)
		if RunService:IsStudio() and ServerStorage:GetAttribute(STUDIO_MARKER) == true then
			player:SetAttribute("NoProgress", true) -- decided before Play started: deterministic Mock
		end
		if RunService:IsStudio() and not isNoProgress(player) then
			local deadline = os.clock() + NO_PROGRESS_WAIT
			while not isNoProgress(player) and os.clock() < deadline and player.Parent == Players do
				task.wait(0.1)
			end
		end
		if player.Parent ~= Players then
			return
		end
		local mock = isNoProgress(player)
		player:SetAttribute("DataMock", mock)
		if mock then
			print(`[Data] {player.Name} is NoProgress: Mock profile, nothing is saved`)
			options.useMock = true
			task.spawn(loadProfile, self, player)
			options.useMock = false
		else
			loadProfile(self, player)
		end
	end

	-- One-time data changes by profile Version (DataService/Migrations), after the profile loaded and reconciled and
	-- before it is replicated or any service reads it.
	function service:onPlayerInit(player: Player, data: any)
		local applied = Migrations.Run(data)
		if #applied > 0 then
			print(`[Data] {player.Name}: migrated the profile to version {data.Version}`)
		end
	end

	-- Stamp LastOnline while playing so offline income knows when the player left.
	service:addPlayerRemovingCallback(function(_player: Player, data: any)
		data.LastOnline = os.time()
	end)
end

return Data
