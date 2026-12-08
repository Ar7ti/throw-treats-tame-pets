--!strict
-- NEW EQUIPMENT! banner (#75, owner reference 2026-11-24): the first time the player's cash covers the next
-- dumbbell tier the server sends Event "DumbbellOffer"(tierIndex) (Services/Training/DumbbellNotice, once per tier,
-- ever). A small banner slides down at the top centre (Logic/HudLayout slot Banner): a blue header "NEW EQUIPMENT!"
-- with the red X, a 3D picture of the dumbbell, "YOU CAN NOW BUY", the tier's name, its price and XP per rep, a
-- green UPGRADE button and a thin timer bar; it hides by itself after Config/Dumbbells.Banner.Seconds. It is a
-- notification, not a menu: no window state, nothing else closes. UPGRADE asks the server (Function
-- "BuyDumbbells", the same sale as the hold-E prompt on the circle); the answer is shown on the button.
-- It waits while the player trains or throws (the HUD belongs to those) and shows as soon as they are done.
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
local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local DumbbellLogic = require(ReplicatedStorage.Shared.Logic.Dumbbells)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)
local DumbbellIcon = require(script.Parent._DumbbellIcon)
local ShopState = require(script.Parent.Parent.Shop._State)
local BannerLock = require(script.Parent.Parent.Shop._BannerLock)

local e = React.createElement

local SETTINGS = Config.Banner
local HEADER = 0.27 -- of the banner's height
local BUTTON = 0.34

type Offer = { Id: number, Tier: number }

-- A thin bar that runs out over the banner's life.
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

local function Banner(props: { Offer: Offer, Rect: any, OnClose: () -> () })
	local rect = props.Rect
	local tier = Config.Tiers[props.Offer.Tier]
	local saved = useDataValue({ "DumbbellTier" })
	local power = useDataValue({ "Power" })
	local state, setState = React.useState("Offer") -- "Offer" | "Busy" | "Bought"
	local slideRef = React.useRef(nil :: Frame?)
	local _, ownedIndex = Config.Get(saved)

	-- slides down from above the screen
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

	-- hides by itself; a purchase (from here or on the circle) shows UPGRADED! for a moment first
	local owned = ownedIndex >= props.Offer.Tier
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

	if not tier then
		return nil
	end
	local headerH = rect.H * HEADER
	local bodyH = rect.H - headerH
	local pad = math.max(6, rect.H * 0.05)
	local iconSide = bodyH - pad * 2 - 4
	local textX = pad * 2 + iconSide
	local textW = rect.W - textX - pad
	local buttonH = math.max(rect.H * BUTTON, 44)
	local buttonW = math.min(textW * 0.46, buttonH * 3.1)
	local bought = owned or state == "Bought"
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
			Gradient = e("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Theme.Colors.Blue.Top, Theme.Colors.Blue.Bottom),
			}),
			-- squares off the header's bottom corners
			Foot = e("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, 0.4),
				BackgroundColor3 = Theme.Colors.Blue.Bottom,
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
				-- a 44 px target on phones even though the header is lower than that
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
			Picture = e(DumbbellIcon, {
				Tier = props.Offer.Tier,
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
		TierName = e(OutlinedText, {
			Text = string.upper(tier.Name),
			Size = UDim2.fromOffset(textW, bodyH * 0.3),
			Position = UDim2.fromOffset(textX, headerH + pad * 0.7 + bodyH * 0.17),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 3,
		}),
		Price = e(OutlinedText, {
			Text = Format.Cash(tier.Price),
			Color = Color3.fromHex(SETTINGS.PriceColor),
			Size = UDim2.fromOffset((textW - buttonW - pad) * 0.4, bodyH * 0.2),
			Position = UDim2.new(0, textX, 1, -pad * 1.6 - buttonH / 2),
			AnchorPoint = Vector2.new(0, 0.5),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2.5,
		}),
		Gain = e(OutlinedText, {
			Text = `+{Format.Xp(Config.Xp(DumbbellLogic.PerRep(props.Offer.Tier, power)))} XP / rep`,
			Color = Color3.fromHex(SETTINGS.GainColor),
			Size = UDim2.fromOffset((textW - buttonW - pad) * 0.58, bodyH * 0.17),
			Position = UDim2.new(0, textX + (textW - buttonW - pad) * 0.42, 1, -pad * 1.6 - buttonH / 2),
			AnchorPoint = Vector2.new(0, 0.5),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2.5,
		}),
		Upgrade = e(GameButton, {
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
						return Net.Function("BuyDumbbells"):InvokeServer(props.Offer.Tier)
					end)
					-- not enough money: the server already said so in a toast; the offer stays until it times out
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

local function NewEquipment()
	local slots = Hud.useSlots()
	local phase = Hud.useThrowPhase()
	local training = usePlayerAttribute("Training") == true
	-- first-time tutorial (2026-11-27): the banner waits while it runs (it took the tutorial card's place)
	local tutorialStep = usePlayerAttribute("TutorialStep")
	local tutorial = type(tutorialStep) == "string" and tutorialStep ~= ""
	local overlay = Hud.useOverlay()
	-- the dumbbell rack shows the same offer; release fix 2026-11-26: the banner waits while ANY window
	-- (Shop/_State: shops, Index, Settings, Inventory, the rack...) is open, so it never draws behind or over one
	local window = ShopState.useCurrent() ~= nil
	local offer, setOffer = React.useState(nil :: Offer?)
	local nextId = React.useRef(0)

	React.useEffect(function()
		local alive = true
		local connection: RBXScriptConnection? = nil
		task.spawn(function()
			local remote = Net.Event("DumbbellOffer")
			if not alive then
				return
			end
			connection = remote.OnClientEvent:Connect(function(tier: any)
				if type(tier) == "number" and Config.Tiers[tier] then
					nextId.current += 1
					setOffer({ Id = nextId.current, Tier = tier }) -- a newer offer replaces the one on screen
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

	-- the HUD belongs to the training and to the throw while they run, and to an overlay ("While you were away",
	-- the egg opening, My Animals) and to any open window: the banner waits for them to end and never draws over them
	-- one top banner at a time: NEW FOOD! (Screens/Shop/NewFood) shares the slot (Shop/_BannerLock)
	local mine =
		BannerLock.use("Equipment", offer ~= nil and not (training or tutorial or overlay or window or phase ~= "Idle"))
	if not offer or not mine or training or tutorial or overlay or window or phase ~= "Idle" then
		return nil
	end
	local id = offer.Id
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 25 }, {
		["Banner" .. id] = e(Banner, {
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

return NewEquipment
