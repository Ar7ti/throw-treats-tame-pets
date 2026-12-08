--!strict
-- The Inventory panel's Items tab (2026-11-27, Config/Boosts): one card per boost item (always all of them, in Config
-- order): the item icon, "xN" owned (saved data.Items), the time left when it runs (server-published attributes),
-- and a button: USE (Net function UseBoost(itemId); the server takes one and extends the timer, or refuses when the
-- timer is full), or SHOP while none are owned (opens the shop, which has the Boosts section).
-- Studio scenarios: cards "Item<ItemId>" with TextButton "Use" and StringValue "Count".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Config = require(ReplicatedStorage.Shared.Config.Boosts)
local ShopConfig = require(ReplicatedStorage.Shared.Config.Shop)
local Logic = require(ReplicatedStorage.Shared.Logic.Boosts)
local BoostKit = require(script.Parent._BoostKit)
local Kit = require(script.Parent.Parent.Shop._Kit)
local ShopState = require(script.Parent.Parent.Shop._State)

local e = React.createElement
local Look = Config.Look

local ItemsGrid = {}

-- Card size for a hotbar cell of `cell` px: an icon square + a text / button column, the button >= 44 px.
function ItemsGrid.CardSize(cell: number): (number, number)
	local h = math.max(cell, HudLayout.MinTouch + 30)
	return math.floor(h * 2.6), h
end

-- Rows the cards take in `width` px with `gap` between them.
function ItemsGrid.Rows(width: number, cell: number, gap: number): number
	local w = ItemsGrid.CardSize(cell)
	local columns = math.max(1, math.floor((width + gap) / (w + gap)))
	return math.ceil(#Config.List / columns)
end

local function Card(props: { Item: Config.Item, Count: number, Left: number, Order: number, Height: number })
	local item = props.Item
	local busy = React.useRef(false)
	local has = props.Count > 0
	local h = props.Height
	local buttonH = math.max(HudLayout.MinTouch, h * 0.5)
	local colors = if has then Theme.Colors.Green else Theme.Colors.Blue
	return e("Frame", {
		LayoutOrder = props.Order,
		BackgroundColor3 = Theme.Style.Card.Face,
		BackgroundTransparency = Theme.Style.Card.FaceTransparency,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
		Stroke = e("UIStroke", { Color = Color3.fromHex(item.Color), Thickness = 2 }),
		Count = e("StringValue", { Value = tostring(props.Count) }),
		Icon = e(BoostKit.Icon, {
			Item = item,
			Size = UDim2.fromOffset(h * 0.86, h * 0.86),
			Position = UDim2.fromOffset(h * 0.07, h * 0.07),
			Muted = not has,
			ZIndex = 2,
		}),
		Times = e(OutlinedText, {
			Text = `x{props.Count}`,
			Size = UDim2.fromOffset(h * 0.5, h * 0.3),
			Position = UDim2.fromOffset(h * 0.5, h * 0.66),
			Color = if has then Theme.Text else Theme.TextMuted,
			StrokeThickness = 2,
			ZIndex = 3,
		}),
		Name_ = e(OutlinedText, {
			Text = if props.Left > 0 then `{item.Short}  {Logic.Clock(props.Left)}` else item.Name,
			Size = UDim2.new(1, -h - 8, 0, h - buttonH - 8),
			Position = UDim2.fromOffset(h + 2, 4),
			XAlignment = Enum.TextXAlignment.Left,
			Color = if props.Left > 0 then Color3.fromHex(item.Color):Lerp(Color3.new(1, 1, 1), 0.4) else Theme.Text,
			StrokeThickness = 2,
			ZIndex = 2,
		}),
		Use = e(GameButton, {
			Colors = colors,
			Size = UDim2.new(1, -h - 8, 0, buttonH),
			Position = UDim2.new(0, h + 2, 1, -4),
			AnchorPoint = Vector2.new(0, 1),
			CornerRadius = UDim.new(0.25, 0),
			OnClick = function()
				if not has then
					ShopState.Open(ShopConfig.Window.Name)
					return
				end
				if busy.current then
					return
				end
				busy.current = true
				Kit.Invoke("UseBoost", function()
					busy.current = false
				end, item.Id)
			end,
		}, {
			Label = e(OutlinedText, {
				Text = if has then Look.Use else "SHOP",
				Size = UDim2.new(1, -8, 0.66, 0),
				Position = UDim2.new(0, 4, 0.14, 0),
				StrokeThickness = 2,
			}),
		}),
	})
end

function ItemsGrid.Grid(props: { Cell: number, Gap: number })
	local items = useDataValue({ "Items" }) or {}
	local untils = BoostKit.useUntils()
	local now = BoostKit.useNow(1)
	local w, h = ItemsGrid.CardSize(props.Cell)
	local children: { [string]: any } = {
		Grid = e("UIGridLayout", {
			CellSize = UDim2.fromOffset(w, h),
			CellPadding = UDim2.fromOffset(props.Gap, props.Gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, item in Config.List do
		children["Item" .. item.Id] = e(Card, {
			Item = item,
			Count = tonumber(items[item.Id]) or 0,
			Left = Logic.Left(untils[item.Kind], now),
			Order = index,
			Height = h,
		})
	end
	return e("Frame", {
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, children)
end

return ItemsGrid
