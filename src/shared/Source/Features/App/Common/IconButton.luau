-- Icon-only buttons of the winter HUD (block D, ): the uploaded icon (AssetsIds/Ui[Icon]) with the
-- shared press bounce. Without an uploaded id they fall back to a chunky colored button (red "X" for Close, blue with
-- the shape icon for the rest). Size in the caller's pixels (>= 44 on phones).
-- e(IconButton, { Icon = "Close", Size, Position?, AnchorPoint?, OnClick }) the X of every panel
-- e(IconButton, { Icon = "Gear", ... }) any other icon
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local GameButton = require(script.Parent.GameButton)
local MenuIcon = require(script.Parent.MenuIcon)
local OutlinedText = require(script.Parent.OutlinedText)
local Theme = require(script.Parent.Theme)
local usePressAnimation = require(script.Parent.usePressAnimation)

local e = React.createElement

export type Props = {
	Icon: string?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	OnClick: () -> (),
}

local function Uploaded(props: Props & { Image: string })
	local scaleRef, events = usePressAnimation(1.08, props.OnClick)
	local buttonProps: { [any]: any } = {
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Image = props.Image,
		ScaleType = Enum.ScaleType.Fit,
	}
	for key, handler in events do
		buttonProps[key] = handler
	end
	return e("ImageButton", buttonProps, {
		Scale = e("UIScale", { ref = scaleRef, Scale = 1 }),
	})
end

local function IconButton(props: Props)
	local name = props.Icon or "Close"
	local id = (Ui :: any)[name]
	if type(id) == "string" and id ~= "" then
		local uploaded = table.clone(props) :: any
		uploaded.Image = id
		return e(Uploaded, uploaded)
	end
	local close = name == "Close"
	return e(GameButton, {
		Colors = if close then Theme.Colors.Red else Theme.Colors.Blue,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		CornerRadius = UDim.new(0.3, 0),
		OnClick = props.OnClick,
	}, {
		Mark = if close
			then e(
				OutlinedText,
				{ Text = "X", Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.12) }
			)
			else e(
				MenuIcon,
				{ Name = name, Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.1) }
			),
	})
end

return IconButton
