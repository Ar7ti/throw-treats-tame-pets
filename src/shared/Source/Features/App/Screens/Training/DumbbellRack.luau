--!strict
-- The dumbbell rack window: every dumbbell tier in ONE row of cards that
-- scrolls sideways, in the Food Shop's look (orange header, dark body, black-outlined cards in the tier's colour).
-- A card = name, "Tier N", the tier's hand dumbbell in 3D (Training/_DumbbellIcon: the real models, by name), its
-- XP per rep, and one button from Logic/Dumbbells.CardState: OWNED / EQUIPPED (dark), the next tier's price in green
-- (a tap buys it through the "Pad" sale) or red (a tap says how much is missing), and the tiers after it under a
-- dark veil with their price in grey (a tap says which tier comes first). Opened by standing on your BUY circle
-- (Controllers/DumbbellRack), at the next tier; closed by walking off or the X.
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
local Dumbbells = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Logic = require(ReplicatedStorage.Shared.Logic.Dumbbells)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local Kit = require(script.Parent.Parent.Shop._Kit)
local State = require(script.Parent.Parent.Shop._State)
local DumbbellIcon = require(script.Parent._DumbbellIcon)

local e = React.createElement

local LOOK = Dumbbells.Rack
local PAD = 28
local BUTTON_HEIGHT = 112 -- 1080p reference px: 44 px and more on a phone
local BLACK = Color3.new(0, 0, 0)

local function cardColours(hex: string, dim: boolean): (Color3, Color3)
	local hue, saturation, value = Color3.fromHex(hex):ToHSV()
	if dim then
		saturation *= 0.35
	end
	return Color3.fromHSV(hue, saturation * 0.55, math.min(1, value * 1.02 + 0.08)),
		Color3.fromHSV(hue, math.min(1, saturation * 1.05), value * 0.78)
end

local function buttonLook(state: string, tier: Dumbbells.Tier): (string, Theme.ColorSet)
	if state == "Current" then
		return LOOK.Current, Theme.Colors.Dark
	elseif state == "Owned" then
		return LOOK.Owned, Theme.Colors.Dark
	elseif state == "Buy" then
		return Format.Cash(tier.Price), Theme.Colors.Green
	elseif state == "Short" then
		return Format.Cash(tier.Price), Theme.Colors.Red
	end
	return Format.Cash(tier.Price), Theme.Colors.Gray
end

local function Card(props: {
	Index: number,
	Height: number,
	State: string,
	Cash: number?,
	Power: number?,
	ButtonHeight: number,
})
	local tier = Dumbbells.Tiers[props.Index]
	local locked = props.State == "Locked"
	local top, bottom = cardColours(tier.Color, locked)
	local text, colours = buttonLook(props.State, tier)
	local pictureTop = 132
	local buttonHeight = props.ButtonHeight
	local capText, capMaxed = Logic.CapText(props.Index, props.Power)
	local pictureHeight = props.Height - pictureTop - 62 - buttonHeight - 40
	return e("Frame", {
		Size = UDim2.fromOffset(LOOK.CardWidth, props.Height),
		LayoutOrder = props.Index,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) }),
		Gradient = e("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) }),
		-- your own tier is framed in green, the next one in gold
		Stroke = e("UIStroke", {
			Color = if props.State == "Current"
				then Color3.fromHex(LOOK.TierColor)
				elseif props.State == "Buy" or props.State == "Short" then Theme.Colors.Gold.Top
				else BLACK,
			Thickness = if props.State == "Current" or props.State == "Buy" or props.State == "Short" then 7 else 4,
		}),
		Title = e(OutlinedText, {
			Text = tier.Name,
			Size = UDim2.new(1, -24, 0, 58),
			Position = UDim2.fromOffset(12, 18),
			StrokeColor = BLACK,
			StrokeThickness = 5,
			ZIndex = 3,
		}),
		Tier = e(OutlinedText, {
			-- economy v3: the training level this dumbbell trains up to, or MAXED once the player is past it
			Text = capText,
			Color = Color3.fromHex(if capMaxed then Dumbbells.Cap.MaxedColor else LOOK.TierColor),
			Size = UDim2.new(1, -24, 0, 42),
			Position = UDim2.fromOffset(12, 80),
			StrokeColor = BLACK,
			StrokeThickness = 4,
			ZIndex = 3,
		}),
		Picture = e(DumbbellIcon, {
			Tier = props.Index,
			Size = UDim2.new(1, -30, 0, pictureHeight),
			Position = UDim2.fromOffset(15, pictureTop),
		}),
		Gain = e(OutlinedText, {
			-- the XP one rep really gives (Logic/Dumbbells.PerRep: the top tier keeps up with the level curve)
			Text = string.format(LOOK.GainText, Format.Short(Dumbbells.Xp(Logic.PerRep(props.Index, props.Power)))),
			Color = Color3.fromHex(LOOK.GainColor),
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.new(1, -30, 0, 50),
			Position = UDim2.new(0.5, 0, 1, -buttonHeight - 30),
			StrokeColor = BLACK,
			StrokeThickness = 4,
			ZIndex = 3,
		}),
		Veil = if locked
			then e("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = BLACK,
				BackgroundTransparency = LOOK.LockedTransparency,
				BorderSizePixel = 0,
				ZIndex = 2,
			}, { Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) }) })
			else nil,
		Action = e(GameButton, {
			Colors = colours,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -18),
			Size = UDim2.new(1, -40, 0, buttonHeight),
			CornerRadius = UDim.new(0.22, 0),
			OnClick = function()
				if props.State == "Buy" then
					Kit.Invoke(LOOK.Remote, function(ok: boolean)
						if ok then
							Notify:ShowSuccess(string.format(LOOK.Bought, tier.Name))
						end
					end, props.Index)
				elseif props.State == "Short" then
					local missing = tier.Price - (props.Cash or 0)
					Notify:ShowError(string.format(LOOK.NeedText, Format.Cash(math.max(1, missing))))
				elseif props.State == "Locked" then
					local first = Logic.LockedFirst(props.Saved)
					if first then
						Notify:ShowError(string.format(LOOK.LockedText, first.Name))
					end
				end
			end,
		}, {
			Label = e(OutlinedText, {
				Text = text,
				Size = UDim2.fromScale(0.86, 0.66),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeColor = BLACK,
				StrokeThickness = 4,
			}),
		}),
	})
end

local function DumbbellRack()
	local current = State.useCurrent()
	local scale = useUiScale()
	local cash = useDataValue({ "Cash" })
	local saved = useDataValue({ "DumbbellTier" })
	local power = useDataValue({ "Power" })
	local pop = Juice.usePopIn()
	local egg = Hud.useOverlay("Egg")
	local scrollRef = React.useRef(nil :: ScrollingFrame?)
	local shown = React.useRef(1) -- the window's final UIScale (scale x fit): CanvasPosition is in screen pixels
	local open = current == LOOK.Window

	-- it opens on the next tier (your own one is the card on its left) and follows it after each purchase
	React.useEffect(function()
		local scroll = scrollRef.current
		if not open or not scroll then
			return
		end
		local _, index = Dumbbells.Get(saved)
		local step = (LOOK.CardWidth + LOOK.CardGap) * shown.current
		scroll.CanvasPosition = Vector2.new(math.max(0, (index - 1) * step), 0)
	end, { open, saved } :: { any })

	if not open then
		return nil
	end
	-- under the top bar row, at most 0.92 of the room below it and the width less 24 px (#219)
	local placed = UiScale.windowFit(LOOK.Width, LOOK.Height, scale, 0.92, 24)
	local fit = placed.Scale / scale
	shown.current = scale * fit
	local bodyHeight = LOOK.Height - LOOK.HeaderHeight
	local closeSize = HudLayout.TouchRef(112, scale * fit) -- >= 44 screen px on a phone (invariant 6)
	local cardHeight = bodyHeight - 2 * PAD - 18
	local money = if type(cash) == "number" then cash else nil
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
	for index, tier in Dumbbells.Tiers do
		cards[tier.Id] = e(Card, {
			Index = index,
			Height = cardHeight,
			State = Logic.CardState(index, saved, money),
			Cash = money,
			Power = if type(power) == "number" then power else nil,
			Saved = saved,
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
				Size = UDim2.fromOffset(closeSize, closeSize),
				Position = UDim2.new(1, -14, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				OnClick = function()
					State.Close(LOOK.Window)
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

return DumbbellRack
