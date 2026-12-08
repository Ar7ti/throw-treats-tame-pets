-- Winter HUD left menu (block C, ): Index (book) and Shop (basket) in slot Menu of Logic/HudLayout
-- (left edge, vertically centred; never top-left). they open the Pet Index (red badge = rewards to
-- claim, server attribute IndexClaimable) and the animated Robux shop (Screens/Shop/ShopWindow); until then both
-- only toasted "Soon!", which is why the live game had no shop or index. Animals (paw) is on the right edge, in
-- Screens/PetInventory. an Index progress chip ("3/8", a bar, the zone reward or CLAIM!) beside Index.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local IndexConfig = require(ReplicatedStorage.Shared.Config.IndexRewards)
local ShopConfig = require(ReplicatedStorage.Shared.Config.Shop)
local State = require(script.Parent.Shop._State)
local Common = script.Parent.Parent.Common
local Hud = require(Common.Hud)
local MenuButton = require(Common.MenuButton)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local useDataValue = require(Common.useDataValue)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local ZoneComplete = require(ReplicatedStorage.Shared.Logic.ZoneComplete)

local e = React.createElement

-- The Index progress chip: "3/8" of the zone the player is
-- filling (Logic/ZoneComplete.Focus), a fill bar and the zone's one-time reward ("+$12K"), or CLAIM! once a reward
-- waits (IndexClaimable). Beside the Index button (column) or above it (a row on short phones); a tap opens the Index.
local function IndexChip(props: { Side: number, Row: boolean, Claimable: number })
	local index = useDataValue({ "Index" })
	local _, found, total, cash = ZoneComplete.Focus(if type(index) == "table" then index else {})
	local side = props.Side
	local w, h = side * 1.1, side * 0.58
	local gap = math.max(4, side * 0.08)
	local claim = props.Claimable > 0
	local fill = if total > 0 then math.clamp(found / total, 0, 1) else 0
	local style = Theme.Style
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Position = if props.Row then UDim2.fromOffset(0, -h - gap) else UDim2.fromOffset(side + gap, (side - h) / 2),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = style.Card.Face,
		BackgroundTransparency = style.Card.FaceTransparency,
		[React.Event.Activated] = function()
			State.Toggle(IndexConfig.Window.Name)
		end,
	}, {
		Corner = e("UICorner", { CornerRadius = style.Corner.Card }),
		Rim = e("UIStroke", {
			Color = if claim then Theme.Colors.Gold.Top else style.Stroke.Rim,
			Thickness = style.Stroke.Card,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Count = e(OutlinedText, {
			Text = `{found}/{total}`,
			Size = UDim2.fromScale(0.9, 0.42),
			Position = UDim2.fromScale(0.5, 0.06),
			AnchorPoint = Vector2.new(0.5, 0),
			StrokeThickness = style.Stroke.TextSmall,
		}),
		Track = e("Frame", {
			Size = UDim2.fromScale(0.84, 0.12),
			Position = UDim2.fromScale(0.5, 0.52),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = style.Stroke.Color,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = style.Corner.Pill }),
			Fill = e("Frame", {
				Size = UDim2.fromScale(fill, 1),
				BackgroundColor3 = if claim or fill >= 1 then Theme.Colors.Gold.Top else Theme.Colors.Green.Top,
				BorderSizePixel = 0,
			}, { Corner = e("UICorner", { CornerRadius = style.Corner.Pill }) }),
		}),
		Reward = e(OutlinedText, {
			Text = if claim then "CLAIM!" else `+{Format.Cash(cash)}`,
			Color = if claim then Theme.Colors.Gold.Top else Theme.Colors.Green.Top,
			Size = UDim2.fromScale(0.9, 0.3),
			Position = UDim2.fromScale(0.5, 0.92),
			AnchorPoint = Vector2.new(0.5, 1),
			StrokeThickness = style.Stroke.TextSmall,
		}),
	})
end

local function MenuButtons()
	local slots = Hud.useSlots()
	local claimable = usePlayerAttribute("IndexClaimable") or 0
	local menu = slots.Menu
	-- A column (menu taller than wide) or, on short phones, a row of two (Logic/HudLayout).
	local side = math.min(menu.W, menu.H)
	local row = menu.W > menu.H
	-- #76: while the Inventory panel is open the column slides out past the left edge
	local slide = Hud.useSideSlide()
	local away = menu.X + menu.W + 24
	return e("Frame", {
		Position = slide:map(function(t: number)
			return UDim2.fromOffset(menu.X - t * away, menu.Y)
		end),
		Size = UDim2.fromOffset(menu.W, menu.H),
		BackgroundTransparency = 1,
	}, {
		Index = e(MenuButton, {
			Icon = "Index",
			Text = "Index",
			Size = side,
			Badge = if claimable > 0 then tostring(claimable) else nil,
			OnClick = function()
				State.Toggle(IndexConfig.Window.Name)
			end,
		}),
		IndexChip = e(IndexChip, { Side = side, Row = row, Claimable = claimable }),
		Shop = e(MenuButton, {
			Icon = "Shop",
			Text = "Shop",
			Size = side,
			Position = if row then UDim2.fromOffset(menu.W - side, 0) else UDim2.fromOffset(0, menu.H - side),
			OnClick = function()
				State.Toggle(ShopConfig.Window.Name)
			end,
		}),
	})
end

return MenuButtons
