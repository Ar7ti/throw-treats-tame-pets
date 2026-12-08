--!strict
-- Food Shop window (#79, owner reference 2026-11-24): a pink header "Food Shop" with the red X and ONE long row of
-- cards that scrolls to the right. A card = the food's name, its rarity under it, a body in the rarity's colour, the
-- food's 3D model turning slowly (Shop/_FoodIcon; a neutral placeholder until a model exists), the "Tier N" bar and
-- one button: EQUIP (owned, green), EQUIPPED (the current one), or the price in orange (buys with cash). Any
-- tier can be bought at its listed price; the server validates ownership and available cash. The equipped food is the one the player throws. Opened by walking up to
-- the blue stall (Controllers/FoodStall), closed by walking away or the X. Window name: Config/Treats.Stall.Window.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local IconButton = require(Common.IconButton)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local UiScale = require(Common.UiScale)
local useUiScale = require(Common.useUiScale)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local TreatOrder = require(ReplicatedStorage.Shared.Logic.TreatOrder)
local Treats = require(ReplicatedStorage.Shared.Config.Treats)
local FoodIcon = require(script.Parent._FoodIcon)
local Kit = require(script.Parent._Kit)
local State = require(script.Parent._State)

local e = React.createElement

local LOOK = Treats.Shop
local WINDOW = Treats.Stall.Window
local PAD = 28
local STRIPES = 6
local BUTTON_HEIGHT = 118 -- 1080p reference px: 44 px and more on a phone
local TIER_HEIGHT = 84
local BLACK = Color3.new(0, 0, 0)

-- The rarity colour as a card body: lighter at the top, the full colour at the bottom.
local function cardColours(rarityId: string): (Color3, Color3)
	local own = (LOOK :: any).CardColors and (LOOK :: any).CardColors[rarityId]
	if own then
		return Color3.fromHex(own.Top), Color3.fromHex(own.Bottom)
	end
	local rarity = Rarities.ById[rarityId]
	local base = if rarity then Color3.fromHex(rarity.Color) else Color3.fromRGB(184, 196, 214)
	local hue, saturation, value = base:ToHSV()
	return Color3.fromHSV(hue, saturation * 0.55, math.min(1, value * 1.06 + 0.06)),
		Color3.fromHSV(hue, math.min(1, saturation * 1.05), value * 0.92)
end

local function Card(props: {
	Treat: Treats.Treat,
	Index: number,
	Height: number,
	Owned: boolean,
	Equipped: boolean,
	CanPay: boolean,
	ButtonHeight: number,
})
	local treat = props.Treat
	local rarity = Rarities.ById[treat.Rarity]
	local top, bottom = cardColours(treat.Rarity)
	local buttonText, colours
	if props.Equipped then
		buttonText, colours = LOOK.Equipped, Theme.Colors.Dark
	elseif props.Owned then
		buttonText, colours = LOOK.Equip, Theme.Colors.Green
	else
		-- release fix 2026-11-26: red when the cash does not cover it (a tap still asks the server, which says so)
		buttonText, colours = Format.Cash(treat.Price), if props.CanPay then Theme.Colors.Gold else Theme.Colors.Red
	end
	local stripes: { [string]: any } = {}
	for index = 1, STRIPES do
		stripes["Stripe" .. index] = e("Frame", {
			Position = UDim2.fromScale((index - 0.75) / STRIPES, 0),
			Size = UDim2.fromScale(0.5 / STRIPES, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.9,
			BorderSizePixel = 0,
		})
	end
	local pictureTop = 150
	local buttonHeight = props.ButtonHeight
	local pictureHeight = props.Height - pictureTop - TIER_HEIGHT - buttonHeight - 44
	return e("Frame", {
		Size = UDim2.fromOffset(LOOK.CardWidth, props.Height),
		LayoutOrder = props.Index,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 26) }),
		Gradient = e("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) }),
		-- the equipped food's card is framed in green, like the reference
		Stroke = e("UIStroke", {
			Color = if props.Equipped then Color3.fromHex(LOOK.TierColor) else BLACK,
			Thickness = if props.Equipped then 7 else 4,
		}),
		Stripes = e("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 26) }),
			Lines = e(React.Fragment, nil, stripes),
		}),
		Title = e(OutlinedText, {
			Text = treat.Name,
			Size = UDim2.new(1, -28, 0, 68),
			Position = UDim2.fromOffset(14, 22),
			StrokeColor = BLACK,
			StrokeThickness = 5,
			ZIndex = 2,
		}),
		Rarity = e(OutlinedText, {
			Text = if rarity then rarity.Name else treat.Rarity,
			Size = UDim2.new(1, -28, 0, 42),
			Position = UDim2.fromOffset(14, 92),
			StrokeColor = BLACK,
			StrokeThickness = 3.5,
			ZIndex = 2,
		}),
		Picture = e(FoodIcon, {
			TreatId = treat.Id,
			Phase = props.Index / #Treats.List, -- the foods do not all face the same way at once
			Size = UDim2.new(1, -40, 0, pictureHeight),
			Position = UDim2.fromOffset(20, pictureTop),
		}),
		Tier = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -buttonHeight - 32),
			Size = UDim2.new(1, -56, 0, TIER_HEIGHT),
			BackgroundColor3 = BLACK,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
			Stroke = e("UIStroke", { Color = BLACK, Thickness = 4 }),
			Text = e(OutlinedText, {
				Text = string.format(LOOK.TierText, treat.Grade),
				Color = Color3.fromHex(LOOK.TierColor),
				Size = UDim2.fromScale(0.9, 0.74),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeColor = BLACK,
				StrokeThickness = 4,
			}),
		}),
		Action = e(GameButton, {
			Colors = colours,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -20),
			Size = UDim2.new(1, -56, 0, buttonHeight),
			CornerRadius = UDim.new(0.22, 0),
			OnClick = function()
				if props.Equipped then
					return
				end
				-- Equip an owned item or buy it at its listed price.
				Kit.Invoke(if props.Owned then "EquipTreat" else "BuyTreat", function(ok: boolean)
					if ok then
						Notify:ShowSuccess(`{treat.Name} equipped!`)
					end
				end, treat.Id)
			end,
		}, {
			Label = e(OutlinedText, {
				Text = buttonText,
				Size = UDim2.fromScale(0.88, 0.68),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeColor = BLACK,
				StrokeThickness = 4,
			}),
		}),
	})
end

local function FoodShopWindow()
	local current = State.useCurrent()
	local scale = useUiScale()
	local owned = useDataValue({ "OwnedTreats" }) or {}
	local equipped = useDataValue({ "EquippedTreat" })
	local cash = useDataValue({ "Cash" })
	local pop = Juice.usePopIn()
	local egg = Hud.useOverlay("Egg")
	local scrollRef = React.useRef(nil :: ScrollingFrame?)
	local open = current == WINDOW

	-- it opens on the food the player has on: the owned ones before it are a short scroll to the left
	React.useEffect(function()
		local scroll = scrollRef.current
		if not open or not scroll then
			return
		end
		local index = Treats.Tier[if type(equipped) == "string" then equipped else Treats.Default] or 1
		scroll.CanvasPosition = Vector2.new(math.max(0, (index - 1) * (LOOK.CardWidth + LOOK.CardGap)), 0)
	end, { open })

	if not open then
		return nil
	end
	-- never wider or taller than the screen (a narrow window, a phone held upright)
	-- under the top bar row, at most 0.92 of the room below it and the width less 24 px (#219)
	local placed = UiScale.windowFit(LOOK.Width, LOOK.Height, scale, 0.92, 24)
	local fit = placed.Scale / scale
	local bodyHeight = LOOK.Height - LOOK.HeaderHeight
	-- the window shrinks to fit a short phone (fit < 1): the X still draws >= 44 screen px (invariant 6)
	local closeSize = HudLayout.TouchRef(112, scale * fit)
	local cardHeight = bodyHeight - 2 * PAD - 18
	local cards: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			Padding = UDim.new(0, LOOK.CardGap),
		}),
		Padding = e("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
			PaddingTop = UDim.new(0, 6),
		}),
	}
	local equippedId = if type(equipped) == "string" and Treats.ById[equipped] then Treats.ById[equipped].Id else nil
	for index, treat in Treats.List do
		cards[treat.Id] = e(Card, {
			Treat = treat,
			Index = index,
			Height = cardHeight,
			Owned = TreatOrder.Owns(owned, treat.Id),
			Equipped = equippedId == treat.Id,
			CanPay = type(cash) == "number" and cash >= treat.Price,
			-- >= 44 screen px also when the window shrinks under the top bar row on a phone (#219)
			ButtonHeight = HudLayout.TouchRef(BUTTON_HEIGHT, scale * fit),
		})
	end

	return e("Frame", {
		Visible = not egg,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, placed.CentreY),
		Size = UDim2.fromOffset(LOOK.Width, LOOK.Height),
		BackgroundColor3 = Color3.fromHex(LOOK.Body),
		BorderSizePixel = 0,
		ZIndex = 30,
	}, {
		Scale = e("UIScale", {
			Scale = pop:map(function(p: number)
				return scale * fit * p
			end),
		}),
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 40) }),
		Stroke = e("UIStroke", { Color = BLACK, Thickness = 8 }),
		Header = e("Frame", {
			Size = UDim2.new(1, 0, 0, LOOK.HeaderHeight),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 40) }),
			Gradient = e("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(Color3.fromHex(LOOK.HeaderTop), Color3.fromHex(LOOK.HeaderBottom)),
			}),
			-- squares off the header's bottom corners
			Foot = e("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, 0.4),
				BackgroundColor3 = Color3.fromHex(LOOK.HeaderBottom),
				BorderSizePixel = 0,
			}),
			Title = e(OutlinedText, {
				Text = LOOK.Title,
				Size = UDim2.fromScale(0.6, 0.7),
				Position = UDim2.new(0, 36, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeColor = BLACK,
				StrokeThickness = 6,
				ZIndex = 2,
			}),
			Close = e(IconButton, {
				Icon = "Close",
				Size = UDim2.fromOffset(closeSize, closeSize), -- 44 px and more on a phone
				Position = UDim2.new(1, -14, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				OnClick = function()
					State.Close(WINDOW)
				end,
			}),
		}),
		Row = e("ScrollingFrame", {
			ref = scrollRef,
			Position = UDim2.fromOffset(PAD, LOOK.HeaderHeight + PAD - 6),
			Size = UDim2.new(1, -2 * PAD, 0, bodyHeight - PAD),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollingDirection = Enum.ScrollingDirection.X,
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			CanvasSize = UDim2.new(),
			ScrollBarThickness = 14,
			ScrollBarImageColor3 = Color3.fromRGB(70, 76, 96),
			ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		}, cards),
	})
end

return FoodShopWindow
