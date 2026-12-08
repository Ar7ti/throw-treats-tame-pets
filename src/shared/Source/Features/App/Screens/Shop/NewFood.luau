--!strict
-- NEW FOOD! card:
-- the first time the player's cash covers the lowest treat they do not own the server sends Event "TreatOffer"
-- (treatId) once per treat, ever (Services/Shop/TreatNotice). A small card slides down at the top centre
-- (Logic/HudLayout slot Banner, shared with NEW EQUIPMENT through Shop/_BannerLock: one at a time): a pink header
-- "NEW FOOD!" with the X, the food's turning 3D model (Shop/_FoodIcon), "YOU CAN NOW BUY", its name, price and luck,
-- a green BUY button and a timer bar; it hides by itself after Config/Treats.Banner.Seconds. BUY asks the server
-- (Function "BuyTreatBanner": only the announced treat, from anywhere; it is then equipped). It waits while the
-- player trains, throws, runs the tutorial, or has an overlay / window open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local IconButton = require(Common.IconButton)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Treats = require(ReplicatedStorage.Shared.Config.Treats)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local TreatOrder = require(ReplicatedStorage.Shared.Logic.TreatOrder)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)
local FoodIcon = require(script.Parent._FoodIcon)
local ShopState = require(script.Parent._State)
local BannerLock = require(script.Parent._BannerLock)

local e = React.createElement

local SETTINGS = Treats.Banner
local HEADER = 0.27 -- of the card's height
local BUTTON = 0.34

type Offer = { Id: number, TreatId: string }

-- A thin bar that runs out over the card's life.
local function Timer(props: { Seconds: number })
	local ref = React.useRef(nil :: Frame?)
	React.useEffect(function()
		local bar = ref.current
		if not bar then
			return
		end
		local tween = TweenService:Create(
			bar,
			TweenInfo.new(props.Seconds, Enum.EasingStyle.Linear),
			{ Size = UDim2.fromScale(0, 1) }
		)
		tween:Play()
		return function()
			tween:Cancel()
		end
	end, {})
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -5),
		Size = UDim2.new(1, -28, 0, 4),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		Fill = e("Frame", {
			ref = ref,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex(SETTINGS.TimerColor),
			BorderSizePixel = 0,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
	})
end

local function Card(props: { Offer: Offer, Rect: any, OnClose: () -> () })
	local rect = props.Rect
	local treat = Treats.ById[props.Offer.TreatId]
	local ownedTreats = useDataValue({ "OwnedTreats" })
	local state, setState = React.useState("Offer") -- "Offer" | "Busy" | "Bought"
	local slideRef = React.useRef(nil :: Frame?)

	React.useEffect(function()
		local frame = slideRef.current
		if not frame then
			return
		end
		frame.Position = UDim2.fromOffset(rect.X, -rect.H - 10)
		local tween = TweenService:Create(
			frame,
			TweenInfo.new(SETTINGS.SlideSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.fromOffset(rect.X, rect.Y) }
		)
		tween:Play()
		if SETTINGS.Sound ~= "" then
			soundController:PlaySFX(SETTINGS.Sound)
		end
		return function()
			tween:Cancel()
		end
	end, {})

	-- hides by itself; a purchase (here or at the stall) shows YUMMY! for a moment first
	local owned = treat ~= nil and type(ownedTreats) == "table" and TreatOrder.Owns(ownedTreats, treat.Id)
	React.useEffect(function()
		local seconds = if owned then SETTINGS.BoughtSeconds else SETTINGS.Seconds
		local alive = true
		task.delay(seconds, function()
			if alive then
				props.OnClose()
			end
		end)
		return function()
			alive = false
		end
	end, { owned })

	if not treat then
		return nil
	end
	local rarity = Rarities.ById[treat.Rarity]
	local headerH = rect.H * HEADER
	local bodyH = rect.H - headerH
	local pad = math.max(6, rect.H * 0.05)
	local iconSide = bodyH - pad * 2 - 4
	local textX = pad * 2 + iconSide
	local textW = rect.W - textX - pad
	local buttonH = math.max(rect.H * BUTTON, 44)
	local buttonW = math.min(textW * 0.46, buttonH * 3.1)
	local bought = owned or state == "Bought"
	local top = Color3.fromHex(Treats.Shop.HeaderTop)
	local bottom = Color3.fromHex(Treats.Shop.HeaderBottom)
	return e("Frame", {
		ref = slideRef,
		Position = UDim2.fromOffset(rect.X, rect.Y),
		Size = UDim2.fromOffset(rect.W, rect.H),
		BackgroundColor3 = Theme.Panel.Outline,
		BorderSizePixel = 0,
		ZIndex = 25,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, math.max(10, rect.H * 0.1)) }),
		Outline = e("UIStroke", { Color = Theme.Panel.Outline, Thickness = math.max(3, rect.H * 0.022) }),
		Header = e("Frame", {
			Size = UDim2.new(1, 0, 0, headerH),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, math.max(10, rect.H * 0.1)) }),
			Gradient = e("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) }),
			Foot = e("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, 0.4),
				BackgroundColor3 = bottom,
				BorderSizePixel = 0,
			}),
			Title = e(OutlinedText, {
				Text = SETTINGS.Title,
				Size = UDim2.new(1, -headerH * 1.5 - pad, 0.72, 0),
				Position = UDim2.new(0, pad * 1.6, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 3,
				ZIndex = 2,
			}),
			Close = e(IconButton, {
				Icon = "Close",
				Size = UDim2.fromOffset(math.max(headerH * 0.9, 44), math.max(headerH * 0.9, 44)),
				Position = UDim2.new(1, -pad * 0.6, 0, pad * 0.3),
				AnchorPoint = Vector2.new(1, 0),
				OnClick = props.OnClose,
			}),
		}),
		Icon = e("Frame", {
			Position = UDim2.fromOffset(pad, headerH + pad),
			Size = UDim2.fromOffset(iconSide, iconSide),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.16, 0) }),
			Gradient = e("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Theme.Colors.Ice.Top, Theme.Colors.Ice.Bottom),
			}),
			Rim = rarity and e("UIStroke", { Color = Color3.fromHex(rarity.Color), Thickness = 2.5 }),
			Picture = e(FoodIcon, {
				TreatId = treat.Id,
				Size = UDim2.fromScale(0.94, 0.94),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
			}),
		}),
		Line = e(OutlinedText, {
			Text = SETTINGS.Line,
			Color = Theme.TextMuted,
			Size = UDim2.fromOffset(textW, bodyH * 0.17),
			Position = UDim2.fromOffset(textX, headerH + pad * 0.7),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2,
		}),
		TreatName = e(OutlinedText, {
			Text = string.upper(treat.Name),
			Color = if rarity then Color3.fromHex(rarity.Color) else nil,
			Size = UDim2.fromOffset(textW, bodyH * 0.3),
			Position = UDim2.fromOffset(textX, headerH + pad * 0.7 + bodyH * 0.17),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 3,
		}),
		Price = e(OutlinedText, {
			Text = Format.Cash(treat.Price),
			Color = Color3.fromHex(SETTINGS.PriceColor),
			Size = UDim2.fromOffset((textW - buttonW - pad) * 0.48, bodyH * 0.2),
			Position = UDim2.new(0, textX, 1, -pad * 1.6 - buttonH / 2),
			AnchorPoint = Vector2.new(0, 0.5),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2.5,
		}),
		Gain = e(OutlinedText, {
			Text = `LUCK x{treat.Luck}`,
			Color = Color3.fromHex(SETTINGS.GainColor),
			Size = UDim2.fromOffset((textW - buttonW - pad) * 0.5, bodyH * 0.17),
			Position = UDim2.new(0, textX + (textW - buttonW - pad) * 0.5, 1, -pad * 1.6 - buttonH / 2),
			AnchorPoint = Vector2.new(0, 0.5),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2.5,
		}),
		Buy = e(GameButton, {
			Colors = if bought then Theme.Colors.Gold else Theme.Colors.Green,
			Size = UDim2.fromOffset(buttonW, buttonH),
			Position = UDim2.new(1, -pad, 1, -pad * 1.6),
			AnchorPoint = Vector2.new(1, 1),
			CornerRadius = UDim.new(0.28, 0),
			OnClick = function()
				if state ~= "Offer" or bought then
					return
				end
				setState("Busy")
				task.spawn(function()
					local ok, sold = pcall(function()
						return Net.Function("BuyTreatBanner"):InvokeServer(treat.Id)
					end)
					-- not enough money any more: the server already said so in a toast; the card stays until it times out
					setState(if ok and sold == true then "Bought" else "Offer")
				end)
			end,
		}, {
			Label = e(OutlinedText, {
				Text = if bought then SETTINGS.Bought else SETTINGS.Button,
				Size = UDim2.fromScale(0.88, 0.66),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeThickness = 3,
			}),
		}),
		Timer = not bought and e(Timer, { Seconds = SETTINGS.Seconds }),
	})
end

local function NewFood()
	local slots = Hud.useSlots()
	local phase = Hud.useThrowPhase()
	local training = usePlayerAttribute("Training") == true
	local tutorialStep = usePlayerAttribute("TutorialStep")
	local tutorial = type(tutorialStep) == "string" and tutorialStep ~= ""
	local overlay = Hud.useOverlay()
	local window = ShopState.useCurrent() ~= nil
	local offer, setOffer = React.useState(nil :: Offer?)
	local nextId = React.useRef(0)

	React.useEffect(function()
		local alive = true
		local connection: RBXScriptConnection? = nil
		task.spawn(function()
			local remote = Net.Event("TreatOffer")
			if not alive then
				return
			end
			connection = remote.OnClientEvent:Connect(function(treatId: any)
				if type(treatId) == "string" and Treats.ById[treatId] then
					nextId.current += 1
					setOffer({ Id = nextId.current, TreatId = treatId }) -- a newer offer replaces the one waiting
				end
			end)
		end)
		return function()
			alive = false
			if connection then
				connection:Disconnect()
			end
		end
	end, {})

	-- an offer bought at the stall before it could show (the tutorial's Buy step) is dropped, never shown as YUMMY!
	local ownedTreats = useDataValue({ "OwnedTreats" })
	local shown = React.useRef(0)
	local stale = offer ~= nil
		and shown.current ~= offer.Id
		and type(ownedTreats) == "table"
		and TreatOrder.Owns(ownedTreats, offer.TreatId)
	React.useEffect(function()
		if stale then
			setOffer(nil)
		end
	end, { stale })

	local free = not (training or tutorial or overlay or window or phase ~= "Idle")
	local mine = BannerLock.use("Food", offer ~= nil and free and not stale)
	if not offer or not mine or not free or stale then
		return nil
	end
	local id = offer.Id
	shown.current = id
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 25 }, {
		["Card" .. id] = e(Card, {
			Offer = offer,
			Rect = slots.Banner,
			OnClose = function()
				setOffer(function(current: Offer?)
					return if current and current.Id == id then nil else current
				end)
			end,
		}),
	})
end

return NewFood
