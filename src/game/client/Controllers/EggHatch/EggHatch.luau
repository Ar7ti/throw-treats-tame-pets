--!strict
-- Egg hatch reel (; "like the crate opening in Tower Defense Simulator, the same idea
-- but a more beautiful animation that takes more time"). Client only, driven only by the server remote
-- EggOpened(eggId, { { Uid, Id, Mutation } }): every pet shown is already granted and (for Robux) saved; the reel only
-- presents that decided result (invariant 1 / 5). Numbers: Config/HatchReel; maths: Logic/HatchReel.
--
-- Intro the egg (a 3D egg in a ViewportFrame) drops in with a squash, wobbles harder and harder, cracks with light
-- in the best pet's rarity colour leaking out (glow + rays), swells and bursts (flash + shell pieces)
-- Reels one horizontal reel per pet (x3: three stacked; x10: as many rows as fit, wave after wave). Each strip
-- spins fast (cards blur in their rarity colour), eases out (ticks get slower and lower), stops just off the
-- won card, settles onto it ("ding"), and the card flips to its winner face
-- Finale x1: the won card grows to the middle with the 3D pet swaying, rays (Rare+), confetti, the rarity banner;
-- Mythic / Secret / Rainbow: gold flash, camera kick, longer hold. x3 / x10: a results grid, cards popping in.
-- Moment (Mythic / Secret / Rainbow only, before the finale; ) blackout, a pulsing glow in the
-- rarity colour, rays spinning up, a rising rumble and shake -> white boom -> the huge 3D pet spins once
-- under a slammed-in "MYTHIC!!" with its name. Numbers: Config/HatchReel.Moment.
--
-- A tap skips to the finale after Config SkipAfter s; a tap on the finale closes it after its hold (or it closes
-- itself). Openings that arrive meanwhile queue (Config Queue). Bounded: one ScreenGui, one Heartbeat while playing,
-- <= 10 pooled cards per reel, one model clone per card; everything is destroyed when the opening ends.
-- Studio only: BindableFunction LocalPlayer.EggHatchDebug ("state" | "tap" | "skip" | "close") for tools/studio
-- scenarios; the stage carries attributes Phase, Count, Result<i> (server pets) and Under<i> (card under the marker).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.HatchReel)
local Eggs = require(Shared.Config.Eggs)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local EggIncome = require(Shared.Logic.EggIncome)
local Format = require(Shared.Logic.Format)
local HatchReel = require(Shared.Logic.HatchReel)
local JuiceLogic = require(Shared.Logic.Juice)
local AudioLogic = require(Shared.Logic.Audio)
local JuiceConfig = require(Shared.Config.Juice)
local Net = require(Shared.Net.Net)
local Juice = require(Shared.Features.Services.Juice.Juice)
local soundController = require(Shared.Features.Services.SoundController.soundController)
local Hud = require(Shared.Source.Features.App.Common.Hud)
local UiScale = require(Shared.Source.Features.App.Common.UiScale)
local View = require(script.Parent._HatchView)
local Fx = require(script.Parent._HatchFx)
local Row = require(script.Parent._ReelRow)

local EggHatch = { Priority = 80 }

type Opened = { Uid: string, Id: string, Mutation: string }
type Opening = { EggId: string, Pets: { Opened } }

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 210, 70)
local WHITE = Color3.new(1, 1, 1)
local NAVY = Color3.fromRGB(8, 14, 34)
local sounds = Config.Sounds

local queue: { Opening } = {}
local playing = false
local gui: ScreenGui? = nil
local current: { [string]: any }? = nil -- the opening on screen (debug / skip / close)

-- Crack lines on the egg (shares of the egg frame): x1, y1, x2, y2, shown one by one.
local CRACKS = {
	{ 0.5, 0.2, 0.44, 0.36 },
	{ 0.44, 0.36, 0.56, 0.47 },
	{ 0.56, 0.47, 0.42, 0.6 },
	{ 0.3, 0.48, 0.44, 0.36 },
	{ 0.56, 0.47, 0.72, 0.42 },
	{ 0.42, 0.6, 0.5, 0.74 },
}

local function rarityOf(petId: string): Rarities.Rarity
	local pet = Pets.ById[petId]
	return Rarities.ById[pet and pet.Rarity or "Common"] or Rarities.List[1]
end

local function rankOf(petId: string): number
	return Rarities.Order[rarityOf(petId).Id] or 1
end

local function petName(petId: string): string
	local pet = Pets.ById[petId]
	return if pet then pet.Name else petId
end

-- The best pet of an opening: highest rarity, a Rainbow wins a tie.
local function bestIndex(pets: { Opened }): number
	local best, bestScore = 1, -1
	for index, opened in pets do
		local score = rankOf(opened.Id) * 2 + (if opened.Mutation == Config.Reveal.BigMutation then 1 else 0)
		if score > bestScore then
			best, bestScore = index, score
		end
	end
	return best
end

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local made = Instance.new("ScreenGui")
	made.Name = "EggHatch"
	made.ResetOnSpawn = false
	made.IgnoreGuiInset = true
	made.DisplayOrder = 30 -- over the HUD (React) and the flight controls (20 / 21), under the throw cutscene (1000)
	made.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	made.Parent = player:WaitForChild("PlayerGui")
	gui = made
	return made
end

local function bestRate(): number
	local ok, rate = pcall(function()
		local Data = require(Shared.Features.Services.DataService.Data).client
		return EggIncome.BestRate((Data :: any).Pets())
	end)
	return if ok and type(rate) == "number" then rate else Eggs.MinBestRate
end

-- A card with a 3D pet for the finale (x1 big card, x3 / x10 grid). Its viewport gets its own clone.
local function petCard(
	parent: Instance,
	opened: Opened,
	template: View.Template?,
	width: number,
	height: number,
	scale: number,
	rate: number,
	zindex: number
): (Frame, ViewportFrame, Camera, Model?)
	local rarity = rarityOf(opened.Id)
	local colour = Color3.fromHex(rarity.Color)
	local card = Instance.new("Frame")
	card.Name = "PetCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Size = UDim2.fromOffset(width, height)
	card.BackgroundColor3 = Color3.fromRGB(30, 42, 74)
	card.ZIndex = zindex
	card:SetAttribute("PetId", opened.Id)
	card:SetAttribute("Mutation", opened.Mutation)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, math.max(8, 16 * scale))
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = colour
	stroke.Thickness = math.max(3, 6 * scale)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = card
	local glow = Instance.new("UIGradient")
	glow.Rotation = 90
	glow.Color = ColorSequence.new(colour:Lerp(WHITE, 0.5), Color3.fromRGB(24, 32, 58))
	glow.Transparency = NumberSequence.new(0.35, 0)
	glow.Parent = card
	local viewport, camera = View.Viewport("Pet")
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.Position = UDim2.fromScale(0.5, 0.03)
	viewport.Size = UDim2.new(1, -8, 0.64, 0)
	viewport.ZIndex = zindex + 1
	viewport.Parent = card
	local model: Model? = nil
	local aspect = (width - 8) / (height * 0.64)
	if template then
		model = template.Model:Clone()
		model.Parent = viewport
		camera.CFrame = View.CameraFor(template, aspect)
	end
	local mutation = Mutations.ById[opened.Mutation]
	local name = Fx.Label("Name", petName(opened.Id), card, zindex + 2, math.max(1.5, 3 * scale))
	name.Size = UDim2.new(1, -12, 0.13, 0)
	name.Position = UDim2.new(0, 6, 0.67, 0)
	local tag = if mutation and mutation.Id ~= "None" then `{mutation.Name} {rarity.Name}` else rarity.Name
	local rarityLabel = Fx.Label("Rarity", string.upper(tag), card, zindex + 2, math.max(1.5, 3 * scale))
	rarityLabel.Size = UDim2.new(1, -12, 0.1, 0)
	rarityLabel.Position = UDim2.new(0, 6, 0.79, 0)
	rarityLabel.TextColor3 = if mutation and mutation.Color then Color3.fromHex(mutation.Color) else colour
	local income = Fx.Label(
		"Income",
		Format.Cash(EggIncome.Rate(opened.Id, opened.Mutation, rate)) .. " / s",
		card,
		zindex + 2,
		math.max(1.5, 3 * scale)
	)
	income.Size = UDim2.new(1, -12, 0.09, 0)
	income.Position = UDim2.new(0, 6, 0.89, 0)
	income.TextColor3 = Color3.fromRGB(255, 226, 92)
	card.Parent = parent
	return card, viewport, camera, model
end

local function play(opening: Opening)
	local egg = Eggs.ById[opening.EggId]
	local pets = opening.Pets
	if not egg or #pets == 0 then
		return
	end
	local screenGui = ensureGui()
	local size = screenGui.AbsoluteSize
	if size.X < 50 or size.Y < 50 then
		size = UiScale.viewport()
	end
	local W, H = size.X, size.Y
	local scale = UiScale.compute()
	local count = #pets
	local rate = bestRate()
	local best = pets[bestIndex(pets)]
	local bestRarity = rarityOf(best.Id)
	local bestColour = Color3.fromHex(bestRarity.Color)
	local bigs = {}
	for index, opened in pets do
		bigs[index] = HatchReel.Big(Config.Reveal, rankOf(opened.Id), opened.Mutation)
	end
	local anyBig = table.find(bigs, true) ~= nil
	local perWave, cardH, cardW = HatchReel.Rows(count, H, scale, Config.Card)
	local plan = HatchReel.Plan(Config, count, perWave, bigs)
	local rng = Random.new()
	local function roll(): number
		return rng:NextNumber()
	end
	local pitch = cardW + Config.Card.Gap * scale
	local strips = {}
	for index, opened in pets do
		local cards, stop = HatchReel.Strip(egg, opened.Id, Config.Strip, roll)
		strips[index] = {
			Cards = cards,
			Stop = stop,
			Target = HatchReel.StopOffset(stop, pitch, cardW, Config.Spin.Jitter, roll()),
			Centre = HatchReel.CentreOffset(stop, pitch),
		}
	end

	local alive = true
	local templates: { [string]: View.Template } = {}
	task.spawn(function()
		local keys, seen = {}, {}
		local function want(petId: string, mutation: string)
			local key = View.Key(petId, mutation)
			if not seen[key] then
				seen[key] = true
				table.insert(keys, { petId, mutation, key })
			end
		end
		for _, opened in pets do
			want(opened.Id, opened.Mutation)
		end
		for _, odds in egg.Odds do
			want(odds.PetId, "None")
		end
		for _, entry in keys do
			if not alive then
				return
			end
			local template = View.Template(entry[1], entry[2])
			if template then
				if alive then
					templates[entry[3]] = template
				else
					template.Model:Destroy()
				end
			end
		end
	end)

	-- Stage --------------------------------------------------------------------------------------------------------
	local stage = Instance.new("TextButton")
	stage.Name = "Stage"
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundColor3 = NAVY
	stage.BackgroundTransparency = 1
	stage.AutoButtonColor = false
	stage.Text = ""
	stage.ZIndex = 1
	stage:SetAttribute("Phase", "Intro")
	stage:SetAttribute("Count", count)
	stage:SetAttribute("EggId", egg.Id)
	stage:SetAttribute("PerWave", perWave)
	stage:SetAttribute("Waves", #plan.Waves)
	stage:SetAttribute("FinaleAt", plan.FinaleAt)
	stage:SetAttribute("CardHeight", cardH)
	stage:SetAttribute("Big", anyBig)
	for index, opened in pets do
		stage:SetAttribute("Result" .. index, opened.Id) -- what the server granted (scenarios compare the reel to it)
	end
	stage.Parent = screenGui
	local vignette = Instance.new("Frame")
	vignette.Name = "Vignette"
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.BackgroundColor3 = bestColour:Lerp(NAVY, 0.75)
	vignette.BackgroundTransparency = 1
	vignette.BorderSizePixel = 0
	vignette.ZIndex = 2
	local vg = Instance.new("UIGradient")
	vg.Rotation = 90
	vg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.5, 0.85),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	vg.Parent = vignette
	vignette.Parent = stage

	local fx = Fx.Group()
	local titleText = if count > 1 then `{string.upper(egg.Name)} x{count}` else string.upper(egg.Name)
	local title = Fx.Label("Title", titleText, stage, 40, math.max(2, 5 * scale))
	title.AnchorPoint = Vector2.new(0.5, 0)
	local band = HatchReel.Band(H, scale, Config.Card)
	title.Position = UDim2.new(0.5, 0, 0, band.TitleTop)
	title.Size = UDim2.fromOffset(math.min(W * 0.6, 900 * scale), band.TitleHeight)
	local hint = Fx.Label("Hint", "", stage, 40, math.max(1.5, 3 * scale))
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -band.HintBottom)
	hint.Size = UDim2.fromOffset(math.min(W * 0.6, 600 * scale), band.HintHeight)
	hint.TextTransparency = 0.25

	-- Egg ------------------------------------------------------------------------------------------------------------
	local intro = Config.Intro
	local eggSize = math.min(intro.Size * scale, H * 0.55)
	local eggCentre = UDim2.fromScale(0.5, 0.52)
	local glow: Fx.Glow? = Fx.Glow(stage, bestColour, eggSize * 1.9, eggCentre, 16)
	local eggRays: Fx.Rays? = Fx.Rays(fx, stage, bestColour:Lerp(WHITE, 0.3), 10, eggSize * 1.15, eggCentre, 15, 35)
	local holder: Frame? = Instance.new("Frame")
	local eggHolder = holder :: Frame
	eggHolder.Name = "Egg"
	eggHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	eggHolder.Size = UDim2.fromOffset(eggSize, eggSize)
	eggHolder.Position = eggCentre
	eggHolder.BackgroundTransparency = 1
	eggHolder.ZIndex = 20
	eggHolder.Parent = stage
	local eggViewport, eggCamera = View.Viewport("EggView")
	eggViewport.Size = UDim2.fromScale(1, 1)
	eggViewport.ZIndex = 21
	eggViewport.Parent = eggHolder
	local eggModel, eggPoints, eggMid = View.Egg(egg.Color, Config.EggSpots[egg.Id] or "#4FB4FF", egg.Id)
	eggModel.Parent = eggViewport
	eggCamera.CFrame = View.Fit(eggPoints, eggMid, 1, math.rad(8), 0.78)
	local cracks: { Frame } = {}
	local crackColour = bestColour:Lerp(WHITE, 0.45)
	for index, line in CRACKS do
		if index > intro.Cracks then
			break
		end
		local x1, y1, x2, y2 = line[1], line[2], line[3], line[4]
		local dx, dy = (x2 - x1) * eggSize, (y2 - y1) * eggSize
		local crack = Instance.new("Frame")
		crack.Name = "Crack"
		crack.AnchorPoint = Vector2.new(0.5, 0.5)
		crack.Position = UDim2.fromScale((x1 + x2) / 2, (y1 + y2) / 2)
		crack.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 4, math.max(3, eggSize * 0.022))
		crack.Rotation = math.deg(math.atan2(dy, dx))
		crack.BackgroundColor3 = crackColour
		crack.BorderSizePixel = 0
		crack.ZIndex = 23
		crack.Visible = false
		local light = Instance.new("UIStroke")
		light.Color = bestColour
		light.Thickness = math.max(2, eggSize * 0.016)
		light.Transparency = 0.3
		light.Parent = crack
		crack.Parent = eggHolder
		cracks[index] = crack
	end

	Hud.SetOverlay("Egg", true)

	-- State ------------------------------------------------------------------------------------------------------------
	local started = os.clock()
	local flags: { [string]: boolean } = {}
	local rows: { [number]: any } = {}
	local wavesBuilt: { [number]: boolean } = {}
	local wavesGone: { [number]: boolean } = {}
	local landed: { [number]: boolean } = {}
	local flipped: { [number]: boolean } = {}
	local lastUnder: { [number]: number } = {}
	local lastTick = 0
	local finale: { [string]: any }? = nil
	local moment: { [string]: any }? = nil -- the Mythic moment on screen
	local momentDone = false
	local startMoment: (boolean) -> ()
	local heartbeat: RBXScriptConnection? = nil
	local done = Instance.new("BindableEvent")

	local function once(name: string): boolean
		if flags[name] then
			return false
		end
		flags[name] = true
		return true
	end

	local function removeEgg()
		if holder then
			holder:Destroy()
			holder = nil
		end
		if glow then
			glow.Frame:Destroy()
			glow = nil
		end
		if eggRays then
			eggRays.Frame:Destroy()
			eggRays = nil
		end
	end

	local function rowY(slot: number, rowsInWave: number): number
		local pad = HatchReel.RowPad(scale, Config.Card) * 2
		local rowH = cardH + pad
		local gap = Config.Card.RowGap * scale
		local total = rowsInWave * rowH + (rowsInWave - 1) * gap
		local middle = (band.Top + band.Bottom) / 2
		return middle - total / 2 + rowH / 2 + (slot - 1) * (rowH + gap)
	end

	local removeWave: (number) -> ()
	local function buildWave(index: number)
		-- never two waves on screen: the previous one goes as this one slides in
		for earlier = 1, index - 1 do
			if not wavesGone[earlier] then
				removeWave(earlier)
			end
		end
		local wave = plan.Waves[index]
		local n = wave.Last - wave.First + 1
		for petIndex = wave.First, wave.Last do
			local strip = strips[petIndex]
			local row = Row.new({
				Parent = stage,
				Cards = strip.Cards,
				StopIndex = strip.Stop,
				Result = pets[petIndex],
				Width = math.min(Config.Card.RowWidth * scale, W - 2 * math.max(16, 24 * scale)),
				CardWidth = cardW,
				CardHeight = cardH,
				Gap = Config.Card.Gap * scale,
				Y = rowY(petIndex - wave.First + 1, n),
				Scale = scale,
				Templates = templates,
			})
			row.Frame:SetAttribute("ResultId", pets[petIndex].Id)
			row.Frame:SetAttribute("PetIndex", petIndex)
			row:Update(0, 0)
			rows[petIndex] = row
		end
		wavesBuilt[index] = true
	end

	function removeWave(index: number)
		local wave = plan.Waves[index]
		for petIndex = wave.First, wave.Last do
			if rows[petIndex] then
				rows[petIndex]:Destroy()
				rows[petIndex] = nil
			end
		end
		wavesGone[index] = true
	end

	local function close()
		if not alive then
			return
		end
		alive = false
		if heartbeat then
			heartbeat:Disconnect()
		end
		fx:Destroy()
		for index in rows do
			rows[index]:Destroy()
		end
		table.clear(rows)
		stage:Destroy()
		for _, template in templates do
			template.Model:Destroy()
		end
		table.clear(templates)
		done:Fire()
	end

	-- Finale -----------------------------------------------------------------------------------------------------------
	local function startFinale(skipped: boolean)
		if finale then
			return
		end
		if anyBig and not momentDone then
			if not moment then
				startMoment(skipped)
			end
			return
		end
		local now = os.clock() - started
		local from: Vector2? = nil
		if count == 1 and rows[1] then
			from = rows[1]:WinnerCentre()
		end
		removeEgg()
		for index in rows do
			rows[index]:Destroy()
		end
		table.clear(rows)
		stage:SetAttribute("Phase", "Finale")
		stage:SetAttribute("Skipped", skipped)
		title.Visible = false
		local f = { At = now, Cards = {}, Viewports = {} } :: { [string]: any }
		finale = f
		local rank = rankOf(best.Id)
		local centre = UDim2.fromScale(0.5, 0.56)
		if rank >= Config.Reveal.RaysFromRank or anyBig then
			local rays = Fx.Rays(
				fx,
				stage,
				if anyBig then GOLD else bestColour,
				Config.Reveal.Rays,
				math.max(W, H) * 0.55,
				centre,
				4,
				Config.Reveal.RaySpeed
			)
			f.Rays = rays
		end
		local found = {}
		for _, opened in pets do
			table.insert(found, { Rank = rankOf(opened.Id), Mutation = opened.Mutation })
		end
		soundController:PlaySFX(AudioLogic.BestReveal(JuiceConfig.ThrowSounds, found))
		if anyBig then
			Fx.Flash(fx, stage, GOLD, Config.Reveal.FlashPeak, Config.Reveal.FlashSeconds, 60)
			Juice.Kick()
		else
			Fx.Flash(fx, stage, WHITE, 0.3, 0.3, 60)
		end
		local colours = { bestColour, WHITE, GOLD, Color3.fromHex(egg.Color), bestColour:Lerp(WHITE, 0.4) }
		Fx.Confetti(fx, stage, colours, Config.Reveal.Confetti, W, H, scale, Config.Reveal.ConfettiSeconds, 55)

		if count == 1 then
			local bigSize = math.min(Config.Reveal.BigSize * scale, H * 0.56)
			local card, viewport, camera, model = petCard(
				stage,
				best,
				templates[View.Key(best.Id, best.Mutation)],
				bigSize * 0.82,
				bigSize,
				scale,
				rate,
				30
			)
			card.Name = "WinnerCard"
			card.Position = centre
			local pop = Instance.new("UIScale")
			pop.Scale = 0.35
			pop.Parent = card
			local aspect = (bigSize * 0.82 - 8) / (bigSize * 0.64)
			local entry = {
				Card = card,
				Pop = pop,
				Delay = 0,
				From = from,
				Viewport = viewport,
				Camera = camera,
				Model = model,
				Opened = best,
				Aspect = aspect,
			}
			f.Cards = { entry }
			f.Sway = entry
			local bannerTop = math.max(6, H * 0.56 - bigSize / 2 - 125 * scale) -- banner pill (NameHeight 100) + a gap
			Fx.Banner(
				fx,
				stage,
				bestRarity.Id,
				best.Mutation,
				string.upper(
					if best.Mutation ~= "None" and Mutations.ById[best.Mutation]
						then `{Mutations.ById[best.Mutation].Name} {bestRarity.Name}!`
						else `{bestRarity.Name}!`
				),
				string.upper(petName(best.Id)),
				bannerTop,
				scale,
				45
			)
		else
			local grid = Config.Reveal.GridCard
			local columns = math.min(count, grid.Columns)
			local lines = math.ceil(count / columns)
			local gap = grid.Gap * scale
			local maxW = (W * 0.94 - (columns - 1) * gap) / columns
			local maxH = (H * 0.66 - (lines - 1) * gap) / lines
			local cellH = math.min(grid.Height * scale, maxH, maxW * grid.Height / grid.Width)
			local cellW = cellH * grid.Width / grid.Height
			local top = H * 0.6 - (lines * cellH + (lines - 1) * gap) / 2 + cellH / 2
			for index, opened in pets do
				local line = math.floor((index - 1) / columns)
				local inLine = math.min(columns, count - line * columns)
				local col = (index - 1) % columns
				local x = W / 2 + (col - (inLine - 1) / 2) * (cellW + gap)
				local y = top + line * (cellH + gap)
				local cardScale = scale * cellH / (grid.Height * scale)
				local card, viewport, camera, model = petCard(
					stage,
					opened,
					templates[View.Key(opened.Id, opened.Mutation)],
					cellW,
					cellH,
					cardScale,
					rate,
					30
				)
				card.Position = UDim2.fromOffset(x, y)
				local pop = Instance.new("UIScale")
				pop.Scale = 0
				pop.Parent = card
				table.insert(f.Cards, {
					Card = card,
					Pop = pop,
					Delay = (index - 1) * Config.Reveal.GridStagger,
					Viewport = viewport,
					Camera = camera,
					Model = model,
					Opened = opened,
					Aspect = (cellW - 8) / (cellH * 0.64),
				})
			end
			local bannerTop = math.max(6, top - cellH / 2 - 125 * scale)
			Fx.Banner(
				fx,
				stage,
				bestRarity.Id,
				best.Mutation,
				`BEST: {string.upper(bestRarity.Name)}`,
				string.upper(petName(best.Id)),
				bannerTop,
				scale,
				45
			)
		end
		stage:SetAttribute("FinaleStarted", now)
	end

	local function stepFinale(t: number)
		local f = finale :: { [string]: any }
		local since = t - f.At
		stage.BackgroundTransparency = 0.12
		vignette.BackgroundTransparency = 0
		if f.Rays then
			f.Rays.SetAlpha(math.clamp(1 - since / 0.4, 0.35, 1))
		end
		for _, entry in f.Cards do
			local u = math.clamp((since - entry.Delay) / 0.45, 0, 1)
			if entry.From then
				-- x1: the won card flies from its reel to the middle while it grows (0.35 -> 1, back-out bounce)
				local k = JuiceLogic.EaseOut(u)
				entry.Pop.Scale = 0.35 + 0.65 * JuiceLogic.BackOut(u)
				local to = Vector2.new(W * 0.5, H * 0.56)
				local at = entry.From:Lerp(to, k)
				entry.Card.Position = UDim2.fromOffset(at.X, at.Y)
			else
				entry.Pop.Scale = math.max(0.001, JuiceLogic.BackOut(u))
			end
			if not entry.Model then
				-- the template was still building when the finale started (an early skip): attach it now
				local template = templates[View.Key(entry.Opened.Id, entry.Opened.Mutation)]
				if template then
					entry.Model = template.Model:Clone()
					entry.Model.Parent = entry.Viewport
					entry.Camera.CFrame = View.CameraFor(template, entry.Aspect)
				end
			end
		end
		local sway = f.Sway
		if sway and sway.Model then
			local template = templates[View.Key(sway.Opened.Id, sway.Opened.Mutation)]
			if template then
				local yaw = math.rad(30 + 28 * math.sin(since * 1.3))
				sway.Camera.CFrame = View.Fit(template.Points, template.Centre, sway.Aspect, yaw)
			end
		end
		local hold = if anyBig then Config.Reveal.BigHold else Config.Reveal.Hold
		hint.Text = if since >= hold then "Tap to close" else ""
		if since >= Config.Reveal.CloseAfter + (if anyBig then Config.Reveal.BigHold - Config.Reveal.Hold else 0) then
			close()
		end
	end

	-- Mythic moment -----------------------------------------------------------------------------------------------------
	local M = Config.Moment
	local momentColour: Color3? = if bestRarity.Id == "Secret" or best.Mutation == Config.Reveal.BigMutation
		then nil -- cycles through the rainbow
		else bestColour
	local function momentTint(t: number): Color3
		return momentColour or Color3.fromHSV((t * 0.35) % 1, 0.75, 1)
	end

	function startMoment(skipped: boolean)
		removeEgg()
		for index in rows do
			rows[index]:Destroy()
		end
		table.clear(rows)
		title.Visible = false
		hint.Text = ""
		stage:SetAttribute("Phase", "Moment")
		local m = { At = os.clock() - started, Skipped = skipped, Flags = {} } :: { [string]: any }
		moment = m
		local centre = UDim2.fromScale(0.5, 0.52)
		local black = Instance.new("Frame")
		black.Name = "MomentBlack"
		black.Size = UDim2.fromScale(1, 1)
		black.BackgroundColor3 = Color3.new(0, 0, 0)
		black.BackgroundTransparency = 1
		black.BorderSizePixel = 0
		black.ZIndex = 62
		black.Parent = stage
		m.Black = black
		m.Glow = Fx.Glow(stage, momentTint(0), math.min(W, H) * 0.95, centre, 63)
		m.Rays =
			Fx.Rays(fx, stage, momentTint(0):Lerp(WHITE, 0.25), M.Rays, math.max(W, H) * 0.8, centre, 64, M.RaySpeed)
		local petSize = H * M.PetFill
		local petFrame = Instance.new("Frame")
		petFrame.Name = "MomentPet"
		petFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		petFrame.Position = UDim2.fromScale(0.5, 0.57)
		petFrame.Size = UDim2.fromOffset(petSize, petSize)
		petFrame.BackgroundTransparency = 1
		petFrame.ZIndex = 66
		local pop = Instance.new("UIScale")
		pop.Scale = 0.001
		pop.Parent = petFrame
		local viewport, camera = View.Viewport("MomentView")
		viewport.Size = UDim2.fromScale(1, 1)
		viewport.ZIndex = 66
		viewport.Parent = petFrame
		petFrame.Parent = stage
		m.Pet, m.PetPop, m.Viewport, m.Camera = petFrame, pop, viewport, camera
		local wordText = if best.Mutation ~= "None" and Mutations.ById[best.Mutation]
			then `{Mutations.ById[best.Mutation].Name} {bestRarity.Name}!!`
			else `{bestRarity.Name}!!`
		local word = Fx.Label("MomentWord", string.upper(wordText), stage, 68, math.max(3, 7 * scale))
		word.AnchorPoint = Vector2.new(0.5, 0.5)
		word.Position = UDim2.fromScale(0.5, 0.16)
		word.Size = UDim2.fromOffset(math.min(W * 0.9, 1100 * scale), M.WordSize * scale)
		local wordPop = Instance.new("UIScale")
		wordPop.Scale = 0.001
		wordPop.Parent = word
		m.Word, m.WordPop = word, wordPop
		local name = Fx.Label("MomentName", string.upper(petName(best.Id)), stage, 68, math.max(2, 5 * scale))
		name.AnchorPoint = Vector2.new(0.5, 0.5)
		name.Position = UDim2.fromScale(0.5, 0.9)
		name.Size = UDim2.fromOffset(math.min(W * 0.8, 800 * scale), 70 * scale)
		name.TextTransparency = 1
		local nameStroke = name:FindFirstChildOfClass("UIStroke")
		if nameStroke then
			nameStroke.Transparency = 1
		end
		m.Name, m.NameStroke = name, nameStroke
		soundController:PlaySFX(sounds.Shake)
	end

	local function endMoment()
		local m = moment
		if not m then
			return
		end
		for _, key in { "Black", "Pet", "Word", "Name" } do
			if m[key] then
				m[key]:Destroy()
			end
		end
		m.Glow.Frame:Destroy()
		m.Rays.Frame:Destroy()
		stage.Position = UDim2.new()
		moment = nil
		momentDone = true
		startFinale(m.Skipped)
	end

	local function stepMoment(t: number)
		local m = moment :: { [string]: any }
		local since = t - m.At
		local phase, u = HatchReel.MomentPhase(since, M)
		if phase == "Done" then
			endMoment()
			return
		end
		local tint = momentTint(since)
		m.Glow.SetColor(tint)
		stage.BackgroundTransparency = 0.12
		m.Black.BackgroundTransparency = 1 - 0.94 * math.clamp(since / 0.45, 0, 1)
		if not m.Model then
			local template = templates[View.Key(best.Id, best.Mutation)]
			if template then
				m.Model = template.Model:Clone()
				m.Model.Parent = m.Viewport
				m.Template = template
			end
		end
		local shake = 0
		if phase == "Charge" then
			-- pulses get faster and brighter, rays spin up, the screen shakes harder, kicks + a rising rumble
			local beat = math.abs(math.sin(since * (5 + 22 * u)))
			m.Glow.SetAlpha(1 - (0.25 + 0.65 * u) * (0.55 + 0.45 * beat))
			m.Rays.SetAlpha(1 - 0.75 * u)
			m.Rays.Speed = M.RaySpeed * (1 + 3 * u)
			shake = M.Shake * scale * u * u
			local kick = math.floor(u * M.Kicks)
			if kick > 0 and not m.Flags["kick" .. kick] then
				m.Flags["kick" .. kick] = true
				Juice.Kick()
				soundController:PlaySFXCopy(sounds.Shake, 0.8 + 0.12 * kick)
			end
		else
			if not m.Flags.boom then
				m.Flags.boom = true
				Fx.Flash(fx, stage, WHITE, 1, M.FlashSeconds, 70)
				Juice.Kick()
				local found = { { Rank = rankOf(best.Id), Mutation = best.Mutation } }
				soundController:PlaySFX(AudioLogic.BestReveal(JuiceConfig.ThrowSounds, found))
				soundController:PlaySFX(sounds.Burst)
				local colours = { tint, WHITE, GOLD, tint:Lerp(WHITE, 0.5), GOLD:Lerp(tint, 0.5) }
				Fx.Confetti(fx, stage, colours, M.Confetti, W, H, scale, M.ConfettiSeconds, 69)
				stage:SetAttribute("MomentBoom", since)
			end
			local show = u * M.Show
			m.Glow.SetAlpha(0.25 + 0.1 * math.sin(show * 4))
			m.Rays.SetAlpha(0.15)
			m.Rays.Speed = M.RaySpeed * math.max(1, 4 - 3 * math.clamp(show / 0.8, 0, 1))
			shake = M.Shake * scale * math.max(0, 1 - show / 0.5)
			m.PetPop.Scale = math.max(0.001, JuiceLogic.BackOut(math.clamp(show / 0.5, 0, 1)))
			local w = math.clamp((show - 0.15) / 0.35, 0, 1)
			m.WordPop.Scale = math.max(0.001, JuiceLogic.BackOut(w) * (1 + 0.04 * math.sin(show * 9)))
			m.Word.Rotation = 4 * math.sin(show * 7) * math.max(0.3, 1 - show / 2)
			m.Word.TextColor3 = tint:Lerp(WHITE, 0.15)
			local n = math.clamp((show - 0.6) / 0.4, 0, 1)
			m.Name.TextTransparency = 1 - n
			if m.NameStroke then
				m.NameStroke.Transparency = 1 - n
			end
			if m.Template then
				local turn = JuiceLogic.EaseOut(u) * M.Spins * 2 * math.pi
				m.Camera.CFrame = View.Fit(m.Template.Points, m.Template.Centre, 1, math.rad(25) + turn, M.PetZoom)
			end
		end
		if shake > 0 then
			stage.Position = UDim2.fromOffset(rng:NextNumber(-shake, shake), rng:NextNumber(-shake, shake))
		else
			stage.Position = UDim2.new()
		end
	end

	-- Reels ------------------------------------------------------------------------------------------------------------
	local function stepIntro(t: number)
		if not holder then
			return
		end
		local phase, u = HatchReel.IntroPhase(t, intro)
		local h = holder :: Frame
		if phase == "Drop" then
			local height, squash = HatchReel.Drop(u, intro.Squash)
			h.Position = UDim2.new(0.5, 0, 0.52, intro.DropFrom * H * height)
			h.Size = UDim2.fromOffset(eggSize * (1 + squash), eggSize * (1 - squash))
			if u >= 0.7 and once("drop") then
				soundController:PlaySFX(sounds.Drop)
			end
		else
			h.Position = eggCentre
			h.Rotation = HatchReel.Wobble(t, intro)
			if once("shake") then
				soundController:PlaySFX(sounds.Shake)
			end
		end
		local g, r = glow, eggRays
		if phase == "Crack" or phase == "Burst" then
			local shown = if phase == "Burst" then intro.Cracks else HatchReel.CracksShown(u, intro.Cracks)
			for index, crack in cracks do
				if index <= shown and not crack.Visible then
					crack.Visible = true
					soundController:PlaySFX(sounds.Crack)
				end
			end
			local k = if phase == "Burst" then 1 else u
			local flicker = 0.08 * math.sin(t * 40)
			if g then
				g.SetAlpha(1 - 0.85 * k + flicker)
			end
			if r then
				r.SetAlpha(1 - 0.7 * k)
				r.Speed = 35 + 80 * k
			end
		end
		if phase == "Burst" then
			local swell = 1 + 0.3 * u
			h.Size = UDim2.fromOffset(eggSize * swell, eggSize * swell)
			if once("burstSound") then
				soundController:PlaySFX(sounds.Burst)
			end
		elseif phase == "Done" then
			local centrePx = h.AbsolutePosition + h.AbsoluteSize / 2 - stage.AbsolutePosition
			Fx.Flash(fx, stage, WHITE, 0.75, 0.35, 58)
			Fx.Pieces(
				fx,
				stage,
				Color3.fromHex(egg.Color),
				centrePx,
				intro.Pieces,
				eggSize * 0.16,
				intro.PieceSeconds,
				50
			)
			removeEgg()
			stage:SetAttribute("Phase", "Reels")
			stage:SetAttribute("ReelsAt", os.clock() - started)
		end
	end

	local function stepReels(t: number)
		local spin = Config.Spin
		for index, wave in plan.Waves do
			if not wavesBuilt[index] and t >= wave.Start - intro.Burst then
				buildWave(index)
				stage:SetAttribute("Wave", index)
			end
			if wavesBuilt[index] and not wavesGone[index] then
				for petIndex = wave.First, wave.Last do
					local row = rows[petIndex]
					local strip = strips[petIndex]
					local stopAt = wave.Stops[petIndex - wave.First + 1]
					local seconds = stopAt - wave.Start
					local ts = t - wave.Start
					if not row then
						continue
					end
					if ts < 0 then
						row:Update(0, 0)
					elseif t < stopAt then
						local offset = HatchReel.Offset(ts, seconds, strip.Target, spin.EasePower)
						local speed = HatchReel.Speed(ts, seconds, strip.Target, spin.EasePower) / pitch
						row:Update(offset, speed)
						local under = HatchReel.CardUnder(offset, pitch)
						if under ~= lastUnder[petIndex] then
							lastUnder[petIndex] = under
							local now = os.clock()
							if now - lastTick >= sounds.TickGap then
								lastTick = now
								soundController:PlaySFXCopy(sounds.Tick, HatchReel.TickPitch(speed, sounds))
							end
						end
					elseif t < stopAt + spin.Settle then
						if not landed[petIndex] then
							landed[petIndex] = true
							row:Update(strip.Target, 0)
							row:Land()
							soundController:PlaySFX(sounds.Stop)
						end
						local k = JuiceLogic.EaseOut((t - stopAt) / spin.Settle)
						row:Update(strip.Target + (strip.Centre - strip.Target) * k, 0)
					else
						if not flipped[petIndex] then
							row:Update(strip.Centre, 0)
							local under = strip.Cards[HatchReel.CardUnder(strip.Centre, pitch)]
							row.Frame:SetAttribute("UnderMarker", under)
							stage:SetAttribute("Under" .. petIndex, under)
						end
						local u = (t - stopAt - spin.Settle) / Config.Reveal.Flip
						row:Flip(math.min(u, 1))
						if u >= 0.5 and not flipped[petIndex] then
							flipped[petIndex] = true
							if count > 1 then
								soundController:PlaySFXCopy(sounds.Burst, 0.9 + 0.05 * rankOf(pets[petIndex].Id))
							end
						end
					end
				end
				if index < #plan.Waves and t >= wave.End + spin.WaveGap * 0.6 then
					removeWave(index)
				end
			end
		end
		if t >= plan.FinaleAt then
			startFinale(false)
		end
	end

	local function onTap()
		local t = os.clock() - started
		if moment then
			if t - moment.At >= M.SkipAfter then
				endMoment()
			end
			return
		end
		if finale then
			local hold = if anyBig then Config.Reveal.BigHold else Config.Reveal.Hold
			if t - finale.At >= hold then
				close()
			end
		elseif t >= Config.SkipAfter then
			startFinale(true)
		end
	end
	stage.Activated:Connect(onTap)

	current = {
		Stage = stage,
		Skip = function()
			if not finale then
				startFinale(true)
			end
		end,
		Close = close,
		Tap = onTap,
		Plan = plan,
		Started = started,
	}

	heartbeat = RunService.Heartbeat:Connect(function(dt)
		if not alive then
			return
		end
		local t = os.clock() - started
		fx:Step(dt)
		if finale then
			stepFinale(t)
			return
		end
		if moment then
			stepMoment(t)
			return
		end
		stage.BackgroundTransparency = 1 - 0.84 * math.clamp(t / 0.3, 0, 1)
		vignette.BackgroundTransparency = 1 - math.clamp(t / 0.4, 0, 1)
		hint.Text = if t >= Config.SkipAfter then "Tap to skip" else ""
		stepIntro(t)
		if t >= plan.IntroEnd - intro.Burst then
			stepReels(t)
		end
	end)

	-- Bounded: an opening never stays longer than its plan + the finale's own close (then a safety close).
	local cap = plan.HoldUntil + Config.Reveal.CloseAfter + Config.Reveal.BigHold + M.Charge + M.Show + 5
	local safety = task.delay(cap, close)
	if alive then
		done.Event:Wait()
	end
	task.cancel(safety)
	done:Destroy()
	current = nil
end

local function pump()
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		while #queue > 0 do
			local opening = table.remove(queue, 1) :: Opening
			local ok, err = pcall(play, opening)
			if not ok then
				warn(`[EggHatch] {err}`)
			end
		end
		playing = false
		Hud.SetOverlay("Egg", false)
	end)
end

local function debugHook()
	if not RunService:IsStudio() then
		return
	end
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "EggHatchDebug"
	bindable.Archivable = false
	bindable.OnInvoke = function(command: string)
		local on = current
		if command == "state" then
			if not on then
				return { Playing = playing, Queue = #queue }
			end
			local stage = on.Stage
			return {
				Playing = playing,
				Queue = #queue,
				Phase = stage:GetAttribute("Phase"),
				Elapsed = os.clock() - on.Started,
				FinaleAt = on.Plan.FinaleAt,
				Waves = #on.Plan.Waves,
			}
		elseif command == "skip" and on then
			on.Skip()
			return true
		elseif command == "close" and on then
			on.Close()
			return true
		elseif command == "tap" and on then
			on.Tap() -- like a real tap: honours SkipAfter and the finale hold
			return true
		end
		return false
	end
	bindable.Parent = player
end

function EggHatch:Start()
	debugHook()
	local remote = Net.Event("EggOpened")
	remote.OnClientEvent:Connect(function(eggId: any, pets: any)
		if type(eggId) ~= "string" or type(pets) ~= "table" or #pets == 0 then
			return
		end
		local clean: { Opened } = {}
		for _, opened in pets do
			if type(opened) == "table" and type(opened.Id) == "string" and Pets.ById[opened.Id] then
				table.insert(clean, {
					Uid = tostring(opened.Uid),
					Id = opened.Id,
					Mutation = if type(opened.Mutation) == "string" and Mutations.ById[opened.Mutation]
						then opened.Mutation
						else "None",
				})
			end
		end
		if #clean == 0 then
			return
		end
		if #queue >= Config.Queue then
			return -- the pets are already in the inventory; only the show is dropped
		end
		table.insert(queue, { EggId = eggId, Pets = clean })
		pump()
	end)
end

return EggHatch
