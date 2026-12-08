--!strict
-- The x2 button of dumbbell training (#52). The SERVER decides when there is an offer and whether a tap counts:
-- Event "TrainOffer"(id, lifetime) shows the circle, id 0 hides it; a tap sends Event "TrainBoostTap"(id). This
-- screen only draws the circle at a RANDOM free spot (Logic/HudLayout.BoostSpot: never under the menu, the stats,
-- the hotbar, STOP, the jump button or the thumbstick; nor on the "+N XP" popups, the LEVEL UP banner's rect or the
-- trainer's head, name and owner billboards) and hides it when its lifetime ends.
-- A tapping finger (AssetsIds/Ui.TapFinger) sits on the circle and taps gently; still with ReducedMotion. It is
-- look only: an ImageLabel inside the button, so the hit area stays the circle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local JuiceConfig = require(ReplicatedStorage.Shared.Config.Juice)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Screen = require(script.Parent._Screen)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)

local function play(name: string)
	if name ~= "" then
		soundController:PlaySFX(name)
	end
end

local e = React.createElement

local TAP_HALF = 0.4 -- s: press down, then back up = one tap every 0.8 s
local TAP_SCALE = 0.93 -- the finger shrinks 7% on the press
local TAP_DROP = 0.05 -- and moves down 5% of the circle
local FINGER_SPOT = UDim2.fromScale(0.86, 0.84)

type Offer = { Id: number, Lifetime: number, X: number, Y: number, Size: number }

local random = Random.new()

local function Circle(props: { Offer: Offer, OnTap: () -> () })
	local offer = props.Offer
	local scaleRef = React.useRef(nil :: UIScale?)
	local ringRef = React.useRef(nil :: Frame?)
	local fingerRef = React.useRef(nil :: ImageLabel?)
	local fingerScaleRef = React.useRef(nil :: UIScale?)
	local reduced = usePlayerAttribute(JuiceConfig.ReducedMotionAttribute) == true
	React.useEffect(function()
		local finger, fingerScale = fingerRef.current, fingerScaleRef.current
		if reduced or not finger or not fingerScale then
			return nil
		end
		local info = TweenInfo.new(TAP_HALF, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local tweens = {
			TweenService:Create(fingerScale, info, { Scale = TAP_SCALE }),
			TweenService:Create(finger, info, { Position = FINGER_SPOT + UDim2.fromScale(0, TAP_DROP) }),
		}
		for _, tween in tweens do
			tween:Play()
		end
		return function()
			for _, tween in tweens do
				tween:Cancel()
			end
			finger.Position = FINGER_SPOT
			fingerScale.Scale = 1
		end
	end, { offer.Id, reduced } :: { any })
	React.useEffect(function()
		local tweens = {}
		if scaleRef.current then
			scaleRef.current.Scale = 0.2
			table.insert(
				tweens,
				TweenService:Create(
					scaleRef.current,
					TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				)
			)
		end
		if ringRef.current then
			-- the ring closes in while the offer runs out
			table.insert(
				tweens,
				TweenService:Create(ringRef.current, TweenInfo.new(offer.Lifetime, Enum.EasingStyle.Linear), {
					Size = UDim2.fromScale(1, 1),
				})
			)
		end
		for _, tween in tweens do
			tween:Play()
		end
		return function()
			for _, tween in tweens do
				tween:Cancel()
			end
		end
	end, { offer.Id })
	local colour = Color3.fromHex(Config.Boost.Color)
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(offer.X + offer.Size / 2, offer.Y + offer.Size / 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(offer.Size, offer.Size),
		BackgroundColor3 = colour,
		ZIndex = 25,
		[React.Event.Activated] = props.OnTap,
	}, {
		Scale = e("UIScale", { ref = scaleRef }),
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", { Color = Theme.Colors.Gold.Outline, Thickness = math.max(3, offer.Size * 0.05) }),
		Gradient = e("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 190, 90)),
		}),
		Ring = e("Frame", {
			ref = ringRef,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1.45, 1.45),
			BackgroundTransparency = 1,
			ZIndex = 24,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = math.max(2, offer.Size * 0.035) }),
		}),
		Label = e(OutlinedText, {
			Text = "x" .. Config.Boost.Multiplier,
			Size = UDim2.fromScale(0.72, 0.52),
			Position = UDim2.fromScale(0.5, 0.4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			StrokeColor = Theme.Colors.Gold.Outline,
			ZIndex = 26,
		}),
		-- says what to do without a tutorial (judge round 1)
		Hint = e(OutlinedText, {
			Text = Config.Boost.Hint,
			Size = UDim2.fromScale(0.62, 0.24),
			Position = UDim2.fromScale(0.5, 0.77),
			AnchorPoint = Vector2.new(0.5, 0.5),
			StrokeColor = Theme.Colors.Gold.Outline,
			StrokeThickness = 2,
			ZIndex = 26,
		}),
		-- the finger pokes out of the lower right edge, pointing at the circle
		Finger = e("ImageLabel", {
			ref = fingerRef,
			Image = Ui.TapFinger,
			BackgroundTransparency = 1,
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = FINGER_SPOT,
			Size = UDim2.fromScale(0.5, 0.5),
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 27,
		}, {
			Scale = e("UIScale", { ref = fingerScaleRef }),
		}),
	})
end

local function BoostButton()
	local slots, scale = Hud.useSlots()
	local training = usePlayerAttribute("Training")
	local offer, setOffer = React.useState(nil :: Offer?)
	local layout = React.useRef({ Slots = slots, Scale = scale })
	layout.current = { Slots = slots, Scale = scale }

	React.useEffect(function()
		local connection: RBXScriptConnection? = nil
		local alive = true
		task.spawn(function()
			local remote = Net.Event("TrainOffer")
			if not alive then
				return
			end
			connection = remote.OnClientEvent:Connect(function(id: any, lifetime: any)
				if type(id) ~= "number" or id == 0 or type(lifetime) ~= "number" then
					setOffer(nil)
					return
				end
				local screen = Screen.Size()
				local size = Screen.BoostSize(layout.current.Scale)
				local avoid = {
					Screen.PopupArea(layout.current.Scale), -- never on top of the falling "+N XP"
					Screen.LevelUpArea(layout.current.Scale, layout.current.Slots), -- nor where a LEVEL UP banner shows
				}
				local rx, ry = random:NextNumber(), random:NextNumber()
				local function pick(rects: { HudLayout.Rect })
					return HudLayout.BoostSpot(layout.current.Slots, screen.X, screen.Y, size, rx, ry, rects)
				end
				-- also off the trainer's head + name and the owner billboards when the screen has room for it
				local names = Screen.NameAreas()
				local spot, found = pick(table.move(names, 1, #names, #avoid + 1, table.clone(avoid)))
				if #names > 0 and not found then
					spot = pick(avoid)
				end
				setOffer({ Id = id, Lifetime = lifetime, X = spot.X, Y = spot.Y, Size = size })
				play(Config.Sounds.OfferAppears)
				task.delay(lifetime, function()
					if alive then
						setOffer(function(current: Offer?)
							return if current and current.Id == id then nil else current
						end)
					end
				end)
			end)
		end)
		return function()
			alive = false
			if connection then
				connection:Disconnect()
			end
		end
	end, {})

	-- The boost sound plays when the SERVER says the boost runs, not on the tap.
	local boosted = usePlayerAttribute("TrainBoost") == true
	React.useEffect(function()
		if boosted then
			play(Config.Sounds.BoostStarts)
		end
	end, { boosted })

	if training ~= true or not offer then
		return nil
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		Circle = e(Circle, {
			Offer = offer,
			OnTap = function()
				Net.Event("TrainBoostTap"):FireServer(offer.Id)
				setOffer(nil)
			end,
		}),
	})
end

return BoostButton
