-- Big square icon button of the winter HUD (block C): navy chunky face (GameButton, Theme.Colors.Night), the icon
-- on top and the label under it in white outlined text. Size in screen px from Logic/HudLayout (>= 56 px).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local Badge = require(script.Parent.Badge)
local GameButton = require(script.Parent.GameButton)
local MenuIcon = require(script.Parent.MenuIcon)
local OutlinedText = require(script.Parent.OutlinedText)
local Theme = require(script.Parent.Theme)

local e = React.createElement

export type Props = {
	Icon: string,
	Text: string,
	Size: number,
	Position: UDim2?,
	LayoutOrder: number?,
	Badge: string?,
	OnClick: (() -> ())?,
}

local function MenuButton(props: Props)
	-- The badge sits centred on the button's top-right corner, outside the icon (block polish 2026-11-21: on phones
	-- the default badge covered the paw).
	local badge = math.max(20, props.Size * 0.34)
	return e("Frame", {
		Size = UDim2.fromOffset(props.Size, props.Size),
		Position = props.Position,
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
	}, {
		Badge = props.Badge and e(Badge, {
			Text = props.Badge,
			Size = badge,
			Position = UDim2.new(1, -badge * 0.3, 0, badge * 0.3),
			AnchorPoint = Vector2.new(0.5, 0.5),
		}),
		Button = e(GameButton, {
			Colors = Theme.Colors.Night,
			Size = UDim2.fromScale(1, 1),
			CornerRadius = UDim.new(0.2, 0),
			NoHighlight = true, -- no faint white box behind the icon
			OnClick = props.OnClick,
		}, {
			Icon = e(MenuIcon, {
				Name = props.Icon,
				Size = UDim2.fromScale(0.86, 0.66),
				Position = UDim2.fromScale(0.07, 0.01),
			}),
			Label = e(OutlinedText, {
				Text = props.Text,
				Size = UDim2.fromScale(0.94, 0.28),
				Position = UDim2.fromScale(0.03, 0.67),
				StrokeThickness = 2,
				MinTextSize = HudConfig.MinTextPx, -- #219: the BAG caption was 8 px
			}),
		}),
	})
end

return MenuButton
