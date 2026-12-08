--!strict
-- The on-screen BUY pill of the nearest own upgrade sign (fix round; AGENTS.md invariant 6 and the
-- "the player just taps the green thing"). On a 667x330 phone the in-world card's button is ~30
-- px, so while the plot's owner stands within Config/UpgradeSigns.Pill.Studs of one of their signs (Controllers/
-- _UpgradeSignCard picks it and writes _SignStore) this pill sits above the hotbar (Logic/HudLayout slot SignBuy):
-- caption "Upgrade Pen Level 1 > Level 2"
-- button [up-arrow $1K] green = a tap buys / red = a tap says how much is missing / grey MAX = inert
-- A tap runs the very press of the card (the BuyUpgradeSign remote; the server checks owner, reach, price, cap).
-- A bought level pops "+1 LEVEL" over the pill. Hidden during a throw, a window, an overlay, training and while a
-- pet is held (the PLACE button uses the same spot).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local TutorialConfig = require(ReplicatedStorage.Shared.Config.Tutorial)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local ShopState = require(script.Parent.Parent.Shop._State)
local Config = require(ReplicatedStorage.Shared.Config.UpgradeSigns)
local Store = require(script.Parent._SignStore)

local e = React.createElement
local BLACK = Color3.new(0, 0, 0)
local Motion = Config.Motion

local function useSignStore(): Store.State
	local value, setValue = React.useState(Store.Get())
	React.useEffect(function()
		setValue(Store.Get())
		return Store.Subscribe(setValue)
	end, {})
	return value
end

local function colours(state: string): Theme.ColorSet
	return if state == "Buy" then Theme.Colors.Green elseif state == "Short" then Theme.Colors.Red else Theme.Colors.Gray
end

-- A white up-arrow drawn from two frames (no font has to carry the glyph): a turned square cut in half + a stem.
local function Arrow(props: { Visible: boolean })
	local cut = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.499, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	local function half(color: Color3, scale: number, y: number, z: number)
		return e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(0.7071 * scale, 0.7071 * scale),
			Rotation = 45,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = z,
		}, { Cut = e("UIGradient", { Rotation = 225, Transparency = cut }) })
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.06, 0.5),
		Size = UDim2.fromScale(0.62, 0.62),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		Visible = props.Visible,
		ZIndex = 4,
	}, {
		Edge = half(BLACK, 1.3, 0.56, 4),
		Fill = half(Color3.new(1, 1, 1), 1, 0.56, 6),
		Stem = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.36, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 5,
		}, { Stroke = e("UIStroke", { Color = BLACK, Thickness = 2 }) }),
	})
end

local function UpgradeSignPill()
	local slots = Hud.useSlots()
	local overlay = Hud.useOverlay()
	local phase = Hud.useThrowPhase()
	local window = ShopState.useCurrent()
	local held = useDataValue({ "HeldPet" }) or ""
	local training = usePlayerAttribute("Training") == true
	-- first-time tutorial (2026-11-27): the pill covered the player mid-screen; only the dumbbell step may show it
	local tutorialStep = usePlayerAttribute("TutorialStep")
	local tutorialHides = type(tutorialStep) == "string"
		and tutorialStep ~= ""
		and tutorialStep ~= TutorialConfig.SignPillStep
	local sign = useSignStore()
	local popRef = React.useRef(nil :: TextLabel?)
	local popScaleRef = React.useRef(nil :: UIScale?)
	local popStrokeRef = React.useRef(nil :: UIStroke?)

	local shown = sign.Shown
		and not overlay
		and not window
		and phase == "Idle"
		and held == ""
		and not training
		and not tutorialHides

	-- "+1 LEVEL" over the pill: grows with a bounce, holds, rises and fades (Config/UpgradeSigns.Motion)
	React.useEffect(function()
		local label, scale, stroke = popRef.current, popScaleRef.current, popStrokeRef.current
		if sign.PoppedAt == 0 or not label or not scale or not stroke then
			return
		end
		label.Visible = true
		label.TextTransparency = 0
		stroke.Transparency = 0
		label.Position = UDim2.fromScale(0.5, -0.1)
		scale.Scale = Motion.PopFrom
		TweenService:Create(
			scale,
			TweenInfo.new(Motion.PopGrowSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = Motion.PopScale }
		):Play()
		local thread = task.delay(Motion.PopGrowSeconds + Motion.PopHoldSeconds, function()
			local info = TweenInfo.new(Motion.PopSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			local fade =
				TweenService:Create(label, info, { Position = UDim2.fromScale(0.5, -0.6), TextTransparency = 1 })
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
			fade.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed then
					label.Visible = false
				end
			end)
			fade:Play()
		end)
		return function()
			task.cancel(thread)
		end
	end, { sign.PoppedAt })

	local slot = slots.SignBuy
	local buttonH = slots.SignBuyButtonH
	local captionH = slot.H - buttonH
	local max = sign.State == "Max"
	return e("Frame", {
		Position = UDim2.fromOffset(slot.X, slot.Y),
		Size = UDim2.fromOffset(slot.W, slot.H),
		BackgroundTransparency = 1,
		Visible = shown,
	}, {
		Caption = e(OutlinedText, {
			Text = `{sign.Title}   <font color="#62F04A">{sign.LevelLine}</font>`,
			RichText = true,
			Size = UDim2.new(1, 0, 0, captionH * 0.92),
			StrokeColor = BLACK,
			StrokeThickness = 2.5,
		}),
		Buy = e(GameButton, {
			Colors = colours(sign.State),
			Position = UDim2.fromOffset(0, captionH),
			Size = UDim2.new(1, 0, 0, buttonH),
			CornerRadius = UDim.new(0.3, 0),
			OnClick = function()
				if not max then
					Store.Actions.Press()
				end
			end,
		}, {
			Icon = e(Arrow, { Visible = not max }),
			Price = e(OutlinedText, {
				Text = sign.Price,
				Size = UDim2.fromScale(if max then 0.86 else 0.66, 0.64),
				Position = UDim2.fromScale(if max then 0.07 else 0.27, 0.16),
				StrokeColor = BLACK,
				StrokeThickness = 3,
				ZIndex = 4,
			}),
		}),
		Pop = e("TextLabel", {
			ref = popRef,
			Text = Config.Texts.Bought,
			Visible = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, -0.1),
			Size = UDim2.new(0.7, 0, 0, buttonH * 0.8),
			BackgroundTransparency = 1,
			Font = Theme.Font,
			TextScaled = true,
			TextColor3 = Color3.fromHex(Config.Colors.Pop),
			ZIndex = 10,
		}, {
			Stroke = e(
				"UIStroke",
				{ ref = popStrokeRef, Color = BLACK, Thickness = 4, LineJoinMode = Enum.LineJoinMode.Round }
			),
			Scale = e("UIScale", { ref = popScaleRef }),
		}),
	})
end

return UpgradeSignPill
