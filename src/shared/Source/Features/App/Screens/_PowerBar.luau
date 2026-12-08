--!strict
-- Helper (not a screen): the HUD POWER bar in the power row of Screens/Stats ("a new
-- POWER scale, light and beautiful"). A glossy pill: dark rim, thin snow-white frame, navy track, an ice-blue
-- gradient fill with a gloss band, the owner's fist icon over the left end, the Throw Power number (left-aligned
-- right of the fist, so the fill stays visible beside it) and a small "LV N" chip when the bar is wide enough.
-- Everything comes from the server attribute Power (Logic/PowerBar): fill = XP into the training level / XP it
-- needs, tweened (wraps across a level-up). Juice (fix round 2026-11-26): every gain (each rep) sweeps a white
-- shimmer along the fill and swells a glow on the fill's end; a level-up also flashes the bar and pops a big
-- outlined, bouncing "+N" over the bar's right end (Logic/HudLayout slot PowerPop, clear of the NEW EQUIPMENT
-- banner). Lowered THROW POWER (gear popup): the number shows the chosen power and the fill turns purple.
-- Look: Config/Hud.PowerBar.
-- e(PowerBar, { Height = row, Width = w, Power = attr Power (nil before it arrives), Chosen = attr ChosenPower,
-- Pop = slot PowerPop relative to the bar, OnPop = (popping: boolean) -> })
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ChosenPower = require(ReplicatedStorage.Shared.Logic.ChosenPower)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Logic = require(ReplicatedStorage.Shared.Logic.PowerBar)
local TrainLevel = require(ReplicatedStorage.Shared.Logic.TrainLevel)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Common = script.Parent.Parent.Common
local MenuIcon = require(Common.MenuIcon)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)

local e = React.createElement
local CFG = HudConfig.PowerBar
local WHITE = Color3.new(1, 1, 1)
local VALUE_COLOR = WHITE
local CHOSEN_COLOR = Color3.fromRGB(226, 186, 255)

type Rect = { X: number, Y: number, W: number, H: number }

local function gradient(top: string, bottom: string)
	return e("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromHex(top), Color3.fromHex(bottom)),
	})
end

-- a white band, transparent everywhere else; its UIGradient Offset moves it along the fill
local function shimmerTransparency(band: number, peak: number)
	local mid = 0.5
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(math.max(0.001, mid - band), 1),
		NumberSequenceKeypoint.new(mid, peak),
		NumberSequenceKeypoint.new(math.min(0.999, mid + band), 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function PowerBar(props: {
	Height: number,
	Width: number,
	Power: number?,
	Chosen: number?,
	Pop: Rect?,
	OnPop: ((boolean) -> ())?,
})
	local h = props.Height
	local w = props.Width
	local power = props.Power or 0
	local effective = ChosenPower.Effective(power, props.Chosen)
	local lowered = effective < power
	local progress = Logic.Of(power)

	local fill, setFill = React.useBinding(progress.Fill)
	local flash, setFlash = React.useBinding(1)
	local popAlpha, setPopAlpha = React.useBinding(1) -- 1 = gone
	local shimmer, setShimmer = React.useBinding(1) -- 1 = done (hidden)
	local glow, setGlow = React.useBinding(1) -- 1 = done (hidden)
	local popText, setPopText = React.useState("")
	local shownAt = React.useRef(progress.At)
	local lastPower = React.useRef(props.Power)
	local cancels = React.useRef({} :: { [string]: () -> () })
	local onPop = React.useRef(props.OnPop)
	onPop.current = props.OnPop

	local function run(key: string, seconds: number, step: (number) -> ())
		local list = cancels.current :: { [string]: () -> () }
		if list[key] then
			list[key]()
		end
		list[key] = Juice.Animate(seconds, step)
	end

	-- Fill: tween from what is drawn to the new progress (a drop or ReducedMotion: at once).
	React.useEffect(function()
		local target = Logic.Of(power)
		local from = shownAt.current :: number
		if Juice.Reduced() or target.At <= from then
			shownAt.current = target.At
			setFill(target.Fill)
			return
		end
		local seconds = Logic.WrapSeconds(from, target.At, CFG)
		local cancel = Juice.Animate(seconds, function(alpha)
			local at, shown = Logic.WrapFill(from, target.At, alpha * seconds, CFG)
			shownAt.current = at
			setFill(shown)
		end)
		return function()
			cancel()
		end
	end, { power })

	-- Every gain (each rep): shimmer + end glow. A level-up (Throw Power rose) also flashes and pops "+N".
	-- Not on the first value that arrives.
	React.useEffect(function()
		local before = lastPower.current
		lastPower.current = props.Power
		if before == nil or props.Power == nil or props.Power <= before then
			return
		end
		if not Juice.Reduced() then
			run("Shimmer", CFG.Shimmer.Seconds, setShimmer)
			run("Glow", CFG.EndGlow.Seconds, setGlow)
		end
		local gained = Logic.Gain(before, props.Power)
		if gained <= 0 then
			return
		end
		setPopText("+" .. Format.Short(gained))
		if onPop.current then
			onPop.current(true)
		end
		run("Pop", CFG.Pop.Seconds, function(alpha)
			setPopAlpha(alpha)
			if alpha >= 1 and onPop.current then
				onPop.current(false)
			end
		end)
		run("Flash", CFG.Flash.Seconds, function(alpha)
			setFlash(CFG.Flash.Transparency + (1 - CFG.Flash.Transparency) * alpha)
		end)
	end, { props.Power })

	React.useEffect(function()
		return function()
			for _, cancel in cancels.current :: { [string]: () -> () } do
				cancel()
			end
			if onPop.current then
				onPop.current(false)
			end
		end
	end, {})

	local barX = h * CFG.BarLeft
	local barH = h * CFG.BarHeight
	local barW = math.max(h, w - barX)
	local rim = math.max(2, h * 0.06)
	local inset = math.max(2, h * 0.07)
	local trackW, trackH = barW - inset * 2, barH - inset * 2
	-- the part of the track under the fist icon never counts: an empty bar starts at the icon's right edge
	local iconSize = h * CFG.IconSize
	local iconRight = iconSize - h * 0.12
	local lead = math.clamp(iconRight - barX - inset, 0, trackW * 0.5)
	local showLevel = w >= h * CFG.LevelMinRows
	local levelW = if showLevel then h * 1.25 else 0
	local valueX = h * CFG.ValueLeft
	-- the number is left-aligned right of the fist and never wider than ValueMaxRows: the rest of the fill shows
	local valueW = math.clamp(w - valueX - levelW - h * 0.22, h * 0.6, h * CFG.ValueMaxRows)
	local reduced = Juice.Reduced()
	local glowSize = h * CFG.EndGlow.Size
	local pop = props.Pop or { X = w - h * 2.2, Y = -h * 0.75, W = h * 2.2, H = h * 1.7 }
	local popH = h * CFG.Pop.Height

	return e("Frame", {
		Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = 1,
	}, {
		PowerBarFrame = e("Frame", {
			Position = UDim2.fromOffset(barX, (h - barH) / 2),
			Size = UDim2.fromOffset(barW, barH),
			BackgroundColor3 = Color3.fromHex(CFG.Frame),
			BorderSizePixel = 0,
			ZIndex = 1,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", {
				Color = Color3.fromHex(CFG.Rim),
				Thickness = rim,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			-- a soft top-light on the white frame
			FrameGradient = e("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(WHITE, Color3.fromRGB(190, 222, 245)),
			}),
			Track = e("Frame", {
				Position = UDim2.fromOffset(inset, inset),
				Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
				BackgroundColor3 = Color3.fromHex(CFG.Track),
				BackgroundTransparency = CFG.TrackTransparency,
				BorderSizePixel = 0,
				ZIndex = 2,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				PowerBarFill = e("Frame", {
					Size = fill:map(function(f: number)
						return UDim2.fromOffset(Logic.FillWidth(f, trackW, lead), trackH)
					end),
					Visible = fill:map(function(f: number)
						return f > 0.005
					end),
					BackgroundColor3 = WHITE,
					BorderSizePixel = 0,
					ZIndex = 3,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
					-- the hidden lead as a share of the track, for the Studio scenario that measures the fill
					LeadShare = e("NumberValue", { Value = if trackW > 0 then lead / trackW else 0 }),
					Gradient = if lowered
						then gradient(CFG.ChosenTop, CFG.ChosenBottom)
						else gradient(CFG.FillTop, CFG.FillBottom),
					Shine = e("Frame", {
						Position = UDim2.new(0, 2, 0.1, 0),
						Size = UDim2.new(1, -4, 0.34, 0),
						BackgroundColor3 = WHITE,
						BackgroundTransparency = CFG.ShineTransparency,
						BorderSizePixel = 0,
						ZIndex = 4,
					}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
					-- a slanted white band sweeping along the fill on each gain
					PowerBarShimmer = e("Frame", {
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = WHITE,
						BackgroundTransparency = 0,
						BorderSizePixel = 0,
						Visible = shimmer:map(function(a: number)
							return a < 1
						end),
						ZIndex = 5,
					}, {
						Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
						Sweep = e("UIGradient", {
							Rotation = 20,
							Transparency = shimmerTransparency(CFG.Shimmer.Band, CFG.Shimmer.Transparency),
							Offset = shimmer:map(function(a: number)
								return Vector2.new(Logic.Sweep(a), 0)
							end),
						}),
					}),
				}),
				-- a round glow on the fill's end that swells and fades on each gain
				PowerBarGlow = e("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = fill:map(function(f: number)
						return UDim2.fromOffset(
							math.max(lead, Logic.FillWidth(f, trackW, lead) - trackH * 0.4),
							trackH / 2
						)
					end),
					Size = glow:map(function(a: number)
						local d = glowSize * (0.45 + 0.55 * Logic.Ease(a))
						return UDim2.fromOffset(d, d)
					end),
					BackgroundColor3 = Color3.fromHex(CFG.FillTop),
					BackgroundTransparency = glow:map(function(a: number)
						return CFG.EndGlow.Transparency + (1 - CFG.EndGlow.Transparency) * a
					end),
					Visible = glow:map(function(a: number)
						return a < 1
					end),
					BorderSizePixel = 0,
					ZIndex = 6,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
					Soft = e("UIGradient", {
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.6),
							NumberSequenceKeypoint.new(0.5, 0),
							NumberSequenceKeypoint.new(1, 0.6),
						}),
					}),
				}),
				Flash = e("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = WHITE,
					BackgroundTransparency = flash,
					BorderSizePixel = 0,
					ZIndex = 7,
				}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
			}),
		}),
		PowerBarIcon = e(MenuIcon, {
			Name = "Power",
			Size = UDim2.fromOffset(iconSize, iconSize),
			Position = UDim2.fromOffset(-h * 0.08, (h - iconSize) / 2),
			ZIndex = 8,
		}),
		PowerBarValue = e(OutlinedText, {
			Text = Format.Short(TrainLevel.ThrowPower(effective)),
			Color = if lowered then CHOSEN_COLOR else VALUE_COLOR,
			Size = UDim2.fromOffset(valueW, h * CFG.ValueHeight),
			Position = UDim2.fromOffset(valueX, (h - h * CFG.ValueHeight) / 2),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = math.max(2, h * 0.07),
			ZIndex = 9,
		}),
		PowerBarLevel = showLevel and e(OutlinedText, {
			Text = `LV {Format.Short(progress.Level)}`,
			Color = Color3.fromHex(CFG.LevelColor),
			Size = UDim2.fromOffset(levelW, h * CFG.LevelHeight),
			Position = UDim2.fromOffset(w - levelW - h * 0.22, (h - h * CFG.LevelHeight) / 2),
			XAlignment = Enum.TextXAlignment.Right,
			StrokeThickness = math.max(1.5, h * 0.05),
			ZIndex = 9,
		}),
		-- the "+N": big, outlined, bouncing, over the bar's right end, rising into the room above the row
		PowerBarPop = popText ~= "" and e("TextLabel", {
			Text = popText,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = popAlpha:map(function(a: number)
				local rise = if reduced then 0 else Logic.Ease(a) * CFG.Pop.Rise * h
				return UDim2.fromOffset(pop.X + pop.W / 2, pop.Y + pop.H - rise)
			end),
			Size = UDim2.fromOffset(pop.W, popH),
			BackgroundTransparency = 1,
			Font = Theme.Font,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Color3.fromHex(CFG.PopColor),
			TextTransparency = popAlpha:map(function(a: number)
				return Logic.Fade(a, CFG.Pop.FadeFrom)
			end),
			ZIndex = 20,
		}, {
			Scale = e("UIScale", {
				Scale = popAlpha:map(function(a: number)
					return if reduced then 1 else Logic.Bounce(a, CFG.Pop.BounceFrom, CFG.Pop.BouncePeak)
				end),
			}),
			Stroke = e("UIStroke", {
				Color = Theme.Panel.Outline,
				Thickness = math.max(2.5, h * 0.09),
				LineJoinMode = Enum.LineJoinMode.Round,
				Transparency = popAlpha:map(function(a: number)
					return Logic.Fade(a, CFG.Pop.FadeFrom)
				end),
			}),
		}),
	})
end

return PowerBar
