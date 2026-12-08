--!strict
-- ZONE COMPLETE banner (2026-11-27, Config/ZoneComplete.Look.Banner): a gold card in the HudLayout Banner slot, from the
-- server's Event "ZoneComplete" (queued in Index/_ZoneStore):
-- Found = the 8th pet of a zone was just found: "ZONE COMPLETE! <Zone>: all 8 pets found! Claim your bonus in the
-- Index"; waits until no window / overlay is up (never over the throw reveal or a window; hidden if one opens)
-- Claimed = the reward was paid: "ZONE BONUS! $X + Cash Potion (+ 5% income)"; shows at once (replacing a Found
-- banner), mid-screen over the Index window
-- Sound + a gold confetti burst (none under ReducedMotion); hides after Banner.Seconds, a tap closes it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local ShopState = require(script.Parent.Parent.Shop._State)
local Store = require(script.Parent._ZoneStore)
local Config = require(ReplicatedStorage.Shared.Config.ZoneComplete)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local ZoneLogic = require(ReplicatedStorage.Shared.Logic.ZoneComplete)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)

local e = React.createElement
local Look = Config.Look
local Banner = Look.Banner
local Style = Theme.Style
local CONFETTI = 10 -- pieces per burst (bounded)

local function ZoneCompleteBanner()
	local slots = Hud.useSlots()
	local overlay = Hud.useOverlay()
	local window = ShopState.useCurrent()
	local head, setHead = React.useState(Store.Peek())
	local showing, setShowing = React.useState(nil :: Store.Moment?)
	local scaleRef = React.useRef(nil :: UIScale?)
	local burstRef = React.useRef(nil :: Frame?)

	React.useEffect(function()
		setHead(Store.Peek())
		return Store.Subscribe(function()
			setHead(Store.Peek())
		end)
	end, {})

	-- take the oldest moment when it may show
	React.useEffect(function()
		-- a claim replaces a "found" banner still up; otherwise one at a time
		if not head or (showing and not (head.Kind == "Claimed" and showing.Kind == "Found")) then
			return
		end
		if head.Kind == "Found" and (overlay or window) then
			return
		end
		Store.Pop()
		setShowing(head)
		Juice.Sound(Banner.Sound)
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
		-- gold confetti: a few squares fly out of the card and fade (destroyed after)
		local burst = burstRef.current
		if burst and not Juice.Reduced() then
			for i = 1, CONFETTI do
				local piece = Instance.new("Frame")
				piece.Size = UDim2.fromOffset(12, 12)
				piece.AnchorPoint = Vector2.new(0.5, 0.5)
				piece.Position = UDim2.fromScale(0.5, 0.5)
				piece.Rotation = i * 37
				piece.BorderSizePixel = 0
				piece.BackgroundColor3 = if i % 2 == 0 then Color3.fromHex(Look.Gold) else Color3.fromHex(Look.Gold2)
				piece.ZIndex = 62
				piece.Parent = burst
				local angle = (i / CONFETTI) * math.pi * 2
				TweenService:Create(piece, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = UDim2.new(0.5, math.cos(angle) * 260, 0.5, math.sin(angle) * 110),
					Rotation = piece.Rotation + 180,
					BackgroundTransparency = 1,
				}):Play()
				task.delay(1, function()
					piece:Destroy()
				end)
			end
		end
		return
	end, { head, showing, overlay, window } :: { any })

	React.useEffect(function()
		if not showing then
			return
		end
		local thread = task.delay(Banner.Seconds, function()
			setShowing(nil)
		end)
		return function()
			task.cancel(thread)
		end
	end, { showing })

	local slot = slots.Banner
	local h = math.min(slot.H, math.max(Banner.H * slot.W / Banner.W, 96))
	local icon = (Ui :: any).ZoneComplete or ""
	local zone = showing and Zones.List[showing.Zone]
	local title, text = "", ""
	if showing then
		if showing.Kind == "Found" then
			title = Banner.FoundTitle
			text = string.format(Banner.FoundText, if zone then zone.Name else "")
		else
			title = Banner.ClaimedTitle
			text = string.format(Banner.ClaimedText, ZoneLogic.RewardText(showing.Zone))
				.. if showing.Bonus > 0
					then string.format(Banner.ClaimedTotal, ZoneLogic.Percent(showing.Bonus))
					else ""
		end
	end
	local textX = if icon ~= "" then h else h * 0.15
	-- under the Banner slot, so it never covers the NEW EQUIPMENT / LUCKY HOUR banners there (the slot itself when
	-- that would reach the hotbar); over a window (the claim in the Index) mid-screen, clear of its title bar
	local y = slot.Y + slot.H + 8
	if window then
		y = math.floor(slots.Screen.H * 0.42 - h / 2)
	elseif y + h > slots.Hotbar.Y - 8 then
		y = slot.Y
	end
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(slot.X, y),
		Size = UDim2.fromOffset(slot.W, h),
		BackgroundColor3 = Style.Card.Face,
		BackgroundTransparency = Style.Card.FaceTransparency,
		-- a "found" banner never draws over a window (it showed before the window opened)
		Visible = showing ~= nil and (showing.Kind == "Claimed" or not window),
		ZIndex = 60,
		[React.Event.Activated] = function()
			setShowing(nil)
		end,
	}, {
		Corner = e("UICorner", { CornerRadius = Style.Corner.Card }),
		Stroke = e("UIStroke", {
			Color = Color3.fromHex(Look.Gold),
			Thickness = Style.Stroke.Card * 1.8,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Scale = e("UIScale", { ref = scaleRef }),
		Burst = e("Frame", { ref = burstRef, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 62 }),
		Icon = icon ~= "" and e("ImageLabel", {
			Image = icon,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, h * 0.08, 0.5, 0),
			Size = UDim2.fromOffset(h * 0.9, h * 0.9),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 61,
		}) or nil,
		ZoneBannerTitle = e(OutlinedText, {
			Text = title,
			Color = Color3.fromHex(Look.Gold),
			Position = UDim2.new(0, textX, 0.06, 0),
			Size = UDim2.new(1, -(textX + h * 0.15), 0.5, 0),
			ZIndex = 61,
		}),
		ZoneBannerText = e(OutlinedText, {
			Text = text,
			Position = UDim2.new(0, textX, 0.58, 0),
			Size = UDim2.new(1, -(textX + h * 0.15), 0.32, 0),
			StrokeThickness = Style.Stroke.TextSmall,
			ZIndex = 61,
		}),
	})
end

return ZoneCompleteBanner
