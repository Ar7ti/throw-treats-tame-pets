--!strict
-- Robux packs window: cash packs show what they give NOW (Logic/Packs from the replicated plot + pets, the same
-- formula the server grants with), power packs the same from the replicated power. Id 0 = SOON (never prompts).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Packs = require(ReplicatedStorage.Shared.Logic.Packs)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Kit = require(script.Parent._Kit)
local State = require(script.Parent._State)

local e = React.createElement

local CARD_W, CARD_H = 330, 300

local function Card(props: { Key: string, Gives: string, Colors: Theme.ColorSet, LayoutOrder: number })
	local product = Products.Products[props.Key]
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		BackgroundColor3 = Theme.Panel.FaceBottom,
		BackgroundTransparency = 0.2,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 16) }),
		Title = e(OutlinedText, {
			Text = product.Name,
			Size = UDim2.new(1, -20, 0, 50),
			Position = UDim2.fromOffset(10, 12),
		}),
		Gives = e(OutlinedText, {
			Text = props.Gives,
			Size = UDim2.new(1, -20, 0, 70),
			Position = UDim2.fromOffset(10, 70),
			Color = props.Colors.Top,
		}),
		Buy = e(Kit.Button, {
			Text = if product.Id == 0 then "SOON" else `R${product.Robux}`,
			Colors = if product.Id == 0 then Theme.Colors.Gray else Theme.Colors.Green,
			Size = UDim2.new(1, -24, 0, 112),
			Position = UDim2.new(0.5, 0, 1, -12),
			AnchorPoint = Vector2.new(0.5, 1),
			OnClick = function()
				Kit.RequestPurchase(props.Key)
			end,
		}),
	})
end

local function row(order: number, children: { [string]: any })
	children.Layout = e("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 16),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	return e("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, CARD_H),
		BackgroundTransparency = 1,
	}, children)
end

local function PacksWindow()
	local current = State.useCurrent()
	local pets = useDataValue({ "Pets" }) or {}
	local plot = useDataValue({ "Plot" }) or {}
	local power = useDataValue({ "Power" }) or 0
	if current ~= "Packs" then
		return nil
	end
	local income = Packs.IncomePerSec(pets, plot)
	local cashCards: { [string]: any } = {}
	for index, key in Products.CashPacks do
		local amount = Packs.CashGrant(Products.Products[key], income)
		cashCards[key] = e(Card, {
			Key = key,
			Gives = "+" .. Format.Cash(amount),
			Colors = Theme.Colors.Gold,
			LayoutOrder = index,
		})
	end
	local powerCards: { [string]: any } = {}
	for index, key in Products.PowerPacks do
		local amount = Packs.PowerGrant(Products.Products[key], power)
		powerCards[key] = e(Card, {
			Key = key,
			Gives = `+{Format.Short(amount)} power`,
			Colors = Theme.Colors.Purple,
			LayoutOrder = index,
		})
	end
	return e(Kit.Window, {
		Name = "Packs",
		Title = "SHOP",
		Width = HudConfig.Windows.Packs.Width,
		Height = HudConfig.Windows.Packs.Height,
	}, {
		List = e("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 10,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
		}, {
			Layout = e("UIListLayout", { Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder }),
			CashTitle = e(OutlinedText, {
				Text = `Cash packs (scale with your {Format.Cash(income)}/s)`,
				Size = UDim2.new(1, 0, 0, 48),
				LayoutOrder = 1,
			}),
			Cash = row(2, cashCards),
			PowerTitle = e(OutlinedText, {
				Text = "Power packs (scale with your power)",
				Size = UDim2.new(1, 0, 0, 48),
				LayoutOrder = 3,
			}),
			Power = row(4, powerCards),
			-- Server Luck lives in the Robux shop's ladder card (Screens/Shop/ShopWindow, ).
		}),
	})
end

return PacksWindow
