--!nocheck
-- tools/build/Training.luau — rebuilds the built dumbbell and stand models of the dumbbell tiers (#47;
-- 16 more themed tiers, 24 in all). Run in the Edit datamodel (studio_mcp.py luau / execute_luau). Idempotent:
-- replaces only the children it builds (the TIERS names: Tier1..Tier8; the themes Iron .. Infinity only when missing,
-- approved 2026-11-26) of
-- ReplicatedStorage.Assets.Training.{Dumbbells,Stands}; every other child (the approved models Wooden / Candy /
-- Crystal / Sun / Cosmic) and everything else in the place is left alone. Config/Dumbbells names the model of each
-- tier; Tier1..Tier5 are old placeholders no tier uses any more (kept: harmless, and a rollback finds them).
-- Part budget (held in both hands on up to 6 plots): a hand dumbbell <= 11 parts, a stand <= 40.
--
-- Contract (read by Shared/Training/DumbbellModels; names come from Config/Dumbbells, never from code):
-- ReplicatedStorage.Assets.Training.Dumbbells.<DumbbellModel> one hand dumbbell. PrimaryPart "Handle" = the grip
-- (pivot at its centre, bar along X), every other part welded to it, unanchored, massless, no collisions.
-- ReplicatedStorage.Assets.Training.Stands.<StandModel> the rack shown on the plot. PrimaryPart "Root",
-- pivot ON the floor at the centre of the footprint, front = -Z, anchored, no collisions.
-- A real model replaces a placeholder by being put in the same folder under the same name with the same pivot.
-- After that do NOT run this script again (it would put the placeholders back): delete that tier from TIERS first.
-- Style (invariant 8): Plastic + Studs on every face, no shadows; SmoothPlastic only for thin details, Neon for glow.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FACES = { "Top", "Bottom", "Left", "Right", "Front", "Back" }
local function C(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WHITE = C(255, 255, 255)
local RAINBOW = { C(255, 60, 70), C(255, 160, 40), C(255, 230, 50), C(70, 220, 110), C(60, 150, 255), C(170, 90, 255) }

-- One row per Config/Dumbbells tier, in order. scale grows the whole model; heads = plate colours from the grip
-- outwards (one more plate = a heavier look); extra = the trim that makes the tier read from far.
local TIERS = {
	{
		name = "Tier1",
		label = "Wood",
		scale = 1,
		hand = 1,
		grip = C(200, 205, 215),
		heads = { C(150, 96, 52), C(120, 72, 36) }, -- wooden blocks: the name says wood
		rack = C(156, 98, 52),
		trim = C(120, 72, 36),
	},
	{
		name = "Tier2",
		label = "Ice",
		scale = 1.06,
		hand = 1.08,
		grip = C(40, 110, 200),
		heads = { C(90, 190, 255), C(150, 215, 255) },
		rack = C(90, 180, 245),
		trim = WHITE,
		extra = "icicles",
	},
	{
		name = "Tier3",
		label = "Steel",
		scale = 1.12,
		hand = 1.16,
		grip = C(60, 64, 76),
		heads = { C(70, 76, 92), C(214, 40, 40), C(70, 76, 92) }, -- dark steel with a red band: not tier 1's look
		rack = C(96, 104, 120),
		trim = C(214, 220, 230),
		extra = "bolts",
	},
	{
		name = "Tier4",
		label = "Crystal",
		scale = 1.18,
		hand = 1.24,
		grip = C(70, 40, 140),
		heads = { C(200, 120, 255), C(160, 90, 240), C(200, 120, 255) },
		neon = true,
		rack = C(104, 60, 190),
		trim = C(150, 100, 235),
		extra = "crystals",
	},
	{
		name = "Tier5",
		label = "Gold",
		scale = 1.24,
		hand = 1.32,
		grip = C(110, 70, 30),
		heads = { C(255, 200, 30), C(235, 170, 20), C(255, 200, 30) },
		rack = C(70, 44, 26),
		trim = C(255, 196, 36),
		extra = "shine",
	},
	{
		name = "Tier6",
		label = "Aurora",
		scale = 1.3,
		hand = 1.4,
		grip = C(24, 60, 90),
		heads = { C(60, 230, 170), C(150, 120, 255), C(60, 230, 170) }, -- green and violet: not tier 2's ice blue
		neon = true,
		rack = C(24, 60, 90),
		trim = C(111, 245, 192),
		extra = "aurora",
	},
	{
		name = "Tier7",
		label = "Star",
		scale = 1.36,
		hand = 1.5,
		grip = C(30, 36, 92),
		heads = { C(40, 50, 130), C(255, 225, 90), C(40, 50, 130), C(255, 250, 200) }, -- night blue + star yellow: not tier 5's gold
		neon = true,
		rack = C(30, 36, 92),
		trim = C(255, 225, 90),
		extra = "stars",
	},
	{
		name = "Tier8",
		label = "Rainbow",
		scale = 1.42,
		hand = 1.6,
		grip = C(255, 90, 180),
		heads = { RAINBOW[1], RAINBOW[2], RAINBOW[3], RAINBOW[4] },
		headsOther = { RAINBOW[6], RAINBOW[5], RAINBOW[4], RAINBOW[3] },
		neon = true,
		rack = C(255, 110, 195),
		trim = WHITE,
		extra = "rainbow",
	},
	-- (2026-11-26): the new tiers between and after the eight above, themes rising with the price
	-- (iron -> candy -> ice -> fire -> glacier -> aurora -> prism -> comet -> moon -> nebula -> galaxy -> infinity).
	-- scale / hand grow with the tier index, capped at the Rainbow tier's 1.42 / 1.6 (the stand stays <= 6.5 studs
	-- wide at the back of the ring; the hand dumbbell clears the head through Logic/Dumbbells.CurlYaw).
	{
		name = "Iron",
		label = "Iron",
		scale = 1.02,
		hand = 1.03,
		grip = C(40, 42, 50),
		heads = { C(92, 98, 114), C(60, 64, 76) },
		rack = C(70, 76, 90),
		trim = C(150, 158, 172),
		extra = "bolts",
		band = C(150, 158, 172),
	},
	{
		name = "Peppermint",
		label = "Peppermint",
		scale = 1.06,
		hand = 1.08,
		grip = C(255, 255, 255),
		heads = { C(230, 30, 50), C(255, 245, 245), C(230, 30, 50) },
		rack = C(200, 24, 44),
		trim = C(255, 240, 240),
		extra = "stripes",
		stripes = { C(230, 30, 50), C(255, 245, 245), C(230, 30, 50), C(255, 245, 245), C(230, 30, 50) },
	},
	{
		name = "Gumdrop",
		label = "Gumdrop",
		scale = 1.08,
		hand = 1.12,
		grip = C(255, 120, 200),
		heads = { C(120, 226, 90), C(255, 200, 40), C(255, 90, 170) },
		rack = C(90, 190, 70),
		trim = C(255, 210, 60),
		extra = "orbs",
		orbs = { C(255, 90, 170), C(120, 226, 90), C(255, 200, 40) },
	},
	{
		name = "Frost",
		label = "Frost",
		scale = 1.12,
		hand = 1.18,
		grip = C(30, 90, 170),
		heads = { C(127, 216, 255), C(200, 240, 255), C(127, 216, 255) },
		neon = true,
		rack = C(50, 130, 210),
		trim = C(170, 225, 255),
		extra = "icicles",
		icicle = C(200, 240, 255),
	},
	{
		name = "Ember",
		label = "Ember",
		scale = 1.17,
		hand = 1.26,
		grip = C(50, 30, 26),
		heads = { C(255, 106, 30), C(60, 36, 30), C(255, 190, 40) },
		neon = true,
		rack = C(60, 36, 30),
		trim = C(255, 120, 30),
		extra = "flames",
		flames = { C(255, 80, 20), C(255, 170, 30), C(255, 230, 90) },
	},
	{
		name = "Glacier",
		label = "Glacier",
		scale = 1.2,
		hand = 1.3,
		grip = C(20, 70, 140),
		heads = { C(70, 180, 255), C(30, 110, 220), C(70, 180, 255) },
		neon = true,
		rack = C(24, 84, 160),
		trim = C(120, 210, 255),
		extra = "crystals",
		crystal = C(110, 210, 255),
	},
	{
		name = "Polar",
		label = "Polar",
		scale = 1.24,
		hand = 1.36,
		grip = C(40, 70, 120),
		heads = { C(191, 242, 255), C(60, 140, 230), C(191, 242, 255), C(60, 140, 230) },
		neon = true,
		rack = C(40, 70, 120),
		trim = C(191, 242, 255),
		extra = "icicles",
		icicle = C(191, 242, 255),
		top = "orb",
		orb = C(220, 250, 255),
	},
	{
		name = "Borealis",
		label = "Borealis",
		scale = 1.28,
		hand = 1.38,
		grip = C(16, 50, 60),
		heads = { C(62, 232, 154), C(40, 160, 200), C(62, 232, 154) },
		neon = true,
		rack = C(16, 50, 60),
		trim = C(62, 232, 154),
		extra = "aurora",
		bands = { C(40, 160, 200), C(62, 232, 154), C(170, 255, 120) },
	},
	{
		name = "Prism",
		label = "Prism",
		scale = 1.32,
		hand = 1.44,
		grip = C(120, 60, 160),
		heads = { C(255, 156, 242), C(120, 220, 255), C(255, 240, 140), C(255, 156, 242) },
		neon = true,
		rack = C(90, 50, 130),
		trim = C(255, 156, 242),
		extra = "crystals",
		crystal = C(255, 170, 245),
		top = "orb",
		orb = C(160, 240, 255),
	},
	{
		name = "Comet",
		label = "Comet",
		scale = 1.34,
		hand = 1.48,
		grip = C(20, 30, 70),
		heads = { C(92, 200, 255), C(20, 40, 100), C(92, 200, 255), C(230, 250, 255) },
		neon = true,
		rack = C(20, 30, 70),
		trim = C(92, 200, 255),
		extra = "stars",
		star = C(140, 220, 255),
	},
	{
		name = "Moon",
		label = "Moon",
		scale = 1.37,
		hand = 1.52,
		grip = C(50, 56, 90),
		heads = { C(216, 226, 255), C(120, 130, 170), C(216, 226, 255), C(120, 130, 170) },
		neon = true,
		rack = C(40, 46, 80),
		trim = C(216, 226, 255),
		extra = "shine",
		top = "orb",
		orb = C(235, 240, 255),
	},
	{
		name = "Nebula",
		label = "Nebula",
		scale = 1.39,
		hand = 1.55,
		grip = C(40, 16, 70),
		heads = { C(192, 77, 255), C(255, 80, 170), C(192, 77, 255), C(80, 120, 255) },
		neon = true,
		rack = C(40, 16, 70),
		trim = C(192, 77, 255),
		extra = "aurora",
		bands = { C(80, 120, 255), C(192, 77, 255), C(255, 80, 170) },
	},
	{
		name = "Galaxy",
		label = "Galaxy",
		scale = 1.42,
		hand = 1.58,
		grip = C(20, 12, 60),
		heads = { C(91, 59, 255), C(20, 12, 60), C(91, 59, 255), C(255, 255, 255) },
		headsOther = { C(91, 59, 255), C(20, 12, 60), C(91, 59, 255), C(255, 220, 120) },
		neon = true,
		rack = C(20, 12, 60),
		trim = C(91, 59, 255),
		extra = "stars",
		star = C(255, 240, 160),
	},
	{
		name = "Supernova",
		label = "Supernova",
		scale = 1.42,
		hand = 1.6,
		grip = C(60, 10, 40),
		heads = { C(255, 79, 160), C(255, 160, 40), C(255, 79, 160), C(255, 240, 120) },
		neon = true,
		rack = C(60, 10, 40),
		trim = C(255, 79, 160),
		extra = "flames",
		flames = { C(255, 79, 160), C(255, 160, 40), C(255, 240, 120) },
		top = "orb",
		orb = C(255, 230, 150),
	},
	{
		name = "Celestial",
		label = "Celestial",
		scale = 1.38,
		hand = 1.6,
		grip = C(200, 160, 60),
		heads = { C(255, 241, 168), C(255, 255, 255), C(255, 241, 168), C(255, 200, 60) },
		neon = true,
		rack = C(120, 90, 30),
		trim = C(255, 220, 90),
		extra = "crystals",
		crystal = C(255, 241, 168),
		top = "stars",
		star = C(255, 250, 210),
	},
	{
		name = "Infinity",
		label = "Infinity",
		scale = 1.42,
		hand = 1.6,
		grip = C(30, 30, 40),
		heads = { RAINBOW[6], RAINBOW[5], RAINBOW[4], WHITE },
		headsOther = { RAINBOW[1], RAINBOW[2], RAINBOW[3], WHITE },
		neon = true,
		rack = C(24, 24, 34),
		trim = WHITE,
		extra = "rainbow",
		top = "orb",
		orb = WHITE,
	},
}

local function part(parent, name, size, cf, color, opts)
	opts = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts.neon then
		p.Material = Enum.Material.Neon
	elseif opts.smooth then
		p.Material = Enum.Material.SmoothPlastic
	else
		p.Material = Enum.Material.Plastic
		for _, face in FACES do
			p[face .. "Surface"] = Enum.SurfaceType.Studs
		end
	end
	if opts.hidden then
		p.Transparency = 1
	end
	p.CastShadow = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

-- Plate sides from the grip outwards, before the tier scale. Every head is HEAD_THICK wide in total, so more
-- plates = a stepped, heavier-looking head, never a longer dumbbell (two of them must fit on the shelf).
local PLATES = { 0.9, 0.74, 0.58, 0.44 }
local HEAD_THICK = 0.5
local GRIP_LENGTH = 0.8
local GRIP_THICK = 0.26
local CAP = { 0.3, 0.1 }
-- Stand: tall posts and a high tier board, so the rack reads above the plot fence and beside the trainer
-- (judge round 1: a waist-high rack was hidden).
local POST = 4.5 -- post height above the base
local BOARD = 4.05 -- height of the board's centre

-- Builds one dumbbell around `at` (grip centre, bar along X). Returns the grip part and the total length.
local function dumbbell(parent, t, at, k)
	local grip = part(parent, "Handle", Vector3.new(GRIP_LENGTH, GRIP_THICK, GRIP_THICK) * k, at, t.grip)
	local half = GRIP_LENGTH / 2
	for _, side in { -1, 1 } do
		local colors = if side > 0 and t.headsOther then t.headsOther else t.heads
		local x = GRIP_LENGTH / 2
		local w = HEAD_THICK / #colors
		for i, color in colors do
			local d = PLATES[i]
			part(
				parent,
				"Plate",
				Vector3.new(w, d, d) * k,
				at * CFrame.new((x + w / 2) * side * k, 0, 0),
				color,
				{ neon = t.neon and i % 2 == 1 }
			)
			x += w
		end
		part(
			parent,
			"Cap",
			Vector3.new(CAP[2], CAP[1], CAP[1]) * k,
			at * CFrame.new((x + CAP[2] / 2) * side * k, 0, 0),
			t.grip
		)
		half = x + CAP[2]
	end
	return grip, half * 2 * k
end

local function buildDumbbell(parent, t)
	local m = Instance.new("Model")
	m.Name = t.name
	m:SetAttribute("Label", t.label)
	m:SetAttribute("Placeholder", true)
	local grip = dumbbell(m, t, CFrame.new(), t.hand) -- in the hand they grow faster than the rack: a new tier is felt
	m.PrimaryPart = grip
	for _, p in m:GetChildren() do
		p.Anchored = false
		if p ~= grip then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = grip
			weld.Part1 = p
			weld.Parent = p
		end
	end
	m.Parent = parent
	return m
end

local function buildStand(parent, t)
	local m = Instance.new("Model")
	m.Name = t.name
	m:SetAttribute("Label", t.label)
	m:SetAttribute("Placeholder", true)
	local k = t.scale
	local function v(x, y, z)
		return Vector3.new(x, y, z) * k
	end
	local function at(x, y, z)
		return CFrame.new(Vector3.new(x, y, z) * k)
	end
	local root = part(m, "Root", Vector3.one * 0.2, CFrame.new(0, 0.1, 0), WHITE, { hidden = true })
	root.PivotOffset = CFrame.new(0, -0.1, 0) -- pivot on the floor
	m.PrimaryPart = root

	part(m, "Base", v(4.6, 0.4, 1.8), at(0, 0.2, 0), t.rack)
	for _, side in { -1, 1 } do
		part(m, "Post", v(0.5, POST, 0.5), at(1.95 * side, 0.4 + POST / 2, 0.55), t.rack)
		part(m, "PostCap", v(0.7, 0.25, 0.7), at(1.95 * side, 0.4 + POST + 0.125, 0.55), t.trim)
	end
	part(m, "Shelf", v(4.5, 0.3, 1.3), at(0, 1.75, -0.1), t.trim)
	part(m, "Lip", v(4.5, 0.25, 0.2), at(0, 2.025, -0.65), t.rack)
	if t.extra ~= "rainbow" and t.extra ~= "aurora" and t.extra ~= "stripes" then
		part(m, "Board", v(3.4, 1.5, 0.3), at(0, BOARD, 0.55), t.trim)
	end

	-- the pair of dumbbells of this tier, resting on the shelf
	local restY = 1.9 + PLATES[1] / 2
	for _, side in { -1, 1 } do
		local holder = Instance.new("Model")
		holder.Name = if side < 0 then "DumbbellLeft" else "DumbbellRight"
		dumbbell(holder, t, at(1.08 * side, restY, -0.1), k)
		holder.Parent = m
	end

	if t.extra == "icicles" then
		for _, x in { -1.7, -0.6, 0.6, 1.7 } do
			part(m, "Icicle", v(0.22, 0.6, 0.22), at(x, 1.3, -0.62), t.icicle or WHITE, { smooth = true })
		end
	elseif t.extra == "bolts" then
		for _, x in { -1.45, 1.45 } do -- clear of the posts: their outer faces must not share a plane
			for _, z in { -0.65, 0.65 } do
				part(m, "Bolt", v(0.3, 0.16, 0.3), at(x, 0.48, z), t.trim, { smooth = true })
			end
		end
		part(m, "Band", v(3.4, 0.24, 0.08), at(0, BOARD, 0.36), t.band or C(214, 40, 40), { smooth = true })
	elseif t.extra == "crystals" then
		for _, side in { -1, 1 } do
			part(
				m,
				"Crystal",
				v(0.5, 0.9, 0.5),
				at(1.95 * side, 0.4 + POST + 0.7, 0.55) * CFrame.Angles(0, math.rad(45), math.rad(12 * side)),
				t.crystal or C(200, 120, 255),
				{ neon = true }
			)
		end
	elseif t.extra == "shine" then
		part(m, "Trim", v(4.7, 0.16, 0.1), at(0, 0.3, -0.93), t.trim, { smooth = true })
		for _, side in { -1, 1 } do
			part(m, "Shine", v(0.12, 0.9, 0.2), at(1.3 * side, BOARD, 0.33), C(255, 255, 220), { neon = true })
		end
	elseif t.extra == "aurora" then
		local colors = t.bands or { C(60, 230, 170), C(70, 190, 255), C(150, 120, 255) }
		for i, color in colors do
			part(m, "Aurora", v(3.4, 0.46, 0.3), at(0, BOARD - 0.5 + (i - 1) * 0.5, 0.55), color, { neon = true })
		end
	end
	if t.extra == "stars" or t.top == "stars" then
		for i, x in { -1.1, 0, 1.1 } do
			part(
				m,
				"Star",
				v(0.55, 0.55, 0.3),
				-- z 0.62, not the board's 0.55: the star's flat faces must not lie in the board's planes
				at(x, 0.4 + POST + 0.75 + (if i == 2 then 0.25 else 0), 0.62) * CFrame.Angles(0, 0, math.rad(45)),
				t.star or C(255, 235, 110),
				{ neon = true }
			)
		end
	end
	if t.extra == "rainbow" then
		local width = 3.4 / #RAINBOW
		for i, color in RAINBOW do
			part(m, "Stripe", v(width, 1.5, 0.3), at(-1.7 + (i - 0.5) * width, BOARD, 0.55), color, { neon = true })
		end
	elseif t.extra == "stripes" then
		-- candy stripes across the board (plain plastic: a candy, not a light)
		local width = 3.4 / #t.stripes
		for i, color in t.stripes do
			part(m, "Stripe", v(width, 1.5, 0.3), at(-1.7 + (i - 0.5) * width, BOARD, 0.55), color, { smooth = true })
		end
	elseif t.extra == "orbs" then
		-- gumdrops sitting on the board
		for i, color in t.orbs do
			local ball = part(m, "Gumdrop", v(0.5, 0.5, 0.5), at(-1.1 + (i - 1) * 1.1, BOARD + 0.95, 0.55), color)
			ball.Shape = Enum.PartType.Ball
		end
	elseif t.extra == "flames" then
		-- three stacked flame blocks on each post top, turned like a torch
		for _, side in { -1, 1 } do
			for i, color in t.flames do
				local size = 0.5 - (i - 1) * 0.12
				part(
					m,
					"Flame",
					v(size, size, size),
					at(1.85 * side, 0.4 + POST + 0.4 + (i - 1) * 0.3, 0.55)
						* CFrame.Angles(0, math.rad(45 + i * 10), math.rad(45)),
					color,
					{ neon = true }
				)
			end
		end
	end
	if t.top == "orb" then
		-- a glowing ball on the middle of the board (the far tiers read from across the lobby)
		local ball = part(m, "Orb", v(0.8, 0.8, 0.8), at(0, 0.4 + POST + 0.35, 0.55), t.orb, { neon = true })
		ball.Shape = Enum.PartType.Ball
	end

	m.Parent = parent
	return m
end

-- Never destroy Assets.Training: it also holds the approved models (2026-11-24: Wooden, Candy, Crystal, Sun,
-- Cosmic, made in Blender, saved only in the place). This script replaces ONLY the children it builds (TIERS names).
local PROTECTED = { Wooden = true, Candy = true, Crystal = true, Sun = true, Cosmic = true }
local function folder(parent, name)
	local found = parent:FindFirstChild(name)
	if not found then
		found = Instance.new("Folder")
		found.Name = name
		found.Parent = parent
	end
	return found
end
local assets = folder(ReplicatedStorage, "Assets")
local training = folder(assets, "Training")
local dumbbells = folder(training, "Dumbbells")
local stands = folder(training, "Stands")
-- the 16 themed tiers built by this script on the night of 2026-11-25 (Iron .. Infinity) are
-- approved as they are in the place. They are built only when missing (a fresh place), never replaced or restyled.
local APPROVED_BUILT = {
	Iron = true,
	Peppermint = true,
	Gumdrop = true,
	Frost = true,
	Ember = true,
	Glacier = true,
	Polar = true,
	Borealis = true,
	Prism = true,
	Comet = true,
	Moon = true,
	Nebula = true,
	Galaxy = true,
	Supernova = true,
	Celestial = true,
	Infinity = true,
	-- the Tier6 model (the Aurora tier's look) is approved too.
	Tier6 = true,
}
local todo, kept = {}, {}
for _, t in TIERS do
	assert(not PROTECTED[t.name], t.name .. " is an owner-approved model: never rebuilt by this script")
	if APPROVED_BUILT[t.name] and dumbbells:FindFirstChild(t.name) and stands:FindFirstChild(t.name) then
		table.insert(kept, t.name)
		continue
	end
	for _, parent in { dumbbells, stands } do
		local old = parent:FindFirstChild(t.name)
		if old then
			old:Destroy()
		end
	end
	table.insert(todo, t)
end

local report = { "kept: " .. table.concat(kept, ", ") }
for _, t in todo do
	local hand = buildDumbbell(dumbbells, t)
	local stand = buildStand(stands, t)
	local parts = 0
	for _, d in stand:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	local size = stand:GetExtentsSize()
	table.insert(
		report,
		("%s %s: dumbbell %d parts %.2f studs, stand %d parts %.1f x %.1f x %.1f"):format(
			t.name,
			t.label,
			#hand:GetChildren(),
			hand:GetExtentsSize().X,
			parts,
			size.X,
			size.Y,
			size.Z
		)
	)
end
training.Parent = assets

return ("training models: %d tiers\n%s"):format(#TIERS, table.concat(report, "\n"))
