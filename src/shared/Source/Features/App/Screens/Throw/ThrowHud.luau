-- Throw HUD. Only screen drawn during the throw
-- cutscene (RootUI hides the rest):
-- Meter glass tube, pearlescent fill and a moving marker with a "+N" badge,
-- TAP TO THROW! (press anywhere: stops on touch-down; the frozen marker shows a moment, then fades)
-- Spin speed lines + the band word (PERFECT! / GREAT!; SUPER PERFECT! in big gold + a gold flash when the
-- SERVER's launch says Super, Config/Throw.Super)
-- Flying (compact top stack + PERFECT! at the bottom: no text over the treat, Logic/FlightLayout)
-- "4.21X LUCK" counting up (treat luck x snowflakes x Logic/ThrowMath.DistanceLuck of the distance so far;
-- ends exactly at the server's luck) + a banner with the zone under the treat, popping on every new zone
-- Guess the gift box shakes (Controllers/Throw/_GiftReveal): name tiles open letter by letter, "1 in N" counts up
-- Reveal mutation, NAME (rarity colour), $/s, tap to continue, NEW! badge on the first find (no flash: the light
-- burst in the rarity colour is in the world, )
-- State comes from _ThrowStore (written by Controllers/Throw from server events).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Theme = require(script.Parent.Parent.Parent.Common.Theme)
local useUiScale = require(script.Parent.Parent.Parent.Common.useUiScale)
local Store = require(script.Parent._ThrowStore)
local SpinRingView = require(script.Parent._SpinRing)

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Logic.Format)
local Meter = require(Shared.Logic.Meter)
local ThrowMath = require(Shared.Logic.ThrowMath)
local SkyBoost = require(Shared.Logic.SkyBoost)
local SuperThrow = require(Shared.Logic.SuperThrow)
local FlightLayout = require(Shared.Logic.FlightLayout)
local PetEconomy = require(Shared.Logic.PetEconomy)
local Snowflakes = require(Shared.Config.Snowflakes)
local Treats = require(Shared.Config.Treats)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local ThrowConfig = require(Shared.Config.Throw)
local Juice = require(Shared.Features.Services.Juice.Juice)
local CUT = (ThrowConfig :: any).Cutscene
local SPIN_INPUT = (ThrowConfig :: any).Input == "Spin"
local SPIN_RING = ThrowConfig.Spin.Ring
local SUPER = ThrowConfig.Super
local REF = FlightLayout.Ref -- flight text sizes

local e = React.createElement
local C = Color3.fromRGB
local OUTLINE = Theme.Panel.Outline
local BAR_W, BAR_H = 132, 460
local METER_LAYOUT = require(Shared.Logic.HudLayout).Ref
local METER_LOOK = ThrowConfig.MeterLook
local METER_OUTLINE = Color3.fromHex(METER_LOOK.Outline)
local liquidStops = {}
for i, color in METER_LOOK.LiquidColors do
	liquidStops[i] = ColorSequenceKeypoint.new((i - 1) / (#METER_LOOK.LiquidColors - 1), Color3.fromHex(color))
end
local METER_LIQUID = ColorSequence.new(liquidStops)
local STOP_HOLD, STOP_FADE = 0.45, 0.25 -- s the frozen meter stays after the tap, then fades

local ZONE_ICON = {
	SnowyMeadow = "❄️",
	PineForest = "🌲",
	FrozenLake = "🧊",
	IceCaves = "💎",
	AuroraPeak = "🌌",
	SantasVillage = "🎅",
}

local function useStore()
	local state, setState = React.useState(Store.Get())
	React.useEffect(function()
		setState(Store.Get())
		return Store.Subscribe(setState)
	end, {})
	return state
end

local function backOut(x: number): number
	if x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	local c1 = 1.70158
	return 1 + (c1 + 1) * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

local function Label(props: { [string]: any })
	return e("TextLabel", {
		Text = props.Text,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextScaled = true,
		TextColor3 = props.Color or C(255, 255, 255),
		TextTransparency = props.Transparency or 0,
		Rotation = props.Rotation or 0,
		ZIndex = props.ZIndex or 5,
	}, {
		Stroke = e("UIStroke", {
			Color = props.Stroke or OUTLINE,
			Thickness = props.Thickness or 4,
			Transparency = props.Transparency or 0,
			LineJoinMode = Enum.LineJoinMode.Round,
		}),
		Gradient = if props.Gradient then e("UIGradient", { Color = props.Gradient, Rotation = 90 }) else nil,
		Scale = if props.Scale then e("UIScale", { Scale = props.Scale }) else nil,
	})
end

local function round(radius: number)
	return e("UICorner", { CornerRadius = UDim.new(0, radius) })
end

-- The fill, pointer and badge share the cavity coordinates from the flask image.
local function MeterBar(props: { Position: any, Now: any, Fade: any? })
	-- a light, simple tube): a white-rimmed pill, ONE smooth gradient that shimmers,
	-- thin dividers, a white pill marker wider than the tube and a plain "+N" beside it. No title, no bands.
	local function markerY(p: number): number
		return 0.03 + 0.94 * (1 - p)
	end
	local dividers: { [string]: any } = {}
	for i = 1, METER_LOOK.Dividers - 1 do
		dividers["Line" .. i] = e("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, i / METER_LOOK.Dividers),
			Size = UDim2.new(1, 0, 0, 4),
			BackgroundColor3 = METER_OUTLINE,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 3,
		})
	end
	local rim = METER_LOOK.Rim
	return e("CanvasGroup", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -METER_LAYOUT.MeterRight, METER_LAYOUT.MeterCentreY, 0),
		Size = UDim2.fromOffset(300, 568),
		BackgroundTransparency = 1,
		GroupTransparency = props.Fade or 0,
	}, {
		-- Scale the whole drawing into HudLayout's 230 by 440 reference slot.
		Scale = e("UIScale", { Scale = 0.76 }),
		Bar = e("Frame", {
			Position = UDim2.fromOffset(40, 54),
			Size = UDim2.fromOffset(BAR_W, BAR_H),
			BackgroundColor3 = C(255, 255, 255),
			BorderSizePixel = 0,
			ZIndex = 1,
		}, {
			Corner = round(BAR_W // 2),
			Edge = e("UIStroke", { Color = METER_OUTLINE, Thickness = 3 }),
			Track = e("Frame", {
				Position = UDim2.fromOffset(rim, rim),
				Size = UDim2.new(1, -2 * rim, 1, -2 * rim),
				BackgroundColor3 = C(255, 255, 255),
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 2,
			}, {
				Corner = round(BAR_W // 2 - rim),
				Liquid = e("UIGradient", {
					Rotation = 90,
					Color = METER_LIQUID,
					Offset = props.Now:map(function(t: number)
						if Juice.Reduced() then
							return Vector2.zero
						end
						local phase = t * 2 * math.pi / METER_LOOK.ShimmerSeconds
						return Vector2.new(0, METER_LOOK.ShimmerOffset * math.sin(phase))
					end),
				}),
				Dividers = e(
					"Frame",
					{ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 },
					dividers
				),
				-- SUPER PERFECT (Config/Throw.Super): a gold cap over the meter values >= Super.From (look only)
				SuperCap = e("Frame", {
					Size = UDim2.fromScale(1, markerY(SUPER.From)),
					BackgroundColor3 = Color3.fromHex(SUPER.Color),
					BorderSizePixel = 0,
					ZIndex = 3,
				}, {
					Shine = e("UIGradient", {
						Rotation = 90,
						Color = ColorSequence.new(Color3.fromHex(SUPER.Glow), Color3.fromHex(SUPER.Color)),
					}),
				}),
				Gloss = e("Frame", {
					Position = UDim2.fromScale(0.14, 0.04),
					Size = UDim2.fromScale(0.14, 0.92),
					BackgroundColor3 = C(255, 255, 255),
					BackgroundTransparency = 0.6,
					BorderSizePixel = 0,
					ZIndex = 4,
				}, { Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Pill }) }),
			}),
			Marker = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = props.Position:map(function(p: number)
					return UDim2.new(0.5, 0, 0, rim + (BAR_H - 2 * rim) * markerY(p))
				end),
				Size = UDim2.fromOffset(BAR_W + 44, 26),
				BackgroundColor3 = C(255, 255, 255),
				BorderSizePixel = 0,
				ZIndex = 6,
			}, {
				Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Pill }),
				Stroke = e("UIStroke", { Color = METER_OUTLINE, Thickness = 3 }),
				Shade = e("UIGradient", {
					Rotation = 90,
					Color = ColorSequence.new(C(255, 255, 255), C(214, 222, 232)),
				}),
			}),
			Value = e(Label, {
				Text = props.Position:map(function(p: number)
					return "+" .. tostring(1 + math.floor(19 * math.clamp(p, 0, 1) + 0.5)) -- +1..+20
				end),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = props.Position:map(function(p: number)
					return UDim2.new(1, 30, 0, rim + (BAR_H - 2 * rim) * markerY(p))
				end),
				Size = UDim2.fromOffset(96, 52),
				Stroke = METER_OUTLINE,
				Thickness = 4,
				ZIndex = 6,
			}),
		}),
	})
end

local function SpeedLines(props: { Now: any, Until: number })
	local children = {}
	for i = 1, 22 do
		local angle = i / 22 * 2 * math.pi + (i % 3) * 0.13
		local dx, dy = math.cos(angle), math.sin(angle)
		local length = 160 + (i * 37) % 140
		children["Line" .. i] = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = props.Now:map(function(t: number)
				local k = (t * 3 + i * 0.37) % 1
				local r = 0.4 + 0.2 * k
				return UDim2.fromScale(0.5 + dx * r * 0.62, 0.5 + dy * r)
			end),
			Size = UDim2.fromOffset(length, 7),
			Rotation = math.deg(angle),
			BackgroundColor3 = C(255, 255, 255),
			BackgroundTransparency = props.Now:map(function(t: number)
				if t > props.Until then
					return 1
				end
				return 1 - 0.75 * math.clamp((props.Until - t) / 0.3, 0, 1)
			end),
			BorderSizePixel = 0,
			ZIndex = 9,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 9 }, children)
end

-- (2026-11-26): the rarity banner of the gift reveal: a glossy pill in the rarity colour (Rainbow for
-- the top mutation) with the rarity name, sliding in from the left with a Back ease when the pet lands (`At`), a
-- shine sweeping across on Epic and rarer. UI frames only, no image, no baked text. Top centre under "1 in N"
-- (never top-left); `OffsetX` / `Top` come from the caller (on a short canvas it sits on the row of "1 in N").
-- Fix round 2026-11-26: the rarest results get their own dark gradient pill (Config Gift.Banner.Special: Secret,
-- Mythic) with a brighter shine, and the pet's name shows under the rarity once the letters are spelled out
-- (`NameAt`); every size / time is Config/Throw.Gift.Banner.
local BANNER = (ThrowConfig :: any).Gift.Banner

local function RarityBanner(props: {
	Reveal: { [string]: any },
	At: number,
	NameAt: number,
	Now: any,
	Top: number,
	OffsetX: number?,
})
	local reveal = props.Reveal
	local rarity = Rarities.ById[reveal.Rarity]
	if not rarity then
		return nil
	end
	local pet = Pets.ById[reveal.PetId]
	local petName = string.upper(pet and pet.Name or tostring(reveal.PetId))
	local colour = Color3.fromHex(rarity.Color)
	local rainbow = reveal.Mutation == "Rainbow"
	local special = if rainbow then nil else BANNER.Special[rarity.Id]
	local fill = if rainbow
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, C(255, 90, 90)),
			ColorSequenceKeypoint.new(0.33, C(255, 220, 80)),
			ColorSequenceKeypoint.new(0.66, C(90, 220, 255)),
			ColorSequenceKeypoint.new(1, C(200, 110, 255)),
		})
		elseif special then ColorSequence.new(Color3.fromHex(special.From), Color3.fromHex(special.To))
		else ColorSequence.new(colour:Lerp(C(255, 255, 255), 0.35), colour)
	local dark = rarity.Id == "Common" and not rainbow
	local textColour = if special then Color3.fromHex(special.Text) elseif dark then C(40, 46, 70) else C(255, 255, 255)
	local textStroke = if dark then C(255, 255, 255) else OUTLINE
	local shine = (Rarities.Order[rarity.Id] or 1) >= Rarities.Order.Epic or rainbow
	local shineColour = if special then Color3.fromHex(special.Shine) else C(255, 255, 255)
	local named = props.Now:map(function(t: number)
		return t >= props.NameAt
	end)
	local offsetX = props.OffsetX or 0
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = props.Now:map(function(t: number)
			local k = backOut((t - props.At) / BANNER.SlideSeconds)
			return UDim2.new(-0.4 + 0.9 * k, offsetX, 0, props.Top)
		end),
		Size = named:map(function(on: boolean)
			return UDim2.fromOffset(BANNER.Width, if on then BANNER.NameHeight else BANNER.Height)
		end),
		BackgroundColor3 = C(255, 255, 255),
		BorderSizePixel = 0,
		Rotation = -3,
		ZIndex = 6,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", {
			Thickness = 6,
			Color = if special then Color3.fromHex(special.Shine) else OUTLINE,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Fill = e("UIGradient", { Rotation = if rainbow then 0 else 90, Color = fill }),
		-- a band of light sweeping across the pill (Epic and rarer; brighter on the special pills)
		Shine = if shine
			then e("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = shineColour,
				BorderSizePixel = 0,
				ZIndex = 6,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				Sweep = e("UIGradient", {
					Rotation = 20,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.42, 1),
						NumberSequenceKeypoint.new(0.5, if special then 0.25 else 0.55),
						NumberSequenceKeypoint.new(0.58, 1),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Offset = props.Now:map(function(t: number)
						return Vector2.new(((t - props.At) * 0.9) % 2.4 - 1.2, 0)
					end),
				}),
			})
			else nil,
		Text = e(Label, {
			Text = string.upper(rarity.Name),
			Position = named:map(function(on: boolean)
				return UDim2.fromScale(0.5, if on then 0.36 else 0.5)
			end),
			Size = named:map(function(on: boolean)
				return UDim2.fromScale(0.86, if on then 0.5 else 0.74)
			end),
			Color = textColour,
			Stroke = textStroke,
			Thickness = 4,
			ZIndex = 7,
		}),
		Name = e(Label, {
			Text = petName,
			Position = UDim2.fromScale(0.5, 0.75),
			Size = UDim2.fromScale(0.8, 0.3),
			Color = if special then C(255, 255, 255) elseif dark then C(40, 46, 70) else C(255, 255, 255),
			Stroke = textStroke,
			Thickness = 3,
			ZIndex = 7,
			Transparency = named:map(function(on: boolean)
				return if on then 0 else 1
			end),
		}),
	})
end

-- Where "1 in N" and the rarity banner go (fix round 2026-11-26). Tall canvas: "1 in N" centred at `oddsTop`, the
-- banner under it at `bannerTop`. Short canvas (height < Banner.ShortBelow, e.g. a 667x330 phone): both on ONE row,
-- centred together, so the banner never sits on a tall pet's head. Returns odds x offset, banner x offset, banner top.
local function bannerRow(short: boolean, oddsTop: number, bannerTop: number): (number, number, number)
	if not short then
		return 0, 0, bannerTop
	end
	local oddsText = BANNER.OddsWidth * 0.7 -- "1 in N" text is narrower than its label box
	local total = oddsText + BANNER.RowGap + BANNER.Width
	local left = -total / 2
	return left + oddsText / 2,
		left + oddsText + BANNER.RowGap + BANNER.Width / 2,
		oddsTop + (BANNER.OddsHeight - BANNER.Height) / 2
end

local function RevealText(props: { Reveal: { [string]: any }, At: number, Now: any })
	local reveal = props.Reveal
	local pet = Pets.ById[reveal.PetId]
	local rarity = Rarities.ById[reveal.Rarity]
	local mutation = Mutations.ById[reveal.Mutation] or Mutations.ById.None
	local income = PetEconomy.PetRate(reveal.PetId, reveal.Mutation)
	local function pop(delay: number)
		return props.Now:map(function(t: number)
			return backOut((t - props.At - delay) / 0.35)
		end)
	end
	local children: { [string]: any } = {}
	if mutation.Id ~= "None" then
		local tint = if mutation.Color then Color3.fromHex(mutation.Color) else C(255, 220, 90)
		children.Mutation = e(Label, {
			Text = string.upper(mutation.Name),
			Position = UDim2.new(0.5, 0, 1, -330),
			Size = UDim2.fromOffset(380, 72),
			Gradient = ColorSequence.new(tint:Lerp(C(255, 255, 255), 0.45), tint),
			Thickness = 5,
			Scale = pop(0),
		})
	end
	children.Name = e(Label, {
		Text = string.upper(pet and pet.Name or reveal.PetId),
		Position = UDim2.new(0.5, 0, 1, -240),
		Size = UDim2.fromOffset(780, 120),
		Color = if rarity then Color3.fromHex(rarity.Color) else C(255, 255, 255),
		Gradient = ColorSequence.new(C(255, 255, 255), C(205, 205, 205)),
		Thickness = 6,
		Scale = pop(0.12),
	})
	children.Income = e(Label, {
		Text = Format.Cash(income) .. "/s",
		Position = UDim2.new(0.5, 0, 1, -142),
		Size = UDim2.fromOffset(520, 86),
		Color = C(120, 238, 90),
		Thickness = 5,
		Scale = pop(0.24),
	})
	children.Tap = e(Label, {
		Text = "tap to continue",
		Position = UDim2.new(0.5, 0, 1, -72),
		Size = UDim2.fromOffset(380, 44),
		Color = C(235, 235, 240),
		Thickness = 3,
		Transparency = props.Now:map(function(t: number)
			if t - props.At < 0.7 then
				return 1
			end
			return 0.25 + 0.25 * math.sin((t - props.At) * 4)
		end),
	})
	if reveal.New then
		children.New = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.82, 0, 1, -230),
			Size = UDim2.fromOffset(250, 96),
			Rotation = -12,
			BackgroundColor3 = C(255, 255, 255),
			BorderSizePixel = 0,
			ZIndex = 6,
		}, {
			Corner = round(26),
			Stroke = e("UIStroke", { Thickness = 6, Color = OUTLINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			Fill = e("UIGradient", { Rotation = 90, Color = ColorSequence.new(C(255, 186, 60), C(240, 110, 20)) }),
			Scale = e("UIScale", { Scale = pop(0.45) }),
			Text = e(Label, {
				Text = "NEW!",
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.82, 0.72),
				Thickness = 5,
				ZIndex = 7,
			}),
		})
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

-- Letters of the pet's name: total letters, seconds per letter, odds shown after `shown` letters.
local function guessInfo(reveal: { [string]: any })
	local pet = Pets.ById[reveal.PetId]
	local name = string.upper(pet and pet.Name or tostring(reveal.PetId))
	local chars = {}
	local total = 0
	for c in string.gmatch(name, ".") do
		table.insert(chars, c)
		if c ~= " " then
			total += 1
		end
	end
	total = math.max(1, total)
	return chars, total, CUT.GuessSeconds * 0.85 / total
end

local function oddsAt(odds: number, shown: number, total: number): number
	return math.max(1, math.floor((odds or 1) ^ (shown / total) + 0.5))
end

-- Ice tiles, one per letter: a snowflake while hidden, the letter pops in one by one.
local function GuessTiles(props: { Reveal: { [string]: any }, At: number, Now: any })
	local chars, _, interval = guessInfo(props.Reveal)
	local tile = math.min(66, math.floor(860 / math.max(1, #chars)) - 6)
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	-- letters open in a random order, the same order every frame
	local slots = {}
	for i, c in chars do
		if c ~= " " then
			table.insert(slots, i)
		end
	end
	local rng = Random.new(#chars * 131 + string.byte(chars[1] or "A") * 7)
	for i = #slots, 2, -1 do
		local j = rng:NextInteger(1, i)
		slots[i], slots[j] = slots[j], slots[i]
	end
	local rank = {}
	for order, i in slots do
		rank[i] = order
	end
	local index = 0
	for i, c in chars do
		if c == " " then
			children["T" .. i] =
				e("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(tile * 0.4, tile), BackgroundTransparency = 1 })
		else
			index += 1
			local openAt = rank[i] * interval
			local function opened(t: number): number
				return math.clamp((t - props.At - openAt) / 0.18, 0, 1)
			end
			children["T" .. i] = e("Frame", {
				LayoutOrder = i,
				Size = UDim2.fromOffset(tile, math.floor(tile * 1.2)),
				BackgroundColor3 = C(255, 255, 255),
				BorderSizePixel = 0,
			}, {
				Corner = round(10),
				Stroke = e(
					"UIStroke",
					{ Thickness = 4, Color = OUTLINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }
				),
				Fill = e("UIGradient", {
					Rotation = 90,
					Color = props.Now:map(function(t: number)
						local k = opened(t)
						return ColorSequence.new(
							C(150, 210, 255):Lerp(C(255, 255, 255), k),
							C(70, 140, 220):Lerp(C(205, 228, 255), k)
						)
					end),
				}),
				Flake = e(Label, {
					Text = "❄",
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(0.6, 0.6),
					Color = C(235, 248, 255),
					Thickness = 0,
					Transparency = props.Now:map(function(t: number)
						return 0.25 + 0.75 * opened(t)
					end),
				}),
				Letter = e(Label, {
					Text = c,
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(0.86, 0.86),
					Color = C(40, 60, 110),
					Stroke = C(255, 255, 255),
					Thickness = 2,
					Transparency = props.Now:map(function(t: number)
						return 1 - opened(t)
					end),
					Scale = props.Now:map(function(t: number)
						return 0.3 + 0.7 * backOut((t - props.At - openAt) / 0.22)
					end),
				}),
			})
		end
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -120),
		Size = UDim2.fromOffset(900, math.floor(tile * 1.3)),
		BackgroundTransparency = 1,
	}, children)
end

-- Spinning pink/gold rays behind LUCKY!.
local function Burst(props: { Now: any })
	local rays = {}
	for i = 1, 9 do
		rays["Ray" .. i] = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(34, 520),
			Rotation = i * 20,
			BackgroundColor3 = if i % 2 == 0 then C(255, 90, 140) else C(255, 200, 80),
			BorderSizePixel = 0,
		}, {
			Fade = e("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.25),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 130),
		Size = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		Rotation = props.Now:map(function(t: number)
			return (t * 25) % 360
		end),
		ZIndex = 1,
	}, rays)
end

local function Letterbox(props: { Now: any, From: number })
	local function bar(top: boolean)
		return e("Frame", {
			AnchorPoint = Vector2.new(0, if top then 0 else 1),
			Position = UDim2.fromScale(0, if top then 0 else 1),
			Size = props.Now:map(function(t: number)
				return UDim2.fromScale(1, 0.11 * math.clamp((t - props.From) / 0.18, 0, 1))
			end),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 20,
		})
	end
	return e(
		"Frame",
		{ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20 },
		{ Top = bar(true), Bottom = bar(false) }
	)
end

-- Full-screen tap. the meter must stop the instant the finger / mouse goes DOWN (Activated fires
-- on release, which felt late), so it listens to InputBegan.
local function tapCatcher(action: () -> ())
	return e("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 0,
		[React.Event.InputBegan] = function(_rbx: GuiObject, input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				action()
			end
		end,
	})
end

local function ThrowHud()
	local state = useStore()
	local scale = useUiScale()
	-- the canvas height in 1080p px: a short one (phone landscape) puts the rarity banner on the row of "1 in N"
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local shortCanvas = viewport.Y / math.max(scale, 0.01) < BANNER.ShortBelow
	local now, setNow = React.useBinding(os.clock())
	local meterPos, setMeterPos = React.useBinding(0)
	local flight, setFlight = React.useBinding({ Luck = 1, ZoneId = "", ZoneName = "", Meters = 0, Pop = 1 })
	local zoneRef = React.useRef({ Id = "", At = 0 })
	local boostRef = React.useRef({ Launch = nil :: any, Boost = nil :: SkyBoost.Boost? })
	local stopRef = React.useRef(0)
	if state.Phase == "Spin" and stopRef.current < (state.OpenedAt or 0) then
		stopRef.current = os.clock() -- first render after the tap
	end

	React.useEffect(function()
		if state.Phase == "Idle" then
			return nil
		end
		if state.Phase == "Flying" then
			zoneRef.current = { Id = "", At = 0 }
		end
		local connection = RunService.RenderStepped:Connect(function()
			local t = os.clock()
			setNow(t)
			local st = Store.Get()
			if st.Phase == "Meter" then
				setMeterPos(Meter.At(t - st.OpenedAt))
			elseif st.Stopped then
				setMeterPos(st.Stopped)
			end
			local launch = st.Launch
			if launch and (st.FlightStart or 0) > 0 then
				local s = math.clamp((t - st.FlightStart) / math.max(0.1, launch.Seconds), 0, 1)
				local cached = boostRef.current
				if cached.Launch ~= launch then
					cached.Launch, cached.Boost = launch, SkyBoost.Read(launch.Boost)
				end
				-- the treat's own path (sky booster rings speed it up; ends on the server's Distance)
				local along = SkyBoost.Point(s, launch.Distance or 0, launch.Apex or 0, cached.Boost)
				local treat = Treats.ById[launch.TreatId] or Treats.ById[Treats.Default]
				local hits = math.min(st.FlakeHits or 0, Snowflakes.MaxStack)
				local luck = treat.Luck
					* (launch.LuckBoost or 1)
					* SuperThrow.Luck(Snowflakes.LuckMultiplier ^ hits, launch.Super == true)
					* ThrowMath.DistanceLuck(along)
				local zone = ThrowMath.ZoneAt(along)
				local z = zoneRef.current
				if z.Id ~= zone.Id then
					z.Id, z.At = zone.Id, t
				end
				setFlight({
					Luck = luck,
					ZoneId = zone.Id,
					ZoneName = zone.Name,
					Meters = along,
					Pop = 0.55 + 0.45 * backOut((t - z.At) / 0.35),
				})
			end
		end)
		return function()
			connection:Disconnect()
		end
	end, { state.Phase } :: { any })

	local phase = state.Phase
	local children: { [string]: any } = { Scale = e("UIScale", { Scale = scale }) }

	if SPIN_INPUT then
		-- Config/Throw.Input = "Spin": the spin ring replaces the meter, its hint and tap
		if
			phase == "Meter"
			or (phase == "Spin" and os.clock() - stopRef.current < SPIN_RING.FrozenSeconds + SPIN_RING.FadeSeconds)
		then
			children.SpinRing = e(SpinRingView, {
				Phase = phase,
				OpenedAt = state.OpenedAt,
				HoldAt = state.HoldAt or 0,
				Stopped = state.Stopped,
				Scale = scale,
			})
		end
	elseif phase == "Meter" then
		children.Meter = e(MeterBar, { Position = meterPos, Now = now })
	elseif phase == "Spin" and os.clock() - stopRef.current < STOP_HOLD + STOP_FADE then
		-- The tap froze the marker: it stays on screen where it stopped, then fades out.
		children.Meter = e(MeterBar, {
			Position = meterPos,
			Now = now,
			Fade = now:map(function(t: number)
				return math.clamp((t - stopRef.current - STOP_HOLD) / STOP_FADE, 0, 1)
			end),
		})
	end
	if phase == "Meter" and not SPIN_INPUT then
		children.Hint = e(Label, {
			Text = "TAP TO THROW!",
			Position = UDim2.new(0.5, 0, 1, -96),
			Size = UDim2.fromOffset(660, 90),
			Thickness = 6,
			Scale = now:map(function(t: number)
				return 1 + 0.05 * math.sin(t * 6)
			end),
		})
		children.Catcher = tapCatcher(function()
			Store.Actions.Release()
		end)
	end
	if phase == "Spin" then
		children.Letterbox = e(Letterbox, { Now = now, From = (state.SpinEnd or os.clock()) - CUT.ReleaseAt })
	end
	if phase == "Spin" or phase == "Flying" then
		children.Speed = e(SpeedLines, { Now = now, Until = state.SpeedUntil or 0 })
		local band = Meter.Band(state.Stopped or 0)
		local super = state.Launch ~= nil and state.Launch.Super == true
		if super then
			-- SUPER PERFECT! (server-confirmed): big gold word in the FlightLayout Super rect, slams in, stays longer
			local spinEnd = state.SpinEnd or os.clock()
			children.Band = e(Label, {
				Text = SUPER.Label,
				Color = Color3.fromHex(SUPER.Color),
				Stroke = Color3.fromHex(SUPER.Stroke),
				Gradient = ColorSequence.new(Color3.fromHex(SUPER.Glow), Color3.fromHex(SUPER.Color)),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -(FlightLayout.HintRowHeight() + FlightLayout.BandGap) / scale),
				Size = UDim2.fromOffset(REF.Super.W, REF.Super.H),
				Thickness = 7,
				ZIndex = 21, -- over the swing's letterbox bars (ZIndex 20): gold on black while the arm swings
				Transparency = now:map(function(t: number)
					return math.clamp((t - spinEnd - SUPER.TextSeconds) / SUPER.FadeSeconds, 0, 1)
				end),
				Scale = now:map(function(t: number)
					local pop = 0.5 + 0.5 * backOut((t - (state.SuperAt or t)) / 0.3)
					if Juice.Reduced() then
						return 1
					end
					return pop * (1 + 0.04 * math.sin(t * 14))
				end),
			})
			if not Juice.Reduced() and (state.SuperAt or 0) > 0 then
				local at = state.SuperAt
				children.SuperFlash = e("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.fromHex(SUPER.Glow),
					BackgroundTransparency = now:map(function(t: number)
						local k = math.clamp(1 - (t - at) / SUPER.Flash.Seconds, 0, 1)
						return 1 - (1 - SUPER.Flash.Transparency) * k
					end),
					BorderSizePixel = 0,
					ZIndex = 1,
				})
			end
		elseif band.Label ~= "" then
			children.Band = e(Label, {
				Text = band.Label,
				Color = Color3.fromHex(band.Color),
				-- bottom centre, just above the steer hint row (screen px, so / scale inside the scaled canvas)
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -(FlightLayout.HintRowHeight() + FlightLayout.BandGap) / scale),
				Size = UDim2.fromOffset(REF.Band.W, REF.Band.H),
				Thickness = 6,
				Transparency = now:map(function(t: number)
					return math.clamp((t - (state.SpinEnd or t) - 0.9) / 0.4, 0, 1)
				end),
				Scale = now:map(function(t: number)
					return 0.6 + 0.4 * backOut((t - (state.SpinEnd or t) + 0.55) / 0.3)
				end),
			})
		end
	end
	if (phase == "Flying" or phase == "Landed") and state.Launch then
		children.Luck = e(Label, {
			Text = flight:map(function(f)
				return string.format("%.2fX", f.Luck)
			end),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, REF.Luck.Top),
			Size = UDim2.fromOffset(REF.Luck.W, REF.Luck.H),
			Gradient = ColorSequence.new(C(190, 255, 255), C(70, 210, 240)),
			Thickness = 6,
		})
		children.LuckWord = e(Label, {
			Text = "LUCK",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, REF.LuckWord.Top),
			Size = UDim2.fromOffset(REF.LuckWord.W, REF.LuckWord.H),
			Thickness = 4,
		})
		children.Banner = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, REF.Banner.Top),
			Size = UDim2.new(1, 0, 0, REF.Banner.H),
			BackgroundColor3 = C(14, 22, 44),
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
		}, {
			Fade = e("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.2, 0),
					NumberSequenceKeypoint.new(0.8, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
			Zone = e(Label, {
				Text = flight:map(function(f)
					return f.ZoneName .. "  " .. (ZONE_ICON[f.ZoneId] or "❄️")
				end),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(REF.Zone.W, REF.Zone.H),
				Color = C(255, 198, 92),
				Stroke = C(70, 34, 8),
				Thickness = 5,
				Scale = flight:map(function(f)
					return f.Pop
				end),
			}),
		})
		children.Meters = e(Label, {
			Text = flight:map(function(f)
				return string.format("%d m", math.floor(f.Meters))
			end),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, REF.Meters.Top),
			Size = UDim2.fromOffset(REF.Meters.W, REF.Meters.H),
			Color = C(235, 245, 255),
			Thickness = 3,
		})
	end
	if phase == "Guess" and state.Reveal then
		local reveal = state.Reveal
		local _, total, interval = guessInfo(reveal)
		local at = state.GuessAt or os.clock()
		local oddsX, bannerX, bannerTop = bannerRow(shortCanvas, BANNER.OddsTop, BANNER.Top)
		children.Odds = e(Label, {
			Text = now:map(function(t: number)
				local shown = math.clamp(math.floor((t - at) / interval), 0, total)
				return "1 in " .. tostring(oddsAt(reveal.Odds, shown, total))
			end),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, oddsX, 0, BANNER.OddsTop),
			Size = UDim2.fromOffset(BANNER.OddsWidth, BANNER.OddsHeight),
			Color = C(255, 250, 235),
			Thickness = 6,
			Scale = now:map(function(t: number)
				local k = ((t - at) % interval) / interval
				return 1 + 0.12 * (1 - k) * (1 - k)
			end),
		})
		children.Tiles = e(GuessTiles, { Reveal = reveal, At = at, Now = now })
		children.Rarity = e(RarityBanner, {
			Reveal = reveal,
			At = at,
			NameAt = at + total * interval, -- the name shows on the banner once the letters are spelled out
			Now = now,
			Top = bannerTop,
			OffsetX = bannerX,
		})
	end
	if phase == "Reveal" and state.Reveal then
		local odds = state.Reveal.Odds or 1
		local lucky = odds >= CUT.LuckyFrom
		local oddsTop = if lucky then BANNER.LuckyOddsTop else BANNER.OddsTop
		local oddsX, bannerX, bannerTop = bannerRow(shortCanvas, oddsTop, if lucky then BANNER.LuckyTop else BANNER.Top)
		if lucky then
			children.Burst = e(Burst, { Now = now })
			children.Lucky = e(Label, {
				Text = "LUCKY!",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 30),
				Size = UDim2.fromOffset(360, 80),
				Gradient = ColorSequence.new(C(255, 236, 160), C(255, 150, 60)),
				Thickness = 6,
				Scale = now:map(function(t: number)
					return backOut((t - (state.RevealAt or t)) / 0.35) * (1 + 0.04 * math.sin(t * 6))
				end),
			})
		end
		children.Odds = e(Label, {
			Text = "1 in " .. Format.Short(odds),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, oddsX, 0, oddsTop),
			Size = UDim2.fromOffset(BANNER.OddsWidth, BANNER.OddsHeight),
			Color = C(255, 255, 255),
			Thickness = 6,
		})
		children.Reveal = e(RevealText, { Reveal = state.Reveal, At = state.RevealAt or os.clock(), Now = now })
		children.Rarity = e(RarityBanner, {
			Reveal = state.Reveal,
			At = if (state.GuessAt or 0) > 0 then state.GuessAt else (state.RevealAt or os.clock()),
			NameAt = 0,
			Now = now,
			Top = bannerTop,
			OffsetX = bannerX,
		})
		children.Catcher = tapCatcher(function()
			Store.Actions.CloseReveal()
		end)
	end

	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		-- UIScale on a full-screen frame would shrink it; scale an inner canvas sized by the inverse instead.
		Canvas = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1 / scale, 1 / scale),
			BackgroundTransparency = 1,
		}, children),
	})
end

return ThrowHud
