--!strict
-- Flight controls hint (helper, not auto-mounted: RootUI draws only ThrowHud during the throw cutscene).
-- Controllers/Throw/_Flight mounts it in its own ScreenGui for every own flight and passes OnClosed. It fades in
-- while _ThrowStore's Phase is "Flying" (the treat left the hand) and fades out when the phase moves on (landing,
-- cancel), then calls OnClosed. Bottom centre between the touch steer buttons, inside Logic/FlightLayout.Hint, so it
-- never covers the treat. Content: Logic/FlightHint (keyboard A / D, touch finger + "Drag to steer", gamepad LS),
-- full two lines for the first Config/Steer.Hint.Throws throws (saved Stats.Throws), then one smaller line.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local Steer = require(ReplicatedStorage.Shared.Config.Steer)
local FlightHint = require(ReplicatedStorage.Shared.Logic.FlightHint)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local Common = script.Parent.Parent.Parent.Common
local Theme = require(Common.Theme)
local KeyCap = require(Common.KeyCap)
local useDataValue = require(Common.useDataValue)
local Store = require(script.Parent._ThrowStore)

local e = React.createElement
local LOOK = Steer.Hint
local STYLE = Theme.Style
local INSET = 4 -- px around the card inside the fading CanvasGroup (its rim stroke is drawn outside the card)

local function text(value: string, size: number, color: Color3, order: number)
	return e("TextLabel", {
		LayoutOrder = order,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size),
		Font = Theme.Font,
		Text = value,
		TextSize = size,
		TextColor3 = color,
	}, {
		Stroke = e("UIStroke", {
			Color = STYLE.Stroke.Color,
			Thickness = STYLE.Stroke.TextSmall,
			LineJoinMode = Enum.LineJoinMode.Round,
		}),
	})
end

local function usePlatform(): FlightHint.Platform
	local platform, setPlatform = React.useState(function()
		return FlightHint.Platform(UserInputService:GetLastInputType().Name)
	end)
	React.useEffect(function()
		local connection = UserInputService.LastInputTypeChanged:Connect(function(kind)
			setPlatform(function(previous)
				return FlightHint.Platform(kind.Name, previous)
			end)
		end)
		return function()
			connection:Disconnect()
		end
	end, {})
	return platform
end

export type Props = { OnClosed: () -> () }

local function FlightHintView(props: Props)
	local phase, setPhase = React.useState(Store.Get().Phase)
	React.useEffect(function()
		local unsubscribe = Store.Subscribe(function(state)
			setPhase(state.Phase)
		end)
		setPhase(Store.Get().Phase) -- a change between the first render and this subscription
		return unsubscribe
	end, {})
	local platform = usePlatform()
	local throws = useDataValue({ "Stats", "Throws" })
	local content = FlightHint.Content(platform, throws)

	local groupRef = React.useRef(nil :: CanvasGroup?)
	local shownRef = React.useRef(false)
	local flying = phase == "Flying"
	React.useEffect(function()
		local group = groupRef.current
		if flying and group then
			shownRef.current = true
			local slide = if Juice.Reduced() then 0 else LOOK.SlidePixels
			group.GroupTransparency = 1
			group.Position = UDim2.new(0.5, 0, 1, slide)
			local info = TweenInfo.new(LOOK.FadeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(group, info, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 1) }):Play()
		elseif phase ~= "Spin" and not flying then
			-- Landed / cancelled: fade out (if it was shown), then let the controller unmount it.
			if shownRef.current and group then
				TweenService:Create(group, TweenInfo.new(LOOK.FadeSeconds), { GroupTransparency = 1 }):Play()
				task.delay(LOOK.FadeSeconds, props.OnClosed)
			else
				props.OnClosed()
			end
		end
		return nil
	end, { flying, phase == "Spin" } :: { any })

	local height = if content.Full then LOOK.Height else LOOK.SmallHeight
	local card = height - 2 * INSET
	local rowHeight = if content.Full then math.floor(card * 0.58) else card
	local textSize = math.floor(rowHeight * LOOK.TextShare)
	local capSize = math.floor(rowHeight * 0.72)

	local row: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, math.floor(rowHeight * 0.18)),
		}),
	}
	if content.Finger then
		row.Finger = e("ImageLabel", {
			LayoutOrder = 0,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(rowHeight, rowHeight),
			Image = Ui.TapFinger,
			ScaleType = Enum.ScaleType.Fit,
		})
	end
	for index, key in content.Keys or {} do
		row["Key" .. index] = e("Frame", {
			LayoutOrder = 0,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(capSize, capSize),
		}, {
			Cap = e(KeyCap, { Text = key, Size = UDim2.fromScale(1, 1) }),
		})
		if index < #(content.Keys :: { string }) then
			row["Slash" .. index] = e("TextLabel", {
				LayoutOrder = 0,
				BackgroundTransparency = 1,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, textSize),
				Font = Theme.Font,
				Text = "/",
				TextSize = textSize,
				TextColor3 = Theme.TextMuted,
			})
		end
	end
	row.Text = text(content.Text, textSize, Theme.Text, 2)

	local lines: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Row = e("Frame", {
			LayoutOrder = 1,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, rowHeight),
		}, row),
	}
	if content.Sub then
		local subSize = math.floor((card - rowHeight) * 0.9)
		lines.Sub = text(content.Sub, subSize, Color3.fromHex(LOOK.SubColor), 2)
	end

	-- The old pill's box (Logic/FlightLayout.Hint): bottom edge, between the steer buttons, at most MaxWidth.
	return e("Frame", {

		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Steer.Buttons.Margin),
		Size = UDim2.new(1, -2 * (Steer.Buttons.Size + Steer.Buttons.Margin + LOOK.Gap), 0, LOOK.Height),
		BackgroundTransparency = 1,
	}, {
		Limit = e("UISizeConstraint", { MaxSize = Vector2.new(LOOK.MaxWidth, LOOK.Height) }),
		-- One CanvasGroup fades everything (key caps included); a small inset keeps the card's rim inside it.
		Fade = e("CanvasGroup", {
			ref = groupRef,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(0, height),
			AutomaticSize = Enum.AutomaticSize.X,
			GroupTransparency = 1,
			BackgroundTransparency = 1,
		}, {
			Inset = e("UIPadding", {
				PaddingLeft = UDim.new(0, INSET),
				PaddingRight = UDim.new(0, INSET),
				PaddingTop = UDim.new(0, INSET),
				PaddingBottom = UDim.new(0, INSET),
			}),
			-- Named for tools/studio/scenarios (SteerHint, FindFirstChild recursive).
			SteerHint = e("Frame", {
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = STYLE.Card.Face,
				BackgroundTransparency = STYLE.Card.FaceTransparency,
				BorderSizePixel = 0,
			}, {
				Corner = e("UICorner", { CornerRadius = STYLE.Corner.Pill }),
				Stroke = e("UIStroke", {
					Color = STYLE.Stroke.Rim,
					Thickness = STYLE.Stroke.Card,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				Padding = e("UIPadding", {
					PaddingLeft = UDim.new(0, math.floor(height * 0.5)),
					PaddingRight = UDim.new(0, math.floor(height * 0.5)),
				}),
				Lines = e("Frame", {
					BackgroundTransparency = 1,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromScale(0, 1),
				}, lines),
			}),
		}),
	})
end

return FlightHintView
