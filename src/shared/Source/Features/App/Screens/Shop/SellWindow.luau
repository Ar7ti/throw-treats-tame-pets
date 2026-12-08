--!strict
-- Sell window (#105, owner reference 2026-11-24): opened by walking onto the owner's Workspace.SellPlace
-- (Controllers/SellStall), closed by walking off or the X. Our own winter take on the reference layout: an icy teal
-- header with a snow cap, a value box (what the spare pets are worth + SELL ALL with a confirm step) and one
-- scrolling list of pet rows: picture, name in the rarity colour, rarity, mutation tag, $/s, sell price and a SELL
-- button that asks "SURE?" once before it sells. A pet on the plot cannot be sold here (pick it up first); SELL ALL
-- never touches a pet that is on the plot, in the hands or on the hotbar. The server decides every sale
-- (Services/PetInventory:SellAtStall); this window only asks with the price it showed.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local IconButton = require(Common.IconButton)
local MenuIcon = require(Common.MenuIcon)
local MutationLabel = require(Common.MutationLabel)
local OutlinedText = require(Common.OutlinedText)
local PetIcon = require(Common.PetIcon)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local UiScale = require(Common.UiScale)
local useUiScale = require(Common.useUiScale)
local Animals = require(Shared.Logic.Animals)
local AnimalsConfig = require(Shared.Config.Animals)
local Format = require(Shared.Logic.Format)
local HudLayout = require(Shared.Logic.HudLayout)
local Inventory = require(Shared.Logic.Inventory)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Net = require(Shared.Net.Net)
local Notify = require(Shared.Features.Services.Notify.Notify)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local State = require(script.Parent._State)

local e = React.createElement

local PLACE = AnimalsConfig.SellPlace
local LOOK = AnimalsConfig.SellWindow
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local PAD = 28

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function Button(props: {
	Text: string,
	Colors: Theme.ColorSet,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	OnClick: (() -> ())?,
})
	return e(GameButton, {
		Colors = props.Colors,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		CornerRadius = UDim.new(0.2, 0),
		OnClick = props.OnClick,
	}, {
		Label = e(OutlinedText, {
			Text = props.Text,
			Size = UDim2.fromScale(0.88, 0.66),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			StrokeColor = BLACK,
			StrokeThickness = 4,
		}),
	})
end

local function Row(
	props: {
		Index: number,
		Uid: string,
		Pet: Inventory.OwnedPet,
		Rate: number,
		Price: number,
		Use: string?,
		Armed: boolean,
		Busy: boolean,
		Arm: (string) -> (),
		Sell: (string, number) -> (),
		-- 1080p px; on a short phone the window shrinks to fit, so the SELL button grows to stay >= 44 screen px and the
		-- row grows with it (it keeps clear of the price above it). Desktop: LOOK.ButtonHeight / LOOK.RowHeight.
		ButtonHeight: number,
		RowHeight: number,
	}
)
	local pet = Pets.ById[props.Pet.Id]
	local rarity = pet and Rarities.ById[pet.Rarity]
	local colour = if rarity then hex(rarity.Color) else hex(LOOK.Ice)
	local onPlot = props.Use == "On plot"
	local sellable = props.Price > 0 and not onPlot
	local text, colours
	if onPlot then
		text, colours = LOOK.OnPlot, Theme.Colors.Gray
	elseif props.Price <= 0 then
		text, colours = "-", Theme.Colors.Gray
	elseif props.Armed then
		text, colours = LOOK.Sure, Theme.Colors.Gold
	else
		text, colours = LOOK.Sell, Theme.Colors.Red
	end
	return e("Frame", {
		Size = UDim2.new(1, -18, 0, props.RowHeight),
		LayoutOrder = props.Index,
		BackgroundColor3 = hex(LOOK.Row),
		BorderSizePixel = 0,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 26) }),
		Edge = e("UIStroke", { Color = BLACK, Thickness = 4 }),
		-- the picture sits on nothing: only a thin frame in the rarity colour
		Tile = e("Frame", {
			Position = UDim2.new(0, 14, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Size = UDim2.fromOffset(props.RowHeight - 28, props.RowHeight - 28),
			BackgroundTransparency = 1,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 20) }),
			Edge = e("UIStroke", { Color = colour, Thickness = 4 }),
			Picture = e(PetIcon, {
				PetId = props.Pet.Id,
				Mutation = props.Pet.Mutation,
				Size = UDim2.fromScale(0.92, 0.92),
				Position = UDim2.fromScale(0.04, 0.04),
			}),
		}),
		Name = e(OutlinedText, {
			Text = if pet then pet.Name else props.Pet.Id,
			Color = colour,
			Size = UDim2.new(0.42, 0, 0, 46),
			Position = UDim2.fromOffset(LOOK.RowHeight + 4, 12),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeColor = BLACK,
			StrokeThickness = 4,
		}),
		Rarity = e(OutlinedText, {
			Text = (if rarity then rarity.Name else "") .. (if props.Use then "  ·  " .. props.Use else ""),
			Color = if props.Use then hex(LOOK.Used) else hex(LOOK.Dim),
			Size = UDim2.new(0.42, 0, 0, 30),
			Position = UDim2.fromOffset(LOOK.RowHeight + 4, 58),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeColor = BLACK,
			StrokeThickness = 3,
		}),
		Rate = e(OutlinedText, {
			Text = Format.Cash(props.Rate) .. "/s",
			Color = hex(LOOK.Money),
			Size = UDim2.new(0.2, 0, 0, 36),
			Position = UDim2.new(0, LOOK.RowHeight + 4, 1, -14),
			AnchorPoint = Vector2.new(0, 1),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeColor = BLACK,
			StrokeThickness = 3,
		}),
		Mutation = e(MutationLabel, {
			Mutation = props.Pet.Mutation,
			Size = UDim2.new(0.2, 0, 0, 34),
			Position = UDim2.new(0.2, LOOK.RowHeight + 12, 1, -15),
			AnchorPoint = Vector2.new(0, 1),
			XAlignment = Enum.TextXAlignment.Left,
		}),
		Price = e(OutlinedText, {
			Text = Format.Cash(props.Price),
			Color = hex(LOOK.Money),
			Size = UDim2.fromOffset(LOOK.ButtonWidth, 40),
			Position = UDim2.new(1, -16, 0, 8),
			AnchorPoint = Vector2.new(1, 0),
			StrokeColor = BLACK,
			StrokeThickness = 4,
		}),
		Sell = e(Button, {
			Text = text,
			Colors = colours,
			Size = UDim2.fromOffset(LOOK.ButtonWidth, props.ButtonHeight),
			Position = UDim2.new(1, -16, 1, -12),
			AnchorPoint = Vector2.new(1, 1),
			OnClick = if sellable and not props.Busy
				then function()
					if props.Armed then
						props.Sell(props.Uid, props.Price)
					else
						props.Arm(props.Uid)
					end
				end
				else nil,
		}),
	})
end

-- "+$N" that rises out of the value box after a sale (our own touch; the cash row's coins come from Screens/CashCoins).
local function Gain(props: { Text: string, Serial: number })
	local ref = React.useRef(nil :: TextLabel?)
	React.useEffect(function()
		local label = ref.current
		if not label or props.Serial == 0 then
			return
		end
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.TextTransparency = 0
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = 0
		end
		local info = TweenInfo.new(LOOK.GainSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(label, info, { Position = UDim2.new(0.5, 0, 0.5, -LOOK.GainRise), TextTransparency = 1 })
			:Play()
		if stroke then
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		end
	end, { props.Serial })
	return e("TextLabel", {
		ref = ref,
		Text = props.Text,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 70),
		BackgroundTransparency = 1,
		TextScaled = true,
		Font = Theme.Font,
		TextColor3 = hex(LOOK.Money),
		TextTransparency = 1,
		ZIndex = 5,
	}, {
		Stroke = e("UIStroke", { Color = BLACK, Thickness = 4, Transparency = 1 }),
	})
end

local function OpenWindow()
	local scale = useUiScale()
	local pop = Juice.usePopIn()
	local egg = Hud.useOverlay("Egg")
	local pets = useDataValue({ "Pets" }) or {}
	local plot = useDataValue({ "Plot" }) or {}
	local held = useDataValue({ "HeldPet" }) or ""
	local hotbar = useDataValue({ "Hotbar" }) or {}
	local encodedRates = usePlayerAttribute("PetRates")
	local rates: { [string]: number } = {}
	if type(encodedRates) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, encodedRates)
		if ok and type(decoded) == "table" then
			for uid in pets do
				rates[uid] = decoded[uid]
			end
		end
	end
	local used = Animals.InUse(plot, hotbar, held)
	local spare, spareValue, quote = Animals.UnusedQuote(rates, used)
	local armed, setArmed = React.useState("") -- uid whose SELL asks "SURE?", or "All"
	local busy, setBusy = React.useState(false)
	local gain, setGain = React.useState({ Text = "", Serial = 0 })
	local pending = React.useRef(false)
	local armSerial = React.useRef(0)

	local function arm(target: string)
		armSerial.current += 1
		local serial = armSerial.current
		setArmed(target)
		if target ~= "" then
			task.delay(LOOK.SureSeconds, function() -- an unanswered "SURE?" goes back to SELL
				if armSerial.current == serial then
					setArmed("")
				end
			end)
		end
	end

	local function sell(target: string, price: number, uids: string?)
		if pending.current then
			return
		end
		pending.current = true
		setBusy(true)
		task.spawn(function()
			local ok, sold, message, paid = pcall(function()
				return Net.Function("PetSellAtStall"):InvokeServer(target, price, uids)
			end)
			pending.current = false
			setBusy(false)
			arm("")
			if ok and sold and type(paid) == "number" then
				Juice.Sound(LOOK.Sound)
				setGain(function(last)
					return { Text = "+" .. Format.Cash(paid), Serial = last.Serial + 1 }
				end)
			else
				Notify:ShowError(if ok and type(message) == "string" then message else "Sale unavailable. Try again.")
			end
		end)
	end

	local uids = {}
	for uid in pets do
		table.insert(uids, uid)
	end
	uids = Inventory.List(uids, pets, rates, "", "Newest")
	local rows: { [string]: any } = {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 14) }),
		Padding = e("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 4) }),
	}
	-- never wider or taller than the screen (phones: 667x375 and up)
	-- under the top bar row, at most 0.94 of the room below it and the width less 24 px (#219)
	local placed = UiScale.windowFit(LOOK.Width, LOOK.Height, scale, 0.94, 24)
	local fit = placed.Scale / scale
	local buttonHeight = HudLayout.TouchRef(LOOK.ButtonHeight, scale * fit)
	local rowHeight = math.max(LOOK.RowHeight, buttonHeight + 66)
	local shown = math.min(#uids, LOOK.MaxRows)
	for index = 1, shown do
		local uid = uids[index]
		rows[uid] = e(Row, {
			Index = index,
			Uid = uid,
			Pet = pets[uid],
			Rate = rates[uid] or 0,
			Price = Animals.SellPrice(rates[uid]),
			Use = used[uid],
			Armed = armed == uid,
			Busy = busy,
			Arm = arm,
			ButtonHeight = buttonHeight,
			RowHeight = rowHeight,
			Sell = function(target: string, price: number)
				sell(target, price, nil)
			end,
		})
	end
	if #uids > shown then
		rows.More = e(OutlinedText, {
			Text = ("+%d more"):format(#uids - shown),
			Size = UDim2.new(1, -18, 0, 44),
			LayoutOrder = shown + 1,
			Color = hex(LOOK.Dim),
		})
	end

	local confirming = armed == "All"
	local closeSize = HudLayout.TouchRef(112, scale * fit)
	-- SELL ALL / CANCEL / CONFIRM: >= 44 screen px when the window shrinks under the top bar row (#219), inside
	-- the value box
	local valueButton = math.min(LOOK.ValueHeight - 8, HudLayout.TouchRef(LOOK.ValueHeight - 44, scale * fit))
	local listTop = LOOK.HeaderHeight + PAD + LOOK.ValueHeight + 70

	return e("Frame", {
		Visible = not egg,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, placed.CentreY),
		Size = UDim2.fromOffset(LOOK.Width, LOOK.Height),
		BackgroundColor3 = hex(LOOK.Body),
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
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 40) }),
			Gradient = e("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new(hex(LOOK.HeaderTop), hex(LOOK.HeaderBottom)),
			}),
			Foot = e("Frame", { -- squares off the header's bottom corners
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, 0.4),
				BackgroundColor3 = hex(LOOK.HeaderBottom),
				BorderSizePixel = 0,
			}),
			-- the snow cap: a white strip lying on the header's top edge with three soft drifts under it
			Snow = e("Frame", {
				Position = UDim2.fromOffset(46, -10),
				Size = UDim2.new(1, -220, 0, 26),
				BackgroundColor3 = hex(LOOK.Snow),
				BorderSizePixel = 0,
				ZIndex = 3,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }),
				Edge = e("UIStroke", { Color = BLACK, Thickness = 4 }),
				DriftA = e("Frame", {
					Position = UDim2.fromScale(0.12, 0.5),
					Size = UDim2.fromOffset(74, 30),
					BackgroundColor3 = hex(LOOK.Snow),
					BorderSizePixel = 0,
				}, { Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				DriftB = e("Frame", {
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(110, 34),
					BackgroundColor3 = hex(LOOK.Snow),
					BorderSizePixel = 0,
				}, { Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				DriftC = e("Frame", {
					Position = UDim2.fromScale(0.82, 0.5),
					Size = UDim2.fromOffset(60, 26),
					BackgroundColor3 = hex(LOOK.Snow),
					BorderSizePixel = 0,
				}, { Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			}),
			Icon = e(MenuIcon, {
				Name = "Sell",
				Size = UDim2.fromOffset(78, 78),
				Position = UDim2.new(0, 30, 0.56, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				ZIndex = 2,
			}),
			Title = e(OutlinedText, {
				Text = LOOK.Title,
				Size = UDim2.fromScale(0.5, 0.62),
				Position = UDim2.new(0, 124, 0.56, 0),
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
					State.Close(PLACE.Window)
				end,
			}),
		}),
		Value = e("Frame", {
			Position = UDim2.fromOffset(PAD, LOOK.HeaderHeight + PAD),
			Size = UDim2.new(1, -2 * PAD, 0, LOOK.ValueHeight),
			BackgroundColor3 = hex(LOOK.Row),
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 28) }),
			Edge = e("UIStroke", { Color = hex(LOOK.Ice), Thickness = 4, Transparency = 0.45 }),
			Label = e(OutlinedText, {
				Text = if confirming then ("Sell %d spare pets?"):format(#spare) else LOOK.ValueLabel,
				Color = if confirming then hex(LOOK.Used) else hex(LOOK.Dim),
				Size = UDim2.new(0.5, 0, 0, 40),
				Position = UDim2.fromOffset(28, 18),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeColor = BLACK,
				StrokeThickness = 4,
			}),
			Cash = e(OutlinedText, {
				Text = Format.Cash(spareValue),
				Color = hex(LOOK.Money),
				Size = UDim2.new(0.45, 0, 0, 68),
				Position = UDim2.new(0, 28, 1, -18),
				AnchorPoint = Vector2.new(0, 1),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeColor = BLACK,
				StrokeThickness = 5,
			}),
			Gain = e(Gain, gain),
			SellAll = not confirming and e(Button, {
				Text = if #spare > 0 then ("%s (%d)"):format(LOOK.SellAll, #spare) else LOOK.NoSpare,
				Colors = if #spare > 0 then Theme.Colors.Green else Theme.Colors.Gray,
				Size = UDim2.new(0.42, 0, 0, valueButton),
				Position = UDim2.new(1, -22, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				OnClick = if #spare > 0 and not busy
					then function()
						arm("All")
					end
					else nil,
			}),
			Cancel = confirming and e(Button, {
				Text = LOOK.Cancel,
				Colors = Theme.Colors.Gray,
				Size = UDim2.new(0.2, 0, 0, valueButton),
				Position = UDim2.fromScale(0.56, 0.5),
				AnchorPoint = Vector2.new(0, 0.5),
				OnClick = function()
					arm("")
				end,
			}),
			Confirm = confirming and e(Button, {
				Text = if busy then "..." else LOOK.Confirm,
				Colors = Theme.Colors.Red,
				Size = UDim2.new(0.2, 0, 0, valueButton),
				Position = UDim2.new(1, -22, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				OnClick = if not busy
					then function()
						sell("Unused", spareValue, quote)
					end
					else nil,
			}),
		}),
		ListTitle = e(OutlinedText, {
			Text = ("%s  %d"):format(LOOK.ListLabel, #uids),
			Size = UDim2.new(0.6, 0, 0, 40),
			Position = UDim2.fromOffset(PAD + 8, listTop - 54),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeColor = BLACK,
			StrokeThickness = 4,
		}),
		Hint = e(OutlinedText, {
			Text = LOOK.Hint,
			Color = hex(LOOK.Dim),
			Size = UDim2.new(0.5, -PAD, 0, 30),
			Position = UDim2.new(1, -PAD - 8, 0, listTop - 46),
			AnchorPoint = Vector2.new(1, 0),
			XAlignment = Enum.TextXAlignment.Right,
			StrokeColor = BLACK,
			StrokeThickness = 3,
		}),
		Empty = #uids == 0 and e(OutlinedText, {
			Text = LOOK.Empty,
			Color = hex(LOOK.Dim),
			Size = UDim2.new(1, -2 * PAD, 0, 50),
			Position = UDim2.fromOffset(PAD, listTop + 40),
		}),
		List = #uids > 0 and e("ScrollingFrame", {
			Position = UDim2.fromOffset(PAD, listTop),
			Size = UDim2.new(1, -2 * PAD, 1, -listTop - PAD),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ScrollBarThickness = 12,
			ScrollBarImageColor3 = hex(LOOK.Ice),
			ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		}, rows),
	})
end

local function SellWindow()
	if State.useCurrent() == PLACE.Window then
		return e(OpenWindow)
	end
	return nil
end

return SellWindow
