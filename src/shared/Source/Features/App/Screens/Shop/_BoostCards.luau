--!strict
-- The shop's Boosts section (2026-11-27, Config/Boosts): one card per boost item in a row, priced in IN-GAME CASH
-- (the cash icon + the price, green when affordable, grey when short). The price is Logic/Boosts.Price at the
-- server-published BoostRate; BUY sends Net function BuyBoost(itemId, shownPrice) and the server decides (it re-prices,
-- spends the cash first, then adds the item to the saved item inventory). "You have N" = saved data.Items.
-- Studio scenarios: cards are named "Boost<ItemId>" with a TextButton "Buy" and StringValue "Price".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local MenuIcon = require(Common.MenuIcon)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local Config = require(ReplicatedStorage.Shared.Config.Boosts)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Logic = require(ReplicatedStorage.Shared.Logic.Boosts)
local BoostKit = require(script.Parent.Parent.Boosts._BoostKit)
local Kit = require(script.Parent._Kit)
local ShopKit = require(script.Parent._ShopKit)

local e = React.createElement
local GAP = 16
local Look = Config.Look

local BoostCards = {}

-- Card height for a buy button of `buttonH` (the section row uses it).
function BoostCards.Height(buttonH: number): number
	return 300 + buttonH
end

local function Card(props: {
	Item: Config.Item,
	Width: number,
	ButtonH: number,
	LayoutOrder: number,
	Price: number,
	Cash: number,
	Owned: number,
	Clock: any,
	Reduced: boolean,
})
	local item = props.Item
	local busy = React.useRef(false)
	local color = ShopKit.color(item.Color)
	local short = props.Cash < props.Price
	local colors = if short then Theme.Colors.Gray else Theme.Colors.Green
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.fromOffset(props.Width, BoostCards.Height(props.ButtonH)),
		BackgroundColor3 = Theme.Panel.Face,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 20) }),
		Stroke = e("UIStroke", { Color = color, Thickness = 4 }),
		Glow = e("UIGradient", {
			Color = ColorSequence.new(Theme.Panel.Face, color:Lerp(Theme.Panel.FaceBottom, 0.6)),
			Rotation = 90,
		}),
		Rays = e(ShopKit.Rays, {
			Clock = props.Clock,
			Reduced = props.Reduced,
			Color = color,
			Size = UDim2.fromOffset(210, 210),
			Position = UDim2.new(0.5, 0, 0, 92),
		}),
		IconHolder = e("Frame", {
			Size = UDim2.fromOffset(140, 140),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = ShopKit.motion(props.Clock, props.Reduced, "Bob", props.LayoutOrder * 0.35)
				:map(function(bob: number)
					return UDim2.new(0.5, 0, 0, 92 + bob)
				end),
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, {
			Icon = e(BoostKit.Icon, { Item = item, Size = UDim2.fromScale(1, 1), ZIndex = 3 }),
		}),
		Owned = props.Owned > 0 and e(OutlinedText, {
			Text = string.format(Look.Owned, props.Owned),
			Size = UDim2.new(0.5, 0, 0, 30),
			Position = UDim2.new(1, -10, 0, 10),
			AnchorPoint = Vector2.new(1, 0),
			XAlignment = Enum.TextXAlignment.Right,
			Color = Color3.fromHex(Look.CashColor),
			StrokeThickness = 2,
			ZIndex = 4,
		}) or nil,
		Title = e(OutlinedText, {
			Text = item.Name,
			Size = UDim2.new(1, -20, 0, 46),
			Position = UDim2.fromOffset(10, 170),
			ZIndex = 3,
		}),
		Effect = e(OutlinedText, {
			Text = item.Effect,
			Size = UDim2.new(1, -20, 0, 40),
			Position = UDim2.fromOffset(10, 222),
			Color = color:Lerp(Color3.new(1, 1, 1), 0.4),
			StrokeThickness = 3,
			ZIndex = 3,
		}),
		Price = e("StringValue", { Value = tostring(props.Price) }),
		Buy = e(GameButton, {
			Colors = colors,
			Size = UDim2.new(1, -20, 0, props.ButtonH),
			Position = UDim2.new(0.5, 0, 1, -10),
			AnchorPoint = Vector2.new(0.5, 1),
			OnClick = function()
				if busy.current then
					return
				end
				busy.current = true
				Kit.Invoke("BuyBoost", function()
					busy.current = false
				end, item.Id, props.Price)
			end,
		}, {
			Shine = not short and e(ShopKit.Shine, {
				Clock = props.Clock,
				Reduced = props.Reduced,
				Delay = props.LayoutOrder * 0.2,
			}) or nil,
			-- the cash icon makes it plain this is an in-game cash price, not Robux
			CashIcon = e(MenuIcon, {
				Name = "Cash",
				Size = UDim2.fromScale(0.26, 0.78),
				Position = UDim2.fromScale(0.04, 0.11),
				ZIndex = 7,
			}),
			Label = e(OutlinedText, {
				Text = Format.Cash(props.Price),
				Size = UDim2.fromScale(0.64, 0.6),
				Position = UDim2.fromScale(0.32, 0.2),
				StrokeColor = colors.TextStroke,
				ZIndex = 7,
			}),
		}),
	})
end

-- The section's cards in one row: props.Width = the row width.
function BoostCards.Row(props: {
	Width: number,
	ButtonH: number,
	Clock: any,
	Reduced: boolean,
	Cash: number,
	LayoutOrder: number?,
})
	local rate = BoostKit.useRate()
	local items = useDataValue({ "Items" }) or {}
	local cardW = math.floor((props.Width - GAP * (#Config.List - 1)) / #Config.List)
	local cards: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, item in Config.List do
		cards["Boost" .. item.Id] = e(Card, {
			Item = item,
			Width = cardW,
			ButtonH = props.ButtonH,
			LayoutOrder = index,
			Price = Logic.Price(item, rate),
			Cash = props.Cash,
			Owned = tonumber(items[item.Id]) or 0,
			Clock = props.Clock,
			Reduced = props.Reduced,
		})
	end
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.new(1, 0, 0, BoostCards.Height(props.ButtonH)),
		BackgroundTransparency = 1,
	}, cards)
end

return BoostCards
