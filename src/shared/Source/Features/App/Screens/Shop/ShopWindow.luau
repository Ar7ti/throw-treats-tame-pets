-- The Robux shop: one animated scrolling
-- window (Config/Shop) with Eggs (eggs are back and first, "the donations are built mainly
-- on people buying eggs": a tall card per egg, the pets inside with their REAL chances, x1 / x3 / x10 + the Regular
-- egg's cash x1; PolicyService-restricted players get the non-random offer), Featured (Server Luck x1 > x2 with the
-- real server timer), Packs (cash scaled with income via Logic/Packs, power scaled with power) and Gamepasses (x2
-- Cash, x2 Training, +4 Slots). A rail on the right (mouse) or tabs on top (touch) scroll to a section. Gifting: only
-- the title-bar GIFT! menu -> gift picker -> server RequestGift. Every offer shows its real Robux
-- price; while its id is 0 its buy / GIFT buttons do nothing (no prompt, no toast; the server never prompts id 0).
-- Motion: one clock binding while the window is open (rays, bob, wiggle, shine, breathe); ReducedMotion = still.
-- Boosts (2026-11-27): the last section sells boost items for IN-GAME CASH (Screens/Shop/_BoostCards, Config/Boosts).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local EggView = require(Common.EggView)
local GameButton = require(Common.GameButton)
local MenuIcon = require(Common.MenuIcon)
local OutlinedText = require(Common.OutlinedText)
local PetIcon = require(Common.PetIcon)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local IsTouch = require(Common.useIsTouch)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local EggIncome = require(ReplicatedStorage.Shared.Logic.EggIncome)
local EggRoll = require(ReplicatedStorage.Shared.Logic.EggRoll)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Packs = require(ReplicatedStorage.Shared.Logic.Packs)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local ShopConfig = require(ReplicatedStorage.Shared.Config.Shop)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.Shop)
local ServerLuck = require(ReplicatedStorage.Shared.Logic.ServerLuck)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local Kit = require(script.Parent._Kit)
local BoostCards = require(script.Parent._BoostCards)
local BoostsConfig = require(ReplicatedStorage.Shared.Config.Boosts)
local ShopKit = require(script.Parent._ShopKit)
local State = require(script.Parent._State)

local e = React.createElement
local W = ShopConfig.Window
local GAP = 16

local function soon(key: string): boolean
	local product = Products.Products[key] or Products.Passes[key]
	return not product or product.Id == 0
end

local function robux(key: string): string
	local product = Products.Products[key] or Products.Passes[key]
	return if product then ShopKit.Robux(product.Robux) else ""
end

-- true when AssetsIds/Ui has an uploaded picture under `name`
local function hasArt(name: string): boolean
	local id = (Ui :: any)[name]
	return type(id) == "string" and id ~= ""
end

local function useWorkspaceAttribute(name: string): any
	local value, setValue = React.useState(workspace:GetAttribute(name))
	React.useEffect(function()
		local connection = workspace:GetAttributeChangedSignal(name):Connect(function()
			setValue(workspace:GetAttribute(name))
		end)
		setValue(workspace:GetAttribute(name))
		return function()
			connection:Disconnect()
		end
	end, { name })
	return value
end

-- An offer whose id is still 0 does nothing on a tap, never a prompt or a toast.
local function buy(key: string)
	if not soon(key) then
		Kit.RequestPurchase(key)
	end
end

-- Price + GIFT side by side (the gift button only for giftable keys).
local function PriceRow(props: {
	Key: string,
	Caption: string?,
	Height: number,
	LayoutOrder: number?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Clock: any,
	Reduced: boolean,
	Delay: number?,
	Owned: boolean?,
})
	-- no GIFT button on the cards; gifting lives only in the title-bar GIFT! menu
	local giftable = false
	local gift = 0
	return e("Frame", {
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
	}, {
		Price = e(ShopKit.Price, {
			Text = robux(props.Key),
			Caption = props.Caption,
			Soon = soon(props.Key),
			Owned = props.Owned,
			Size = UDim2.new(1, -(gift + (if giftable then 8 else 0)), 1, 0),
			Clock = props.Clock,
			Reduced = props.Reduced,
			Delay = props.Delay,
			OnClick = function()
				buy(props.Key)
			end,
		}),
		Gift = giftable and e(ShopKit.Gift, {
			Key = props.Key,
			Size = UDim2.fromOffset(gift, props.Height),
			Position = UDim2.fromScale(1, 0),
			AnchorPoint = Vector2.new(1, 0),
		}),
	})
end

local function cardFrame(
	props: { Name: string, Height: number, LayoutOrder: number, Color: string, Color2: string },
	children
)
	children.Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) })
	children.Stroke = e("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4, Transparency = 0.35 })
	children.Gradient = e("UIGradient", {
		Color = ColorSequence.new(ShopKit.color(props.Color), ShopKit.color(props.Color2)),
		Rotation = 25,
	})
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.new(1, -18, 0, props.Height),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClipsDescendants = true,
	}, children)
end

-- The Server Luck ODDS list: each rank's real chance per throw now -> after the next step (no other luck).
local function LuckOdds(props: { ButtonH: number })
	local level = useWorkspaceAttribute("ServerLuckMultiplier") or 1
	local lucky = useWorkspaceAttribute("LuckyHourMultiplier") or 1 -- the daily Lucky Hour multiplies with it
	local cfg = ShopConfig.ServerLuck
	local nextStep = ServerLuck.NextStep(level)
	local rows: { [string]: any } = {
		Layout = e("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		Header = e(OutlinedText, {
			Text = if nextStep
				then `SERVER LUCK ODDS: x{level} -> x{nextStep.Level}`
				else `SERVER LUCK ODDS: x{level} (MAX)`,
			Size = UDim2.new(1, 0, 0, 56),
			LayoutOrder = 0,
		}),
		Note = e(OutlinedText, {
			Text = if lucky > 1 then `{cfg.OddsNote} (Lucky Hour x{lucky} included)` else cfg.OddsNote,
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = 1,
		}),
	}
	local function percent(p: number): string
		return if p >= 0.1 then string.format("%.1f%%", p * 100) else string.format("%.2f%%", p * 100)
	end
	for _, row in ServerLuck.OddsRows(level, lucky) do
		rows["Rank" .. row.Rank] = e("Frame", {
			LayoutOrder = 1 + row.Rank,
			Size = UDim2.new(1, -20, 0, 58), -- clear of the scroll bar
			BackgroundColor3 = Theme.Panel.FaceBottom,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 12) }),
			Name_ = e(OutlinedText, {
				Text = cfg.RankNames[row.Rank] or `Rank {row.Rank}`,
				Size = UDim2.new(0.5, -12, 0.78, 0),
				Position = UDim2.new(0, 12, 0.11, 0),
				XAlignment = Enum.TextXAlignment.Left,
			}),
			Chance = e(OutlinedText, {
				Text = if row.After
					then `{percent(row.Now)}  ->  <font color="#FFE14A">{percent(row.After)}</font>`
					else percent(row.Now),
				RichText = true,
				Size = UDim2.new(0.5, -24, 0.78, 0),
				Position = UDim2.fromScale(0.5, 0.11),
				XAlignment = Enum.TextXAlignment.Right,
			}),
		})
	end
	rows.Back = e(Kit.Button, {
		Text = "BACK",
		Colors = Theme.Colors.Gray,
		Size = UDim2.new(1, 0, 0, props.ButtonH),
		LayoutOrder = 99,
		OnClick = function()
			State.ShowOdds(nil)
		end,
	})
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		ZIndex = 60,
	}, {
		Box = e("ScrollingFrame", {
			Size = UDim2.fromScale(0.8, 0.94),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Panel.Face,
			BorderSizePixel = 0,
			ScrollBarThickness = 10,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
		}, {
			Pad = e("UIPadding", {
				PaddingTop = UDim.new(0, 14),
				PaddingLeft = UDim.new(0, 18),
				PaddingRight = UDim.new(0, 18),
				PaddingBottom = UDim.new(0, 14),
			}),
			List = e(
				"Frame",
				{ Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 },
				rows
			),
		}),
	})
end

local function LuckCard(props: { LayoutOrder: number, ButtonH: number, Clock: any, Reduced: boolean, Touch: boolean })
	local multiplier = useWorkspaceAttribute("ServerLuckMultiplier") or 1
	local ends = useWorkspaceAttribute("ServerLuckEnds") or 0
	-- the ladder: always the server's NEXT step and its price; MAX + the timer at the top
	local card = ServerLuck.Card(multiplier)
	local cfg = ShopConfig.ServerLuck
	local step = card.Next
	-- clover on the left, "BOOST Server Luck!" + the timer + "x1 > x2" centred in the
	-- middle, the price on the right, everything inside the card and vertically centred.
	local touch = props.Touch
	local height = if touch then math.max(210, props.ButtonH + 100) else math.max(250, props.ButtonH + 130)
	local icon = math.floor(height * 0.8)
	local pad = 24
	local priceW = 330
	local midX = pad + icon + pad
	local midW = -(midX + pad + priceW + pad)
	local function middle(y: number, h: number)
		return UDim2.new(1, midW, 0, h), UDim2.fromOffset(midX, y)
	end
	local titleH = if touch then 58 else 68
	local subH = if touch then 34 else 38
	local upH = if touch then 78 else 96
	local top = math.floor((height - (titleH + subH + upH)) / 2)
	local titleSize, titlePos = middle(top, titleH)
	local subSize, subPos = middle(top + titleH, subH)
	local upSize, upPos = middle(top + titleH + subH, upH)
	return cardFrame(
		{ Name = "Luck", Height = height, LayoutOrder = props.LayoutOrder, Color = cfg.Color, Color2 = cfg.Color2 },
		{
			Rays = e(ShopKit.Rays, {
				Clock = props.Clock,
				Reduced = props.Reduced,
				Color = Color3.fromRGB(255, 255, 200),
				Size = UDim2.fromOffset(height * 1.3, height * 1.3),
				Position = UDim2.new(0, pad + icon / 2, 0.5, 0),
			}),
			Clover = e("Frame", {
				Size = UDim2.fromOffset(icon, icon),
				Position = ShopKit.motion(props.Clock, props.Reduced, "Bob"):map(function(bob: number)
					return UDim2.new(0, pad + icon / 2, 0.5, bob)
				end),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.fromRGB(40, 190, 80),
				BackgroundTransparency = if hasArt("ShopLuck") then 1 else 0,
				ZIndex = 3,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				Art = hasArt("ShopLuck") and e(MenuIcon, {
					Name = "ShopLuck",
					Size = UDim2.fromScale(1, 1),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					ZIndex = 3,
				}),
			}),
			Title = e(OutlinedText, {
				Text = `<font color="#FFF36B">{cfg.Boost}</font> {cfg.Title}`,
				RichText = true,
				Size = titleSize,
				Position = titlePos,
				StrokeThickness = 5,
				ZIndex = 3,
			}),
			Sub = e(OutlinedText, {
				Text = props.Clock:map(function()
					local left, text = ShopLogic.TimeLeft(ends, workspace:GetServerTimeNow())
					if left <= 0 then
						return `Lasts {Events.ServerLuck.Seconds // 60} min for everyone`
					end
					return `x{multiplier} ends in {text}`
				end),
				Size = subSize,
				Position = subPos,
				StrokeThickness = 3,
				ZIndex = 3,
			}),
			Upgrade = e(OutlinedText, {
				Text = if step
					then `<font color="#FFFFFF">x{card.Now}</font>  ▶  <font color="#FFE14A">x{step.Level}</font>`
					else `<font color="#FFE14A">x{card.Now}</font>  MAX`,
				RichText = true,
				Size = upSize,
				Position = upPos,
				StrokeThickness = 6,
				ZIndex = 3,
			}),
			-- no ODDS button on the Server Luck card (the LuckOdds list stays in the code, unused)
			Max = not step and e(ShopKit.Price, {
				Text = "MAX",
				Done = "MAX",
				Size = UDim2.fromOffset(priceW, props.ButtonH),
				Position = UDim2.new(1, -pad, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Clock = props.Clock,
				Reduced = props.Reduced,
				OnClick = function() end,
			}),
			Buy = step and e(PriceRow, {
				Key = step.ProductKey,
				Height = props.ButtonH,
				Size = UDim2.fromOffset(priceW, props.ButtonH),
				Position = UDim2.new(1, -pad, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Clock = props.Clock,
				Reduced = props.Reduced,
			}),
		}
	)
end

-- Egg card sizes (ref px; one wide card per egg). Touch: the whole card with its buy row
-- fits the first screen of a 667x330 phone under the tabs (scroll ~600 ref px there, scale ~0.35: 36 ref px = 12 px);
-- mouse: the section title + the first card fit the first screen too.
local function eggLayout(touch: boolean, buttonH: number)
	local layout = {
		Pad = 16,
		Title = if touch then 72 else 76,
		Sub = if touch then 40 else 42,
		Tiles = if touch then 250 else 236, -- the pet row under the title line (incl. the rarest pet's name)
		Name = if touch then 38 else 34, -- the rarest pet's rarity name over its tile
		Band = if touch then 36 else 30, -- min height of a tile's chance text (>= 12 screen px on a phone)
		Caption = if touch then 36 else 34, -- under each price button
		EggCol = if touch then 330 else 320, -- the egg's column on the left
		Height = 0,
	}
	layout.Height = layout.Pad + layout.Title + layout.Sub + layout.Tiles + 10 + buttonH + layout.Caption + layout.Pad
	return layout
end

local function sequence(hexes: { string }): ColorSequence
	local points = {}
	for index, hex in hexes do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / math.max(1, #hexes - 1), ShopKit.color(hex)))
	end
	return ColorSequence.new(points)
end

-- Rainbow outlined text (the rarest pet's rarity name).
local function RainbowText(props: { Text: string, Size: UDim2, Position: UDim2, AnchorPoint: Vector2?, ZIndex: number })
	return e("TextLabel", {
		Text = props.Text,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = props.ZIndex,
	}, {
		Gradient = e("UIGradient", { Color = sequence(ShopConfig.EggCards.Rainbow) }),
		Stroke = e("UIStroke", { Color = Theme.Panel.Outline, Thickness = 4, LineJoinMode = Enum.LineJoinMode.Round }),
	})
end

-- One pet inside the egg: a dark frame with its 3D picture and its REAL chance bottom-right (Logic/EggRoll.OddsRows).
-- The rarest gets a turning rainbow frame and its rarity name in rainbow text above it.
local function EggPetTile(props: {
	Row: EggRoll.OddsRow,
	Size: number,
	Band: number,
	NameH: number,
	Rarest: boolean,
	Order: number,
	Clock: any,
	Reduced: boolean,
})
	local rarity = Rarities.ById[props.Row.Rarity]
	local color = if rarity then ShopKit.color(rarity.Color) else Theme.Text
	local size = props.Size
	local band = math.max(props.Band, math.floor(size * 0.3))
	return e("Frame", {
		LayoutOrder = props.Order,
		Size = UDim2.fromOffset(size, size + (if props.Rarest then props.NameH else 0)),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		Name_ = props.Rarest and e(RainbowText, {
			Text = string.upper(if rarity then rarity.Name else props.Row.Rarity),
			Size = UDim2.new(1, 20, 0, props.NameH),
			Position = UDim2.fromScale(0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0),
			ZIndex = 6,
		}),
		Box = e("Frame", {
			Size = UDim2.fromOffset(size, size),
			Position = UDim2.fromScale(0, 1),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = if props.Rarest then Color3.fromRGB(70, 48, 12) else Color3.fromRGB(26, 14, 40),
			BackgroundTransparency = 0.25,
			ZIndex = 3,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
			Stroke = e("UIStroke", {
				Color = if props.Rarest then Color3.new(1, 1, 1) else color:Lerp(Color3.new(0, 0, 0), 0.35),
				Thickness = if props.Rarest then 7 else 4,
			}, {
				Glow = props.Rarest and e("UIGradient", {
					Color = sequence(ShopConfig.EggCards.Rainbow),
					Rotation = if props.Reduced
						then 45
						else props.Clock:map(function(t: number)
							return (t * 90) % 360
						end),
				}),
			}),
			Icon = e(PetIcon, {
				PetId = props.Row.PetId,
				Mutation = "None",
				Size = UDim2.new(1, -8, 1, -8),
				Position = UDim2.fromOffset(4, 4),
			}),
			Chance = e(OutlinedText, {
				Text = props.Row.Percent,
				Size = UDim2.new(0.92, 0, 0, band),
				Position = UDim2.new(1, -6, 1, -4),
				AnchorPoint = Vector2.new(1, 1),
				XAlignment = Enum.TextXAlignment.Right,
				Color = if props.Row.Chance < 0.1 then Color3.fromRGB(255, 226, 60) else Color3.new(1, 1, 1),
				StrokeThickness = 4,
				ZIndex = 5,
			}),
		}),
	})
end

-- Tile sizes from the most common (smallest) to the rarest (biggest), shrunk together until the row fits `width`.
local function tileSizes(count: number, biggest: number, width: number): { number }
	local smallest = biggest * ShopConfig.EggCards.SmallestTile
	local sizes, total = {}, 0
	for index = 1, count do
		local t = if count > 1 then (index - 1) / (count - 1) else 1
		local size = smallest + (biggest - smallest) * t
		sizes[index] = size
		total += size
	end
	local fit = math.min(1, (width - 10 * (count - 1)) / total)
	for index = 1, count do
		sizes[index] = math.floor(sizes[index] * fit)
	end
	return sizes
end

-- One wide egg card: a big 3D egg on the left over rays, the
-- badge + title + subtitle top-left, the pets in one growing row on the right with their real chances, and the buy
-- row along the bottom (x10, x3, x1 + the Regular egg's cash x1), or the NonRandom offer where paid random items are
-- restricted. No GIFT button on the card (gifting is the title-bar GIFT! menu).
local function EggCard(props: {
	Egg: Eggs.Egg,
	LayoutOrder: number,
	Width: number,
	ButtonH: number,
	Touch: boolean,
	Restricted: boolean,
	Cash: number,
	BestRate: number,
	Credits: number?,
	Clock: any,
	Reduced: boolean,
})
	local egg = props.Egg
	local cfg = ShopConfig.EggCards
	local look = (cfg :: any)[egg.Id] or cfg.Fallback
	local layout = eggLayout(props.Touch, props.ButtonH)
	local pad = layout.Pad
	local width = props.Width
	local height = layout.Height
	local odds = EggRoll.OddsRows(egg)
	local cashPrice = EggIncome.CashPrice(egg, props.BestRate)
	local best = 0
	for _, oddsRow in odds do
		local pet = Pets.ById[oddsRow.PetId]
		best = math.max(best, pet and pet.IncomePerSec or 0)
	end

	-- the pet row: right of the egg column, bottom-aligned on the buy row's top
	local rowTop = pad + layout.Title
	local rowH = layout.Sub + layout.Tiles
	local rowW = width - layout.EggCol - 2 * pad
	local sizes = tileSizes(#odds, rowH - layout.Name, rowW)
	local tiles: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, oddsRow in odds do
		tiles["Pet" .. index] = e(EggPetTile, {
			Row = oddsRow,
			Size = sizes[index],
			Band = layout.Band,
			NameH = layout.Name,
			Rarest = index == #odds,
			Order = index,
			Clock = props.Clock,
			Reduced = props.Reduced,
		})
	end

	-- the buy row: largest pack first, a caption under each button
	local buyH = props.ButtonH + layout.Caption
	local entries: { { Key: string?, Caption: string, Cash: boolean?, Free: boolean? } } = {}
	-- eggs the player owns unopened (data.EggCredits, e.g. a gift) open from here, first in the row
	if (props.Credits or 0) > 0 then
		table.insert(entries, { Caption = `You have {props.Credits}`, Free = true })
	end
	if props.Restricted then
		local pet = Pets.ById[egg.NonRandom.PetId]
		table.insert(entries, {
			Key = egg.NonRandom.ProductKey,
			Caption = `{cfg.DirectCaption} {if pet then pet.Name else egg.NonRandom.PetId}`,
		})
	else
		for index = #Eggs.Amounts, 1, -1 do
			local amount = Eggs.Amounts[index]
			table.insert(entries, { Key = egg.ProductKeys[amount], Caption = cfg.Captions[amount] or `{amount} Eggs` })
		end
	end
	if cashPrice then
		table.insert(entries, { Caption = cfg.CashCaption, Cash = true })
	end
	local count = #entries
	local buttons: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 14),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, entry in entries do
		local button
		if entry.Free then
			button = e(ShopKit.Price, {
				Text = "OPEN FREE",
				Colors = Theme.Colors.Gold,
				Size = UDim2.new(1, 0, 0, props.ButtonH),
				Clock = props.Clock,
				Reduced = props.Reduced,
				Delay = index * 0.15,
				OnClick = function()
					Kit.Invoke("OpenEggCredit", nil, egg.Id)
				end,
			})
		elseif entry.Cash then
			button = e(ShopKit.Price, {
				Text = Format.Cash(cashPrice :: number),
				Colors = if props.Cash >= (cashPrice :: number) then Theme.Colors.Gold else Theme.Colors.Gray,
				Size = UDim2.new(1, 0, 0, props.ButtonH),
				Clock = props.Clock,
				Reduced = props.Reduced,
				Delay = index * 0.15,
				OnClick = function()
					Kit.Invoke("OpenEggCash", nil, egg.Id)
				end,
			})
		else
			button = e(PriceRow, {
				Key = entry.Key :: string,
				Height = props.ButtonH,
				Size = UDim2.new(1, 0, 0, props.ButtonH),
				Clock = props.Clock,
				Reduced = props.Reduced,
				Delay = index * 0.15,
			})
		end
		buttons["Buy" .. index] = e("Frame", {
			LayoutOrder = index,
			Size = UDim2.new(1 / count, -math.ceil(14 * (count - 1) / count), 1, 0),
			BackgroundTransparency = 1,
		}, {
			Button = button,
			Caption = e(OutlinedText, {
				Text = entry.Caption,
				Size = UDim2.new(1, 0, 0, layout.Caption),
				Position = UDim2.fromOffset(0, props.ButtonH),
				StrokeThickness = 3,
				ZIndex = 5,
			}),
		})
	end

	-- the egg: big, on the left, from under the title line down over the buy row's top edge a little
	local eggTop = pad + layout.Title + layout.Sub - 10
	local eggSize = height - pad - buyH + 34 - eggTop
	local eggX = pad + layout.EggCol / 2
	local titleW = width - 2 * pad - (if look.Badge ~= "" then 200 else 0)
	-- 2D art slots (ChatGPT illustrations); "" keeps the gradient body / the 3D egg
	local fx = cfg.Effects
	local eggKey, bgKey = "EggArt" .. egg.Id, "EggCardBg" .. egg.Id
	local eggArt, bgArt = hasArt(eggKey), hasArt(bgKey)
	-- twinkling sparkles around the egg: a fixed set (bounded), each fading in and out on its own phase; only while the
	-- window is open (the clock), none under ReducedMotion
	local sparkles: { [string]: any } = {}
	if not props.Reduced then
		for index = 1, fx.Sparkles do
			local angle = (index - 1) / fx.Sparkles * 2 * math.pi + 0.4
			local ring = if index % 2 == 0 then 0.46 else 0.38
			local size = if index % 3 == 0 then 30 else 20
			local phase = index * 0.37
			sparkles["S" .. index] = e("Frame", {
				Size = UDim2.fromOffset(size, size),
				Position = UDim2.fromScale(0.5 + math.cos(angle) * ring, 0.5 + math.sin(angle) * ring),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = 45,
				BackgroundColor3 = Color3.fromRGB(255, 250, 210),
				BorderSizePixel = 0,
				BackgroundTransparency = props.Clock:map(function(t: number)
					local wave = math.sin((t / fx.SparkleSeconds + phase) * 2 * math.pi)
					return 1 - math.max(0, wave) * 0.9
				end),
				ZIndex = 4,
			}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.2, 0) }) })
		end
	end
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClipsDescendants = true,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) }),
		Frame = e("UIStroke", {
			Color = Color3.new(1, 1, 1),
			Thickness = 7,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, {
			Gradient = e("UIGradient", { Color = sequence(look.Frame), Rotation = 30 }),
		}),
		Body = e("UIGradient", { Color = sequence(look.Body), Rotation = 15 }),
		-- the illustrated banner (AssetsIds/Ui EggCardBg<Id>, ~3:1) behind everything, darker at the bottom so the buy
		-- row reads; "" = the gradient body above
		Background = bgArt and e("ImageLabel", {
			Image = (Ui :: any)[bgKey],
			ScaleType = Enum.ScaleType.Crop,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 0,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) }) }),
		BottomShade = bgArt and e("Frame", {
			Size = UDim2.fromScale(1, 0.5),
			Position = UDim2.fromScale(0, 1),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) }),
			Fade = e("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new(1, 1 - fx.BottomShade),
			}),
		}),
		Gloss = not bgArt and e("Frame", {
			Size = UDim2.new(1, -24, 0, pad + layout.Title),
			Position = UDim2.fromOffset(12, 6),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.85,
			BorderSizePixel = 0,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0, 20) }) }),
		Rays = e(ShopKit.Rays, {
			Clock = props.Clock,
			Reduced = props.Reduced,
			Color = Color3.fromRGB(255, 250, 220),
			Size = UDim2.fromOffset(eggSize * 1.9, eggSize * 1.9),
			Position = UDim2.fromOffset(eggX, eggTop + eggSize / 2),
			ZIndex = 1,
		}),
		-- a soft glow behind the egg that pulses slowly (still under ReducedMotion)
		Glow = e("Frame", {
			Size = if props.Reduced
				then UDim2.fromOffset(eggSize * 0.8, eggSize * 0.8)
				else props.Clock:map(function(t: number)
					local k = 0.8 * (1 + fx.GlowPulse * math.sin(t / fx.GlowPulseSeconds * 2 * math.pi))
					return UDim2.fromOffset(eggSize * k, eggSize * k)
				end),
			Position = UDim2.fromOffset(eggX, eggTop + eggSize / 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = ShopKit.color(egg.Color),
			BackgroundTransparency = 0.55,
			ZIndex = 2,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
		Sparkles = not props.Reduced and e("Frame", {
			Size = UDim2.fromOffset(eggSize * 1.5, eggSize * 1.3),
			Position = UDim2.fromOffset(eggX, eggTop + eggSize / 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, sparkles),
		Shine = not props.Reduced and e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) }),
			Band = e("UIGradient", {
				Rotation = 20,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.44, 1),
					NumberSequenceKeypoint.new(0.5, 0.3),
					NumberSequenceKeypoint.new(0.56, 1),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Offset = props.Clock:map(function(t: number)
					local at = (t + props.LayoutOrder * 1.3) % fx.ShineEverySeconds
					return Vector2.new(if at < fx.ShineSeconds then at / fx.ShineSeconds * 2 - 1 else -2, 0)
				end),
			}),
		}),
		Badge = look.Badge ~= "" and e("Frame", {
			Size = UDim2.fromOffset(180, layout.Title - 12),
			Position = UDim2.fromOffset(pad, pad + 6),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Rotation = ShopKit.motion(props.Clock, props.Reduced, "Wiggle", props.LayoutOrder * 0.4),
			ZIndex = 6,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 12) }),
			Stroke = e("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4 }),
			Gradient = e("UIGradient", { Color = sequence(cfg.Rainbow) }),
			Label = e(OutlinedText, {
				Text = look.Badge,
				Size = UDim2.fromScale(0.86, 0.8),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeThickness = 4,
				ZIndex = 7,
			}),
		}),
		Title = e(OutlinedText, {
			Text = string.upper(egg.Name),
			Size = UDim2.fromOffset(math.min(titleW, 760), layout.Title),
			Position = UDim2.fromOffset(pad + (if look.Badge ~= "" then 200 else 0), pad),
			XAlignment = Enum.TextXAlignment.Left,
			Color = ShopKit.color(cfg.TitleColor),
			StrokeThickness = 6,
			ZIndex = 6,
		}),
		Sub = e(OutlinedText, {
			Text = string.format(look.Subtitle, Format.Cash(best)),
			Size = UDim2.fromOffset(math.min(width - 2 * pad, 760), layout.Sub),
			Position = UDim2.fromOffset(pad + (if look.Badge ~= "" then 200 else 0), pad + layout.Title),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 4,
			ZIndex = 6,
		}),
		-- the egg: the 2D illustration (AssetsIds/Ui EggArt<Id>) with a gentle bob, else the 3D egg (Common/EggView),
		-- bobbing and wiggling
		Egg = if eggArt
			then e("ImageLabel", {
				Image = (Ui :: any)[eggKey],
				ScaleType = Enum.ScaleType.Fit,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(eggSize * fx.ArtScale, eggSize * fx.ArtScale),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = ShopKit.motion(props.Clock, props.Reduced, "Bob", props.LayoutOrder * 0.4)
					:map(function(bob: number)
						return UDim2.fromOffset(eggX, eggTop + eggSize * (0.5 - fx.ArtLift) + bob)
					end),
				ZIndex = 3,
			})
			else e(EggView, {
				EggId = egg.Id,
				Size = UDim2.fromOffset(eggSize, eggSize),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = ShopKit.motion(props.Clock, props.Reduced, "Bob", props.LayoutOrder * 0.4)
					:map(function(bob: number)
						return UDim2.fromOffset(eggX, eggTop + eggSize / 2 + bob)
					end),
				Rotation = ShopKit.motion(props.Clock, props.Reduced, "Wiggle", 0.9 + props.LayoutOrder * 0.5),
				ZIndex = 3,
			}),
		Tiles = e("Frame", {
			Size = UDim2.fromOffset(rowW, rowH),
			Position = UDim2.fromOffset(pad + layout.EggCol, rowTop),
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, tiles),
		Buttons = e("Frame", {
			Size = UDim2.new(1, -2 * pad, 0, buyH),
			Position = UDim2.new(0, pad, 1, -pad),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, buttons),
	})
end

local function Tag(props: { Text: string, Clock: any, Reduced: boolean, Delay: number })
	return e("Frame", {
		-- wide enough that "BEST VALUE" reads >= 12 px on a 667x330 phone (#147, now on the first screen)
		Size = UDim2.fromOffset(264, 60),
		Position = UDim2.new(1, -6, 0, 6),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = ShopKit.color(ShopConfig.TagColors[props.Text] or "#FF4F8B"),
		Rotation = ShopKit.motion(props.Clock, props.Reduced, "Wiggle", props.Delay),
		ZIndex = 8,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 3 }),
		Label = e(OutlinedText, {
			Text = props.Text,
			Size = UDim2.fromScale(0.86, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 9,
		}),
	})
end

-- Icon layout per pack tier (1..4): count, icon size (ref px) and offsets from the pile centre, back to front.
local PILES = {
	{ Size = 120, At = { { 0, 0 } } },
	{ Size = 104, At = { { -30, 6 }, { 30, 10 } } },
	{ Size = 98, At = { { 0, -30 }, { -42, 16 }, { 42, 16 } } },
	{ Size = 92, At = { { -28, -44 }, { 28, -44 }, { -56, 10 }, { 0, 16 }, { 56, 10 }, { 0, -6 } } },
}

-- The pack art: one icon at tier 1 up to a heap of six with a glow at the top tier; the whole pile bobs.
local function PackPile(props: {
	Icon: string,
	Art: string?,
	Tier: number,
	Clock: any,
	Reduced: boolean,
	Delay: number,
	Color: string,
})
	local art = props.Art ~= nil and hasArt(props.Art)
	local pile = if art then { Size = 170, At = { { 0, 0 } } } else PILES[math.clamp(props.Tier, 1, #PILES)]
	local iconName = if art then props.Art :: string else props.Icon
	local children: { [string]: any } = {}
	if props.Tier >= #PILES then
		children.Glow = e("Frame", {
			Size = UDim2.fromOffset(200, 200),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(255, 236, 140),
			BackgroundTransparency = 0.6,
			ZIndex = 2,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end
	for index, at in pile.At do
		children["Icon" .. index] = e("Frame", {
			Size = UDim2.fromOffset(pile.Size, pile.Size),
			Position = UDim2.new(0.5, at[1], 0.5, at[2]),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = if art then 0 else (index % 3 - 1) * 9,
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, { Image = e(MenuIcon, { Name = iconName, ZIndex = 3 }) })
	end
	return e("Frame", {
		Size = UDim2.fromOffset(190, 160),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = ShopKit.motion(props.Clock, props.Reduced, "Bob", props.Delay):map(function(bob: number)
			return UDim2.new(0.5, 0, 0, 100 + bob)
		end),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, children)
end

local function PackCard(props: {
	Key: string,
	Icon: string,
	Tier: number,
	Gives: string,
	Tag: string?,
	Width: number,
	ButtonH: number,
	LayoutOrder: number,
	Color: string,
	Clock: any,
	Reduced: boolean,
})
	local product = Products.Products[props.Key]
	local height = 300 + props.ButtonH
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.fromOffset(props.Width, height),
		BackgroundColor3 = Theme.Panel.Face,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 20) }),
		Stroke = e("UIStroke", { Color = ShopKit.color(props.Color), Thickness = 4 }),
		Glow = e("UIGradient", {
			Color = ColorSequence.new(Theme.Panel.Face, ShopKit.color(props.Color):Lerp(Theme.Panel.FaceBottom, 0.55)),
			Rotation = 90,
		}),
		Rays = e(ShopKit.Rays, {
			Clock = props.Clock,
			Reduced = props.Reduced,
			Color = ShopKit.color(props.Color),
			Size = UDim2.fromOffset(230, 230),
			Position = UDim2.new(0.5, 0, 0, 100),
		}),
		Icon = e(PackPile, {
			Icon = props.Icon,
			Art = props.Key,
			Tier = props.Tier,
			Clock = props.Clock,
			Reduced = props.Reduced,
			Delay = props.LayoutOrder * 0.3,
			Color = props.Color,
		}),
		Tag = props.Tag and e(
			Tag,
			{ Text = props.Tag, Clock = props.Clock, Reduced = props.Reduced, Delay = props.LayoutOrder * 0.4 }
		),
		Title = e(OutlinedText, {
			Text = product.Name,
			Size = UDim2.new(1, -20, 0, 46),
			Position = UDim2.fromOffset(10, 176),
			ZIndex = 3,
		}),
		Gives = e(OutlinedText, {
			Text = props.Gives,
			Size = UDim2.new(1, -20, 0, 62),
			Position = UDim2.fromOffset(10, 224),
			Color = ShopKit.color(props.Color):Lerp(Color3.new(1, 1, 1), 0.35),
			StrokeThickness = 4,
			ZIndex = 3,
		}),
		Buy = e(PriceRow, {
			Key = props.Key,
			Height = props.ButtonH,
			Size = UDim2.new(1, -20, 0, props.ButtonH),
			Position = UDim2.new(0.5, 0, 1, -10),
			AnchorPoint = Vector2.new(0.5, 1),
			Clock = props.Clock,
			Reduced = props.Reduced,
			Delay = props.LayoutOrder * 0.2,
		}),
	})
end

local function PassCard(props: {
	Key: string,
	Width: number,
	ButtonH: number,
	LayoutOrder: number,
	Clock: any,
	Reduced: boolean,
})
	local pass = Products.Passes[props.Key]
	local owned = usePlayerAttribute("Pass_" .. props.Key) == true
	local color = ShopConfig.PassColors[props.Key] or "#4FA8FF"
	local big = if props.Key == "ExtraSlots" then "+4" else `x{pass.Multiplier or 2}`
	local art = hasArt("Pass" .. props.Key)
	local height = 330 + props.ButtonH
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.fromOffset(props.Width, height),
		BackgroundColor3 = Theme.Panel.Face,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 20) }),
		Stroke = e("UIStroke", { Color = ShopKit.color(color), Thickness = 4 }),
		Rays = e(ShopKit.Rays, {
			Clock = props.Clock,
			Reduced = props.Reduced,
			Color = ShopKit.color(color),
			Size = UDim2.fromOffset(250, 250),
			Position = UDim2.new(0.5, 0, 0, 106),
		}),
		Circle = e("Frame", {
			Size = UDim2.fromOffset(150, 150),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = ShopKit.motion(props.Clock, props.Reduced, "Bob", props.LayoutOrder * 0.5)
				:map(function(bob: number)
					return UDim2.new(0.5, 0, 0, 106 + bob)
				end),
			BackgroundColor3 = ShopKit.color(color),
			BackgroundTransparency = if art then 1 else 0,
			ZIndex = 3,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = not art and e("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 6 }),
			Art = art and e(MenuIcon, {
				Name = "Pass" .. props.Key,
				Size = UDim2.fromScale(1.25, 1.25),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				ZIndex = 3,
			}),
			Big = e(OutlinedText, {
				Text = big,
				Size = if art then UDim2.fromScale(0.62, 0.42) else UDim2.fromScale(0.78, 0.6),
				Position = if art then UDim2.fromScale(0.82, 0.86) else UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Color = Color3.fromRGB(255, 230, 80),
				StrokeThickness = 5,
				ZIndex = 4,
			}),
		}),
		Title = e(OutlinedText, {
			Text = pass.Name,
			Size = UDim2.new(1, -20, 0, 58),
			Position = UDim2.fromOffset(10, 196),
			StrokeThickness = 5,
			ZIndex = 3,
		}),
		Text = e(OutlinedText, {
			Text = ShopConfig.PassText[props.Key] or "",
			Size = UDim2.new(1, -24, 0, 40),
			Position = UDim2.fromOffset(12, 260),
			Color = Theme.TextMuted,
			ZIndex = 3,
		}),
		Buy = e(PriceRow, {
			Key = props.Key,
			Owned = owned,
			Height = props.ButtonH,
			Size = UDim2.new(1, -20, 0, props.ButtonH),
			Position = UDim2.new(0.5, 0, 1, -10),
			AnchorPoint = Vector2.new(0.5, 1),
			Clock = props.Clock,
			Reduced = props.Reduced,
			Delay = props.LayoutOrder * 0.25,
		}),
	})
end

local function row(order: number, height: number, children: { [string]: any })
	children.Layout = e("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	return e("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundTransparency = 1,
	}, children)
end

local function Subtitle(props: { Text: string, LayoutOrder: number })
	return e(OutlinedText, {
		Text = props.Text,
		Size = UDim2.new(1, -18, 0, 50),
		LayoutOrder = props.LayoutOrder,
		XAlignment = Enum.TextXAlignment.Left,
		Color = Theme.TextMuted,
	})
end

local function GiftPicker(props: { Key: string, ButtonH: number })
	local players, setPlayers = React.useState(Players:GetPlayers())
	React.useEffect(function()
		local function refresh()
			setPlayers(Players:GetPlayers())
		end
		local added = Players.PlayerAdded:Connect(refresh)
		local removed = Players.PlayerRemoving:Connect(function()
			task.defer(refresh)
		end)
		return function()
			added:Disconnect()
			removed:Disconnect()
		end
	end, {})
	local list: { [string]: any } = {
		Layout = e("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		Header = e(OutlinedText, { Text = ShopConfig.Gift.Title, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 0 }),
	}
	local count = 0
	for _, other in players do
		if other ~= Players.LocalPlayer then
			count += 1
			list["P" .. other.UserId] = e(Kit.Button, {
				Text = other.DisplayName,
				Colors = Theme.Colors.Blue,
				Size = UDim2.new(1, 0, 0, props.ButtonH),
				LayoutOrder = count,
				OnClick = function()
					ShopKit.OpenGift(nil)
					Kit.Invoke("RequestGift", function(ok, message)
						if not ok and message then
							Notify:ShowError(if message == "SOON" then "Coming soon!" else message)
						end
					end, props.Key, other.UserId)
				end,
			})
		end
	end
	if count == 0 then
		list.Empty = e(OutlinedText, {
			Text = ShopConfig.Gift.Empty,
			Size = UDim2.new(1, 0, 0, 50),
			LayoutOrder = 1,
			Color = Theme.TextMuted,
		})
	end
	list.Cancel = e(Kit.Button, {
		Text = "CANCEL",
		Colors = Theme.Colors.Gray,
		Size = UDim2.new(1, 0, 0, props.ButtonH),
		LayoutOrder = 999,
		OnClick = function()
			ShopKit.OpenGift(nil)
		end,
	})
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		ZIndex = 70,
	}, {
		Box = e("ScrollingFrame", {
			Size = UDim2.fromScale(0.5, 0.9),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Panel.Face,
			BorderSizePixel = 0,
			ScrollBarThickness = 10,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 20) }),
			Pad = e("UIPadding", {
				PaddingTop = UDim.new(0, 14),
				PaddingLeft = UDim.new(0, 18),
				PaddingRight = UDim.new(0, 18),
				PaddingBottom = UDim.new(0, 14),
			}),
			List = e(
				"Frame",
				{ Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 },
				list
			),
		}),
	})
end

-- Title-bar GIFT!: everything that can be gifted (Config/Products.Giftable + the passes), each opens the picker.
local function GiftMenu(props: { ButtonH: number })
	local list: { [string]: any } = {
		Layout = e("UIGridLayout", {
			CellSize = UDim2.new(0.5, -6, 0, props.ButtonH),
			CellPadding = UDim2.fromOffset(12, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, key in ShopKit.GiftMenuKeys() do
		local product = Products.Passes[key] or Products.Products[key]
		list[key] = e(Kit.Button, {
			Text = `{product.Name}  {ShopKit.Robux(product.Robux)}`,
			Colors = Theme.Colors.Blue,
			Size = UDim2.new(1, 0, 0, props.ButtonH),
			LayoutOrder = index,
			OnClick = function()
				if not ShopKit.GiftInert(key) then
					ShopKit.OpenGift(key)
				end
			end,
		})
	end
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		ZIndex = 70,
	}, {
		Box = e("Frame", {
			Size = UDim2.fromScale(0.86, 0.94),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Panel.Face,
			ZIndex = 71,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 20) }),
			Title = e(OutlinedText, {
				Text = ShopConfig.Gift.MenuTitle,
				Size = UDim2.new(1, -40, 0, 64),
				Position = UDim2.fromOffset(20, 12),
				ZIndex = 72,
			}),
			Scroll = e("ScrollingFrame", {
				Size = UDim2.new(1, -36, 1, -(96 + props.ButtonH + 24)),
				Position = UDim2.fromOffset(18, 86),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 10,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				ZIndex = 72,
			}, list),
			Cancel = e(Kit.Button, {
				Text = "CLOSE",
				Colors = Theme.Colors.Gray,
				Size = UDim2.new(1, -36, 0, props.ButtonH),
				Position = UDim2.new(0, 18, 1, -14),
				AnchorPoint = Vector2.new(0, 1),
				OnClick = function()
					ShopKit.OpenGift(nil)
				end,
			}),
		}),
	})
end

local function RailButton(props: { Section: any, Height: number, LayoutOrder: number, Size: UDim2, OnClick: () -> () })
	local color = ShopKit.color(props.Section.Color)
	return e(GameButton, {
		Colors = {
			Top = color:Lerp(Color3.new(1, 1, 1), 0.25),
			Bottom = color,
			Lip = color:Lerp(Color3.new(0, 0, 0), 0.4),
			Outline = Theme.Panel.Outline,
			TextStroke = Theme.Panel.Outline,
		},
		Size = props.Size,
		LayoutOrder = props.LayoutOrder,
		OnClick = props.OnClick,
	}, {
		-- a section whose rail art is not uploaded yet but names an egg draws that 3D egg instead (Eggs)
		Icon = if props.Section.Egg and not hasArt(props.Section.Icon)
			then e(EggView, {
				EggId = props.Section.Egg,
				Size = UDim2.fromScale(0.5, 0.56),
				Position = UDim2.fromScale(0.25, 0.04),
				ZIndex = 7,
			})
			else e(MenuIcon, {
				Name = props.Section.Icon,
				Size = UDim2.fromScale(0.5, 0.56),
				Position = UDim2.fromScale(0.25, 0.04),
				ZIndex = 7,
			}),
		Label = e(OutlinedText, {
			Text = props.Section.Rail,
			Size = UDim2.fromScale(0.9, 0.32),
			Position = UDim2.fromScale(0.05, 0.62),
			ZIndex = 7,
		}),
	})
end

local function ShopBody()
	local scale = ShopKit.useWindowScale(W.Width, W.Height, W.MaxScreen)
	local touch = IsTouch.use()
	local clock = ShopKit.useClock()
	local reduced = React.useRef(Juice.Reduced()).current :: boolean
	local pets = useDataValue({ "Pets" }) or {}
	local eggCredits = useDataValue({ "EggCredits" }) or {}
	local plot = useDataValue({ "Plot" }) or {}
	local power = useDataValue({ "Power" }) or 0
	local cash = useDataValue({ "Cash" }) or 0
	-- nil until the server checked PolicyService: treat as restricted (never show a random offer by mistake)
	local restricted = usePlayerAttribute("PaidRandomRestricted") ~= false
	local giftKey = ShopKit.useGiftKey()
	local oddsId = State.useOdds()
	local scrollRef = React.useRef(nil :: ScrollingFrame?)
	local sectionRefs = React.useRef({} :: { [string]: Frame })

	React.useEffect(function()
		return function()
			ShopKit.OpenGift(nil)
		end
	end, {})

	local buttonH = ShopKit.atLeast(110, 46, scale)
	local contentW = W.Width - 16 - 28
	local railW = if touch then 0 else W.RailWidth
	local tabsH = if touch then ShopKit.atLeast(110, 46, scale) else 0
	local scrollW = contentW - railW - (if touch then 0 else 14)
	local innerW = scrollW - 30
	local income = Packs.IncomePerSec(pets, plot)

	local function jump(id: string)
		local scroll = scrollRef.current
		local section = sectionRefs.current[id]
		if not scroll or not section then
			return
		end
		-- CanvasPosition is in screen px (measured 2026-11-26: under the window's UIScale it is clamped to
		-- AbsoluteCanvasSize - AbsoluteWindowSize); k = screen px per reference px, for the 6 ref px of air
		local k = scroll.AbsoluteSize.X / scrollW
		if k <= 0 then
			k = 1
		end
		local delta = section.AbsolutePosition.Y - scroll.AbsolutePosition.Y - 6 * k
		scroll.CanvasPosition = Vector2.new(0, math.max(0, scroll.CanvasPosition.Y + delta))
	end

	local function sectionFrame(id: string, order: number, children: { [string]: any })
		children.Layout = e("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder })
		return e("Frame", {
			LayoutOrder = order,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			ref = function(frame: Frame?)
				if frame then
					sectionRefs.current[id] = frame
				end
			end,
		}, children)
	end

	local titles: { [string]: string } = {}
	for _, section in ShopConfig.Sections do
		titles[section.Id] = section.Title
	end

	-- Eggs (first: the main donation), one wide card per egg stacked in Config/Shop.EggCards.Order. Touch: no section
	-- title, so the whole first card with its buy row is on the first screen under the tabs.
	local eggs: { [string]: any } = {
		Title = not touch
			and e(ShopKit.SectionTitle, { Text = titles.Eggs, LayoutOrder = 0, Clock = clock, Reduced = reduced }),
	}
	for index, eggId in ShopConfig.EggCards.Order do
		local egg = Eggs.ById[eggId]
		if not egg then
			continue
		end
		eggs[egg.Id] = e(EggCard, { -- keyed by the egg id: the card instance is named "Premium" / "Regular"
			Egg = egg,
			LayoutOrder = index,
			Width = innerW - 18,
			ButtonH = buttonH,
			Touch = touch,
			Restricted = restricted,
			Cash = cash,
			BestRate = EggIncome.BestRate(pets),
			Credits = eggCredits[egg.Id],
			Clock = clock,
			Reduced = reduced,
		})
	end

	-- Featured
	local featured: { [string]: any } = {
		Title = e(ShopKit.SectionTitle, { Text = titles.Featured, LayoutOrder = 0, Clock = clock, Reduced = reduced }),
		Luck = e(LuckCard, {
			LayoutOrder = 1,
			ButtonH = buttonH,
			Clock = clock,
			Reduced = reduced,
			Touch = touch,
		}),
	}

	-- Packs
	local cashW = math.floor((innerW - 18 - GAP * (#Products.CashPacks - 1)) / #Products.CashPacks)
	local cashCards: { [string]: any } = {}
	for index, key in Products.CashPacks do
		cashCards[key] = e(PackCard, {
			Key = key,
			Icon = "Cash",
			Tier = index,
			Gives = "+" .. Format.Cash(Packs.CashGrant(Products.Products[key], income)),
			Tag = ShopLogic.Tag(index),
			Width = cashW,
			ButtonH = buttonH,
			LayoutOrder = index,
			Color = "#3FCB5A",
			Clock = clock,
			Reduced = reduced,
		})
	end
	local powerW = math.floor((innerW - 18 - GAP * (#Products.PowerPacks - 1)) / #Products.PowerPacks)
	local powerCards: { [string]: any } = {}
	for index, key in Products.PowerPacks do
		powerCards[key] = e(PackCard, {
			Key = key,
			Icon = "Power",
			Tier = index + #Products.CashPacks - #Products.PowerPacks, -- the 3 power packs use the top 3 piles
			Gives = `+{Format.Short(Packs.PowerGrant(Products.Products[key], power))} Power`,
			Tag = ShopLogic.Tag(index + 1),
			Width = powerW,
			ButtonH = buttonH,
			LayoutOrder = index,
			Color = "#B86BFF",
			Clock = clock,
			Reduced = reduced,
		})
	end
	local packs = {
		Title = e(ShopKit.SectionTitle, { Text = titles.Packs, LayoutOrder = 0, Clock = clock, Reduced = reduced }),
		CashSub = e(Subtitle, {
			-- a new player has no income yet: no "$0/s" (it reads as broken)
			Text = if income > 0
				then `Cash packs: grow with your {Format.Cash(income)}/s`
				else "Cash packs: scale with your income",
			LayoutOrder = 1,
		}),
		Cash = row(2, 300 + buttonH, cashCards),
		PowerSub = e(Subtitle, { Text = "Power packs: grow with your power", LayoutOrder = 3 }),
		Power = row(4, 300 + buttonH, powerCards),
	}

	-- Gamepasses
	local passW = math.floor((innerW - 18 - GAP * (#Products.ShopPasses - 1)) / #Products.ShopPasses)
	local passCards: { [string]: any } = {}
	for index, key in Products.ShopPasses do
		passCards[key] = e(
			PassCard,
			{ Key = key, Width = passW, ButtonH = buttonH, LayoutOrder = index, Clock = clock, Reduced = reduced }
		)
	end
	local passes = {
		Title = e(ShopKit.SectionTitle, { Text = titles.Passes, LayoutOrder = 0, Clock = clock, Reduced = reduced }),
		Cards = row(1, 330 + buttonH, passCards),
	}

	-- Boosts (in-game cash; the items go to the Inventory's Items tab)
	local boosts = {
		Title = e(ShopKit.SectionTitle, { Text = titles.Boosts, LayoutOrder = 0, Clock = clock, Reduced = reduced }),
		Note = e(Subtitle, { Text = ShopConfig.BoostsNote, LayoutOrder = 1 }),
		Cards = e(BoostCards.Row, {
			Width = innerW - 18,
			ButtonH = buttonH,
			Clock = clock,
			Reduced = reduced,
			Cash = cash,
			LayoutOrder = 2,
		}),
	}

	local rail: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = if touch then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, section in ShopConfig.Sections do
		rail[section.Id] = e(RailButton, {
			Section = section,
			Height = buttonH,
			LayoutOrder = index,
			Size = if touch
				then UDim2.new(1 / #ShopConfig.Sections, -8, 1, 0)
				else UDim2.fromOffset(railW, math.max(buttonH, 170)),
			OnClick = function()
				jump(section.Id)
			end,
		})
	end

	-- Studio only: scenarios press a rail button through LocalPlayer attribute DebugShopSection (same jump()).
	React.useEffect(function()
		if not RunService:IsStudio() then
			return
		end
		local player = Players.LocalPlayer
		local last: string? = nil
		local connection = player:GetAttributeChangedSignal("DebugShopSection"):Connect(function()
			-- deferred signals: a nil -> id pair fires twice with the attribute already = id, and AbsolutePosition
			-- only updates on the next frame; one jump per new value, like one tap
			local id = player:GetAttribute("DebugShopSection")
			if type(id) == "string" and id ~= last then
				jump(id)
			end
			last = if type(id) == "string" then id else nil
		end)
		return function()
			connection:Disconnect()
		end
	end, { scrollW }) -- jump() reads scrollW; refs are stable

	return e(ShopKit.HeaderWindow, {
		Name = W.Name,
		Title = W.Title,
		Width = W.Width,
		Height = W.Height,
		MaxScreen = W.MaxScreen,
		Color = W.HeaderColor,
		Color2 = W.HeaderColor2,
		Scale = scale,
		HeaderButton = e(ShopKit.TitleGift, {
			Size = UDim2.fromOffset(ShopKit.atLeast(230, 46, scale), ShopKit.atLeast(96, 46, scale)),
			OnClick = function()
				ShopKit.OpenGift(ShopKit.GIFT_MENU)
			end,
		}),
	}, {
		Rail = e("Frame", {
			Size = if touch then UDim2.new(1, 0, 0, tabsH) else UDim2.new(0, railW, 1, 0),
			Position = if touch then UDim2.new() else UDim2.new(1, -railW, 0, 0),
			BackgroundTransparency = 1,
		}, rail),
		Scroll = e("ScrollingFrame", {
			ref = scrollRef,
			Size = UDim2.new(0, scrollW, 1, -(tabsH + (if touch then 10 else 0))),
			Position = UDim2.fromOffset(0, tabsH + (if touch then 10 else 0)),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 12,
			ScrollBarImageColor3 = Theme.TextMuted,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, {
			Layout = e("UIListLayout", { Padding = UDim.new(0, 24), SortOrder = Enum.SortOrder.LayoutOrder }),
			Eggs = sectionFrame("Eggs", 0, eggs),
			Featured = sectionFrame("Featured", 1, featured),
			Packs = sectionFrame("Packs", 2, packs),
			Passes = sectionFrame("Passes", 3, passes),
			Boosts = BoostsConfig.Enabled and sectionFrame("Boosts", 4, boosts) or nil,
			Bottom = e("Frame", { LayoutOrder = 9, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 }),
		}),
		LuckOdds = oddsId == ShopConfig.ServerLuck.OddsId and e(LuckOdds, { ButtonH = buttonH }),
		GiftMenu = giftKey == ShopKit.GIFT_MENU and e(GiftMenu, { ButtonH = buttonH }),
		GiftPicker = giftKey and giftKey ~= ShopKit.GIFT_MENU and e(GiftPicker, { Key = giftKey, ButtonH = buttonH }),
	})
end

local function ShopWindow()
	local current = State.useCurrent()
	if current ~= W.Name then
		return nil
	end
	return e(ShopBody)
end

return ShopWindow
