-- Winter HUD stats (block C, ), slot Stats in Logic/HudLayout (bottom-left): a power row (the POWER
-- bar, fist + Throw Power from the server-published Power, or the chosen lower power, a fill to the
-- next training level, "+N" on a gain; Screens/_PowerBar) + a small gear button, and a cash row (cash + $4.12B).
-- The gear opens the THROW POWER popup above the stats: a slider from 1 to the player's power, ticks at the zone
-- thresholds (Config/Zones.PowerLevel via Logic/ChosenPower) and a live "Lands in: <zone>". Releasing the slider
-- sends Net "SetChosenPower"; the server clamps it into player attribute ChosenPower (nil = full power).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local ChosenPower = require(ReplicatedStorage.Shared.Logic.ChosenPower)
local PowerBar = require(script.Parent._PowerBar)
local usePowerBump = require(script.Parent.Training._PowerBump)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Common = script.Parent.Parent.Common
local IconButton = require(Common.IconButton)
local Hud = require(Common.Hud)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local MenuIcon = require(Common.MenuIcon)
local OutlinedText = require(Common.OutlinedText)
local Panel = require(Common.Panel)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local ShopState = require(script.Parent.Shop._State)

local e = React.createElement
local WINDOW = "ThrowPower"

local CASH_COLOR = Color3.fromRGB(255, 255, 255)

local function send(power: number)
	task.spawn(function()
		Net.Event("SetChosenPower"):FireServer(power)
	end)
end

local function Slider(props: {
	Value: number,
	Ticks: { any },
	Height: number,
	OnChange: (number) -> (),
	OnRelease: (number) -> (),
})
	local track = React.useRef(nil :: GuiObject?)
	local dragging = React.useRef(false)
	local latest = React.useRef(props.Value)

	local function at(x: number): number
		local frame = track.current
		if not frame or frame.AbsoluteSize.X <= 0 then
			return latest.current
		end
		return math.clamp((x - frame.AbsolutePosition.X) / frame.AbsoluteSize.X, 0, 1)
	end

	React.useEffect(function()
		local moved = UserInputService.InputChanged:Connect(function(input)
			if
				dragging.current
				and (
					input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				latest.current = at(input.Position.X)
				props.OnChange(latest.current)
			end
		end)
		local ended = UserInputService.InputEnded:Connect(function(input)
			if
				dragging.current
				and (
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				dragging.current = false
				props.OnRelease(latest.current)
			end
		end)
		return function()
			moved:Disconnect()
			ended:Disconnect()
		end
	end, { props.OnChange, props.OnRelease } :: { any })

	local knob = props.Height
	local ticks = {}
	for index, tick in props.Ticks do
		ticks["Tick" .. index] = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(tick.T, 0.5),
			Size = UDim2.new(0, 4, 1, 6),
			BackgroundColor3 = Color3.fromHex(tick.Zone.Color),
			BorderSizePixel = 0,
			ZIndex = 3,
		}, { Stroke = e("UIStroke", { Thickness = 1.5, Color = Theme.Panel.Outline }) })
	end
	ticks.Fill = e("Frame", {
		Size = UDim2.fromScale(props.Value, 1),
		BackgroundColor3 = Color3.fromRGB(120, 200, 255),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	ticks.Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) })
	ticks.Stroke = e("UIStroke", { Thickness = 3, Color = Theme.Panel.Outline })
	ticks.Knob = e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(props.Value, 0.5),
		Size = UDim2.fromOffset(knob, knob),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		ZIndex = 4,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", { Thickness = 3, Color = Theme.Panel.Outline }),
	})
	return e("TextButton", {
		ref = track,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(1, -knob, 0, math.max(12, knob * 0.45)),
		Position = UDim2.new(0, knob / 2, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Panel.FaceBottom,
		[React.Event.InputBegan] = function(_, input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dragging.current = true
				latest.current = at(input.Position.X)
				props.OnChange(latest.current)
			end
		end,
	}, ticks)
end

local function zoneText(zone: any): string
	return `<font color="#{Color3.fromHex(zone.Color):ToHex()}">{string.upper(zone.Name)}</font>`
end

-- "Lands in: FROZEN LAKE · PERFECT: FROST GIANT RUINS" (one name when both throws land in the same zone)
local function landsIn(landing: any): string
	if landing.Normal.Index == landing.Perfect.Index then
		return `Lands in: {zoneText(landing.Perfect)}`
	end
	return `Lands in: {zoneText(landing.Normal)}  PERFECT: {zoneText(landing.Perfect)}`
end

local function ThrowPowerPopup(props: {
	Power: number,
	Chosen: number?,
	Slot: any,
	Row: number,
	Scale: number,
	OnClose: () -> (),
})
	local power = props.Power
	local value, setValue = React.useState(ChosenPower.ToSlider(props.Chosen, power))
	React.useEffect(function()
		setValue(ChosenPower.ToSlider(props.Chosen, power))
	end, { props.Chosen, power } :: { any })

	local treat = usePlayerAttribute("EquippedTreat")
	local treatId = if type(treat) == "string" then treat else nil
	local preview = ChosenPower.FromSlider(value, power)
	-- the server's own distance (treat, meter band, zones 7-12 stretch): a normal throw and a PERFECT one
	local landing = ChosenPower.Landing(preview, treatId)
	local atMax = value >= 1
	local s = props.Scale
	local control = math.max(HudLayout.MinTouch, 50 * s)
	local width = math.max(290, 480 * s)
	local height = control * 3 + math.max(30, 44 * s) + 24
	local onChange = React.useCallback(function(t: number)
		setValue(t)
	end, {})
	local onRelease = React.useCallback(function(t: number)
		send(if t >= 1 then power else ChosenPower.FromSlider(t, power))
	end, { power })
	local pop = Juice.usePopIn()

	-- #80: pops in from its bottom-left corner (the gear it came from); the wrapper only carries the UIScale.
	return e("Frame", {
		Position = UDim2.fromOffset(props.Slot.X, props.Slot.Y - 10),
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
	}, {
		Pop = e("UIScale", { Scale = pop }),
		Panel = e(Panel, {
			Size = UDim2.fromScale(1, 1),
		}, {
			Title = e(OutlinedText, {
				Text = `THROW POWER {Format.Short(preview)}`,
				Size = UDim2.new(1, -control * 2.6 - 24, 0, control * 0.7),
				Position = UDim2.fromOffset(12, 10 + control * 0.15),
				XAlignment = Enum.TextXAlignment.Left,
			}),
			Max = atMax and e("Frame", {
				Position = UDim2.new(1, -control * 2.5 - 16, 0, 10 + control * 0.2),
				Size = UDim2.fromOffset(control * 1.3, control * 0.6),
				BackgroundColor3 = Color3.fromRGB(255, 196, 40),
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
				Stroke = e("UIStroke", { Thickness = 2, Color = Theme.Panel.Outline }),
				Text = e(
					OutlinedText,
					{ Text = "MAX", Size = UDim2.fromScale(0.86, 0.8), Position = UDim2.fromScale(0.07, 0.1) }
				),
			}),
			Close = e(IconButton, {
				Icon = "Close",
				Position = UDim2.new(1, -control - 8, 0, 8),
				Size = UDim2.fromOffset(control, control),
				OnClick = props.OnClose,
			}),
			Track = e("Frame", {
				Position = UDim2.fromOffset(16, control + 18),
				Size = UDim2.new(1, -32, 0, control),
				BackgroundTransparency = 1,
			}, {
				Slider = e(Slider, {
					Value = value,
					Ticks = ChosenPower.Ticks(power, treatId),
					Height = control * 0.8,
					OnChange = onChange,
					OnRelease = onRelease,
				}),
			}),
			Ends = e("Frame", {
				Position = UDim2.fromOffset(16, control * 2 + 18),
				Size = UDim2.new(1, -32, 0, math.max(16, 22 * s)),
				BackgroundTransparency = 1,
			}, {
				Min = e(OutlinedText, {
					Text = "MIN",
					Size = UDim2.fromScale(0.3, 1),
					XAlignment = Enum.TextXAlignment.Left,
					Color = Theme.TextMuted,
					StrokeThickness = 1.5,
				}),
				Top = e(OutlinedText, {
					Text = Format.Short(power),
					Size = UDim2.fromScale(0.3, 1),
					Position = UDim2.fromScale(0.7, 0),
					XAlignment = Enum.TextXAlignment.Right,
					Color = Theme.TextMuted,
					StrokeThickness = 1.5,
				}),
			}),
			LandsIn = e(OutlinedText, {
				Text = landsIn(landing),
				RichText = true,
				Size = UDim2.new(1, -24, 0, math.max(26, 40 * s)),
				Position = UDim2.new(0, 12, 1, -math.max(26, 40 * s) - 10),
			}),
		}),
	})
end

local function Row(
	props: {
		Icon: string,
		Text: any, -- a string or a binding (the cash row counts up, #80)
		Color: Color3,
		Height: number,
		Y: number,
		Width: number,
		Bump: any?,
	}
)
	local h = props.Height
	local icon = { X = 0, Y = 0.05, Size = 0.9 }
	local value = { X = 1.05, Y = 0.05, Height = 0.9 }
	return e("Frame", {
		Position = UDim2.fromOffset(0, props.Y),
		Size = UDim2.fromOffset(props.Width, props.Height),
		BackgroundTransparency = 1,
	}, {
		-- #51: the power row swells for a moment on every training rep (Training/_PowerBump); look only.
		Bump = props.Bump and e("UIScale", { Scale = props.Bump }),
		Icon = e(MenuIcon, {
			Name = props.Icon,
			Size = UDim2.fromOffset(h * icon.Size, h * icon.Size),
			Position = UDim2.fromOffset(h * icon.X, h * icon.Y),
		}),
		Value = e(OutlinedText, {
			Text = props.Text,
			Color = props.Color,
			Size = UDim2.new(1, -h * value.X, value.Height, 0),
			Position = UDim2.new(0, h * value.X, value.Y, 0),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 3,
		}),
	})
end

local function Stats()
	local slots, scale = Hud.useSlots()
	local published = usePlayerAttribute("Power")
	local power = published or 0
	local chosen = usePlayerAttribute("ChosenPower")
	local cash = useDataValue({ "Cash" }) or 0
	local open = ShopState.useCurrent() == WINDOW -- one window at a time (Shop/_State)
	local bump = usePowerBump()
	local cashText = Juice.useCountUp(cash, Format.Cash) -- #80: counts up instead of jumping
	local cashBump = Juice.usePulse("Cash") -- #80: swells when a "+$N" shows (PlotIncome)
	local stats = slots.Stats
	local row = slots.StatsRow
	-- the POWER bar takes the row's width up to the gear (#74: it shows Throw Power, not the raw XP).
	local gap = (slots.StatsGear or row) * 0.08
	local barWidth = slots.PowerBarW
	-- the "+N" pop's slot (Logic/HudLayout.PowerPop) relative to the bar; while it shows, the stats draw over the
	-- menu buttons and the NEW EQUIPMENT banner (fix round 2026-11-26)
	local popSlot = slots.PowerPop
	local pop = { X = popSlot.X - stats.X, Y = popSlot.Y - stats.Y, W = popSlot.W, H = popSlot.H }
	local popping, setPopping = React.useState(false)

	return e("Frame", {
		Position = UDim2.fromOffset(stats.X, stats.Y),
		ZIndex = if open then 10 elseif popping then 30 else 1, -- the THROW POWER popup draws over the menu buttons
		Size = UDim2.fromOffset(stats.W, stats.H),
		BackgroundTransparency = 1,
	}, {
		Power = e("Frame", {
			Size = UDim2.fromOffset(barWidth, row),
			BackgroundTransparency = 1,
		}, {
			-- #51: the power row swells for a moment on a level-up (Training/_PowerBump); look only.
			Bump = e("UIScale", { Scale = bump }),
			PowerBar = e(PowerBar, {
				Height = row,
				Width = barWidth,
				Power = published,
				Chosen = chosen,
				Pop = pop,
				OnPop = setPopping,
			}),
		}),
		Gear = e(IconButton, {
			Icon = "Gear",
			Size = UDim2.fromOffset(slots.StatsGear or row, slots.StatsGear or row),
			Position = UDim2.fromOffset(barWidth + gap, (row - (slots.StatsGear or row)) / 2),
			OnClick = function()
				ShopState.Toggle(WINDOW)
			end,
		}),
		Cash = e(Row, {
			Icon = "Cash",
			Text = cashText,
			Color = CASH_COLOR,
			Height = stats.H - row,
			Y = row,
			Width = stats.W,
			Bump = cashBump,
		}),
		Popup = open and e(ThrowPowerPopup, {
			Power = power,
			Chosen = chosen,
			Slot = { X = 0, Y = 0 },
			Row = row,
			Scale = scale,
			OnClose = function()
				ShopState.Close(WINDOW)
			end,
		}),
	})
end

return Stats
