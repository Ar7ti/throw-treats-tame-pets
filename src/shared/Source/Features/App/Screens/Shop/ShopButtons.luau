--!strict
-- HUD left column (slot ShopColumn in Logic/HudLayout: left edge, vertically centred; not top-left, not under the
-- jump button): TREATS, EGGS, SHOP (cash/power packs), DAILY (badge "!" while the server says DailyClaimable). Each
-- toggles its window (_State). When the throw meter opens, any open window closes (#20: nothing covers the meter).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Theme = require(Common.Theme)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Kit = require(script.Parent._Kit)
local State = require(script.Parent._State)

local e = React.createElement

local BUTTON = HudLayout.Ref.ShopButton -- reference px (>= 44 px on phones after the UI scale)
local GAP = HudLayout.Ref.ShopGap

local function ShopButtons()
	local slots, scale = Hud.useSlots()
	local claimable = usePlayerAttribute("DailyClaimable")
	local phase = Hud.useThrowPhase()

	React.useEffect(function()
		if phase == "Meter" then
			State.Close()
		end
	end, { phase })
	if not HudConfig.LegacyHud then
		return nil
	end

	local buttons = {
		{ Name = "Treats", Text = "TREATS", Colors = Theme.Colors.Gold },
		{ Name = "Eggs", Text = "EGGS", Colors = Theme.Colors.Purple },
		{ Name = "Packs", Text = "SHOP", Colors = Theme.Colors.Green },
		{ Name = "Daily", Text = "DAILY", Colors = Theme.Colors.Ice, Badge = if claimable then "!" else nil },
	}
	local children: { [string]: any } = {
		Scale = e("UIScale", { Scale = scale }),
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, button in buttons do
		children[button.Name] = e(Kit.Button, {
			Text = button.Text,
			Colors = button.Colors,
			Size = UDim2.fromOffset(BUTTON, BUTTON),
			LayoutOrder = index,
			Badge = button.Badge,
			OnClick = function()
				State.Toggle(button.Name)
			end,
		})
	end
	return e("Frame", {
		Size = UDim2.fromOffset(BUTTON, #buttons * BUTTON + (#buttons - 1) * GAP),
		Position = UDim2.fromOffset(slots.ShopColumn.X, slots.ShopColumn.Y),
		BackgroundTransparency = 1,
	}, children)
end

return ShopButtons
