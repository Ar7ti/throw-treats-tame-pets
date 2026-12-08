--!strict
-- Renders every plot's pets on this client from the server-published plot attribute PetsJson (Services/PlotService)
-- and runs the approved behaviour (2026-11-22): pets wander the plot on their own; while the plot's owner stands
-- on the plot each pet keeps switching between its own walk (Plot.SoloSeconds) and a visit to the owner
-- (Plot.VisitSeconds): it walks SLOWLY to him, stands behind him (rows of 3, Logic/PetEconomy.FollowOffset) and
-- faces him. Pets are never faded. Purely visual: the server decides who owns what.
-- Budget (invariant 4): pets beyond Plot.AnimateWithinStuds from the camera freeze (no move, no animation); at most
-- Plot.MaxAnimatedPets nearest pets animate; models are destroyed when they leave the plot, and a removed plot (or a
-- replaced Map) drops its pets and connections; a new Map.Plots is picked up while playing.
-- Settings: "View Other's Pets" / "View Your Pets" OFF moves that plot's models out of Workspace into
-- the client-only folder ReplicatedStorage.HiddenPlotPets (nothing changes on the server or the network); hidden
-- pets never animate or move, and they come back where they were when the switch is ON again.
-- Name tags + income popups: every plot pet (own and others') has one tag (rarity /
-- name with mutation / server-published $/s from PetsJson Rate); every Config/PetTags.Popups.EverySeconds each earning
-- pet near the camera pops "+$N" = Rate x EverySeconds (other players' plots: slower and fewer, or off). Hidden plots
-- (Settings) hide their tags and never pop. The throw cutscene parks every plot's pets the same way.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PetAnimator = require(ReplicatedStorage.Shared.Pets.PetAnimator)
local PetEconomy = require(ReplicatedStorage.Shared.Logic.PetEconomy)
local PetTagLogic = require(ReplicatedStorage.Shared.Logic.PetTags)
local PetTagsConfig = require(ReplicatedStorage.Shared.Config.PetTags)
local PetTags = require(script.Parent._PetTags)
local PetModels = require(ReplicatedStorage.Shared.Pets.PetModels)
local Plot = require(ReplicatedStorage.Shared.Config.Plot)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local JuiceConfig = require(ReplicatedStorage.Shared.Config.Juice)
local GameSettings = require(ReplicatedStorage.Shared.Features.Services.Settings.GameSettings)
local SettingsLogic = require(ReplicatedStorage.Shared.Logic.Settings)
local ThrowStore = require(ReplicatedStorage.Shared.Source.Features.App.Screens.Throw._ThrowStore)

type PlotPet = {
	key: string,
	slot: number,
	model: Model,
	root: BasePart,
	anim: PetAnimator.PetAnimator,
	size: number, -- footprint (max of width/depth) in studs
	pos: Vector3,
	look: Vector3,
	target: Vector3?,
	pauseUntil: number,
	visiting: boolean, -- true: walking to / standing at the owner; false: wandering on its own
	modeUntil: number, -- os.clock() when the pet reconsiders visiting
	near: boolean,
	height: number, -- VisibleHeight (studs above the feet)
	rate: number?, -- server-published $/s (PetsJson Rate)
	tag: PetTags.Tag,
	nextPop: number, -- os.clock() of this pet's next "+$N"
}

type PlotState = {
	plot: Model,
	base: BasePart,
	pets: { [string]: PlotPet }, -- by key uid|id|mutation
	conns: { RBXScriptConnection },
	ownerAt: number, -- os.clock() of the last Owner change (#80: the saved plot loading never pops)
	ownerLoaded: boolean, -- the first pets since that change were seen
	hidden: boolean, -- Settings: this plot's pets are parked in hiddenFolder
}

local PlotPets = { Priority = 70 }

local states: { [Model]: PlotState } = {}
local rng = Random.new()
local folder: Folder
local hiddenFolder: Folder

-- Settings: are this plot's pets drawn here? (own = the local player owns the plot)
-- during this player's throw cutscene EVERY plot pet is parked (giant pets used to stand in the
-- throw camera's view). Local only: other players still see them.
local function plotHidden(plot: Instance): boolean
	if ThrowStore.Get().Cutscene == true then
		return true
	end
	local own = plot:GetAttribute("Owner") == Players.LocalPlayer.UserId
	return not SettingsLogic.PetsShown(GameSettings.Get(), own)
end

local function randomPause(): number
	local range = Plot.WanderPauseSeconds
	return os.clock() + rng:NextNumber(range[1], range[2])
end

local function after(range: { number }): number
	return os.clock() + rng:NextNumber(range[1], range[2])
end

-- Plot floor top and the walkable rectangle (XZ, inset from the edge by Plot.EdgeInsetStuds + half the pet).
local function floorY(state: PlotState): number
	return state.base.Position.Y + state.base.Size.Y / 2
end

local function clampToPlot(state: PlotState, point: Vector3, size: number): Vector3
	local base = state.base
	-- Wide pets (the eagle's wingspan is ~20 studs) may overhang the edge, else they'd be stuck in the middle.
	local inset = Plot.EdgeInsetStuds + math.min(size, Plot.MaxInsetFootprint) / 2
	local hx = math.max(0, base.Size.X / 2 - inset)
	local hz = math.max(0, base.Size.Z / 2 - inset)
	local c = base.Position
	return Vector3.new(math.clamp(point.X, c.X - hx, c.X + hx), floorY(state), math.clamp(point.Z, c.Z - hz, c.Z + hz))
end

local function randomPoint(state: PlotState, size: number): Vector3
	local base = state.base
	local p = base.Position
		+ Vector3.new(rng:NextNumber(-0.5, 0.5) * base.Size.X, 0, rng:NextNumber(-0.5, 0.5) * base.Size.Z)
	return clampToPlot(state, p, size)
end

local function padPosition(state: PlotState, slot: number): Vector3?
	local pads = state.plot:FindFirstChild("Pads")
	local pad = pads and pads:FindFirstChild(`Pad{slot}`)
	return if pad and pad:IsA("BasePart") then pad.Position else nil
end

local function spawnPet(
	state: PlotState,
	key: string,
	slot: number,
	petId: string,
	mutation: string,
	at: Vector2?,
	rate: number?
): PlotPet?
	local ok, model = pcall(PetModels.Create, petId, mutation)
	if not ok then
		warn(`[PlotPets] {petId}: {model}`)
		return nil
	end
	local _, extents = model:GetBoundingBox()
	local size = math.max(extents.X, extents.Z)
	local start = if at
		then Vector3.new(at.X, floorY(state), at.Y)
		else clampToPlot(state, padPosition(state, slot) or state.base.Position, size)
	local look = Vector3.new(0, 0, -1)
	local visiting = rng:NextNumber() < Plot.VisitChance
	model:PivotTo(CFrame.lookAt(start, start + look))
	model.Parent = if state.hidden then hiddenFolder else folder
	local placeholderTag = model:FindFirstChild("NameTag") -- the placeholder's own name label: the tag replaces it
	if placeholderTag then
		placeholderTag:Destroy()
	end
	local root = model.PrimaryPart :: BasePart
	local height = tonumber(model:GetAttribute("VisibleHeight")) or PetModels.VisibleHeight(model)
	local own = state.plot:GetAttribute("Owner") == Players.LocalPlayer.UserId
	local tag = PetTags.Tag(root, petId, mutation, rate, height, not own)
	tag:SetShown(not state.hidden)
	local every = if own then PetTagsConfig.Popups.EverySeconds else PetTagsConfig.Popups.Others.EverySeconds
	return {
		key = key,
		slot = slot,
		model = model,
		root = root,
		anim = PetAnimator.new(model),
		size = size,
		pos = start,
		look = look,
		target = nil,
		pauseUntil = randomPause(),
		visiting = visiting,
		modeUntil = after(if visiting then Plot.VisitSeconds else Plot.SoloSeconds),
		near = false,
		height = height,
		rate = rate,
		tag = tag,
		nextPop = PetTagLogic.NextAt(os.clock(), every, PetTagLogic.Phase(slot, every)),
	}
end

-- #80: a pet that arrives while playing (PLACE / EQUIP BEST, not the first render on join) drops in with a snow
-- puff near the camera; the "pop" sound only for the local player's own plot. Looks only.
local function dropIn(state: PlotState, pet: PlotPet)
	local pop = JuiceConfig.WorldPop
	if state.hidden or not Juice.NearCamera(pet.pos, pop.WithinStuds) then
		return
	end
	Juice.PopModel(pet.model)
	Juice.Puff(pet.pos + Vector3.new(0, 0.5, 0))
	if state.plot:GetAttribute("Owner") == Players.LocalPlayer.UserId then
		Juice.Sound(pop.Sound, 0.1)
	end
end

local function sync(state: PlotState, arrived: boolean?)
	local raw = state.plot:GetAttribute("PetsJson")
	local ok, decoded =
		pcall(HttpService.JSONDecode, HttpService, if type(raw) == "string" and raw ~= "" then raw else "{}")
	local wanted: {
		[string]: { slot: number, id: string, mutation: string, at: Vector2?, rate: number?, level: number? },
	} =
		{}
	if ok and type(decoded) == "table" then
		for slot, entry in decoded do
			local index = tonumber(slot)
			if index and type(entry) == "table" and type(entry.Id) == "string" then
				local mutation = if type(entry.Mutation) == "string" then entry.Mutation else "None"
				local point = entry.At
				local at = if type(point) == "table"
						and type(point[1]) == "number"
						and type(point[2]) == "number"
					then Vector2.new(point[1], point[2])
					else nil
				local rate = if type(entry.Rate) == "number" then entry.Rate else nil
				local level = if type(entry.Level) == "number" then entry.Level else nil -- Frosty's pet level
				wanted[`{entry.Uid}|{entry.Id}|{mutation}`] =
					{ slot = index, id = entry.Id, mutation = mutation, at = at, rate = rate, level = level }
			end
		end
	end
	local puffs = 0
	for key, pet in state.pets do
		if not wanted[key] then
			-- #80: a pet leaving the plot (PICK UP, SELL, the owner leaving) leaves a snow puff where it stood.
			if
				arrived
				and not state.hidden
				and puffs < JuiceConfig.LeavePuffs
				and Juice.NearCamera(pet.pos, JuiceConfig.WorldPop.WithinStuds)
			then
				puffs += 1
				Juice.Puff(pet.pos + Vector3.new(0, 0.5, 0))
			end
			PetTags.Release(key)
			pet.tag:Destroy()
			pet.anim:Destroy()
			pet.model:Destroy()
			state.pets[key] = nil
		end
	end
	if not state.ownerLoaded and next(wanted) ~= nil then
		state.ownerLoaded = true
		if os.clock() - state.ownerAt < JuiceConfig.WorldPop.LoadGraceSeconds then
			arrived = false -- the saved plot loading after a join, not a pet being placed
		end
	end
	for key, entry in wanted do
		if not state.pets[key] then
			local pet = spawnPet(state, key, entry.slot, entry.id, entry.mutation, entry.at, entry.rate)
			if pet then
				state.pets[key] = pet
				pet.tag:SetRate(entry.rate, entry.level)
				if arrived then
					dropIn(state, pet)
				end
			end
		else
			local pet = state.pets[key]
			pet.slot = entry.slot
			pet.rate = entry.rate
			pet.tag:SetRate(entry.rate, entry.level)
		end
	end
end

-- Drops a plot's rendered pets, animators and connections (plot removed, or the whole Map swapped: #25).
local function releasePlot(plot: Model)
	local state = states[plot]
	if not state then
		return
	end
	states[plot] = nil
	for _, connection in state.conns do
		connection:Disconnect()
	end
	for key, pet in state.pets do
		PetTags.Release(key)
		pet.tag:Destroy()
		pet.anim:Destroy()
		pet.model:Destroy()
	end
	table.clear(state.pets)
end

-- Settings: parks or brings back this plot's pet models when its "View ... Pets" switch changed.
local function applyVisibility(state: PlotState)
	local hidden = plotHidden(state.plot)
	if hidden == state.hidden then
		return
	end
	state.hidden = hidden
	for _, pet in state.pets do
		if hidden then
			pet.anim:Rest()
			pet.near = false
		end
		pet.model.Parent = if hidden then hiddenFolder else folder
		pet.tag:SetShown(not hidden)
	end
end

local function watchPlot(plot: Instance, plots: Instance)
	if not plot:IsA("Model") or states[plot] then
		return
	end
	local base = plot:WaitForChild("Base", 10)
	-- Still a plot of the live map after the wait (it may have been removed meanwhile)?
	if not base or not base:IsA("BasePart") or plot.Parent ~= plots or not plots:IsDescendantOf(workspace) then
		return
	end
	if states[plot] then
		return
	end
	local state: PlotState = {
		plot = plot,
		base = base,
		pets = {},
		conns = {},
		ownerAt = os.clock(),
		ownerLoaded = false,
		hidden = plotHidden(plot),
	}
	states[plot] = state
	table.insert(
		state.conns,
		plot:GetAttributeChangedSignal("Owner"):Connect(function()
			state.ownerAt = os.clock()
			state.ownerLoaded = false
			applyVisibility(state)
		end)
	)
	table.insert(
		state.conns,
		plot:GetAttributeChangedSignal("PetsJson"):Connect(function()
			sync(state, true)
		end)
	)
	-- AncestryChanged fires when the plot or any ancestor (Plots, Map) is reparented or destroyed.
	table.insert(
		state.conns,
		plot.AncestryChanged:Connect(function()
			if plot.Parent ~= plots or not plots:IsDescendantOf(workspace) then
				releasePlot(plot)
			end
		end)
	)
	table.insert(
		state.conns,
		base.AncestryChanged:Connect(function()
			if base.Parent ~= plot then
				releasePlot(plot)
			end
		end)
	)
	sync(state)
end

-- Follows the current workspace.Map.Plots, also when the owner's map replaces the greybox while playing. Binding
-- again (a Map or Plots put back) rescans the children; plots already rendered are skipped.
local plotsConn: RBXScriptConnection? = nil
local mapConn: RBXScriptConnection? = nil

local function bindPlots(plots: Instance)
	if plotsConn then
		plotsConn:Disconnect()
	end
	plotsConn = plots.ChildAdded:Connect(function(plot)
		watchPlot(plot, plots)
	end)
	for _, plot in plots:GetChildren() do
		task.spawn(watchPlot, plot, plots)
	end
end

local function bindMap(map: Instance)
	if mapConn then
		mapConn:Disconnect()
	end
	mapConn = map.ChildAdded:Connect(function(child)
		if child.Name == "Plots" then
			bindPlots(child)
		end
	end)
	local plots = map:FindFirstChild("Plots")
	if plots then
		bindPlots(plots)
	end
end

-- The owner's HumanoidRootPart when he stands on his plot, else nil.
local function ownerOnPlot(state: PlotState): BasePart?
	local owner = state.plot:GetAttribute("Owner")
	if type(owner) ~= "number" or owner == 0 then
		return nil
	end
	local player = Players:GetPlayerByUserId(owner)
	local character = player and player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return nil
	end
	local rel = state.base.CFrame:PointToObjectSpace(hrp.Position)
	local half = state.base.Size / 2
	if math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and rel.Y > -2 and rel.Y < 30 then
		return hrp
	end
	return nil
end

local function stepPlot(state: PlotState, dt: number, now: number)
	local hrp = ownerOnPlot(state)
	-- Following order: by slot, so the row is stable.
	local order: { PlotPet } = {}
	local widest = 0
	for _, pet in state.pets do
		if pet.near then
			table.insert(order, pet)
		end
		widest = math.max(widest, pet.size)
	end
	if #order == 0 then
		return
	end
	table.sort(order, function(a, b)
		return a.slot < b.slot
	end)
	for _, pet in order do
		if now >= pet.modeUntil then
			pet.visiting = rng:NextNumber() < Plot.VisitChance
			pet.modeUntil = after(if pet.visiting then Plot.VisitSeconds else Plot.SoloSeconds)
			if not pet.visiting then
				pet.target = randomPoint(state, pet.size) -- leave the owner right away
			end
		end
	end
	-- Places behind the owner go only to the visiting pets, packed in slot order.
	local row = 0
	for _, pet in order do
		local goal: Vector3
		local speed: number
		local following = hrp ~= nil and pet.visiting
		local index = 0
		if following then
			row += 1
			index = row
		end
		if following and hrp then
			local x, z = PetEconomy.FollowOffset(index, widest)
			local flatLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
			local frame = CFrame.lookAt(
				hrp.Position,
				hrp.Position + (if flatLook.Magnitude > 0.01 then flatLook else Vector3.zAxis)
			)
			goal = clampToPlot(state, frame:PointToWorldSpace(Vector3.new(x, 0, z)), pet.size)
			speed = Plot.FollowSpeed
		else
			if not pet.target or ((pet.target - pet.pos).Magnitude <= Plot.ArriveStuds and now >= pet.pauseUntil) then
				pet.target = randomPoint(state, pet.size)
			end
			goal = pet.target :: Vector3
			speed = Plot.WanderSpeed
		end
		local flat = Vector3.new(goal.X - pet.pos.X, 0, goal.Z - pet.pos.Z)
		local distance = flat.Magnitude
		local walking = distance > Plot.ArriveStuds
		if walking then
			local step = math.min(distance, speed * dt)
			pet.pos = Vector3.new(pet.pos.X, floorY(state), pet.pos.Z) + flat.Unit * step
			pet.look = pet.look:Lerp(flat.Unit, math.min(1, dt * 5))
			if not following and distance - step <= Plot.ArriveStuds then
				pet.pauseUntil = randomPause()
			end
		elseif following and hrp then
			-- Arrived: turn to look at the owner.
			local toOwner = Vector3.new(hrp.Position.X - pet.pos.X, 0, hrp.Position.Z - pet.pos.Z)
			if toOwner.Magnitude > 0.01 then
				pet.look = pet.look:Lerp(toOwner.Unit, math.min(1, dt * 3))
			end
		end
		if pet.look.Magnitude > 0.01 then
			pet.root.CFrame = CFrame.lookAt(pet.pos, pet.pos + Vector3.new(pet.look.X, 0, pet.look.Z))
		end
		pet.anim:Step(dt, walking)
	end
end

-- Every half second: mark the nearest Plot.MaxAnimatedPets pets within range as near; rest the others.
local function refreshNear()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local camPos = camera.CFrame.Position
	local all: { { pet: PlotPet, d: number } } = {}
	for _, state in states do
		if state.hidden then
			continue -- parked by Settings: never animated
		end
		for _, pet in state.pets do
			table.insert(all, { pet = pet, d = (pet.pos - camPos).Magnitude })
		end
	end
	table.sort(all, function(a, b)
		return a.d < b.d
	end)
	for i, item in all do
		local near = i <= Plot.MaxAnimatedPets and item.d <= Plot.AnimateWithinStuds
		if item.pet.near and not near then
			item.pet.anim:Rest()
		end
		item.pet.near = near
	end
end

-- "+$N" over each earning pet whose popup time came. The amount is the pet's server-published Rate x
-- the popup period: what the server paid for it in that time. Far pets skip a beat (no popup, clock moves on).
local function popIncome(now: number)
	local config = PetTagsConfig.Popups
	if not config.Enabled then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local camPos = camera.CFrame.Position
	local me = Players.LocalPlayer.UserId
	for _, state in states do
		if state.hidden then
			continue
		end
		local other = state.plot:GetAttribute("Owner") ~= me
		if other and not config.Others.Enabled then
			continue
		end
		local every = if other then config.Others.EverySeconds else config.EverySeconds
		for key, pet in state.pets do
			if now < pet.nextPop then
				continue
			end
			pet.nextPop = PetTagLogic.NextAt(now, every, PetTagLogic.Phase(pet.slot, every))
			local amount = PetTagLogic.Amount(pet.rate, every)
			local distance = (pet.pos - camPos).Magnitude
			if amount > 0 and distance <= PetTagLogic.PopupWithin(pet.height) then
				PetTags.Pop(key, pet.root, amount, pet.height, distance, other)
			end
		end
	end
end

-- Studio scenarios read this (count of rendered / animated plot pets).
function PlotPets:Stats(): (number, number)
	local total, near = 0, 0
	for _, state in states do
		for _, pet in state.pets do
			total += 1
			if pet.near then
				near += 1
			end
		end
	end
	return total, near
end

function PlotPets:Start()
	folder = Instance.new("Folder")
	folder.Name = "PlotPets"
	folder.Parent = workspace
	hiddenFolder = Instance.new("Folder")
	hiddenFolder.Name = "HiddenPlotPets"
	hiddenFolder.Parent = ReplicatedStorage
	GameSettings.Subscribe(function()
		for _, state in states do
			applyVisibility(state)
		end
	end)
	local cutscene = ThrowStore.Get().Cutscene == true
	ThrowStore.Subscribe(function(throwState)
		local now = throwState.Cutscene == true
		if now ~= cutscene then
			cutscene = now
			for _, state in states do
				applyVisibility(state)
			end
		end
	end)
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "Map" then
			bindMap(child)
		end
	end)
	local map = workspace:WaitForChild("Map", 60)
	if map then
		bindMap(map)
	else
		warn("[PlotPets] workspace.Map missing")
	end
	local sinceRefresh = math.huge
	RunService.RenderStepped:Connect(function(dt)
		sinceRefresh += dt
		if sinceRefresh >= 0.5 then
			sinceRefresh = 0
			refreshNear()
		end
		local now = os.clock()
		for _, state in states do
			stepPlot(state, math.min(dt, 0.1), now)
		end
		popIncome(now)
		PetTags.Step(dt)
	end)
	-- Expose counts for Studio scenarios without a second module cache.
	if RunService:IsStudio() then
		RunService.Heartbeat:Connect(function()
			local total, near = PlotPets:Stats()
			folder:SetAttribute("Total", total)
			folder:SetAttribute("Animated", near)
			local plots = 0
			for _ in states do
				plots += 1
			end
			folder:SetAttribute("Plots", plots)
			local popups, pooled, passMs = PetTags.Counts()
			folder:SetAttribute("Popups", popups)
			folder:SetAttribute("TagPassMs", passMs)
			folder:SetAttribute("PopupPool", popups + pooled)
		end)
	end
end

return PlotPets
