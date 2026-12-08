-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (unchanged)
-- White game text with a thick dark outline, scaled to fit its box.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage.Packages.React)
local Theme = require(script.Parent.Theme)
local e = React.createElement

export type Props = {
	Text: string,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Color: Color3?,
	StrokeColor: Color3?,
	StrokeThickness: number?,
	XAlignment: Enum.TextXAlignment?,
	ZIndex: number?,
	LayoutOrder: number?,
	RichText: boolean?,
	-- #219: scaled text stops shrinking at this many SCREEN px (UITextSizeConstraint counts screen px, also under a
	-- UIScale); the text no longer fits a box that is too small, so use it on short words
	MinTextSize: number?,
}

local function OutlinedText(props: Props)
	return e("TextLabel", {
		Text = props.Text,
		RichText = props.RichText,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextScaled = true,
		TextColor3 = props.Color or Theme.Text,
		TextXAlignment = props.XAlignment or Enum.TextXAlignment.Center,
		ZIndex = props.ZIndex,
		LayoutOrder = props.LayoutOrder,
	}, {
		Stroke = e("UIStroke", {
			Color = props.StrokeColor or Theme.Panel.Outline,
			Thickness = props.StrokeThickness or 3,
			LineJoinMode = Enum.LineJoinMode.Round,
		}),
		MinSize = props.MinTextSize and e("UITextSizeConstraint", {
			MinTextSize = math.ceil(props.MinTextSize),
			MaxTextSize = 100,
		}),
	})
end

return OutlinedText
