--!strict
-- Frosty's pet level window: one row per pet,
-- best earners first (plot pets too: a level does not need them picked up): picture, name + mutation, "Lv N",
-- "$a/s -> $b/s" and the price button (green = can pay, red = short: tap says how much, grey MAX at Lv 10). The $/s
-- and the price are computed here exactly as the server does (Logic/PetEconomy.PetRate with the saved Level); the
-- server checks the shown price (Net PetLevelUp). Window "PetLevels" in Shop/_State, closes away from Frosty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local MutationLabel = require(Common.MutationLabel)
local OutlinedText = require(Common.OutlinedText)
local PetIcon = require(Common.PetIcon)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local EggIncome = require(Shared.Logic.EggIncome)
local Format = require(Shared.Logic.Format)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Notify = require(Shared.Features.Services.Notify.Notify)
local PetEconomy = require(Shared.Logic.PetEconomy)
local PetLevel = require(Shared.Logic.PetLevel)
local PetLevels = require(Shared.Config.PetLevels)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Ui = require(Shared.Source.Game.AssetsIds.Ui)
local Wizard = require(Shared.Config.PetWizard)
local Kit = require(script.Parent.Parent.Shop._Kit)
local State = require(script.Parent.Parent.Shop._State)
local TitleRow = require(script.Parent._TitleRow)

local e = React.createElement
local LOOK = Wizard.Look
local ROW = 150

type Row = { Uid: string, Pet: any, Rate: number, Next: number?, Price: number?, Level: number }

local function RowView(props: { Row: Row, Order: number, Cash: number, Busy: boolean, OnBuy: (Row) -> () })
	local row = props.Row
	local pet = Pets.ById[row.Pet.Id]
	local rarity = pet and Rarities.ById[pet.Rarity]
	local colour = if rarity then Color3.fromHex(rarity.Color) else Theme.Text
	local price = row.Price
	local text: string, colours: Theme.ColorSet
	if not price then
		text, colours = "MAX", Theme.Colors.Gray
	elseif props.Cash >= price then
		text, colours = Format.Cash(price), Theme.Colors.Green
	else
		text, colours = Format.Cash(price), Theme.Colors.Red
	end
	return e("Frame", {
		LayoutOrder = props.Order,
		Size = UDim2.new(1, -16, 0, ROW),
		BackgroundColor3 = Theme.Style.Card.Face,
		BackgroundTransparency = Theme.Style.Card.FaceTransparency,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 22) }),
		Stroke = e("UIStroke", { Color = Theme.Style.Stroke.Color, Thickness = 3 }),
		Tile = e("Frame", {
			Size = UDim2.fromOffset(ROW - 24, ROW - 24),
			Position = UDim2.new(0, 12, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 18) }),
			Edge = e("UIStroke", { Color = colour, Thickness = 3 }),
			Pet = e(PetIcon, {
				PetId = row.Pet.Id,
				Mutation = row.Pet.Mutation,
				Size = UDim2.fromScale(0.92, 0.92),
				Position = UDim2.fromScale(0.04, 0.04),
			}),
		}),
		Name = e(OutlinedText, {
			Text = if pet then pet.Name else row.Pet.Id,
			Color = colour,
			Size = UDim2.new(0.36, 0, 0, 44),
			Position = UDim2.fromOffset(ROW + 6, 14),
			XAlignment = Enum.TextXAlignment.Left,
		}),
		Mutation = e(MutationLabel, {
			Mutation = row.Pet.Mutation,
			Size = UDim2.new(0.2, 0, 0, 32),
			Position = UDim2.fromOffset(ROW + 6, 62),
			XAlignment = Enum.TextXAlignment.Left,
		}),
		Level = e(OutlinedText, {
			Text = if row.Next then `Lv {row.Level} > {row.Level + 1}` else `Lv {row.Level}`,
			Color = Color3.fromHex(LOOK.NameColor),
			Size = UDim2.new(0.22, 0, 0, 40),
			Position = UDim2.new(0.5, 0, 0, 16),
			XAlignment = Enum.TextXAlignment.Left,
		}),
		Rate = e(OutlinedText, {
			Text = if row.Next
				then `{Format.Cash(row.Rate)}/s > {Format.Cash(row.Next)}/s`
				else `{Format.Cash(row.Rate)}/s`,
			Color = Color3.fromHex(LOOK.Money),
			Size = UDim2.new(0.3, 0, 0, 34),
			Position = UDim2.new(0.5, 0, 0, 66),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2,
		}),
		Buy = e(Kit.Button, {
			Text = if props.Busy then "..." else text,
			Colors = colours,
			Size = UDim2.new(0.2, 0, 0, 112),
			Position = UDim2.new(1, -14, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			OnClick = if price
				then function()
					props.OnBuy(row)
				end
				else nil,
		}),
	})
end

local function OpenWindow()
	local pets = useDataValue({ "Pets" }) or {}
	local cash = useDataValue({ "Cash" }) or 0
	local busy, setBusy = React.useState(false)

	local best = EggIncome.BestRate(pets)
	local rows: { Row } = {}
	for uid, pet in pets do
		local level = PetLevel.Read(pet.Level)
		local rate = PetEconomy.PetRate(pet.Id, pet.Mutation, best, pet.Level)
		local price = PetLevel.Price(rate, level)
		table.insert(rows, {
			Uid = uid,
			Pet = pet,
			Level = level,
			Rate = rate,
			Next = if price then PetEconomy.PetRate(pet.Id, pet.Mutation, best, level + 1) else nil,
			Price = price,
		})
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.Rate ~= b.Rate then
			return a.Rate > b.Rate
		end
		return (tonumber(a.Uid) or 0) < (tonumber(b.Uid) or 0)
	end)

	local function buy(row: Row)
		local price = row.Price
		if busy or not price then
			return
		end
		if cash < price then
			Notify:ShowError(`Need {Format.Cash(price - cash)} more`)
			return
		end
		setBusy(true)
		Kit.Invoke("PetLevelUp", function(ok, message, level)
			setBusy(false)
			if ok then
				Juice.Sound(Wizard.Sounds.LevelUp)
				local pet = Pets.ById[row.Pet.Id]
				Notify:ShowSuccess(`{if pet then pet.Name else row.Pet.Id} is now Lv {level}!`)
			else
				Notify:ShowError(message or "Level up failed. Try again.")
			end
		end, row.Uid, price)
	end

	local list: { [string]: any } = {
		Layout = e("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
		Padding = e("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6) }),
	}
	local shown = math.min(#rows, LOOK.MaxRows)
	for index = 1, shown do
		local row = rows[index]
		list[row.Uid] = e(RowView, { Row = row, Order = index, Cash = cash, Busy = busy, OnBuy = buy })
	end
	if #rows > shown then
		list.More = e(OutlinedText, {
			Text = `+{#rows - shown} more`,
			Color = Theme.TextMuted,
			Size = UDim2.new(1, -16, 0, 44),
			LayoutOrder = shown + 1,
		})
	end
	return e(Kit.Window, {
		Name = Wizard.Windows.Levels,
		Title = "", -- drawn by _TitleRow: the icon left of the text
		Width = LOOK.LevelsWidth,
		Height = LOOK.LevelsHeight,
		MaxScreen = 0.94,
	}, {
		TitleRow = e(TitleRow, { Text = "LEVEL UP PETS", Icon = Ui.PetLevel }),
		Hint = e(OutlinedText, {
			Text = `Each level: +{math.floor(PetLevels.BonusPerLevel * 100 + 0.5)}% income, up to Lv {PetLevels.Max}`,
			Color = Theme.TextMuted,
			Size = UDim2.new(1, 0, 0, 36),
			StrokeThickness = 2,
		}),
		Empty = #rows == 0 and e(OutlinedText, {
			Text = "You have no pets yet. Throw a treat to find some!",
			Color = Theme.TextMuted,
			Size = UDim2.new(1, 0, 0, 50),
			Position = UDim2.fromScale(0, 0.4),
		}),
		List = #rows > 0 and e("ScrollingFrame", {
			Size = UDim2.new(1, 0, 1, -46),
			Position = UDim2.fromOffset(0, 46),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 10,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, list),
	})
end

local function PetLevelWindow()
	if State.useCurrent() == Wizard.Windows.Levels then
		return e(OpenWindow)
	end
	return nil
end

return PetLevelWindow
