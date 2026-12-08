--!strict
-- "LUCKY HOUR!" banner: once per lucky hour, when the server's
-- workspace LuckyHourMultiplier goes above x1 (also for an hour already running when the player joins, or that began
-- during a throw: the HUD shows it as soon as it is back), a top-centre card (HudLayout slot Banner) with the
-- Lucky Hour icon (AssetsIds/Ui.LuckyHour; "" = no picture), the title and "x2 pet luck for everyone for 1 hour" +
-- the real time left, and the EventStart sound. Hides after Banner.Seconds; a tap closes it. ReducedMotion: no grow.
-- Waits while a window or an overlay is open (it never covers a window).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local ShopState = require(script.Parent.Parent.Shop._State)
local Config = require(ReplicatedStorage.Shared.Config.Events)
local LuckyHour = require(ReplicatedStorage.Shared.Logic.LuckyHour)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)

local e = React.createElement
local Look = Config.LuckyHour
local Style = Theme.Style

local announced = 0 -- LuckyHourStartsAt of the last hour announced (module state: survives the cutscene remount)

local function useWorkspace(name: string): any
	local value, setValue = React.useState(workspace:GetAttribute(name))
	React.useEffect(function()
		setValue(workspace:GetAttribute(name))
		local connection = workspace:GetAttributeChangedSignal(name):Connect(function()
			setValue(workspace:GetAttribute(name))
		end)
		return function()
			connection:Disconnect()
		end
	end, { name })
	return value
end

local function LuckyHourBanner()
	local slots = Hud.useSlots()
	local overlay = Hud.useOverlay()
	local window = ShopState.useCurrent()
	local multiplier = tonumber(useWorkspace("LuckyHourMultiplier")) or 1
	local startsAt = tonumber(useWorkspace("LuckyHourStartsAt")) or 0
	local endsAt = tonumber(useWorkspace("LuckyHourEndsAt")) or 0
	local showing, setShowing = React.useState(false)
	local scaleRef = React.useRef(nil :: UIScale?)

	local due = multiplier > 1 and startsAt ~= announced and workspace:GetServerTimeNow() < endsAt
	React.useEffect(function()
		if not due or overlay or window then
			return
		end
		announced = startsAt
		setShowing(true)
		Juice.Sound(Look.Banner.Sound)
		local scale = scaleRef.current
		if scale then
			if Juice.Reduced() then
				scale.Scale = 1
			else
				scale.Scale = 0.6
				TweenService:Create(
					scale,
					TweenInfo.new(Style.Tween.Normal, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				):Play()
			end
		end
		return
	end, { due, overlay, window } :: { any })

	React.useEffect(function()
		if not showing then
			return
		end
		local thread = task.delay(Look.Banner.Seconds, function()
			setShowing(false)
		end)
		return function()
			task.cancel(thread)
		end
	end, { showing })

	local slot = slots.Banner
	local h = math.min(slot.H, math.max(Look.Banner.H * slot.W / Look.Banner.W, 96))
	local icon = (Ui :: any)[Look.Icon] or ""
	local left = LuckyHour.Clock(endsAt - workspace:GetServerTimeNow())
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(slot.X, slot.Y),
		Size = UDim2.fromOffset(slot.W, h),
		BackgroundColor3 = Style.Card.Face,
		BackgroundTransparency = Style.Card.FaceTransparency,
		Visible = showing and not window and not overlay,
		ZIndex = 25,
		[React.Event.Activated] = function()
			setShowing(false)
		end,
	}, {
		Corner = e("UICorner", { CornerRadius = Style.Corner.Card }),
		Stroke = e("UIStroke", {
			Color = Color3.fromHex(Look.Color),
			Thickness = Style.Stroke.Card * 1.6,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Scale = e("UIScale", { ref = scaleRef }),
		Icon = icon ~= "" and e("ImageLabel", {
			Image = icon,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, h * 0.08, 0.5, 0),
			Size = UDim2.fromOffset(h * 0.9, h * 0.9),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 26,
		}) or nil,
		Title = e(OutlinedText, {
			Text = Look.Banner.Title,
			Color = Color3.fromHex(Look.Color),
			Position = UDim2.new(0, if icon ~= "" then h else h * 0.15, 0.06, 0),
			Size = UDim2.new(1, -(if icon ~= "" then h * 1.1 else h * 0.3), 0.5, 0),
			ZIndex = 26,
		}),
		Text = e(OutlinedText, {
			Text = `{Look.Banner.Text}  ({left} left)`,
			Position = UDim2.new(0, if icon ~= "" then h else h * 0.15, 0.58, 0),
			Size = UDim2.new(1, -(if icon ~= "" then h * 1.1 else h * 0.3), 0.32, 0),
			StrokeThickness = Style.Stroke.TextSmall,
			ZIndex = 26,
		}),
	})
end

return LuckyHourBanner
