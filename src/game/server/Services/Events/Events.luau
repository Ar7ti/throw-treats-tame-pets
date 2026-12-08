--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Events)
local Data = require(Shared.Features.Services.DataService.Data).server
local EventRotation = require(Shared.Logic.EventRotation)
local LuckyHour = require(Shared.Logic.LuckyHour)
local Format = require(Shared.Logic.Format)
local Mutation = require(Shared.Logic.Mutation)
local ServerLuck = require(Shared.Logic.ServerLuck)
local Notify = require(Shared.Features.Services.Notify.Notify)
local Audio = require(Shared.Config.Audio)
local soundController = require(Shared.Features.Services.SoundController.soundController)
local Income = require(script.Parent.Parent.IncomeService)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)

-- Workstream D (2026-11-25) + an event (Config/Events.EventSeconds), then a calm with no event
-- (CalmSeconds), repeating, from Logic/EventRotation on the server clock. Published on workspace: WeatherId ("" =
-- calm), WeatherStartsAt, WeatherEndsAt (this phase, server time), WeatherNextId + WeatherNextStartsAt (the next event,
-- what the widget counts down to in the calm). Studio: DebugStart(id, secondsLeft?) holds an event until it ends,
-- DebugCalm(secondsLeft?) holds a calm, DebugClear() goes back to the rotation.
local Events = { Priority = 55 }
local rng = Random.new()
local activeId = ""
local begins, ends, nextGift = 0, 0, 0
local forced: { Id: string, StartsAt: number, EndsAt: number }? = nil
local activeGifts: { [BasePart]: { Arrives: number, Expires: number } } = {}
local claimed: { [number]: number } = {}
local luckLevel, luckEnds = 1, 0 -- Server Luck ladder: the level and when it drops to x1
-- Daily Lucky Hour: the schedule's hour, or a Studio-forced one until it ends.
local luckyForced: LuckyHour.Slot? = nil
local giftFolder: Folder
local giftCursor = 0

local function schedule(id: string, startAt: number, endAt: number, nextId: string, nextStartsAt: number)
	for gift in activeGifts do
		gift:Destroy()
	end
	table.clear(activeGifts)
	table.clear(claimed)
	giftCursor = 0
	activeId = id
	begins = startAt
	ends = endAt
	nextGift = begins

	workspace:SetAttribute("WeatherStartsAt", begins)
	workspace:SetAttribute("WeatherEndsAt", ends)
	workspace:SetAttribute("WeatherNextId", nextId)
	workspace:SetAttribute("WeatherNextStartsAt", nextStartsAt)
	workspace:SetAttribute("WeatherId", activeId)
end

-- The event (or calm, id "") that should run at `now`: a Studio-forced one until it ends, else the rotation.
local function refresh(now: number)
	if forced and now >= forced.EndsAt then
		forced = nil
	end
	local slot = EventRotation.At(now)
	if forced then
		if activeId ~= forced.Id or begins ~= forced.StartsAt or ends ~= forced.EndsAt then
			local nextId, nextStartsAt = EventRotation.Upcoming(forced.EndsAt)
			schedule(forced.Id, forced.StartsAt, forced.EndsAt, nextId, math.max(nextStartsAt, forced.EndsAt))
		end
	elseif activeId ~= slot.Id or begins ~= slot.StartsAt then
		schedule(slot.Id, slot.StartsAt, slot.EndsAt, slot.NextId, slot.NextStartsAt)
	end
end

local function anchor(): BasePart?
	local map = workspace:FindFirstChild("Map")
	if not map then
		return nil
	end
	local options = {}
	local line = map:FindFirstChild("ThrowOrigin")
	if line and line:IsA("BasePart") then
		table.insert(options, line)
	end
	local plots = map:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		local base = plot:FindFirstChild("Base")
		if base and base:IsA("BasePart") then
			table.insert(options, base)
		end
	end
	if #options == 0 then
		return nil
	end
	giftCursor = giftCursor % #options + 1
	return options[giftCursor]
end

local function spawnGift(now: number)
	local origin = anchor()
	if not origin then
		return
	end
	local settings = Config.Gift
	local scatter = settings.Scatter
	local localX = rng:NextNumber(-scatter, scatter)
	local localZ = rng:NextNumber(-scatter, scatter)
	local point = origin.CFrame:PointToWorldSpace(Vector3.new(localX, origin.Size.Y / 2, localZ))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Map }
	params.RespectCanCollide = true
	local floor =
		workspace:Raycast(point + Vector3.yAxis * settings.FallHeight, -Vector3.yAxis * settings.FallHeight * 2, params)
	if not floor then
		return
	end
	local gift = Instance.new("Part")
	gift.Name = "Gift"
	gift.Size = Vector3.one
	gift.Anchored = true
	gift.Transparency = 1
	gift.CanCollide, gift.CanTouch, gift.CanQuery = false, false, false
	gift.Position = floor.Position + Vector3.yAxis * settings.GroundHeight
	local arrives = now + settings.FallSeconds
	local expires = math.min(ends, arrives + settings.LifeSeconds)
	gift:SetAttribute("Arrives", arrives)
	gift:SetAttribute("Expires", expires)
	activeGifts[gift] = { Arrives = arrives, Expires = expires }
	gift.Parent = giftFolder
end

local function tryCollect(gift: BasePart, player: Player): boolean
	local config = Config.Gift
	local userId = player.UserId
	local count = claimed[userId] or 0
	local data = Data[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not data
		or count >= config.PerPlayer
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or (gift.Position - root.Position).Magnitude > config.Radius
	then
		return false
	end

	activeGifts[gift] = nil
	claimed[userId] = count + 1
	gift:Destroy()
	local cash = math.floor(math.max(config.MinCash, config.IncomeSeconds * Income:Rate(player)))
	data.Cash(CashCap.Add(data.Cash(), cash))
	data.Stats.CashEarned(data.Stats.CashEarned() + cash)
	Notify:ShowSuccess(`Gift Snowfall: +{Format.Cash(cash)}`, player)
	return true
end

local function tickGifts(now: number)
	local live = 0
	local players = Players:GetPlayers()
	for gift, timings in activeGifts do
		if now >= timings.Expires then
			activeGifts[gift] = nil
			gift:Destroy()
		else
			local collected = false
			if now >= timings.Arrives then
				for _, player in players do
					if tryCollect(gift, player) then
						collected = true
						break
					end
				end
			end
			live += if collected then 0 else 1
		end
	end
	if now >= nextGift and now + Config.Gift.FallSeconds < ends and live < Config.Gift.MaxActive then
		nextGift = now + Config.Gift.SpawnSeconds
		spawnGift(now)
	end
end

local function luckAt(now: number): number
	luckLevel = ServerLuck.Current(luckLevel, luckEnds, now)
	if luckLevel <= 1 then
		luckEnds = 0
	end
	return luckLevel
end

-- The shop card and the tray tile read these: ServerLuckMultiplier = the level now, ServerLuckEnds = the server time
-- it drops back to x1 (0 = x1), so the shown timer is real.
local function publishLuck(multiplier: number)
	if workspace:GetAttribute("ServerLuckMultiplier") ~= multiplier then
		workspace:SetAttribute("ServerLuckMultiplier", multiplier)
	end
	if workspace:GetAttribute("ServerLuckEnds") ~= luckEnds then
		workspace:SetAttribute("ServerLuckEnds", luckEnds)
	end
end

-- A Server Luck step bought by `player` (Monetization:Grant; must not yield). Logic/ServerLuck.Purchase decides the
-- level (never less than the step paid for) and restarts the timer. Returns the new level.
function Events:BoostServerLuck(player: Player, productKey: string): number
	local now = workspace:GetServerTimeNow()
	luckAt(now)
	local level, endsAt = ServerLuck.Purchase(luckLevel, luckEnds, now, productKey)
	if not level then
		error(`Events: {productKey} is not a Server Luck step`)
	end
	luckLevel, luckEnds = level, endsAt
	publishLuck(luckLevel)
	soundController:PlaySFX(Audio.Server.ServerLuck) -- every player hears it
	for _, recipient in Players:GetPlayers() do
		Notify:ShowSuccess(`{player.DisplayName} boosted server luck to x{luckLevel}!`, recipient)
	end
	return luckLevel
end

-- The Server Luck level in force now (x1 after the timer ran out).
function Events:LuckLevel(): number
	return luckAt(workspace:GetServerTimeNow())
end

-- Studio only, Mock profiles only: the ladder's state, or set the time left (a short timer to see the drop to x1).
function Events:DebugLuck(secondsLeft: number?): (number, number)
	local now = workspace:GetServerTimeNow()
	if secondsLeft and RunService:IsStudio() and luckLevel > 1 then
		luckEnds = now + math.max(0, secondsLeft)
		publishLuck(luckAt(now))
	end
	return luckAt(now), math.max(0, luckEnds - now)
end

-- The Lucky Hour in force at `now` (running, or the next one): a Studio-forced one until it ends, else the schedule.
local function luckyAt(now: number): LuckyHour.Slot
	if luckyForced and now >= luckyForced.EndsAt then
		luckyForced = nil
	end
	return luckyForced or LuckyHour.At(now)
end

-- workspace LuckyHourMultiplier (1 = off), LuckyHourStartsAt / LuckyHourEndsAt (the running hour or the next one):
-- the tray tile and the banner read only these (invariant 5).
local function publishLucky(now: number)
	local slot = luckyAt(now)
	local multiplier = if slot.Active then Config.LuckyHour.Multiplier else 1
	for name, value in
		{ LuckyHourMultiplier = multiplier, LuckyHourStartsAt = slot.StartsAt, LuckyHourEndsAt = slot.EndsAt }
	do
		if workspace:GetAttribute(name) ~= value then
			workspace:SetAttribute(name, value)
		end
	end
end

-- The free luck multiplier of the Lucky Hour now (1 when it is not running).
function Events:LuckyMultiplier(): number
	return if luckyAt(workspace:GetServerTimeNow()).Active then Config.LuckyHour.Multiplier else 1
end

-- Distance, normal-mutation luck, snowflake rate, server luck and the running event's id ("" = none) for a throw
-- released now. The id picks the event mutation in Logic/Mutation.Odds. Server luck = the Server Luck level x the
-- daily Lucky Hour; the pet odds stay bounded by Pets.RankCap / CommonShare at any luck.
function Events:Modifiers(): (number, number, number, number, string)
	local now = workspace:GetServerTimeNow()
	local event = if activeId ~= "" and now >= begins and now < ends then Config.ById[activeId] else nil
	return if event then event.Distance or 1 else 1,
		if event then event.Mutation or 1 else 1,
		if event then event.Snowflake or 1 else 1,
		luckAt(now) * (if luckyAt(now).Active then Config.LuckyHour.Multiplier else 1),
		if event then activeId else ""
end

-- The running event id ("" = calm) and the server-time end of this phase (for scenarios and tools).
function Events:Current(): (string, number)
	return activeId, ends
end

local function debugAllowed(): boolean
	if not RunService:IsStudio() then
		return false
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("DataMock") ~= true then
			return false
		end
	end
	return true
end

-- Studio only, Mock profiles only: run event `id` now with `secondsLeft` left (default a full event); the rotation
-- takes over again when it ends or after DebugClear.
function Events:DebugStart(id: string, secondsLeft: number?): boolean
	if not Config.ById[id] or not debugAllowed() then
		return false
	end
	local now = workspace:GetServerTimeNow()
	local left = math.clamp(tonumber(secondsLeft) or Config.EventSeconds, 1, 4 * Config.EventSeconds)
	forced = { Id = id, StartsAt = now, EndsAt = now + left }
	refresh(now)
	return true
end

-- Studio only, Mock profiles only: a calm (no event) now for `secondsLeft` (default a full calm); the widget counts
-- down to the event the rotation runs (or runs next) when it ends.
function Events:DebugCalm(secondsLeft: number?): boolean
	if not debugAllowed() then
		return false
	end
	local now = workspace:GetServerTimeNow()
	local left = math.clamp(tonumber(secondsLeft) or Config.CalmSeconds, 1, 4 * Config.CalmSeconds)
	forced = { Id = "", StartsAt = now, EndsAt = now + left }
	refresh(now)
	return true
end

-- Studio only, Mock profiles only: mode "start" runs a Lucky Hour now for `seconds` (default a full hour), "soon"
-- makes one start in `seconds`, "clear" goes back to the daily schedule. Returns the published multiplier, starts,
-- ends.
function Events:DebugLuckyHour(mode: string, seconds: number?): (number, number, number)
	local now = workspace:GetServerTimeNow()
	if debugAllowed() then
		local length = Config.LuckyHour.Seconds
		if mode == "start" then
			local left = math.clamp(tonumber(seconds) or length, 1, length)
			luckyForced = { Active = true, StartsAt = now, EndsAt = now + left }
		elseif mode == "soon" then
			local startsAt = now + math.clamp(tonumber(seconds) or 60, 1, 86400)
			luckyForced = { Active = false, StartsAt = startsAt, EndsAt = startsAt + length }
		elseif mode == "clear" then
			luckyForced = nil
		end
		publishLucky(now)
	end
	return workspace:GetAttribute("LuckyHourMultiplier") or 1,
		workspace:GetAttribute("LuckyHourStartsAt") or 0,
		workspace:GetAttribute("LuckyHourEndsAt") or 0
end

function Events:DebugClear(): boolean
	if not debugAllowed() then
		return false
	end
	forced = nil
	refresh(workspace:GetServerTimeNow())
	return true
end

-- Studio only: the server's event roll for one throw, `n` times (seeded), as counts by mutation id.
function Events:DebugRolls(n: number, seed: number?): { [string]: number }
	if not debugAllowed() then
		return {}
	end
	local random = Random.new(seed or 1)
	local _, luck, _, _, eventId = self:Modifiers()
	local counts: { [string]: number } = {}
	for _ = 1, math.clamp(math.floor(n), 1, 100000) do
		local id = Mutation.Roll(function()
			return random:NextNumber()
		end, luck, false, eventId)
		counts[id] = (counts[id] or 0) + 1
	end
	return counts
end

function Events:Init()
	giftFolder = Instance.new("Folder")
	giftFolder.Name = Config.Folder
	giftFolder.Parent = workspace
end

function Events:Start()
	while true do
		local now = workspace:GetServerTimeNow()
		refresh(now)
		if activeId == "GiftSnowfall" and now >= begins then
			tickGifts(now)
		end
		publishLuck(luckAt(now))
		-- a "soon" forced hour turns active on its own start time
		if luckyForced and not luckyForced.Active and now >= luckyForced.StartsAt then
			luckyForced = { Active = true, StartsAt = luckyForced.StartsAt, EndsAt = luckyForced.EndsAt }
		end
		publishLucky(now)
		task.wait(Config.TickSeconds)
	end
end

return Events
