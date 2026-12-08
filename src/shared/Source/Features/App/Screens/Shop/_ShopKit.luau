--!strict
-- Pieces of the animated shop and the Pet Index: a header window (gradient title bar,
-- title left, X right), the window clock (one Heartbeat binding while the window is mounted: every motion maps it),
-- rotating rays, a shine sweep for buy buttons, the price button, the GIFT button and a section title pill.
-- Sizes are 1080p reference px under the window's UIScale; MinButton keeps every tap target >= 44 screen px.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local IconButton = require(Common.IconButton)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local UiScale = require(Common.UiScale)
local useUiScale = require(Common.useUiScale)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local ShopConfig = require(ReplicatedStorage.Shared.Config.Shop)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.Shop)
local State = require(script.Parent._State)

local e = React.createElement

local ShopKit = {}

-- Seconds since the component mounted, as a binding (no re-render). The connection ends on unmount (bounded).
function ShopKit.useClock(): any
	local clock, setClock = React.useBinding(0)
	React.useEffect(function()
		local started = os.clock()
		local connection = RunService.Heartbeat:Connect(function()
			setClock(os.clock() - started)
		end)
		return function()
			connection:Disconnect()
		end
	end, {})
	return clock
end

-- The motion curves at the clock (Logic/Shop.Motion), ReducedMotion read once per window.
function ShopKit.motion(clock: any, reduced: boolean, field: string, delay: number?): any
	return clock:map(function(t: number)
		return (ShopLogic.Motion(t + (delay or 0), reduced) :: any)[field]
	end)
end

function ShopKit.color(hex: string): Color3
	return Color3.fromHex(hex)
end

-- Rays behind featured art: RayCount thin wedges turning around the centre.
function ShopKit.Rays(
	props: { Clock: any, Reduced: boolean, Color: Color3, Size: UDim2, Position: UDim2?, ZIndex: number? }
)
	local m = ShopConfig.Motion
	local rays: { [string]: any } = {}
	-- A GuiObject turns around its own centre: each ray is a bar across the whole disc (two opposite rays), bright at
	-- the rim and fading out towards the centre.
	local bars = math.max(1, m.RayCount // 2)
	for i = 1, bars do
		rays["Ray" .. i] = e("Frame", {
			Size = UDim2.fromScale(0.11, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = (i - 1) * 180 / bars,
			BackgroundColor3 = props.Color,
			BorderSizePixel = 0,
			ZIndex = props.ZIndex,
		}, {
			Fade = e("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.12, 0.45),
					NumberSequenceKeypoint.new(0.5, 1),
					NumberSequenceKeypoint.new(0.88, 0.45),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	return e("Frame", {
		Size = props.Size,
		Position = props.Position or UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex,
		Rotation = if props.Reduced
			then 0
			else props.Clock:map(function(t: number)
				return (t * m.RaysDegreesPerSecond) % 360
			end),
	}, {
		Aspect = e("UIAspectRatioConstraint", { AspectRatio = 1 }),
		Rays = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, rays),
	})
end

-- A white band sweeping across its parent every Motion.ShineEverySeconds (put it inside a button face).
function ShopKit.Shine(props: { Clock: any, Reduced: boolean, Delay: number?, Corner: UDim? })
	if props.Reduced then
		return nil
	end
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, {
		Corner = e("UICorner", { CornerRadius = props.Corner or UDim.new(0, 16) }),
		Band = e("UIGradient", {
			Rotation = 20,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.42, 1),
				NumberSequenceKeypoint.new(0.5, 0.2),
				NumberSequenceKeypoint.new(0.58, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = ShopKit.motion(props.Clock, false, "Shine", props.Delay):map(function(shine: number)
				return Vector2.new(if shine < 0 then -2 else shine * 2 - 1, 0)
			end),
		}),
	})
end

export type PriceProps = {
	Text: string,
	Caption: string?, -- small text over the button ("Buy x3")
	Soon: boolean?,
	Owned: boolean?,
	Done: string?, -- grey and inert with this text instead of the price ("MAX")
	Colors: Theme.ColorSet?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Clock: any,
	Reduced: boolean,
	Delay: number?,
	OnClick: () -> (),
}

-- Chunky green price button with the shine sweep; OWNED draws grey and inert. `Soon` (id 0, ) keeps
-- the normal look and price, the tap just does nothing.
function ShopKit.Price(props: PriceProps)
	local inert = props.Owned or props.Done ~= nil
	local colors = if inert then Theme.Colors.Gray else props.Colors or Theme.Colors.Green
	return e(GameButton, {
		Colors = colors,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		OnClick = if props.Soon or props.Done then function() end else props.OnClick,
	}, {
		Shine = not inert and e(ShopKit.Shine, { Clock = props.Clock, Reduced = props.Reduced, Delay = props.Delay }),
		Caption = props.Caption and e(OutlinedText, {
			Text = props.Caption,
			Size = UDim2.fromScale(0.9, 0.3),
			Position = UDim2.fromScale(0.05, 0.04),
			StrokeColor = colors.TextStroke,
			ZIndex = 7,
		}),
		Label = e(OutlinedText, {
			Text = if props.Done then props.Done elseif props.Owned then "OWNED" else props.Text,
			Size = if props.Caption then UDim2.fromScale(0.86, 0.5) else UDim2.fromScale(0.86, 0.62),
			Position = if props.Caption then UDim2.fromScale(0.5, 0.66) else UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			StrokeColor = colors.TextStroke,
			ZIndex = 7,
		}),
	})
end

-- Robux price text.
function ShopKit.Robux(amount: number): string
	return `R$ {amount}`
end

local GOLD = Color3.fromRGB(255, 214, 64)
local OUTLINE = Color3.fromRGB(28, 22, 48)

local function giftPiece(
	props: { Size: UDim2, Position: UDim2, Color: Color3, Rotation: number?, Corner: UDim?, Z: number }
)
	return e("Frame", {
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = props.Rotation,
		BackgroundColor3 = props.Color,
		ZIndex = props.Z,
	}, {
		Corner = e("UICorner", { CornerRadius = props.Corner or UDim.new(0.18, 0) }),
		Stroke = e("UIStroke", { Color = OUTLINE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
end

-- A drawn present (box, lid, ribbon, a two-loop bow), square, inside its parent. Flat UI shapes, no image.
function ShopKit.GiftBox(props: { Size: UDim2, Position: UDim2?, AnchorPoint: Vector2?, ZIndex: number? })
	local z = props.ZIndex or 7
	local red, lid = Color3.fromRGB(240, 60, 84), Color3.fromRGB(210, 36, 64)
	return e("Frame", {
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		ZIndex = z,
	}, {
		Aspect = e("UIAspectRatioConstraint", { AspectRatio = 1 }),
		LoopL = giftPiece({
			Size = UDim2.fromScale(0.34, 0.22),
			Position = UDim2.fromScale(0.34, 0.2),
			Rotation = 28,
			Color = GOLD,
			Corner = UDim.new(0.5, 0),
			Z = z,
		}),
		LoopR = giftPiece({
			Size = UDim2.fromScale(0.34, 0.22),
			Position = UDim2.fromScale(0.66, 0.2),
			Rotation = -28,
			Color = GOLD,
			Corner = UDim.new(0.5, 0),
			Z = z,
		}),
		Box = giftPiece({
			Size = UDim2.fromScale(0.72, 0.5),
			Position = UDim2.fromScale(0.5, 0.7),
			Color = red,
			Corner = UDim.new(0.1, 0),
			Z = z + 1,
		}),
		Lid = giftPiece({
			Size = UDim2.fromScale(0.86, 0.2),
			Position = UDim2.fromScale(0.5, 0.42),
			Color = lid,
			Corner = UDim.new(0.2, 0),
			Z = z + 2,
		}),
		RibbonBox = giftPiece({
			Size = UDim2.fromScale(0.16, 0.5),
			Position = UDim2.fromScale(0.5, 0.7),
			Color = GOLD,
			Corner = UDim.new(0, 0),
			Z = z + 3,
		}),
		RibbonLid = giftPiece({
			Size = UDim2.fromScale(0.18, 0.2),
			Position = UDim2.fromScale(0.5, 0.42),
			Color = GOLD,
			Corner = UDim.new(0, 0),
			Z = z + 3,
		}),
		Knot = giftPiece({
			Size = UDim2.fromScale(0.2, 0.17),
			Position = UDim2.fromScale(0.5, 0.29),
			Color = GOLD,
			Corner = UDim.new(0.5, 0),
			Z = z + 4,
		}),
	})
end

-- The small blue GIFT button next to a price (opens the gift picker for that key).
function ShopKit.Gift(
	props: { Key: string, Size: UDim2, Position: UDim2?, AnchorPoint: Vector2?, LayoutOrder: number? }
)
	return e(GameButton, {
		Colors = Theme.Colors.Blue,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		OnClick = function()
			if not ShopKit.GiftInert(props.Key) then
				ShopKit.OpenGift(props.Key)
			end
		end,
	}, {
		Box = e(ShopKit.GiftBox, {
			Size = UDim2.fromScale(0.56, 0.56),
			Position = UDim2.fromScale(0.5, 0.33),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 7,
		}),
		Label = e(OutlinedText, {
			Text = "GIFT",
			Size = UDim2.fromScale(0.96, 0.33), -- >= 12 screen px on a 44 px phone button
			Position = UDim2.fromScale(0.02, 0.62),
			StrokeColor = Theme.Colors.Blue.TextStroke,
			ZIndex = 12,
		}),
	})
end

-- The title-bar GIFT! button (shop_01): a present + "GIFT!" on a pink button, opens the gift menu.
function ShopKit.TitleGift(props: { Size: UDim2, OnClick: () -> () })
	return e(GameButton, {
		Colors = Theme.Colors.HotPink,
		Size = props.Size,
		OnClick = props.OnClick,
	}, {
		Box = e(ShopKit.GiftBox, {
			Size = UDim2.fromScale(0.36, 0.86),
			Position = UDim2.fromScale(0.04, 0.5),
			AnchorPoint = Vector2.new(0, 0.5),
			ZIndex = 41,
		}),
		Label = e(OutlinedText, {
			Text = "GIFT!",
			Size = UDim2.fromScale(0.56, 0.6),
			Position = UDim2.fromScale(0.4, 0.2),
			StrokeThickness = 4,
			ZIndex = 47,
		}),
	})
end

-- The gift picker key that opens the title-bar menu instead of the player list.
ShopKit.GIFT_MENU = "__menu"

-- True while the developer product that gifts `key` has no id yet.
function ShopKit.GiftInert(key: string): boolean
	local giftKey = ShopLogic.GiftProductFor(key)
	local product = giftKey and Products.Products[giftKey]
	return not product or product.Id == 0
end

-- Everything the title-bar GIFT! menu lists: x1 of each egg first (eggs are back and the
-- main donation; gifting lives only here, never on the cards), then passes, cash, power.
function ShopKit.GiftMenuKeys(): { string }
	local keys = {}
	local function add(key: string)
		if ShopLogic.GiftProductFor(key) then
			table.insert(keys, key)
		end
	end
	for _, egg in Eggs.List do
		add(egg.ProductKeys[1])
	end
	for _, key in Products.ShopPasses do
		add(key)
	end
	for _, key in Products.CashPacks do
		add(key)
	end
	for _, key in Products.PowerPacks do
		add(key)
	end
	return keys
end

-- Which key the gift picker is open for (client only); nil = closed.
local giftKey: string? = nil
local giftListeners: { [number]: (string?) -> () } = {}
local nextGiftListener = 0

function ShopKit.OpenGift(key: string?)
	giftKey = key
	for _, listener in giftListeners do
		task.spawn(listener, key)
	end
end

function ShopKit.useGiftKey(): string?
	local key, setKey = React.useState(giftKey)
	React.useEffect(function()
		nextGiftListener += 1
		local id = nextGiftListener
		giftListeners[id] = setKey
		return function()
			giftListeners[id] = nil
		end
	end, {})
	return key
end

-- Section title: a dark pill with lines either side, breathing gently.
function ShopKit.SectionTitle(props: { Text: string, LayoutOrder: number, Clock: any, Reduced: boolean })
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.new(1, 0, 0, 90),
		BackgroundTransparency = 1,
	}, {
		LineL = e("Frame", {
			Size = UDim2.new(0.28, 0, 0, 4),
			Position = UDim2.fromScale(0.04, 0.5),
			BackgroundColor3 = Theme.TextMuted,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
		}),
		LineR = e("Frame", {
			Size = UDim2.new(0.28, 0, 0, 4),
			Position = UDim2.fromScale(0.68, 0.5),
			BackgroundColor3 = Theme.TextMuted,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
		}),
		Pill = e("Frame", {
			Size = UDim2.new(0.32, 0, 0, 74),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Style.Card.Face,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Pill }),
			Stroke = e("UIStroke", { Color = Theme.Style.Stroke.Rim, Thickness = 3 }),
			Scale = e("UIScale", { Scale = ShopKit.motion(props.Clock, props.Reduced, "Breathe") }),
			Label = e(OutlinedText, {
				Text = props.Text,
				Size = UDim2.fromScale(0.86, 0.72),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
			}),
		}),
	})
end

-- The scale of a window `width` x `height` ref px: the HUD scale, capped to maxScreen of the screen width and of the
-- room under the top bar row (#219).
function ShopKit.useWindowScale(width: number, height: number, maxScreen: number): number
	return UiScale.windowFit(width, height, useUiScale(), maxScreen).Scale
end

-- Ref px for `screenPx` screen px at `scale` (tap targets: never below 44 screen px).
function ShopKit.atLeast(ref: number, screenPx: number, scale: number): number
	return math.max(ref, math.ceil(screenPx / scale))
end

export type HeaderWindowProps = {
	Name: string,
	Title: string,
	Width: number,
	Height: number,
	MaxScreen: number,
	Color: string,
	Color2: string,
	Scale: number,
	HeaderButton: any?, -- shown in the title bar, left of the X (the shop's GIFT!)
	children: any?,
}

-- A window with a gradient title bar (title left, X right) and a dark body; hidden while an egg opens (#27).
function ShopKit.HeaderWindow(props: HeaderWindowProps)
	local pop = Juice.usePopIn()
	local egg = Hud.useOverlay("Egg")
	local scale = props.Scale
	local header = 120
	local close = ShopKit.atLeast(104, 46, scale)
	return e("Frame", {
		Visible = not egg,
		Size = UDim2.fromOffset(props.Width, props.Height),
		-- centred in the room under the top bar row (#219), never under the Settings gear
		Position = UDim2.new(0.5, 0, 0, UiScale.windowFit(props.Width, props.Height, scale).CentreY),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Panel.Outline,
		ZIndex = 30,
	}, {
		Scale = e("UIScale", {
			Scale = pop:map(function(p: number)
				return scale * p
			end),
		}),
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 28) }),
		Body = e("Frame", {
			Size = UDim2.new(1, -16, 1, -16),
			Position = UDim2.fromOffset(8, 8),
			BackgroundColor3 = ShopKit.color(ShopConfig.Window.BodyColor),
			ZIndex = 30,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 22) }),
			Content = e("Frame", {
				Size = UDim2.new(1, -28, 1, -header - 22),
				Position = UDim2.fromOffset(14, header + 10),
				BackgroundTransparency = 1,
				ZIndex = 31,
			}, props.children),
		}),
		Header = e("Frame", {
			Size = UDim2.new(1, -16, 0, header),
			Position = UDim2.fromOffset(8, 8),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 32,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 22) }),
			Gradient = e("UIGradient", {
				Color = ColorSequence.new(ShopKit.color(props.Color), ShopKit.color(props.Color2)),
			}),
			Gloss = e("Frame", {
				Size = UDim2.new(1, -24, 0.4, 0),
				Position = UDim2.fromOffset(12, 6),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.75,
				BorderSizePixel = 0,
				ZIndex = 33,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, 16) }),
			}),
			Title = e(OutlinedText, {
				Text = props.Title,
				Size = UDim2.new(0.5, 0, 0, 84),
				Position = UDim2.fromOffset(34, 18),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 5,
				ZIndex = 34,
			}),
		}),
		HeaderButton = props.HeaderButton and e("Frame", {
			Size = UDim2.fromOffset(0, 0),
			-- >= 10 screen px clear of the X, whose snow cap draws past its box (#219: they touched on a phone)
			Position = UDim2.new(1, -(20 + close + math.max(18, 10 / scale)), 0, 8 + header / 2),
			AnchorPoint = Vector2.new(1, 0.5),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			ZIndex = 40,
		}, { Button = props.HeaderButton }),
		Close = e("Frame", {
			Size = UDim2.fromOffset(close, close),
			Position = UDim2.new(1, -20, 0, 16),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			ZIndex = 40,
		}, {
			Button = e(IconButton, {
				Icon = "Close",
				Size = UDim2.fromScale(1, 1),
				OnClick = function()
					State.Close(props.Name)
				end,
			}),
		}),
	})
end

return ShopKit
