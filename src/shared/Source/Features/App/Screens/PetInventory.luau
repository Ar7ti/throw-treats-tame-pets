-- Pets HUD: the bottom-centre hotbar (ten saved slots data.Hotbar, keys 1-9 and 0, a tap holds /
-- puts away), the Inventory panel above it (#76; the BAG button in front of the hotbar opens it
-- on every device, the backquote key is a shortcut; every pet off the plot that is not on the bar, with search and
-- sort; tap a pet to put it on the bar, while it is open tap a bar slot to send that pet back; remote PetHotbar), the
-- Animals icon button on the right edge (slot Pets in Logic/HudLayout) and the My Animals panel (block C, owner
-- 2026-11-21): ON YOUR PLOT rows with PICK UP / SELL, INVENTORY rows with EQUIP / SELL, an inline "Sell for $X?"
-- confirm and EQUIP BEST. Every action is a request; Services/PetInventory decides (PetRemove, PetPlace, PetSell,
-- PetEquipBest). Rates come from the server-published PetRates attribute.
-- Items tab (2026-11-27, Config/Boosts): two tabs (Pets | Items) take the Inventory title's place; Items lists the
-- boost items with USE (Screens/Boosts/_ItemsGrid, Net function UseBoost). Studio: LocalPlayer attribute
-- DebugInventoryTab = "Items" / "Pets" switches the tab (scenarios).
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local React = require(ReplicatedStorage.Packages.React)
local AnimalsConfig = require(Shared.Config.Animals)
local Animals = require(Shared.Logic.Animals)
local Format = require(Shared.Logic.Format)
local Hotbar = require(Shared.Logic.Hotbar)
local HudConfig = require(Shared.Config.Hud)
local Inventory = require(Shared.Logic.Inventory)
local Notify = require(Shared.Features.Services.Notify.Notify)
local HudLayout = require(Shared.Logic.HudLayout)
local Net = require(Shared.Net.Net)
local Pets = require(Shared.Config.Pets)
local Plot = require(Shared.Config.Plot)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local Common = script.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local IconButton = require(Common.IconButton)
local Hud = require(Common.Hud)
local MenuButton = require(Common.MenuButton)
local MenuIcon = require(Common.MenuIcon)
local OutlinedText = require(Common.OutlinedText)
local Panel = require(Common.Panel)
local PetPortrait = require(Common.PetPortrait)
local PetSlot = require(Common.PetSlot)
local Theme = require(Common.Theme)
local UiScale = require(Common.UiScale)
local IsTouch = require(Common.useIsTouch)
local useDataValue = require(Common.useDataValue)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local ShopState = require(script.Parent.Shop._State)
local ItemsGrid = require(script.Parent.Boosts._ItemsGrid)
local BoostsConfig = require(Shared.Config.Boosts)
local StarterGui = game:GetService("StarterGui")

local e = React.createElement
local MIN_TOUCH = HudLayout.MinTouch
local WINDOW = "Animals"
local INVENTORY = HudConfig.Inventory.Window
local GREEN_TEXT = Color3.fromHex("#A1FF82")
local RAINBOW_TEXT = Color3.fromHex("#FF8AF0")

local function fire(remote: string, ...: any)
	local args = table.pack(...)
	task.spawn(function()
		Net.Event(remote):FireServer(table.unpack(args, 1, args.n))
	end)
end

local function button(text: string, colors, position: UDim2, size: UDim2, onClick: () -> (), order: number?)
	return e(GameButton, {
		Colors = colors,
		Position = position,
		Size = size,
		LayoutOrder = order,
		CornerRadius = UDim.new(0.25, 0),
		OnClick = onClick,
	}, {
		Label = e(OutlinedText, {
			Text = text,
			Size = UDim2.new(1, -8, 0.66, 0),
			Position = UDim2.new(0, 4, 0.14, 0),
			StrokeThickness = 2,
		}),
	})
end

type Layout = { RowH: number, Control: number, ButtonW: number, Stacked: boolean }

local function Row(props: {
	Uid: string,
	Pet: { Id: string, Mutation: string },
	Rate: number,
	OnPlot: boolean,
	Held: boolean,
	Confirm: boolean,
	SetConfirm: (string?) -> (),
	Layout: Layout,
	Order: number,
})
	local layout = props.Layout
	local definition = Pets.ById[props.Pet.Id]
	local rarity = definition and Rarities.ById[definition.Rarity]
	local mutation = Mutations.ById[props.Pet.Mutation]
	local mutationName = if mutation and mutation.Name ~= "" then string.upper(mutation.Name) else nil
	local mutationColor = if mutation and mutation.Color
		then Color3.fromHex(mutation.Color)
		elseif mutation and mutation.Id == "Rainbow" then RAINBOW_TEXT
		else Theme.Text
	local size = definition and Animals.SizeTag(definition.Size)
	local tags = {}
	if size then
		table.insert(tags, size)
	end
	if props.Held then
		table.insert(tags, "IN HANDS")
	end
	local portrait = layout.RowH - (if layout.Stacked then 12 else 4)
	local buttonsW = if layout.Stacked then layout.ButtonW else layout.ButtonW * 2 + 6
	local control = layout.Control
	local uid = props.Uid

	local actions
	if props.Confirm then
		local price = Animals.SellPrice(props.Rate)
		actions = {
			-- Side-by-side rows (phones) have no room above the buttons: the question replaces the $/s line.
			Ask = layout.Stacked and e(OutlinedText, {
				Text = `Sell for {Format.Cash(price)}?`,
				Size = UDim2.new(1, 0, 0, control * 0.6),
				StrokeThickness = 2,
			}),
			Yes = button(
				"YES",
				Theme.Colors.Green,
				UDim2.new(0, 0, 1, -control),
				UDim2.new(0.5, -3, 0, control),
				function()
					props.SetConfirm(nil)
					fire("PetSell", uid)
				end
			),
			No = button(
				"NO",
				Theme.Colors.Gray,
				UDim2.new(0.5, 3, 1, -control),
				UDim2.new(0.5, -3, 0, control),
				function()
					props.SetConfirm(nil)
				end
			),
		}
	else
		local mainText = if props.OnPlot then "PICK UP" else "EQUIP"
		local mainColors = if props.OnPlot then Theme.Colors.Blue else Theme.Colors.Green
		local onMain = function()
			fire(if props.OnPlot then "PetRemove" else "PetPlace", uid)
		end
		local onSell = function()
			props.SetConfirm(uid)
		end
		if layout.Stacked then
			actions = {
				Main = button(mainText, mainColors, UDim2.new(), UDim2.new(1, 0, 0, control), onMain),
				Sell = button(
					"SELL",
					Theme.Colors.Red,
					UDim2.new(0, 0, 1, -control),
					UDim2.new(1, 0, 0, control),
					onSell
				),
			}
		else
			actions = {
				Main = button(
					mainText,
					mainColors,
					UDim2.new(0, 0, 0.5, -control / 2),
					UDim2.new(0.5, -3, 0, control),
					onMain
				),
				Sell = button(
					"SELL",
					Theme.Colors.Red,
					UDim2.new(0.5, 3, 0.5, -control / 2),
					UDim2.new(0.5, -3, 0, control),
					onSell
				),
			}
		end
	end

	local textW = UDim2.new(1, -portrait - buttonsW - 30, 0, 0)
	local textX = portrait + 14
	local name = definition and definition.Name or props.Pet.Id
	local nameColor = if rarity then Color3.fromHex(rarity.Color) else Theme.Text
	local asking = props.Confirm and not layout.Stacked
	local text: { [string]: any }
	if layout.Stacked then
		-- Desktop / tablet: four lines (mutation, name, size, $/s) like the reference.
		local line = (layout.RowH - 14) / 4
		text = {
			Mutation = mutationName and e(OutlinedText, {
				Text = mutationName,
				Color = mutationColor,
				Size = textW + UDim2.fromOffset(0, line * 0.85),
				Position = UDim2.fromOffset(textX, 6),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 1.5,
			}),
			Name = e(OutlinedText, {
				Text = name,
				Color = nameColor,
				Size = textW + UDim2.fromOffset(0, line * 1.25),
				Position = UDim2.fromOffset(textX, 6 + line * 0.85),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 2,
			}),
			Tags = #tags > 0 and e(OutlinedText, {
				Text = table.concat(tags, " · "),
				Size = textW + UDim2.fromOffset(0, line * 0.8),
				Position = UDim2.fromOffset(textX, 6 + line * 2.1),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 1.5,
			}),
			Rate = e(OutlinedText, {
				Text = Format.Cash(props.Rate) .. "/s",
				Color = GREEN_TEXT,
				Size = textW + UDim2.fromOffset(0, line * 1.05),
				Position = UDim2.fromOffset(textX, 6 + line * 2.9),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 2,
			}),
		}
	else
		-- Phones: two lines, "GOLDEN Name" and "$/s · BIG" (or the
		-- sell question).
		local half = (layout.RowH - 8) / 2
		local prefix = if mutationName then `<font color="#{mutationColor:ToHex()}">{mutationName}</font> ` else ""
		local second = Format.Cash(props.Rate) .. "/s"
		if #tags > 0 then
			second ..= " · " .. table.concat(tags, " · ")
		end
		text = {
			Name = e(OutlinedText, {
				Text = prefix .. name,
				RichText = true,
				Color = nameColor,
				Size = textW + UDim2.fromOffset(0, half),
				Position = UDim2.fromOffset(textX, 4),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 1.5,
			}),
			Rate = e(OutlinedText, {
				Text = if asking then `Sell for {Format.Cash(Animals.SellPrice(props.Rate))}?` else second,
				Color = if asking then Color3.fromRGB(255, 214, 64) else GREEN_TEXT,
				Size = textW + UDim2.fromOffset(0, half),
				Position = UDim2.fromOffset(textX, 4 + half),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 1.5,
			}),
		}
	end
	local pad = if layout.Stacked then 6 else 2 -- phones: a 48 px row keeps 44 px buttons
	local children: { [string]: any } = {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 12) }),
		Stroke = e("UIStroke", {
			Color = if props.Confirm then Color3.fromRGB(255, 96, 96) else Color3.fromRGB(220, 236, 255),
			Thickness = 2,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Portrait = e(PetPortrait, {
			PetId = props.Pet.Id,
			Mutation = props.Pet.Mutation,
			Size = UDim2.fromOffset(portrait, portrait),
			Position = UDim2.fromOffset(pad, pad),
			Corner = UDim.new(0.18, 0),
		}),
	}
	for key, child in text do
		children[key] = child
	end
	children.Actions = e("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, pad),
		Size = UDim2.new(0, buttonsW, 1, -pad * 2),
		BackgroundTransparency = 1,
	}, actions)
	return e("Frame", {
		Size = UDim2.new(1, -8, 0, layout.RowH),
		LayoutOrder = props.Order,
		BackgroundColor3 = Theme.Panel.Outline,
		BackgroundTransparency = 0.15,
	}, children)
end

local function sectionTitle(text: string, count: string, height: number, order: number)
	return e("Frame", { Size = UDim2.new(1, -8, 0, height), LayoutOrder = order, BackgroundTransparency = 1 }, {
		Title = e(OutlinedText, {
			Text = `{text} <font color="#A1FF82">{count}</font>`,
			RichText = true,
			Size = UDim2.new(1, -8, 0.8, 0),
			Position = UDim2.new(0, 4, 0.1, 0),
			XAlignment = Enum.TextXAlignment.Left,
		}),
	})
end

local function AnimalsPanel(props: {
	Pets: { [string]: { Id: string, Mutation: string, Level: number? } },
	Placed: { [string]: boolean },
	PlacedCount: number,
	SlotCount: number,
	Held: string,
	Rates: { [string]: number },
	Scale: number,
	Screen: Vector2,
	Right: number,
	Top: number,
	OnClose: () -> (),
})
	local confirm, setConfirm = React.useState(nil :: string?)
	local s = props.Scale
	local control = math.max(MIN_TOUCH, 52 * s)
	local stacked = 2 * control + 18 <= 132 * s
	local layout: Layout = {
		RowH = if stacked then 2 * control + 18 else control + 4,
		Control = control,
		ButtonW = math.max(72, 140 * s),
		Stacked = stacked,
	}
	-- Right edge, vertically centred under the top bar row (#219: its title went under the Settings gear); on touch
	-- it stops left of the jump button (props.Right) so it can use the full height of a phone.
	local width = math.min(props.Screen.X - props.Right - HudLayout.Gutter, math.max(400, 620 * s))
	local room = props.Screen.Y - props.Top - HudLayout.Gutter
	local height = math.min(room, math.max(300, 820 * s))
	local top = props.Top + (room - height) / 2
	local head = control + (if stacked then 12 else 2)
	local foot = control + (if stacked then 20 else 8)

	local function byRate(a: string, b: string): boolean
		local ra, rb = props.Rates[a] or 0, props.Rates[b] or 0
		if ra ~= rb then
			return ra > rb
		end
		return (tonumber(a) or 0) < (tonumber(b) or 0)
	end
	local onPlot, backpack = {}, {}
	for uid in props.Pets do
		table.insert(if props.Placed[uid] then onPlot else backpack, uid)
	end
	table.sort(onPlot, byRate)
	table.sort(backpack, byRate)

	local section = if stacked then math.max(26, 40 * s) else 16
	local list: { [string]: any } = {
		Layout = e("UIListLayout", {
			Padding = UDim.new(0, if stacked then 6 else 3),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
		PlotTitle = sectionTitle("ON YOUR PLOT", `{props.PlacedCount}/{props.SlotCount}`, section, 1),
		BackpackTitle = sectionTitle("INVENTORY", tostring(#backpack), section, 1000),
	}
	local function add(uid: string, order: number)
		list["Pet" .. uid] = e(Row, {
			Uid = uid,
			Pet = props.Pets[uid],
			Rate = props.Rates[uid] or 0,
			OnPlot = props.Placed[uid] == true,
			Held = props.Held == uid,
			Confirm = confirm == uid,
			SetConfirm = setConfirm,
			Layout = layout,
			Order = order,
		})
	end
	for index, uid in onPlot do
		add(uid, 1 + index)
	end
	for index = 1, math.min(#backpack, AnimalsConfig.MaxBackpackRows) do
		add(backpack[index], 1000 + index)
	end
	if #backpack > AnimalsConfig.MaxBackpackRows then
		list.More = e(OutlinedText, {
			Text = `+{#backpack - AnimalsConfig.MaxBackpackRows} more`,
			Size = UDim2.new(1, -8, 0, section),
			LayoutOrder = 99999,
			Color = Theme.TextMuted,
		})
	end
	if #onPlot == 0 and #backpack == 0 then
		list.Empty = e(OutlinedText, {
			Text = "Throw a treat to find your first pet!",
			Size = UDim2.new(1, -8, 0, section),
			LayoutOrder = 2,
			Color = Theme.TextMuted,
		})
	end

	return e(Panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -props.Right, 0, top),
		Size = UDim2.fromOffset(width, height),
	}, {
		Title = e(OutlinedText, {
			Text = "My Animals",
			Size = UDim2.new(1, -control * 3.6 - 24, 0, control * 0.78),
			Position = UDim2.fromOffset(14, 6 + control * 0.11),
			XAlignment = Enum.TextXAlignment.Left,
		}),
		Badge = e("Frame", {
			Position = UDim2.new(1, -control * 3.4 - 16, 0, 6 + control * 0.12),
			Size = UDim2.fromOffset(control * 2.3, control * 0.76),
			BackgroundColor3 = Color3.fromRGB(90, 200, 70),
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.4, 0) }),
			Stroke = e("UIStroke", { Thickness = 2.5, Color = Theme.Panel.Outline }),
			Paw = e(MenuIcon, {
				Name = "Pets",
				Size = UDim2.fromScale(0.36, 0.9),
				Position = UDim2.fromScale(0.04, 0.05),
			}),
			Count = e(OutlinedText, {
				Text = `{props.PlacedCount}/{props.SlotCount}`,
				Size = UDim2.fromScale(0.58, 0.78),
				Position = UDim2.fromScale(0.4, 0.11),
				StrokeThickness = 2,
			}),
		}),
		Close = e(IconButton, {
			Icon = "Close",
			Position = UDim2.new(1, -control - 8, 0, 6),
			Size = UDim2.fromOffset(control, control),
			OnClick = props.OnClose,
		}),
		List = e("ScrollingFrame", {
			Position = UDim2.fromOffset(6, head),
			Size = UDim2.new(1, -12, 1, -head - foot),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 6,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
		}, list),
		EquipBest = button(
			"EQUIP BEST",
			Theme.Colors.Gold,
			UDim2.new(0, 12, 1, -foot + 4),
			UDim2.new(1, -24, 0, control + 4),
			function()
				fire("PetEquipBest")
			end
		),
	})
end

-- The Inventory panel (#76, owner reference 2026-11-24): a dark translucent panel above the hotbar with the title
-- "Inventory", a Search box, a Sort menu and the red X, and a grid of every pet off the plot and off the hotbar
-- (same cards as the hotbar: $/s on top, mutation tag at the bottom). Tap a pet to put it into the first free
-- hotbar slot. Search and sort are local (Logic/Inventory).
local function InventoryPanel(props: {
	Pets: { [string]: { Id: string, Mutation: string, Level: number? } },
	Uids: { string },
	Rates: { [string]: number },
	Held: string,
	Bar: { [string]: string },
	Side: number,
	Scale: number,
	Left: number,
	Width: number,
	Bottom: number,
	Avoid: HudLayout.Rect?,
	MaxRight: number?,
	OnClose: () -> (),
})
	local settings = HudConfig.Inventory
	local query, setQuery = React.useState("")
	local mode, setMode = React.useState(Inventory.Default)
	local sorting, setSorting = React.useState(false)
	local tab, setTab = React.useState("Pets")
	-- the Items tab exists only while Config/Boosts.Enabled
	local items = BoostsConfig.Enabled and tab == "Items"
	React.useEffect(function()
		if not game:GetService("RunService"):IsStudio() then
			return
		end
		local player = game:GetService("Players").LocalPlayer
		local function read()
			local wanted = player:GetAttribute("DebugInventoryTab")
			if wanted == "Items" or wanted == "Pets" then
				setTab(wanted)
			end
		end
		read()
		local connection = player:GetAttributeChangedSignal("DebugInventoryTab"):Connect(read)
		return function()
			connection:Disconnect()
		end
	end, {})
	local s = props.Scale
	local control = math.max(MIN_TOUCH, 52 * s)
	local cell = props.Side
	local gap = HudLayout.HotbarGap
	local pad = 12
	local head = control + pad * 1.5
	local columns = math.max(3, math.floor((props.Width - 2 * pad + gap) / (cell + gap)))
	local width = math.max(props.Width, columns * (cell + gap) - gap + 2 * pad)
	local shown = Inventory.List(props.Uids, props.Pets, props.Rates, query, mode)
	local drawn = math.min(#shown, AnimalsConfig.MaxBackpackRows)
	local rows = math.clamp(math.ceil(drawn / columns), 1, settings.MaxRows)
	local height = math.min(props.Bottom - HudLayout.Ref.MenuTop, head + rows * (cell + gap) + pad)
	if items then
		local _, cardH = ItemsGrid.CardSize(cell)
		local itemRows = math.min(ItemsGrid.Rows(width - pad * 1.5, cell, gap), settings.MaxRows)
		height = math.min(props.Bottom - HudLayout.Ref.MenuTop, head + itemRows * (cardH + gap) + pad)
	end
	-- on a phone the panel is wider than the hotbar and would cover the stats (bottom-left): it moves right of them
	local left = props.Left + props.Width / 2 - width / 2
	local avoid = props.Avoid
	if avoid and props.Bottom > avoid.Y and props.Bottom - height < avoid.Y + avoid.H then
		local wanted = avoid.X + avoid.W + HudLayout.Gutter
		if left < wanted then
			left = math.max(left, math.min(wanted, (props.MaxRight or math.huge) - width))
		end
	end

	local grid: { [string]: any } = {
		Grid = e("UIGridLayout", {
			CellSize = UDim2.fromOffset(cell, cell),
			CellPadding = UDim2.fromOffset(gap, gap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index = 1, drawn do
		local uid = shown[index]
		local pet = props.Pets[uid]
		grid["Pet" .. uid] = e(PetSlot, {
			Index = index,
			Label = "",
			Size = cell,
			Id = pet.Id,
			Mutation = pet.Mutation,
			Rate = props.Rates[uid],
			Level = pet.Level,
			Equipped = props.Held == uid,
			OnClick = function()
				local free = Hotbar.Free(props.Bar)
				if not free then
					Notify:ShowInfo("Your hotbar is full! Tap a pet on it to send it to the inventory.")
					return
				end
				fire("PetHotbar", uid, free)
			end,
		})
	end
	if drawn == 0 then
		grid.Empty = e(OutlinedText, {
			Text = if #props.Uids == 0 then settings.Empty else settings.NoMatch,
			Size = UDim2.fromOffset(width - 2 * pad, cell),
			Color = Theme.TextMuted,
		})
	end

	-- header: title | search | sort | X, from the left
	local titleW = math.min(width * 0.3, control * 4.4)
	local sortW = math.max(control * 2.1, 96)
	local searchX = pad + titleW + 8
	local searchW = width - searchX - sortW - control - pad - 16
	local modeLabel = settings.SortLabel
	local options: { [string]: any } = {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
	}
	for index, option in Inventory.Modes do
		local chosen = option.Id == mode
		options["Mode" .. option.Id] = e("TextButton", {
			Size = UDim2.new(1, 0, 0, control - 6),
			LayoutOrder = index,
			BackgroundColor3 = if chosen then Theme.Colors.Blue.Bottom else Color3.fromRGB(30, 40, 64),
			AutoButtonColor = true,
			Text = "",
			BorderSizePixel = 0,
			[React.Event.Activated] = function()
				setMode(option.Id)
				setSorting(false)
			end,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
			Label = e(OutlinedText, {
				Text = option.Label,
				Size = UDim2.new(1, -10, 0.62, 0),
				Position = UDim2.new(0, 5, 0.19, 0),
				StrokeThickness = 2,
			}),
		})
	end

	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(left + width / 2, props.Bottom),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Color3.fromHex(settings.PanelColor),
		BackgroundTransparency = settings.PanelTransparency,
		BorderSizePixel = 0,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, math.max(12, 22 * s)) }),
		Stroke = e("UIStroke", { Color = Theme.Panel.Outline, Thickness = 3 }),
		-- Pets | Items tabs in the title's place (each >= 44 px)
		Title = not BoostsConfig.Enabled and e(OutlinedText, {
			Text = settings.Title,
			Size = UDim2.fromOffset(titleW, control * 0.8),
			Position = UDim2.fromOffset(pad + 4, pad * 0.75 + control * 0.1),
			XAlignment = Enum.TextXAlignment.Left,
		}),
		Tabs = BoostsConfig.Enabled and e("Frame", {
			Position = UDim2.fromOffset(pad, pad * 0.75),
			Size = UDim2.fromOffset(titleW, control),
			BackgroundTransparency = 1,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			PetsTab = button(
				BoostsConfig.Look.PetsTab,
				if items then Theme.Colors.Gray else Theme.Colors.Blue,
				UDim2.new(),
				UDim2.new(0.5, -3, 1, 0),
				function()
					setTab("Pets")
				end,
				1
			),
			ItemsTab = button(
				BoostsConfig.Look.ItemsTab,
				if items then Theme.Colors.Blue else Theme.Colors.Gray,
				UDim2.new(),
				UDim2.new(0.5, -3, 1, 0),
				function()
					setTab("Items")
					setSorting(false)
				end,
				2
			),
		}),
		Search = not items and searchW >= control and e("Frame", {
			Position = UDim2.fromOffset(searchX, pad * 0.75),
			Size = UDim2.fromOffset(searchW, control),
			BackgroundColor3 = Color3.fromRGB(22, 30, 48),
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
			Box = e("TextBox", {
				Size = UDim2.new(1, -20, 0.62, 0),
				Position = UDim2.new(0, 12, 0.19, 0),
				BackgroundTransparency = 1,
				ClearTextOnFocus = false,
				Font = Theme.Font,
				PlaceholderText = settings.SearchHint,
				PlaceholderColor3 = Color3.fromRGB(110, 124, 150),
				Text = query,
				TextColor3 = Theme.Text,
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				[React.Change.Text] = function(box: TextBox)
					if #box.Text > Inventory.MaxQuery then
						box.Text = string.sub(box.Text, 1, Inventory.MaxQuery)
						return
					end
					setQuery(box.Text)
				end,
			}),
		}),
		Sort = not items and e("TextButton", {
			Position = UDim2.new(1, -sortW - control - pad - 8, 0, pad * 0.75),
			Size = UDim2.fromOffset(sortW, control),
			BackgroundColor3 = Color3.fromRGB(22, 30, 48),
			AutoButtonColor = true,
			BorderSizePixel = 0,
			Text = "",
			[React.Event.Activated] = function()
				setSorting(not sorting)
			end,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
			Stroke = e("UIStroke", { Color = Theme.Panel.Outline, Thickness = 2 }),
			Label = e(OutlinedText, {
				Text = modeLabel,
				Size = UDim2.new(1, -control * 0.75, 0.62, 0),
				Position = UDim2.new(0, 8, 0.19, 0),
				StrokeThickness = 2,
			}),
			-- a small triangle: a square turned 45 degrees with its upper half made transparent
			Arrow = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -control * 0.36, 0.4, 0),
				Size = UDim2.fromOffset(control * 0.26, control * 0.26),
				Rotation = 45,
				BackgroundColor3 = Theme.Text,
				BorderSizePixel = 0,
			}, {
				Cut = e("UIGradient", {
					Rotation = 45,
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.499, 1),
						NumberSequenceKeypoint.new(0.5, 0),
						NumberSequenceKeypoint.new(1, 0),
					}),
				}),
			}),
		}),
		Close = e(IconButton, {
			Icon = "Close",
			Position = UDim2.new(1, -control - pad, 0, pad * 0.75),
			Size = UDim2.fromOffset(control, control),
			OnClick = props.OnClose,
		}),
		List = e("ScrollingFrame", {
			Position = UDim2.fromOffset(pad, head),
			Size = UDim2.new(1, -pad * 1.5, 1, -head - pad * 0.6),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 6,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
		}, if items then { Items = e(ItemsGrid.Grid, { Cell = cell, Gap = gap }) } else grid),
		SortMenu = not items and sorting and e("Frame", {
			Position = UDim2.new(1, -sortW - control - pad - 8, 0, pad * 0.75 + control + 4),
			Size = UDim2.fromOffset(sortW, 12 + #Inventory.Modes * (control - 2) - 4),
			BackgroundColor3 = Color3.fromHex(settings.PanelColor),
			BorderSizePixel = 0,
			ZIndex = 5,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
			Stroke = e("UIStroke", { Color = Theme.Panel.Outline, Thickness = 2 }),
			Options = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, options),
		}),
	})
end
local function PetInventory()
	local slots, scale = Hud.useSlots()
	local phase = Hud.useThrowPhase()
	local hidden = HudLayout.RightColumnHidden(phase)
	local treadmill = usePlayerAttribute("OnTreadmill")
	local training = usePlayerAttribute("Training")
	local window = ShopState.useCurrent()
	local overlay = Hud.useOverlay()
	-- One window at a time: My Animals is the "Animals" window of Shop/_State, so opening any
	-- other window (shop, THROW POWER) closes it and opening it closes theirs.
	local open = window == WINDOW
	Hud.useOverlayFlag("Pets", open)

	React.useEffect(function()
		if open and hidden then
			ShopState.Close(WINDOW)
		end
	end, { open, hidden } :: { any })

	local pets = useDataValue({ "Pets" }) or {}
	local plot = useDataValue({ "Plot" }) or {}
	local held = useDataValue({ "HeldPet" }) or ""
	local encodedRates = usePlayerAttribute("PetRates")
	local slotCount = usePlayerAttribute("PlotSlots") -- B2: published by Services/PlotSlots
	local rates = React.useMemo(function()
		return if type(encodedRates) == "string" then HttpService:JSONDecode(encodedRates) else {}
	end, { encodedRates })

	local placed = {}
	local placedCount = 0
	for _, uid in plot do
		placed[uid] = true
		placedCount += 1
	end
	-- Hotbar: the saved slots, minus anything stale the server has not cleaned yet.
	local savedBar = useDataValue({ "Hotbar" }) or {}
	local bar = Hotbar.Apply(savedBar, Hotbar.Clean(savedBar, pets, placed))
	local hotbarUids: { [number]: string } = {}
	local onBar: { [string]: boolean } = {}
	for index = 1, Hotbar.Count do
		local uid = bar[tostring(index)]
		if uid then
			hotbarUids[index] = uid
			onBar[uid] = true
		end
	end
	local backpackUids = {}
	local petCount = 0
	for uid in pets do
		petCount += 1
		if not placed[uid] and not onBar[uid] then
			table.insert(backpackUids, uid)
		end
	end
	table.sort(backpackUids, function(a, b)
		return (tonumber(a) or 0) > (tonumber(b) or 0)
	end)
	local inventoryOpen = window == INVENTORY
	local backpackOpen = inventoryOpen
	local touch = IsTouch.use()
	local slide = Hud.useSideSlide()
	local function toggleHold(uid: string)
		fire("PetHold", if uid == held then "" else uid)
	end
	local function pressSlot(index: number)
		local uid = hotbarUids[index]
		if not uid then
			return
		end
		if backpackOpen then
			if held == uid then
				fire("PetHold", "")
			end
			fire("PetHotbar", uid, "")
		else
			toggleHold(uid)
		end
	end
	local hotbar = slots.Hotbar
	-- #73: no hotbar (and no hotbar keys) while training: the player has no control then
	local showHotbar = phase == "Idle"
		and training ~= true
		and (not treadmill or treadmill == "")
		and (window == nil or window == "ThrowPower" or backpackOpen)
		and not overlay

	-- Our Inventory replaces Roblox's backpack (it would open an empty tool bar on the same key).
	React.useEffect(function()
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	end, {})

	local barKey = ""
	for index = 1, Hotbar.Count do
		barKey ..= "," .. (hotbarUids[index] or "")
	end
	React.useEffect(function()
		if not showHotbar then
			return
		end
		local connection = UserInputService.InputBegan:Connect(function(input, processed)
			if processed or UserInputService:GetFocusedTextBox() then
				return
			end
			if input.KeyCode == Enum.KeyCode.Backquote then
				ShopState.Toggle(INVENTORY)
				return
			end
			local index = Hotbar.KeySlot(input.KeyCode.Name)
			if index and index <= slots.HotbarCount then
				pressSlot(index)
			end
		end)
		return function()
			connection:Disconnect()
		end
	end, { showHotbar, held, barKey, backpackOpen, slots.HotbarCount } :: { any })

	local slot = slots.Pets
	-- #76: while the Inventory panel is open the Animals button slides out past the right edge
	local away = slot.W + HudLayout.Gutter + 24
	local children = {
		Toggle = not hidden and not open and e("Frame", {
			Size = UDim2.fromOffset(slot.W, slot.W),
			Position = slide:map(function(t: number)
				return UDim2.fromOffset(slot.X + t * away, slot.Y)
			end),
			BackgroundTransparency = 1,
		}, {
			Button = e(MenuButton, {
				Icon = "Pets",
				Text = "Animals",
				Size = slot.W,
				Badge = if petCount > 0 then tostring(petCount) else nil,
				OnClick = function()
					ShopState.Open(WINDOW)
				end,
			}),
		}),
	}

	-- only slots that hold a pet are drawn (no empty squares) and the whole row stays centred.
	-- Slot n keeps its key label (1..9, 0) wherever it sits. the BAG button sits right in front of
	-- the row on every device (Macs and phones have no backquote key; the key is only a shortcut) and toggles the
	-- Inventory panel. Icon AssetsIds/Ui.Backpack (Codex), the pre-#92 look (MenuButton, slot BackpackButton).
	if showHotbar and petCount > 0 then
		local pack = slots.BackpackButton
		local row = {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, HudLayout.HotbarGap),
			}),
			BagButton = e(
				"Frame",
				{ Size = UDim2.fromOffset(pack.W, pack.H), LayoutOrder = 0, BackgroundTransparency = 1 },
				{
					Button = e(MenuButton, {
						Icon = "Backpack",
						Text = if not touch and UserInputService.KeyboardEnabled then "` Bag" else "Bag",
						Size = pack.W,
						Badge = if #backpackUids > 0 and not inventoryOpen then tostring(#backpackUids) else nil,
						OnClick = function()
							ShopState.Toggle(INVENTORY)
						end,
					}),
				}
			),
		}
		for index = 1, slots.HotbarCount do
			local uid = hotbarUids[index]
			local pet = uid and pets[uid]
			if uid and pet then
				row["Slot" .. index] = e(PetSlot, {
					Index = index,
					Label = Hotbar.KeyLabel(index),
					Size = hotbar.H,
					Id = pet.Id,
					Mutation = pet.Mutation,
					Rate = rates[uid],
					Level = pet.Level,
					Equipped = held == uid,
					OnClick = function()
						pressSlot(index)
					end,
				})
			end
		end
		children.Hotbar = e("Frame", {
			Position = UDim2.fromOffset(pack.X, hotbar.Y),
			Size = UDim2.fromOffset(hotbar.X + hotbar.W - pack.X, hotbar.H),
			BackgroundTransparency = 1,
		}, row)
	end

	local pack = slots.BackpackButton
	local screenW = pack.X * 2 + (hotbar.X + hotbar.W - pack.X)
	if backpackOpen then
		children.Inventory = e(InventoryPanel, {
			Pets = pets,
			Uids = backpackUids,
			Rates = rates,
			Held = held,
			Bar = bar,
			Side = slots.HotbarSide,
			Scale = scale,
			Left = pack.X,
			Width = hotbar.X + hotbar.W - pack.X,
			Bottom = hotbar.Y - 10,
			Avoid = slots.Stats,
			MaxRight = screenW - HudLayout.Gutter,
			OnClose = function()
				ShopState.Close(INVENTORY)
			end,
		})
	end

	if open then
		children.Window = e(AnimalsPanel, {
			Pets = pets,
			Placed = placed,
			PlacedCount = placedCount,
			SlotCount = if type(slotCount) == "number" then slotCount else Plot.StartSlots,
			Held = held,
			Rates = rates,
			Scale = scale,
			Screen = Vector2.new(screenW, hotbar.Y + hotbar.H + HudLayout.Gutter),
			Right = if slots.Jump then screenW - slots.Jump.X + 8 else HudLayout.Gutter,
			Top = UiScale.windowTop(),
			OnClose = function()
				ShopState.Close(WINDOW)
			end,
		})
	end
	-- While open, My Animals draws over the other HUD screens (e.g. the "+$N" popups).
	return e(
		"Frame",
		{ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = if open or backpackOpen then 10 else 1 },
		children
	)
end

return PetInventory
