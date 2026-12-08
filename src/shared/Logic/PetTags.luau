--!strict
-- Pure maths for pet name tags and "+$N" income popups:
-- PetTags.Lines(petId, mutationId, rate, level) -> { Rarity, RarityColor, Name, Rate } texts of the three lines
-- (level > 1: "Epic Lv 3", Frosty's pet levels)
-- PetTags.TagHeight(h) / TagOffset(h) -> tag size and its centre above the feet for a pet h studs tall
-- PetTags.MaxDistance(h, other) -> camera distance past which the tag hides (others: tighter)
-- PetTags.TagPixels(studs, d, vpY, fov) -> on-screen tag height in px, clamped; 0 = too close, hidden
-- PetTags.RichText(lines, px) -> the three lines as one RichText string (LinePixels(tagPx))
-- PetTags.PopupPixels(amount, vpY, d) -> popup text px: bigger amounts pop bigger (log10)
-- PetTags.Amount(rate, seconds) -> what a pet earned in `seconds` (the popup number), 0 = no popup
-- PetTags.Phase(slot, every) / NextAt -> staggered popup clock per pet (pets of one plot don't pop together)
-- PetTags.Admit(perPet, total, maxPerPet, maxTotal) -> may one more popup start (bounded pool)
-- PetTags.Popup(t) -> rise (0..1), scale, transparency of a popup `t` seconds old
local Format = require("./Format")
local Mutations = require("../Config/Mutations")
local PetTagsConfig = require("../Config/PetTags")
local Pets = require("../Config/Pets")
local Rarities = require("../Config/Rarities")

local PetTags = {}

local Tag = PetTagsConfig.Tag
local Popups = PetTagsConfig.Popups

export type Lines = { Rarity: string, RarityColor: string, Name: string, Rate: string }

-- Texts of a tag. The mutation is part of the name ("Golden Frost Fox"); rate = server-published $/s (nil = unknown:
-- the rate line stays empty rather than guessing).
function PetTags.Lines(petId: string, mutationId: string?, rate: number?, level: number?): Lines
	local pet = Pets.ById[petId]
	local rarity = pet and Rarities.ById[pet.Rarity]
	local mutation = Mutations.ById[mutationId or "None"]
	local prefix = if mutation and mutation.Name ~= "" then mutation.Name .. " " else ""
	local lv = if type(level) == "number" and level >= 2 then `Lv {math.floor(level)}` else ""
	local rarityName = if rarity then rarity.Name else ""
	return {
		Rarity = if lv == "" then rarityName elseif rarityName == "" then lv else `{rarityName}  {lv}`,
		RarityColor = if rarity then rarity.Color else Tag.NameColor,
		Name = prefix .. (if pet then pet.Name else petId),
		Rate = if type(rate) == "number"
				and rate == rate
				and rate >= 0
			then Format.Cash(rate) .. Tag.RateSuffix
			else "",
	}
end

function PetTags.TagHeight(visibleHeight: number): number
	return math.clamp(Tag.BaseStuds + Tag.PerPetStud * math.max(0, visibleHeight), Tag.MinStuds, Tag.MaxStuds)
end

-- Centre of the tag above the pet's feet: its top + a gap + half the tag, but never above Tag.TallTagStuds (a giant's
-- tag comes down to its chest where the camera sees it).
function PetTags.TagOffset(visibleHeight: number): number
	local height = PetTags.TagHeight(visibleHeight)
	return math.min(math.max(0, visibleHeight) + height * Tag.GapStuds + height / 2, Tag.TallTagStuds)
end

-- Was the tag pulled down into its pet's body? Then it is drawn on top (AlwaysOnTop) or the body would hide it.
function PetTags.TagInsidePet(visibleHeight: number): boolean
	local height = PetTags.TagHeight(visibleHeight)
	return PetTags.TagOffset(visibleHeight) - height / 2 < math.max(0, visibleHeight)
end

-- Camera distance past which the tag hides; other players' tags use the tighter OthersMaxDistanceStuds (LOD).
function PetTags.MaxDistance(visibleHeight: number, other: boolean?): number
	local base = if other then Tag.OthersMaxDistanceStuds else Tag.MaxDistanceStuds
	return base + Tag.MaxDistancePerPetStud * math.max(0, visibleHeight)
end

-- Pixels per stud at `distance` studs for a camera with vertical field of view `fovDegrees` on a viewport
-- `viewportY` px tall.
function PetTags.PixelsPerStud(distance: number, viewportY: number, fovDegrees: number): number
	return viewportY / (2 * math.max(0.1, distance) * math.tan(math.rad(math.clamp(fovDegrees, 1, 120)) / 2))
end

-- On-screen tag height in px: its stud height seen from `distance`, clamped to [MinPixels, min(MaxPixels,
-- MaxViewportShare x viewportY)]. 0 = hidden (closer than HideWithinStuds).
function PetTags.TagPixels(studs: number, distance: number, viewportY: number, fovDegrees: number): number
	if distance < Tag.HideWithinStuds then
		return 0
	end
	local cap = math.max(Tag.MinPixels, math.min(Tag.MaxPixels, Tag.MaxViewportShare * viewportY))
	return math.clamp(studs * PetTags.PixelsPerStud(distance, viewportY, fovDegrees), Tag.MinPixels, cap)
end

local function escape(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

-- Text px of the name line for a tag `tagPixels` tall (the lines' LineScale add up to the tag height).
function PetTags.LinePixels(tagPixels: number): number
	local scale = Tag.LineScale
	return tagPixels / (scale.Rarity + scale.Name + scale.Rate)
end

-- The three lines as one RichText string with absolute px sizes (one TextLabel, one layout, one stroke per tag).
function PetTags.RichText(lines: Lines, linePixels: number): string
	local scale = Tag.LineScale
	local function part(text: string, color: string, size: number): string
		return `<font color="{color}" size="{math.max(1, math.floor(linePixels * size + 0.5))}">{escape(text)}</font>`
	end
	local out = {
		part(lines.Rarity, lines.RarityColor, scale.Rarity),
		part(lines.Name, Tag.NameColor, scale.Name),
	}
	if lines.Rate ~= "" then
		table.insert(out, part(lines.Rate, Tag.RateColor, scale.Rate))
	end
	return table.concat(out, "\n")
end

-- Popup text size in px: grows with log10(amount) from MinPixels to MaxPixels, x a viewport factor (phones smaller)
-- and a distance factor (far pets smaller).
function PetTags.PopupPixels(amount: number, viewportY: number, distance: number): number
	local p = Popups
	local a = math.clamp((math.log10(math.max(1, amount)) - p.LogFrom) / (p.LogTo - p.LogFrom), 0, 1)
	local base = p.MinPixels + (p.MaxPixels - p.MinPixels) * a
	local viewport = math.clamp(viewportY / p.RefViewportPixels, p.MinViewportFactor, p.MaxViewportFactor)
	local far = math.clamp(p.RefDistanceStuds / math.max(1, distance), p.MinDistanceFactor, 1)
	return base * viewport * far
end

-- Popups only for pets this close to the camera (giants are seen from farther).
function PetTags.PopupWithin(visibleHeight: number): number
	return Popups.WithinStuds + Tag.MaxDistancePerPetStud * math.max(0, visibleHeight)
end

-- What one pet earns in `seconds` at `rate` $/s (the server pays rate x seconds; Logic/PetEconomy.Drip). Below
-- Popups.MinAmount (or a bad rate) = 0: no popup.
function PetTags.Amount(rate: number?, seconds: number): number
	if type(rate) ~= "number" or rate ~= rate or rate <= 0 or seconds <= 0 then
		return 0
	end
	local amount = rate * seconds
	return if amount >= Popups.MinAmount then amount else 0
end

function PetTags.AmountText(amount: number): string
	return "+" .. Format.Cash(amount)
end

-- Popup start offset of a pet inside one period, spread by slot with the golden ratio (no two neighbours together).
function PetTags.Phase(slot: number, every: number): number
	local f = (slot * 0.6180339887) % 1
	return f * every
end

-- Next popup time after `now` for a pet with `phase` on a clock of period `every` (strictly later than now).
function PetTags.NextAt(now: number, every: number, phase: number): number
	local at = phase + (math.floor((now - phase) / every) + 1) * every
	return if at <= now then at + every else at -- float rounding at an exact beat
end

function PetTags.Admit(perPet: number, total: number, maxPerPet: number?, maxTotal: number?): boolean
	return perPet < (maxPerPet or Popups.MaxPerPet) and total < (maxTotal or Popups.MaxTotal)
end

local function easeOut(x: number): number
	return 1 - (1 - x) * (1 - x)
end

-- Look of a popup `t` seconds after it spawned. rise 0..1 of its rise distance (eases out), scale (in, peak, settle,
-- shrink while fading), transparency 0 until FadeFrom of the life, then to 1. done = past its life.
function PetTags.Popup(t: number): { rise: number, scale: number, transparency: number, done: boolean }
	local life = Popups.LifeSeconds
	local a = math.clamp(t / life, 0, 1)
	local scale: number
	if t < Popups.ScaleInSeconds then
		scale = Popups.ScaleFrom + (Popups.ScalePeak - Popups.ScaleFrom) * easeOut(t / Popups.ScaleInSeconds)
	elseif t < Popups.ScaleInSeconds * 2 then
		scale = Popups.ScalePeak + (1 - Popups.ScalePeak) * ((t - Popups.ScaleInSeconds) / Popups.ScaleInSeconds)
	else
		scale = 1
	end
	local fade = if a <= Popups.FadeFrom then 0 else (a - Popups.FadeFrom) / (1 - Popups.FadeFrom)
	scale *= 1 + (Popups.ScaleEnd - 1) * fade
	return { rise = easeOut(a), scale = scale, transparency = fade, done = t >= life }
end

-- Rise distance of a pet's popups: RiseStuds for a normal pet, scaled with its tag height for bigger ones.
function PetTags.RiseStuds(visibleHeight: number): number
	return math.min(Popups.RiseStuds * PetTags.TagHeight(visibleHeight) / Tag.MinStuds, Popups.MaxRiseStuds)
end

-- Spawn height of a pet's popups above its feet: its middle, capped for giants.
function PetTags.SpawnHeight(visibleHeight: number): number
	return math.min(math.max(0, visibleHeight) * Popups.MiddleOfPet, Popups.MaxSpawnStuds)
end

-- Declutter: rects { x, y, w, h } (screen centre + size, px) in priority order (nearest first). A tag whose rect is
-- covered more than Tag.OverlapHide by an already kept one is dropped (hidden this round), so pets standing close
-- show the nearest tags readable instead of one unreadable block. Returns keep[i] = true / false. Bounded: at most
-- Tag.DeclutterMax rects are compared (the rest are kept as they are, far and small).
export type Rect = { x: number, y: number, w: number, h: number }
export type ScreenRect = { X: number, Y: number, W: number, H: number }

-- Do two centre rects { x, y, w, h } overlap by more than `share` of the smaller one (0 = any overlap)?
function PetTags.Covers(r: Rect, k: Rect, share: number?): boolean
	local ix = math.min(r.x + r.w / 2, k.x + k.w / 2) - math.max(r.x - r.w / 2, k.x - k.w / 2)
	local iy = math.min(r.y + r.h / 2, k.y + k.h / 2) - math.max(r.y - r.h / 2, k.y - k.h / 2)
	return ix > 0 and iy > 0 and ix * iy > (share or 0) * math.min(r.w * r.h, k.w * k.h)
end

-- Is a tag's text box (centre rect) on any HUD rect (top-left rects of Logic/HudLayout)? (#150 release fix)
function PetTags.UnderHud(r: Rect, hud: { ScreenRect }): boolean
	for _, s in hud do
		if PetTags.Covers(r, { x = s.X + s.W / 2, y = s.Y + s.H / 2, w = s.W, h = s.H }, 0) then
			return true
		end
	end
	return false
end

-- The HUD rects tags must keep clear of: the named HudLayout slots (missing ones skipped) + the top bar strip.
function PetTags.HudRects(slots: { [string]: any }, width: number, topBar: number): { ScreenRect }
	local list: { ScreenRect } = {}
	for _, name in Tag.HudSlots do
		local s = slots[name]
		if type(s) == "table" and type(s.W) == "number" and s.W > 0 and s.H > 0 then
			table.insert(list, s)
		end
	end
	if topBar > 0 then
		table.insert(list, { X = 0, Y = 0, W = width, H = topBar })
	end
	return list
end

function PetTags.Declutter(rects: { Rect }, overlap: number?): { boolean }
	local keep: { boolean } = {}
	local kept: { Rect } = {}
	for i, r in rects do
		local ok = true
		if i <= Tag.DeclutterMax then
			for _, k in kept do
				if PetTags.Covers(r, k, overlap or Tag.OverlapHide) then
					ok = false
					break
				end
			end
			if ok then
				table.insert(kept, r)
			end
		end
		keep[i] = ok
	end
	return keep
end

return PetTags
