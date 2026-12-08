--!strict
-- Egg shop window: one column per egg (Config/Eggs). ODDS shows Logic/EggRoll.OddsRows, the exact table the server
-- rolls with (invariant 5). Robux x1/x3/x10 go through the server prompt guard (RequestPurchase); Id 0 = SOON.
-- Regular x1 is also sold for cash (OpenEggCash). Where PolicyService restricts paid random items (server attribute
-- PaidRandomRestricted, unknown = restricted) the random Robux buttons are replaced by the non-random pet offer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local EggIncome = require(ReplicatedStorage.Shared.Logic.EggIncome)
local EggRoll = require(ReplicatedStorage.Shared.Logic.EggRoll)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Kit = require(script.Parent._Kit)
local State = require(script.Parent._State)

local e = React.createElement

local COLUMN = 680
local BUTTON_H = 112

-- A product without an id (Config/Products Id 0) draws gray, like the Packs window: it never prompts.
local function isSoon(productKey: string): boolean
	local product = Products.Products[productKey]
	return not product or product.Id == 0
end

local function robuxText(prefix: string, productKey: string): string
	local product = Products.Products[productKey]
	if not product or product.Id == 0 then
		return prefix .. " SOON"
	end
	return `{prefix} R${product.Robux}`
end

local function OddsList(props: { Egg: Eggs.Egg, OnBack: () -> () })
	local children: { [string]: any } = {
		Layout = e("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		Header = e(OutlinedText, {
			Text = "ODDS (real chances)",
			Size = UDim2.new(1, 0, 0, 50),
			LayoutOrder = 0,
		}),
	}
	for index, row in EggRoll.OddsRows(props.Egg) do
		local rarity = Rarities.ById[row.Rarity]
		local income = Pets.ById[row.PetId] and Pets.ById[row.PetId].IncomePerSec or 0
		local share = if income > 0 then ` {Format.Cash(income)}/s` else ""
		children["Odds_" .. row.PetId] = e("Frame", {
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 56),
			BackgroundColor3 = Theme.Panel.FaceBottom,
			BackgroundTransparency = 0.2,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
			Pet = e(OutlinedText, {
				Text = `{row.Name}{share} ({row.Rarity})`,
				Size = UDim2.new(0.72, -12, 0.8, 0),
				Position = UDim2.new(0, 12, 0.1, 0),
				XAlignment = Enum.TextXAlignment.Left,
				Color = if rarity then Color3.fromHex(rarity.Color) else nil,
			}),
			Chance = e(OutlinedText, {
				Text = row.Percent,
				Size = UDim2.new(0.28, -12, 0.8, 0),
				Position = UDim2.fromScale(0.72, 0.1),
				XAlignment = Enum.TextXAlignment.Right,
			}),
		})
	end
	children.Mutations = e(OutlinedText, {
		Text = EggRoll.MutationText(),
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 98,
	})
	children.Back = e(Kit.Button, {
		Text = "BACK",
		Colors = Theme.Colors.Gray,
		Size = UDim2.new(1, 0, 0, BUTTON_H),
		LayoutOrder = 99,
		OnClick = props.OnBack,
	})
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

local function EggColumn(
	props: { Egg: Eggs.Egg, LayoutOrder: number, Restricted: boolean, Cash: number, BestRate: number }
)
	local egg = props.Egg
	local showOdds = State.useOdds() == egg.Id
	local function setShowOdds(value: boolean)
		State.ShowOdds(if value then egg.Id else nil)
	end
	local body: { [string]: any }
	if showOdds then
		body = {
			Odds = e(OddsList, {
				Egg = egg,
				OnBack = function()
					setShowOdds(false)
				end,
			}),
		}
	else
		body = {
			Layout = e("UIListLayout", {
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
			}),
			Title = e(OutlinedText, { Text = egg.Name, Size = UDim2.new(1, 0, 0, 58), LayoutOrder = 1 }),
			Shell = e("Frame", {
				LayoutOrder = 2,
				Size = UDim2.fromOffset(150, 190),
				BackgroundColor3 = Color3.fromHex(egg.Color),
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				Stroke = e("UIStroke", { Color = Theme.Panel.Outline, Thickness = 5 }),
			}),
			Odds = e(Kit.Button, {
				Text = "ODDS",
				Colors = Theme.Colors.Snow,
				Size = UDim2.new(1, 0, 0, BUTTON_H),
				LayoutOrder = 3,
				OnClick = function()
					setShowOdds(true)
				end,
			}),
		}
		if props.Restricted then
			local pet = Pets.ById[egg.NonRandom.PetId]
			body.Direct = e(Kit.Button, {
				Text = robuxText(`Get {if pet then pet.Name else egg.NonRandom.PetId}`, egg.NonRandom.ProductKey),
				Colors = if isSoon(egg.NonRandom.ProductKey) then Theme.Colors.Gray else Theme.Colors.Green,
				Size = UDim2.new(1, 0, 0, BUTTON_H),
				LayoutOrder = 4,
				OnClick = function()
					Kit.RequestPurchase(egg.NonRandom.ProductKey)
				end,
			})
		else
			local row: { [string]: any } = {
				Layout = e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 10),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
			}
			for index, amount in Eggs.Amounts do
				local key = egg.ProductKeys[amount]
				row["Buy" .. amount] = e(Kit.Button, {
					Text = robuxText(`x{amount}`, key),
					Colors = if isSoon(key) then Theme.Colors.Gray else Theme.Colors.Green,
					Size = UDim2.new(1 / #Eggs.Amounts, -7, 1, 0),
					LayoutOrder = index,
					OnClick = function()
						Kit.RequestPurchase(key)
					end,
				})
			end
			body.Robux = e("Frame", {
				LayoutOrder = 4,
				Size = UDim2.new(1, 0, 0, BUTTON_H),
				BackgroundTransparency = 1,
			}, row)
		end
		local price = EggIncome.CashPrice(egg, props.BestRate)
		if price then
			body.Cash = e(Kit.Button, {
				Text = `x1 {Format.Cash(price)}`,
				Colors = if props.Cash >= price then Theme.Colors.Gold else Theme.Colors.Gray,
				Size = UDim2.new(1, 0, 0, BUTTON_H),
				LayoutOrder = 5,
				OnClick = function()
					Kit.Invoke("OpenEggCash", nil, egg.Id)
				end,
			})
		end
	end
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.new(0, COLUMN, 1, 0),
		BackgroundTransparency = 1,
	}, body)
end

local function EggShopWindow()
	local current = State.useCurrent()
	local cash = useDataValue({ "Cash" }) or 0
	local pets = useDataValue({ "Pets" }) or {}
	local restrictedAttr = usePlayerAttribute("PaidRandomRestricted")
	if current ~= "Eggs" then
		return nil
	end
	local columns: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 40),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	}
	for index, egg in Eggs.List do
		columns["Egg_" .. egg.Id] = e(EggColumn, {
			Egg = egg,
			LayoutOrder = index,
			Restricted = restrictedAttr ~= false,
			Cash = cash,
			BestRate = EggIncome.BestRate(pets),
		})
	end
	return e(Kit.Window, {
		Title = "EGGS",
		Width = COLUMN * #Eggs.List + 40 * (#Eggs.List - 1) + 60,
		Height = HudConfig.Windows.Eggs.Height,
	}, columns)
end

return EggShopWindow
