--!strict
-- Spin input ring (helper, not auto-mounted; ThrowHud draws it instead of the meter while Config/Throw.Input is
-- "Spin", owner prototype 2026-11-26). A glowing ring around the avatar's screen position:
-- before the press idle ring + the GREAT / PERFECT windows at the top + "HOLD to spin, RELEASE to throw"
-- (full text for the first Config/Throw.Spin.Hint.Throws throws, then a short one)
-- holding a bright spark (+ ghost trail) runs round the ring, the ring and spark heat up with power
-- released (Phase "Spin") the spark freezes in its band colour, a band-coloured flash on PERFECT / GREAT
-- (not with ReducedMotion), then the ring fades
-- SUPER PERFECT (2026-11-27) a narrow white-gold arc at the very top over PERFECT (Logic/SpinRing.SuperWindow);
-- a release inside it freezes the spark gold with the strongest flash (the server still decides
-- the outcome; ThrowHud shows SUPER PERFECT! only when the launch says so)
-- The spark's angle is Logic/SpinRing.Angle(t) on the same clock as Logic/Meter.At (OpenedAt), so the spark is in
-- the top window exactly when the value the controller sends is in that band. Input: a full-screen button catches
-- the press (mouse / touch, with its InputObject); Controllers/Throw matches the release and owns keys / gamepad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)
local Shared = ReplicatedStorage.Shared
local Ui = require(Shared.Source.Game.AssetsIds.Ui)
local Meter = require(Shared.Logic.Meter)
local SpinRing = require(Shared.Logic.SpinRing)
local FlightHint = require(Shared.Logic.FlightHint)
local ThrowConfig = require(Shared.Config.Throw)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Common = script.Parent.Parent.Parent.Common
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local Store = require(script.Parent._ThrowStore)

local e = React.createElement
local SPIN = ThrowConfig.Spin
local RING = SPIN.Ring
local COLD, HOT, IDLE = Color3.fromHex(RING.Cold), Color3.fromHex(RING.Hot), Color3.fromHex(RING.Idle)
local WINDOWS = SpinRing.Windows()
local SUPER_WINDOW = SpinRing.SuperWindow()
local SUPER = ThrowConfig.Super
local EDGE = 8 -- px kept between the ring and the screen edge

type Frame = {
	X: number, -- ring centre, screen px
	Y: number,
	Angle: number,
	Heat: number,
	Held: boolean,
	Ghosts: { number },
	Fade: number, -- 0 shown .. 1 gone
	Flash: number, -- 0 .. 1 flash strength
}

export type Props = {
	Phase: string, -- "Meter" | "Spin"
	OpenedAt: number,
	HoldAt: number,
	Stopped: number?,
	Scale: number, -- the HUD canvas UIScale (px values are divided by it)
}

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

local function circle(props: { [string]: any }, children: { [string]: any }?)
	local kids = children or {}
	kids.Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) })
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = props.Position,
		Size = props.Size,
		BackgroundColor3 = props.Color,
		BackgroundTransparency = props.Transparency or 0,
		BorderSizePixel = 0,
		ZIndex = props.ZIndex or 2,
	}, kids)
end

local function SpinRingView(props: Props)
	local scale = math.max(props.Scale, 0.01)
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local radius = SpinRing.Radius(viewport.Y) -- px
	local r = radius / scale -- canvas units
	local platform = usePlatform()
	local throws = useDataValue({ "Stats", "Throws" })
	local frozenAt = React.useRef(0)
	local lastAngle = React.useRef(180)
	local frame, setFrame = React.useBinding({
		X = viewport.X / 2,
		Y = viewport.Y / 2,
		Angle = 180,
		Heat = 0,
		Held = false,
		Ghosts = {},
		Fade = 0,
		Flash = 0,
	} :: Frame)

	local phase, openedAt, holdAt, stopped = props.Phase, props.OpenedAt, props.HoldAt, props.Stopped
	if phase == "Spin" and frozenAt.current == 0 then
		frozenAt.current = os.clock()
	elseif phase == "Meter" then
		frozenAt.current = 0
	end

	React.useEffect(function()
		local connection = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			local cam = workspace.CurrentCamera
			local size = if cam then cam.ViewportSize else viewport
			local x, y = size.X / 2, size.Y / 2
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if cam and root and root:IsA("BasePart") then
				local point = cam:WorldToViewportPoint(root.Position + Vector3.yAxis * RING.LiftStuds)
				x, y = point.X, point.Y
			end
			local reach = SpinRing.Radius(size.Y) + EDGE
			x = math.clamp(x, reach, math.max(reach, size.X - reach))
			y = math.clamp(y, reach, math.max(reach, size.Y - reach))
			local t = now - openedAt
			local held = phase == "Meter" and holdAt > 0
			local angle, heat = lastAngle.current, 0
			local ghosts = {}
			local fade, flash = 0, 0
			if phase == "Meter" then
				angle = SpinRing.Angle(t)
				lastAngle.current = angle
				heat = if held then SpinRing.Heat(Meter.At(t)) else 0
				if held then
					for k = 1, RING.Trail do
						local back = t - k * RING.TrailSeconds
						if back >= holdAt - openedAt then
							table.insert(ghosts, SpinRing.Angle(back))
						end
					end
				end
			else
				heat = SpinRing.Heat(stopped or 0)
				local since = now - frozenAt.current
				fade = math.clamp((since - RING.FrozenSeconds) / RING.FadeSeconds, 0, 1)
				flash = math.clamp(1 - since / SPIN.Flash.Seconds, 0, 1)
			end
			setFrame({
				X = x,
				Y = y,
				Angle = angle,
				Heat = heat,
				Held = held,
				Ghosts = ghosts,
				Fade = fade,
				Flash = flash,
			})
		end)
		return function()
			connection:Disconnect()
		end
	end, { phase, openedAt, holdAt, stopped } :: { any })

	local frozenBand = if phase == "Spin" then Meter.Band(stopped or 0) else nil
	local frozenSuper = phase == "Spin" and (stopped or 0) >= SUPER.From
	local function sparkColor(f: Frame): Color3
		if frozenSuper then
			return Color3.fromHex(SUPER.Color)
		end
		if frozenBand then
			return Color3.fromHex(frozenBand.Color)
		end
		return COLD:Lerp(HOT, f.Heat)
	end

	local art = (Ui :: any).SpinRing
	local hasArt = type(art) == "string" and art ~= ""
	local ringKids: { [string]: any } = {
		-- the owner's ring picture under everything (the stroke ring below only shows without it)
		Art = hasArt and e("ImageLabel", {
			Image = art,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1 / RING.ArtBand, 1 / RING.ArtBand),
			ImageTransparency = frame:map(function(f: Frame)
				return f.Fade
			end),
			ZIndex = 0,
		}),
		Base = not hasArt and circle({
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Color = Color3.new(0, 0, 0),
			Transparency = 1,
			ZIndex = 1,
		}, {
			Stroke = e("UIStroke", {
				Thickness = RING.Thickness, -- UIStroke px are not scaled by UIScale
				Color = frame:map(function(f: Frame)
					if f.Held or frozenBand then
						return sparkColor(f)
					end
					return IDLE
				end),
				Transparency = frame:map(function(f: Frame)
					return 0.15 + 0.85 * f.Fade
				end),
			}),
		}),
		-- a second, wider and fainter ring = the glow (one UIStroke per frame); brighter as it heats up
		Glow = circle({
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Color = Color3.new(0, 0, 0),
			Transparency = 1,
			ZIndex = 1,
		}, {
			Stroke = e("UIStroke", {
				Thickness = RING.Thickness * 3,
				Color = frame:map(sparkColor),
				Transparency = frame:map(function(f: Frame)
					local heat = if f.Held or frozenBand then f.Heat else 0
					return 1 - (0.1 + 0.45 * heat) * (1 - f.Fade)
				end),
			}),
		}),
	}

	-- the GREAT / PERFECT windows at the top (short tangential segments; widest first, PERFECT drawn over GREAT)
	local segmentLength = 2 * math.pi * r * RING.SegmentDegrees / 360 + 1
	for index, window in WINDOWS do
		local color = Color3.fromHex(window.Color)
		for i, angle in SpinRing.Segments(window.Half, RING.SegmentDegrees) do
			local dx, dy = SpinRing.Point(angle, r)
			ringKids[`W{index}_{i}`] = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, dx, 0.5, dy),
				Size = UDim2.fromOffset(segmentLength, RING.WindowThickness / scale * (0.8 + 0.25 * index)),
				Rotation = angle,
				BackgroundColor3 = color,
				BackgroundTransparency = frame:map(function(f: Frame)
					return 0.05 + 0.95 * f.Fade
				end),
				BorderSizePixel = 0,
				ZIndex = 2 + index,
			})
		end
	end

	-- the SUPER window: a narrow white-gold arc over PERFECT at the very top (thicker than the other windows)
	local superColor, superGlow = Color3.fromHex(SUPER.Color), Color3.fromHex(SUPER.Glow)
	for i, angle in SpinRing.Segments(SUPER_WINDOW.Half, math.min(RING.SegmentDegrees, SUPER_WINDOW.Half)) do
		local dx, dy = SpinRing.Point(angle, r)
		ringKids[`Super_{i}`] = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, dx, 0.5, dy),
			Size = UDim2.fromOffset(segmentLength, SUPER.WindowThickness / scale),
			Rotation = angle,
			BackgroundColor3 = superColor,
			BackgroundTransparency = frame:map(function(f: Frame)
				return 0.95 * f.Fade
			end),
			BorderSizePixel = 0,
			ZIndex = 4 + #WINDOWS,
		}, {
			Shine = e("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(superGlow, superColor),
			}),
		})
	end

	-- the spark and its ghost trail
	local spark = RING.SparkSize / scale
	ringKids.Spark = circle({
		Position = frame:map(function(f: Frame)
			local dx, dy = SpinRing.Point(f.Angle, r)
			return UDim2.new(0.5, dx, 0.5, dy)
		end),
		Size = frame:map(function(f: Frame)
			local s = spark * (1 + 0.35 * f.Heat)
			return UDim2.fromOffset(s, s)
		end),
		Color = frame:map(sparkColor),
		Transparency = frame:map(function(f: Frame)
			if not f.Held and not frozenBand then
				return 1 -- no spark before the press
			end
			return f.Fade
		end),
		ZIndex = 10,
	}, {
		Core = circle({
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.5, 0.5),
			Color = Color3.new(1, 1, 1),
			Transparency = frame:map(function(f: Frame)
				return if f.Held or frozenBand then f.Fade else 1
			end),
			ZIndex = 11,
		}),
		Stroke = e("UIStroke", {
			Thickness = 2,
			Color = Theme.Style.Stroke.Color,
			Transparency = frame:map(function(f: Frame)
				return if f.Held or frozenBand then 0.3 + 0.7 * f.Fade else 1
			end),
		}),
	})
	for k = 1, RING.Trail do
		local share = 1 - k / (RING.Trail + 1)
		ringKids[`Ghost{k}`] = circle({
			Position = frame:map(function(f: Frame)
				local angle = f.Ghosts[k] or f.Angle
				local dx, dy = SpinRing.Point(angle, r)
				return UDim2.new(0.5, dx, 0.5, dy)
			end),
			Size = UDim2.fromOffset(spark * (0.35 + 0.55 * share), spark * (0.35 + 0.55 * share)),
			Color = frame:map(sparkColor),
			Transparency = frame:map(function(f: Frame)
				return if f.Ghosts[k] then 1 - 0.75 * share else 1
			end),
			ZIndex = 9,
		})
	end

	local children: { [string]: any } = {
		Ring = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = frame:map(function(f: Frame)
				return UDim2.fromOffset(f.X / scale, f.Y / scale)
			end),
			Size = UDim2.fromOffset(2 * r, 2 * r),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, ringKids),
	}

	if phase == "Meter" then
		-- the press: anywhere outside buttons (RootUI shows only ThrowHud during the cutscene)
		children.Catcher = e("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 0,
			[React.Event.InputBegan] = function(_rbx: GuiObject, input: InputObject)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					Store.Actions.SpinHold(input)
				end
			end,
		})
		if holdAt <= 0 then
			local full = (tonumber(throws) or 0) <= SPIN.Hint.Throws
			local text = if full then (SPIN.Hint.Text :: any)[platform] or SPIN.Hint.Text.Touch else SPIN.Hint.Short
			children.Hint = e("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -40),
				Size = UDim2.fromOffset(1100, if full then 84 else 80),
				BackgroundTransparency = 1,
				Font = Theme.Font,
				Text = text,
				TextScaled = true,
				TextColor3 = Color3.new(1, 1, 1),
				ZIndex = 5,
			}, {
				Stroke = e("UIStroke", {
					Color = Theme.Style.Stroke.Color,
					Thickness = 5,
					LineJoinMode = Enum.LineJoinMode.Round,
				}),
				Size = e("UITextSizeConstraint", { MaxTextSize = if full then 64 else 72 }),
			})
		end
	elseif frozenBand and frozenBand.Label ~= "" and not Juice.Reduced() then
		children.Flash = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if frozenSuper then Color3.fromHex(SUPER.Glow) else Color3.fromHex(frozenBand.Color),
			BackgroundTransparency = frame:map(function(f: Frame)
				local strength = if frozenSuper or frozenBand.Id == "Perfect" then 1 else 0.5
				return 1 - (1 - SPIN.Flash.Transparency) * f.Flash * strength
			end),
			BorderSizePixel = 0,
			ZIndex = 1,
		})
	end

	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

return SpinRingView
