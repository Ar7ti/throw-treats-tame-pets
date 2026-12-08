--!strict
-- Name tags and "+$N" income popups over plot pets.
-- local tag = PetTags.Tag(root, petId, mutation, rate, visibleHeight, other) -- one BillboardGui per pet
-- tag:SetRate(rate, level?); tag:SetShown(false); tag:Destroy() (level = Frosty's pet level, "Lv N" past 1)
-- PetTags.Pop(key, root, amount, visibleHeight, cameraStuds, other) -> boolean (false = pool said no)
-- PetTags.Step(dt) -- moves live popups, re-sizes tags (call once per frame)
-- PetTags.Release(key) -- a pet left: drop its popups now
-- Everything lives in ScreenGui PlayerGui.PetTags (ResetOnSpawn off).
-- Tags (fix round 2026-11-26): ONE RichText TextLabel + one UIStroke per tag, sized in PIXELS (Offset), not studs:
-- every Config Tag.UpdateSeconds the client reads the camera distance and sets the height to Logic.TagPixels (stud
-- height seen from there, clamped to a min / max that is at most 17 % of the viewport), rewriting it only when it
-- moved by ResizeStepPixels. Closer than HideWithinStuds or farther than MaxDistance (others: tighter) = hidden.
-- Two tags covering each other on screen: the farther one hides until they part (Logic.Declutter, bounded).
-- Popups come from a pool of at most Config/PetTags.Popups.MaxTotal BillboardGuis that are reused, never more; they
-- are AlwaysOnTop (never swallowed by their own pet), sized in px by log10(amount), and only TextSize changes while
-- they animate (no TextScaled re-fit each frame). Numbers: Config/PetTags; maths: Logic/PetTags.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.PetTags)
local Logic = require(ReplicatedStorage.Shared.Logic.PetTags)
local GuiService = game:GetService("GuiService")
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local UiScale = require(ReplicatedStorage.Shared.Source.Features.App.Common.UiScale)
local IsTouch = require(ReplicatedStorage.Shared.Source.Features.App.Common.useIsTouch)

local PetTags = {}

local TagConfig = Config.Tag
local PopConfig = Config.Popups
local TAG_FONT = (Enum.Font :: any)[TagConfig.Font] :: Enum.Font
local POP_FONT = (Enum.Font :: any)[PopConfig.Font] :: Enum.Font

local screen: ScreenGui? = nil
local function container(): ScreenGui
	if screen and screen.Parent then
		return screen
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "PetTags"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = gui
	return gui
end

local function viewport(): (Camera?, number, number)
	local camera = workspace.CurrentCamera
	if not camera then
		return nil, 0, 70
	end
	return camera, camera.ViewportSize.Y, camera.FieldOfView
end

export type Tag = {
	gui: BillboardGui,
	label: TextLabel,
	root: BasePart,
	lines: Logic.Lines,
	studs: number,
	offset: number,
	maxDistance: number,
	shown: boolean,
	pixels: number,
	SetRate: (self: Tag, rate: number?, level: number?) -> (),
	SetShown: (self: Tag, shown: boolean) -> (),
	Destroy: (self: Tag) -> (),
}

local tags: { [Tag]: true } = {}

local TagClass = {}
TagClass.__index = TagClass

local function draw(tag: Tag)
	local pixels = tag.pixels
	tag.gui.Size = UDim2.fromOffset(math.floor(pixels * TagConfig.WidthPerHeight + 0.5), math.floor(pixels + 0.5))
	tag.label.Text = Logic.RichText(tag.lines, Logic.LinePixels(pixels))
end

-- Camera distance -> shown / hidden and the on-screen size (only rewritten when it moved by ResizeStepPixels).
local function setEnabled(tag: Tag, enabled: boolean)
	if tag.gui.Enabled ~= enabled then
		tag.gui.Enabled = enabled
	end
end

-- Camera distance -> on-screen size (rewritten only when it moved by ResizeStepPixels); returns the distance and
-- whether the tag may show (shown by Settings, inside MaxDistance, not right next to the camera).
local function measure(tag: Tag, camPos: Vector3, viewportY: number, fov: number): (number, boolean)
	local distance = (tag.root.Position + Vector3.new(0, tag.offset, 0) - camPos).Magnitude
	local pixels = if distance > tag.maxDistance then 0 else Logic.TagPixels(tag.studs, distance, viewportY, fov)
	local enabled = tag.shown and pixels > 0
	if enabled and math.abs(pixels - tag.pixels) >= TagConfig.ResizeStepPixels then
		tag.pixels = pixels
		draw(tag)
	end
	return distance, enabled
end

local function fit(tag: Tag, camPos: Vector3, viewportY: number, fov: number)
	local _, enabled = measure(tag, camPos, viewportY, fov)
	setEnabled(tag, enabled)
end

type Candidate = { tag: Tag, distance: number, rect: Logic.Rect }

-- #150 release fix: the HUD rects tags keep clear of, recomputed only when the screen size / input changes
local hudKey, hudRects, touchNow = "", {} :: { Logic.ScreenRect }, false
local function hud(camera: Camera): { Logic.ScreenRect }
	local size = camera.ViewportSize
	local touch = IsTouch.isTouch()
	local key = `{size.X}x{size.Y}{touch}`
	if key ~= hudKey then
		hudKey, touchNow = key, touch
		local slots = HudLayout.Compute(size.X, size.Y, UiScale.compute(), touch)
		hudRects = Logic.HudRects(slots :: any, size.X, GuiService.TopbarInset.Max.Y)
	end
	return hudRects
end

-- the tag text boxes drawn after the last pass (popups keep out of them), with their pet's root
local shownRects: { { root: BasePart, rect: Logic.Rect } } = {}

-- All tags: size, then hide the farther of two tags that cover each other on screen (Logic.Declutter).
local function fitAll(camera: Camera, viewportY: number, fov: number)
	local camPos = camera.CFrame.Position
	local candidates: { Candidate } = {}
	for tag in tags do
		local distance, enabled = measure(tag, camPos, viewportY, fov)
		if enabled then
			local point, onScreen = camera:WorldToViewportPoint(tag.root.Position + Vector3.new(0, tag.offset, 0))
			if onScreen then
				local width = tag.pixels * TagConfig.WidthPerHeight * TagConfig.TextWidthShare
				local rect = { x = point.X, y = point.Y, w = width, h = tag.pixels }
				table.insert(candidates, { tag = tag, distance = distance, rect = rect })
			else
				setEnabled(tag, true) -- off screen: Roblox does not draw it anyway
			end
		else
			setEnabled(tag, false)
		end
	end
	table.sort(candidates, function(a, b)
		return a.distance < b.distance
	end)
	local rects = table.create(#candidates)
	for i, candidate in candidates do
		rects[i] = candidate.rect
	end
	local hudList = hud(camera)
	local keep = Logic.Declutter(rects, if touchNow then TagConfig.OverlapHideTouch else TagConfig.OverlapHide)
	table.clear(shownRects)
	for i, candidate in candidates do
		local underHud = Logic.UnderHud(candidate.rect, hudList)
		local show = keep[i] and not underHud
		setEnabled(candidate.tag, show)
		if show then
			table.insert(shownRects, { root = candidate.tag.root, rect = candidate.rect })
		end
		if candidate.tag.gui:GetAttribute("Decluttered") ~= not keep[i] then
			candidate.tag.gui:SetAttribute("Decluttered", not keep[i]) -- Studio scenarios read it
		end
		if candidate.tag.gui:GetAttribute("UnderHud") ~= underHud then
			candidate.tag.gui:SetAttribute("UnderHud", underHud)
		end
	end
end

function TagClass.SetRate(self: Tag, rate: number?, level: number?)
	local petId = self.gui:GetAttribute("PetId") :: string
	local mutation = self.gui:GetAttribute("Mutation") :: string
	local lines = Logic.Lines(petId, mutation, rate, level)
	if lines.Rate == self.lines.Rate and lines.Rarity == self.lines.Rarity then
		return
	end
	self.lines = lines
	self.gui:SetAttribute("RateText", lines.Rate)
	draw(self)
end

function TagClass.SetShown(self: Tag, shown: boolean)
	self.shown = shown
	self.gui:SetAttribute("Shown", shown) -- Settings view switch; Enabled also depends on the camera distance
	if not shown then
		self.gui.Enabled = false
	else
		local camera, viewportY, fov = viewport()
		if camera then
			fit(self, camera.CFrame.Position, viewportY, fov)
		end
	end
end

function TagClass.Destroy(self: Tag)
	tags[self] = nil
	self.gui:Destroy()
end

function PetTags.Tag(
	root: BasePart,
	petId: string,
	mutation: string,
	rate: number?,
	visibleHeight: number,
	other: boolean?
): Tag
	local lines = Logic.Lines(petId, mutation, rate)
	local gui = Instance.new("BillboardGui")
	gui.Name = `Tag_{petId}`
	gui.Adornee = root
	gui.StudsOffsetWorldSpace = Vector3.new(0, Logic.TagOffset(visibleHeight), 0)
	gui.MaxDistance = Logic.MaxDistance(visibleHeight, other)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = Logic.TagInsidePet(visibleHeight) -- a giant's chest tag is drawn over its body
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui:SetAttribute("PetId", petId)
	gui:SetAttribute("Mutation", mutation)
	gui:SetAttribute("RateText", lines.Rate)
	gui:SetAttribute("Shown", true)
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = TAG_FONT
	label.RichText = true
	label.TextScaled = false
	label.TextSize = 14
	label.TextWrapped = false
	label.TextColor3 = Color3.fromHex(TagConfig.NameColor)
	label.TextYAlignment = Enum.TextYAlignment.Bottom
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex(TagConfig.StrokeColor)
	stroke.Thickness = TagConfig.StrokeThickness
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = container()
	local tag = (
		setmetatable({
			gui = gui,
			label = label,
			root = root,
			lines = lines,
			studs = Logic.TagHeight(visibleHeight),
			offset = Logic.TagOffset(visibleHeight),
			maxDistance = Logic.MaxDistance(visibleHeight, other),
			shown = true,
			pixels = TagConfig.MinPixels,
		}, TagClass) :: any
	) :: Tag
	draw(tag)
	tags[tag] = true
	local camera, viewportY, fov = viewport()
	if camera then
		fit(tag, camera.CFrame.Position, viewportY, fov)
	end
	return tag
end

-- Popups -----------------------------------------------------------------------------------------------------------

type Popup = {
	gui: BillboardGui,
	label: TextLabel,
	stroke: UIStroke,
	key: string?,
	other: boolean,
	t: number,
	base: number, -- studs above the feet at spawn
	rise: number, -- studs it rises over its life
	pixels: number, -- text px at scale 1
	textSize: number, -- last TextSize written
}

local pool: { Popup } = {}
local live: { Popup } = {}
local perKey: { [string]: number } = {}
local otherLive = 0
local rng = Random.new()

local function newPopup(): Popup
	local gui = Instance.new("BillboardGui")
	gui.Name = "IncomePopup"
	gui.LightInfluence = 0
	gui.AlwaysOnTop = PopConfig.AlwaysOnTop
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = POP_FONT
	label.TextScaled = false
	label.TextWrapped = false
	label.TextColor3 = Color3.fromHex(PopConfig.Color)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex(PopConfig.StrokeColor)
	stroke.Thickness = PopConfig.StrokeThickness
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	gui.Parent = container()
	return {
		gui = gui,
		label = label,
		stroke = stroke,
		key = nil,
		other = false,
		t = 0,
		base = 0,
		rise = 0,
		pixels = PopConfig.MinPixels,
		textSize = 0,
	}
end

local function free(popup: Popup)
	local key = popup.key
	if key then
		perKey[key] = math.max(0, (perKey[key] or 1) - 1)
		if perKey[key] == 0 then
			perKey[key] = nil
		end
	end
	if popup.other then
		otherLive = math.max(0, otherLive - 1)
	end
	popup.key = nil
	popup.other = false
	popup.gui.Enabled = false
	popup.gui.Adornee = nil
	table.insert(pool, popup)
end

local function setTextSize(popup: Popup, scale: number)
	local size = math.max(1, math.floor(popup.pixels * scale + 0.5))
	if size ~= popup.textSize then
		popup.textSize = size
		popup.label.TextSize = size
		-- a thick outline on big text, a thinner one on small text so it never swallows the digits
		popup.stroke.Thickness = math.clamp(PopConfig.StrokeThickness * size / 40, 2, PopConfig.StrokeThickness)
	end
end

function PetTags.Pop(
	key: string,
	root: BasePart,
	amount: number,
	visibleHeight: number,
	cameraStuds: number,
	other: boolean
): boolean
	if amount <= 0 or not PetTags.Admit(key, other) then
		return false
	end
	local camera, viewportY = viewport()
	-- #150 release fix: a popup never starts over a drawn tag, and never rises into its own pet's tag
	local base, rise = Logic.SpawnHeight(visibleHeight), Logic.RiseStuds(visibleHeight)
	local pixels = Logic.PopupPixels(amount, viewportY, cameraStuds)
	if camera then
		local function rectAt(height: number): Logic.Rect?
			local point, onScreen = camera:WorldToViewportPoint(root.Position + Vector3.new(0, height, 0))
			if not onScreen then
				return nil
			end
			return {
				x = point.X,
				y = point.Y,
				w = pixels * PopConfig.WidthPerHeight * TagConfig.TextWidthShare,
				h = pixels,
			}
		end
		local start, finish = rectAt(base), rectAt(base + rise)
		for _, shown in shownRects do
			if start and Logic.Covers(start, shown.rect, 0) then
				return false
			end
			if shown.root == root and finish and Logic.Covers(finish, shown.rect, 0) then
				rise = 0 -- stays at the pet's middle, scales and fades there
			end
		end
	end
	local popup = table.remove(pool) or newPopup()
	popup.key = key
	popup.other = other
	popup.t = 0
	popup.base = base
	popup.rise = rise
	popup.pixels = pixels
	local boxHeight = math.ceil(popup.pixels * PopConfig.ScalePeak + PopConfig.StrokeThickness * 2)
	popup.gui.Size = UDim2.fromOffset(math.ceil(popup.pixels * PopConfig.WidthPerHeight), boxHeight)
	local jitter = PopConfig.JitterStuds
	popup.gui.StudsOffset = Vector3.new(rng:NextNumber(-jitter, jitter), 0, 0)
	popup.gui.StudsOffsetWorldSpace = Vector3.new(0, popup.base, 0)
	popup.gui.MaxDistance = Logic.MaxDistance(visibleHeight, other)
	popup.gui.Adornee = root
	popup.label.Text = Logic.AmountText(amount)
	popup.label.TextTransparency = 0
	popup.stroke.Transparency = 0
	popup.textSize = 0
	setTextSize(popup, Logic.Popup(0).scale)
	popup.gui.Enabled = true
	perKey[key] = (perKey[key] or 0) + 1
	if other then
		otherLive += 1
	end
	table.insert(live, popup)
	return true
end

-- May one more popup start for this pet? (live per pet, live total incl. the pool cap, other players' share)
function PetTags.Admit(key: string, other: boolean): boolean
	if other and otherLive >= PopConfig.Others.MaxTotal then
		return false
	end
	return Logic.Admit(perKey[key] or 0, #live)
end

local sinceFit = math.huge
local lastPassMs = 0

function PetTags.Step(dt: number)
	for i = #live, 1, -1 do
		local popup = live[i]
		popup.t += dt
		local look = Logic.Popup(popup.t)
		local adornee = popup.gui.Adornee
		if look.done or not adornee or not adornee:IsDescendantOf(workspace) then
			table.remove(live, i)
			free(popup)
		else
			popup.gui.StudsOffsetWorldSpace = Vector3.new(0, popup.base + popup.rise * look.rise, 0)
			setTextSize(popup, look.scale)
			if popup.label.TextTransparency ~= look.transparency then
				popup.label.TextTransparency = look.transparency
				popup.stroke.Transparency = look.transparency
			end
		end
	end
	sinceFit += dt
	if sinceFit >= TagConfig.UpdateSeconds then
		sinceFit = 0
		local camera, viewportY, fov = viewport()
		if camera then
			local started = os.clock()
			fitAll(camera, viewportY, fov)
			lastPassMs = (os.clock() - started) * 1000
		end
	end
end

function PetTags.Release(key: string)
	for i = #live, 1, -1 do
		if live[i].key == key then
			free(table.remove(live, i) :: Popup)
		end
	end
end

-- Studio scenarios: live popups, pooled (idle) popups, ms of the last tag pass (perf receipt).
function PetTags.Counts(): (number, number, number)
	return #live, #pool, lastPassMs
end

return PetTags
