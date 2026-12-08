--!strict
-- Zone mastery pill: "[trophy] MASTERY 3/8"
-- centred in Roblox's top bar row (Logic/HudLayout slot Mastery) with a gold fill of the landings towards the next
-- milestone. Every value is a server attribute (MasteryZone / MasteryCount / MasteryNeed, invariant 5); hidden until
-- mastery opens (MasteryZone ""), during a throw, under a window or an overlay. A tap shows which landings count.
-- A milestone (queued by _MasteryStore while the throw cutscene hides the HUD) pops a card under the pill:
-- "MASTERY 3!" + the cash, the luck potion and the Throw XP the server paid, with a sound; ReducedMotion: no grow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local ShopState = require(script.Parent.Parent.Shop._State)
local Store = require(script.Parent._MasteryStore)
local Config = require(ReplicatedStorage.Shared.Config.Mastery)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)

local e = React.createElement
local Style = Theme.Style
local Attrs = Config.Attributes
local HINT_SECONDS = 3

local function useReward(): Store.Reward?
	local value, setValue = React.useState(Store.Peek())
	React.useEffect(function()
		setValue(Store.Peek())
		return Store.Subscribe(function()
			setValue(Store.Peek())
		end)
	end, {})
	return value
end

local function rewardLines(reward: Store.Reward): string
	local pop = Config.Pop
	local lines = { `<font color="{pop.Cash}">+{Format.Cash(reward.Cash)}</font>` }
	if reward.PotionLuck > 0 then
		local luck = string.format(Config.Texts.Luck, tostring(reward.PotionLuck), reward.PotionSeconds // 60)
		table.insert(lines, `<font color="{pop.Luck}">{luck}</font>`)
	end
	if reward.Power > 0 then
		table.insert(
			lines,
			`<font color="{pop.Power}">{string.format(Config.Texts.Power, Format.Short(reward.Power))}</font>`
		)
	end
	return table.concat(lines, "  ")
end

local function MasteryPill()
	local slots = Hud.useSlots()
	local overlay = Hud.useOverlay()
	local phase = Hud.useThrowPhase()
	local window = ShopState.useCurrent()
	local zone = usePlayerAttribute(Attrs.Zone)
	local count = tonumber(usePlayerAttribute(Attrs.Count)) or 0
	local need = math.max(1, tonumber(usePlayerAttribute(Attrs.Need)) or Config.Throws)
	local reward = useReward()
	local hintUntil, setHintUntil = React.useState(0)
	local scaleRef = React.useRef(nil :: UIScale?)
	local popScaleRef = React.useRef(nil :: UIScale?)

	local open = type(zone) == "string" and zone ~= ""
	local calm = phase == "Idle" and not window and not overlay
	local shown = open and calm
	local popping = reward ~= nil and calm

	-- a landing that counted swells the pill a little
	React.useEffect(function()
		local scale = scaleRef.current
		if not scale or Juice.Reduced() or count == 0 then
			return
		end
		scale.Scale = 1.12
		TweenService:Create(scale, TweenInfo.new(Style.Tween.Normal, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		return
	end, { count })
	-- ): the hint says what to do, by itself when the pill appears and after
	-- every landing that counted, not only on a tap
	React.useEffect(function()
		if shown then
			setHintUntil(os.clock())
		end
	end, { shown, count } :: { any })

	-- the milestone card: shown for Pop.Seconds once the HUD is back, then the next queued one
	React.useEffect(function()
		if not popping then
			return
		end
		Juice.Sound(Config.Sound)
		local scale = popScaleRef.current
		if scale then
			if Juice.Reduced() then
				scale.Scale = 1
			else
				scale.Scale = 0.6
				TweenService:Create(
					scale,
					TweenInfo.new(Config.Pop.GrowSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				):Play()
			end
		end
		local thread = task.delay(Config.Pop.Seconds, Store.Pop)
		return function()
			task.cancel(thread)
		end
	end, { popping, reward } :: { any })

	React.useEffect(function()
		if hintUntil == 0 then
			return
		end
		local thread = task.delay(HINT_SECONDS, function()
			setHintUntil(0)
		end)
		return function()
			task.cancel(thread)
		end
	end, { hintUntil })

	local slot = slots.Mastery
	local icon = Ui.Mastery
	local hasIcon = icon ~= ""
	local textX = if hasIcon then slot.H * 1.25 else slot.H * 0.45
	local panel = Ui.PanelMastery
	local slice = Rect.new(table.unpack(Config.Pill.Slice))
	local sliceScale = slot.H / Config.Pill.SliceRef
	local hintPanel = Ui.PanelEventInfo
	local zoneColor = Config.Pill.Bar
	for _, z in Zones.List do
		if open and z.Name == zone then
			-- lifted towards white: a dark zone colour (Polar Night #3B4A9E) must still read on the navy card
			zoneColor = "#" .. Color3.fromHex(z.Color):Lerp(Color3.new(1, 1, 1), 0.45):ToHex()
		end
	end
	local left = math.max(0, need - count)
	local fill = math.clamp(count / need, 0, 1)
	return e("Frame", {
		Position = UDim2.fromOffset(slot.X, slot.Y),
		Size = UDim2.fromOffset(slot.W, slot.H),
		BackgroundTransparency = 1,
		Visible = shown or popping,
	}, {
		Pill = e("TextButton", {
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Style.Card.Face,
			BackgroundTransparency = if panel ~= "" then 1 else Style.Card.FaceTransparency,
			Visible = shown,
			[React.Event.Activated] = function()
				setHintUntil(os.clock())
			end,
		}, {
			-- the Codex frosty plate (AssetsIds/Ui.PanelMastery, 9-slice); a navy pill while its id is ""
			Plate = panel ~= "" and e("ImageLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, slot.H * 0.5, 1, slot.H * Config.Pill.PlateGrow),
				BackgroundTransparency = 1,
				Image = panel,
				ScaleType = Enum.ScaleType.Slice,
				SliceCenter = slice,
				SliceScale = sliceScale,
				ZIndex = 1,
			}) or nil,
			Corner = panel == "" and e("UICorner", { CornerRadius = Style.Corner.Pill }) or nil,
			Stroke = panel == "" and e("UIStroke", {
				Color = Style.Stroke.Rim,
				Thickness = Style.Stroke.Card,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}) or nil,
			Scale = e("UIScale", { ref = scaleRef }),
			Track = e("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, textX, 0.5, 0),
				Size = UDim2.new(1, -textX - slot.H * 0.45, 0.56, 0),
				ZIndex = 2,
				BackgroundColor3 = Color3.fromHex(Config.Pill.Track),
				BackgroundTransparency = 0.2,
			}, {
				Corner = e("UICorner", { CornerRadius = Style.Corner.Pill }),
				Fill = e("Frame", {
					Size = UDim2.fromScale(fill, 1),
					BackgroundColor3 = Color3.fromHex(Config.Pill.Bar),
					Visible = fill > 0,
					ZIndex = 2,
				}, {
					Corner = e("UICorner", { CornerRadius = Style.Corner.Pill }),
					Shine = e("UIGradient", {
						Rotation = 90,
						Color = ColorSequence.new(Color3.fromHex("#FFF3B0"), Color3.fromHex(Config.Pill.Bar)),
					}),
				}),
				Rim = e("UIStroke", { Color = Style.Stroke.Color, Thickness = 1.5 }),
				Label = e(OutlinedText, {
					Text = `{string.upper(Config.Texts.Pill)} {count}/{need}`,
					Size = UDim2.fromScale(0.94, 0.9),
					Position = UDim2.fromScale(0.03, 0.05),
					StrokeThickness = Style.Stroke.TextSmall,
					ZIndex = 3,
				}),
			}),
			Icon = e("ImageLabel", {
				Image = icon,
				Visible = hasIcon,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, -slot.H * 0.15, 0.5, 0),
				Size = UDim2.fromOffset(slot.H * 1.4, slot.H * 1.4),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 4,
			}),
		}),
		-- what to do, in words: "Throw into FROST GIANT RUINS: 7 more = reward!" on the Codex info panel
		Hint = e(if hintPanel ~= "" then "ImageLabel" else "Frame", {
			Visible = shown and hintUntil > 0 and not popping,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 4),
			Size = UDim2.new(1.35, 0, 0, slot.H * 1.25),
			BackgroundColor3 = Style.Card.Face,
			BackgroundTransparency = if hintPanel ~= "" then 1 else Style.Card.FaceTransparency,
			Image = if hintPanel ~= "" then hintPanel else nil,
			ScaleType = if hintPanel ~= "" then Enum.ScaleType.Slice else nil,
			SliceCenter = if hintPanel ~= "" then Rect.new(180, 180, 844, 400) else nil,
			SliceScale = if hintPanel ~= "" then slot.H * 1.25 / 512 * 1.6 else nil,
		}, {
			Corner = hintPanel == "" and e("UICorner", { CornerRadius = Style.Corner.Card }) or nil,
			Text = e(OutlinedText, {
				Name = "HintText",
				Text = if open
					then string.format(Config.Texts.Hint, zoneColor, string.upper(zone :: string), left)
					else "",
				RichText = true,
				Position = UDim2.fromScale(0.06, 0.22),
				Size = UDim2.fromScale(0.88, 0.66),
				StrokeThickness = Style.Stroke.TextSmall,
			}),
		}),
		Pop = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 6),
			Size = UDim2.new(1.4, 0, 0, slot.H * 1.5),
			BackgroundColor3 = Style.Card.Face,
			BackgroundTransparency = Style.Card.FaceTransparency,
			Visible = popping,
			ZIndex = 5,
		}, {
			Corner = e("UICorner", { CornerRadius = Style.Corner.Card }),
			Stroke = e("UIStroke", {
				Color = Color3.fromHex(Config.Pop.Title),
				Thickness = Style.Stroke.Card,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			Scale = e("UIScale", { ref = popScaleRef }),
			Title = e(OutlinedText, {
				Text = if reward then string.format(Config.Texts.Pop, reward.Milestone) else "",
				Color = Color3.fromHex(Config.Pop.Title),
				Size = UDim2.fromScale(0.9, 0.5),
				Position = UDim2.fromScale(0.05, 0.04),
				ZIndex = 6,
			}),
			Lines = e(OutlinedText, {
				Text = if reward then rewardLines(reward) else "",
				RichText = true,
				Size = UDim2.fromScale(0.94, 0.4),
				Position = UDim2.fromScale(0.03, 0.54),
				StrokeThickness = Style.Stroke.TextSmall,
				ZIndex = 6,
			}),
		}),
	})
end

return MasteryPill
