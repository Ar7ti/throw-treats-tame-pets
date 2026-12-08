--!strict
-- Settings window: a glossy light
-- title bar with the red X, a dark navy body and four rows: Music and SFX sliders (0-100, drag or tap anywhere on the
-- row's right half; they change the volume live), View Other's Pets and View Your Pets switches (the knob slides and
-- the colour fades; the whole row is the tap target, so it stays >= 44 px on a 667x330 phone). Opened by the top-bar
-- gear (SettingsGear) as Shop/_State window "Settings" (one window at a time). Values: Shared GameSettings; look and
-- rows: Config/Settings.Window.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local IconButton = require(Common.IconButton)
local OutlinedText = require(Common.OutlinedText)
local UiScale = require(Common.UiScale)
local usePressAnimation = require(Common.usePressAnimation)
local useUiScale = require(Common.useUiScale)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local GameSettings = require(ReplicatedStorage.Shared.Features.Services.Settings.GameSettings)
local Config = require(ReplicatedStorage.Shared.Config.Settings)
local Logic = require(ReplicatedStorage.Shared.Logic.Settings)
local State = require(script.Parent.Parent.Shop._State)

local e = React.createElement
local W = Config.Window
local PAD = W.Pad

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function useSettings(): Logic.Values
	local values, setValues = React.useState(GameSettings.Get())
	React.useEffect(function()
		setValues(GameSettings.Get())
		return GameSettings.Subscribe(setValues)
	end, {})
	return values
end

local function gradient(top: string, bottom: string)
	return e("UIGradient", { Color = ColorSequence.new(hex(top), hex(bottom)), Rotation = 90 })
end

-- Left side of a row: big title, optional small hint under it.
local function Labels(props: { Title: string, Hint: string? })
	return e("Frame", {
		Size = UDim2.fromScale(0.5, 1),
		Position = UDim2.fromOffset(PAD, 0),
		BackgroundTransparency = 1,
	}, {
		Title = e(OutlinedText, {
			Text = props.Title,
			Size = if props.Hint then UDim2.fromScale(1, 0.44) else UDim2.fromScale(1.3, 0.5),
			Position = if props.Hint then UDim2.fromScale(0, 0.12) else UDim2.fromScale(0, 0.25),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 3,
		}),
		Hint = if props.Hint
			then e(OutlinedText, {
				Text = props.Hint,
				Size = UDim2.fromScale(1, 0.26),
				Position = UDim2.fromScale(0, 0.58),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 2,
			})
			else nil,
	})
end

local function RowFrame(props: { Order: number, children: any? })
	return e("Frame", {
		Size = UDim2.new(1, 0, 0, W.Row.Height),
		LayoutOrder = props.Order,
		BackgroundColor3 = hex(W.Row.Face),
		BorderSizePixel = 0,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 12) }),
		Stroke = e("UIStroke", {
			Color = hex(W.Row.Stroke),
			Thickness = 4,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Content = e(React.Fragment, nil, props.children),
	})
end

-- 0..100 slider: the track fills yellow up to the square knob. Press anywhere on the hit area (the row's right half)
-- and drag; every move sets the value (GameSettings sends it throttled).
local function Slider(props: { Key: string, Title: string, Hint: string?, Value: number, Order: number })
	local trackRef = React.useRef(nil :: Frame?)
	local dragging = React.useRef(nil :: InputObject?)
	local fraction = Logic.Fraction(props.Value)

	local function setFrom(x: number)
		local track = trackRef.current
		if not track or track.AbsoluteSize.X <= 0 then
			return
		end
		GameSettings.Set(props.Key, Logic.FromFraction((x - track.AbsolutePosition.X) / track.AbsoluteSize.X))
	end

	React.useEffect(function()
		local moved = UserInputService.InputChanged:Connect(function(input)
			local active = dragging.current
			if not active then
				return
			end
			if
				input.UserInputType == Enum.UserInputType.MouseMovement
				or (input.UserInputType == Enum.UserInputType.Touch and input == active)
			then
				setFrom(input.Position.X)
			end
		end)
		local ended = UserInputService.InputEnded:Connect(function(input)
			local active = dragging.current
			if active and (input == active or input.UserInputType == Enum.UserInputType.MouseButton1) then
				dragging.current = nil
			end
		end)
		return function()
			moved:Disconnect()
			ended:Disconnect()
			dragging.current = nil
		end
	end, {})

	return e(RowFrame, { Order = props.Order }, {
		Labels = e(Labels, { Title = props.Title, Hint = props.Hint }),
		-- The value, left of the track (never under the knob).
		Percent = e(OutlinedText, {
			Text = `{props.Value}%`,
			Size = UDim2.fromOffset(120, 44),
			Position = UDim2.new(0.48, -6, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			XAlignment = Enum.TextXAlignment.Right,
			Color = hex(W.Slider.Fill),
			StrokeThickness = 2.5,
		}),
		Slider = e("TextButton", {
			Size = UDim2.fromScale(0.52, 1),
			Position = UDim2.new(1, -8, 0, 0),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			[React.Event.InputBegan] = function(_rbx: TextButton, input: InputObject)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					dragging.current = input
					setFrom(input.Position.X)
				end
			end,
		}, {
			Track = e("Frame", {
				ref = trackRef,
				Size = UDim2.new(1, -44, 0, 46),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = hex(W.Slider.Track),
				BorderSizePixel = 0,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, 8) }),
				Stroke = e("UIStroke", {
					Color = hex(W.Slider.KnobStroke),
					Thickness = 4,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				Fill = e("Frame", {
					Size = UDim2.fromScale(fraction, 1),
					BackgroundColor3 = hex(W.Slider.Fill),
					BorderSizePixel = 0,
				}, { Corner = e("UICorner", { CornerRadius = UDim.new(0, 8) }) }),
				Knob = e("Frame", {
					Size = UDim2.fromOffset(60, 60),
					Position = UDim2.fromScale(fraction, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = hex(W.Slider.Knob),
					BorderSizePixel = 0,
					ZIndex = 3,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
					Stroke = e("UIStroke", {
						Color = hex(W.Slider.KnobStroke),
						Thickness = 4,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					}),
					Shine = e("UIGradient", {
						Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(235, 205, 90)),
						Rotation = 90,
					}),
				}),
			}),
		}),
	})
end

-- ON / OFF switch: a dark track; the knob slides right and turns green for ON, left and red for OFF.
local function Toggle(props: { Key: string, Title: string, Value: boolean, Order: number })
	local knobRef = React.useRef(nil :: Frame?)
	local first = React.useRef(true)
	local on = props.Value
	local scaleRef, events = usePressAnimation(1.03, function()
		GameSettings.Set(props.Key, not (GameSettings.Get() :: any)[props.Key])
	end)
	React.useEffect(function()
		local knob = knobRef.current
		if not knob then
			return
		end
		local goal = {
			Position = UDim2.fromScale(if on then 0.97 else 0.03, 0.5),
			AnchorPoint = Vector2.new(if on then 1 else 0, 0.5),
			BackgroundColor3 = hex(if on then W.Toggle.On else W.Toggle.Off),
		}
		if first.current or Juice.Reduced() then
			first.current = false
			for key, value in goal do
				(knob :: any)[key] = value
			end
			return
		end
		local tween = TweenService:Create(
			knob,
			TweenInfo.new(W.Toggle.Slide, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			goal
		)
		tween:Play()
		return function()
			tween:Cancel()
		end
	end, { on })

	local buttonProps: { [any]: any } = {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 2,
	}
	for key, handler in events do
		buttonProps[key] = handler
	end
	return e(RowFrame, { Order = props.Order }, {
		Labels = e(Labels, { Title = props.Title }),
		Toggle = e("TextButton", buttonProps, {
			State = e(OutlinedText, {
				Text = if on then "ON" else "OFF",
				Size = UDim2.fromOffset(130, 56),
				Position = UDim2.new(1, -300, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				XAlignment = Enum.TextXAlignment.Right,
				ZIndex = 3,
			}),
			Switch = e("Frame", {
				Size = UDim2.fromOffset(250, 88),
				Position = UDim2.new(1, -32, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundColor3 = hex(W.Toggle.Track),
				BorderSizePixel = 0,
				ZIndex = 3,
			}, {
				Scale = e("UIScale", { ref = scaleRef, Scale = 1 }),
				Corner = e("UICorner", { CornerRadius = UDim.new(0, 14) }),
				Stroke = e("UIStroke", {
					Color = hex(W.Row.Stroke),
					Thickness = 5,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				Knob = e("Frame", {
					ref = knobRef,
					Size = UDim2.fromScale(0.42, 0.76),
					Position = UDim2.fromScale(if on then 0.97 else 0.03, 0.5),
					AnchorPoint = Vector2.new(if on then 1 else 0, 0.5),
					BackgroundColor3 = hex(if on then W.Toggle.On else W.Toggle.Off),
					BorderSizePixel = 0,
					ZIndex = 4,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
					Stroke = e("UIStroke", {
						Color = hex(W.Row.Stroke),
						Thickness = 3,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					}),
					Shine = e("UIGradient", {
						Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)),
						Rotation = 90,
					}),
				}),
			}),
		}),
	})
end

local function Window()
	local values = useSettings()
	local scale = useUiScale()
	local screen = UiScale.viewport()
	-- Below the top bar row (the gear stays reachable), centred in the rest of the screen.
	local free = screen.Y - W.TopReserve
	scale = math.min(scale, W.MaxScreen * screen.X / W.Width, (free - 6) / W.Height)
	local pop = Juice.usePopIn()
	local egg = Hud.useOverlay("Egg")
	local bar = W.TitleBar

	local rows = {
		Layout = e("UIListLayout", {
			Padding = UDim.new(0, W.Row.Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, row in W.Rows do
		local value = (values :: any)[row.Key]
		if row.Kind == "Slider" then
			rows[row.Key] =
				e(Slider, { Key = row.Key, Title = row.Title, Hint = row.Hint, Value = value, Order = index })
		else
			rows[row.Key] = e(Toggle, { Key = row.Key, Title = row.Title, Value = value == true, Order = index })
		end
	end

	-- Close button: >= 44 screen px even when the window is capped small (invariant 6).
	local close = math.max(96, math.ceil(46 / scale))
	return e("Frame", {
		Visible = not egg,
		Size = UDim2.fromOffset(W.Width, W.Height),
		Position = UDim2.new(0.5, 0, 0, W.TopReserve + free / 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 30,
	}, {
		Scale = e("UIScale", {
			Scale = pop:map(function(p: number)
				return scale * p
			end),
		}),
		Body = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 14) }),
			Gradient = gradient(W.Body.Top, W.Body.Bottom),
			Stroke = e("UIStroke", {
				Color = hex(W.Body.Stroke),
				Thickness = 6,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			TitleBar = e("Frame", {
				Size = UDim2.new(1, 0, 0, bar.Height),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 2,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, 14) }),
				Gradient = gradient(bar.Top, bar.Bottom),
				Stroke = e("UIStroke", {
					Color = hex(bar.Stroke),
					Thickness = 4,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				-- Glossy diagonal light streaks (reference title bar).
				Streak1 = e("Frame", {
					Size = UDim2.fromOffset(70, 320),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Rotation = 35,
					BackgroundColor3 = Color3.fromRGB(120, 150, 205),
					BackgroundTransparency = 0.55,
					BorderSizePixel = 0,
					ZIndex = 2,
				}),
				Streak2 = e("Frame", {
					Size = UDim2.fromOffset(28, 320),
					Position = UDim2.fromScale(0.6, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Rotation = 35,
					BackgroundColor3 = Color3.fromRGB(120, 150, 205),
					BackgroundTransparency = 0.6,
					BorderSizePixel = 0,
					ZIndex = 2,
				}),
				Title = e(OutlinedText, {
					Text = W.Title,
					Size = UDim2.new(0.6, 0, 0, 84),
					Position = UDim2.new(0, PAD, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					XAlignment = Enum.TextXAlignment.Left,
					StrokeThickness = 5,
					ZIndex = 3,
				}),
			}),
			Rows = e("Frame", {
				Size = UDim2.new(1, -2 * PAD, 1, -(bar.Height + 2 * PAD)),
				Position = UDim2.fromOffset(PAD, bar.Height + PAD),
				BackgroundTransparency = 1,
			}, rows),
		}),
		-- In its own layer above the body (sibling ZIndex), else the title bar can draw over it.
		CloseLayer = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, {
			Close = e(IconButton, {
				Icon = "Close",
				Size = UDim2.fromOffset(close, close),
				Position = UDim2.new(1, -14, 0, (bar.Height - close) / 2),
				AnchorPoint = Vector2.new(1, 0),
				OnClick = function()
					State.Close(W.Name)
				end,
			}),
		}),
	})
end

local function SettingsWindow()
	local current = State.useCurrent()
	if current ~= W.Name then
		return nil
	end
	return e(Window)
end

return SettingsWindow
