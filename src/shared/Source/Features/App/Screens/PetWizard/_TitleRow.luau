--!strict
-- Title of Frosty's windows (Fusion, Level up): the window's icon LEFT of the title text with a gap, the pair centred
-- in the Kit.Window title strip (a horizontal UIListLayout; the text sizes itself). Kit.Window gets Title = "" and
-- this row draws it in the same place (its Content frame starts 92 px under the window top; the strip is 14..78).
-- Without an uploaded icon (id "") only the text is drawn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Theme = require(Common.Theme)

local e = React.createElement
local HEIGHT = 64
local ICON = 72
local GAP = 14
local TEXT_SIZE = 56

local function TitleRow(props: { Text: string, Icon: string })
	return e("Frame", {
		Size = UDim2.new(1, 0, 0, HEIGHT),
		Position = UDim2.fromOffset(0, 14 - 92),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Icon = props.Icon ~= "" and e("ImageLabel", {
			Image = props.Icon,
			LayoutOrder = 1,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(ICON, ICON),
			ScaleType = Enum.ScaleType.Fit,
		}),
		Text = e("TextLabel", {
			Text = props.Text,
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, HEIGHT),
			BackgroundTransparency = 1,
			Font = Theme.Font,
			TextSize = TEXT_SIZE,
			TextColor3 = Theme.Text,
		}, {
			Stroke = e("UIStroke", {
				Color = Theme.Panel.Outline,
				Thickness = 3,
				LineJoinMode = Enum.LineJoinMode.Round,
			}),
		}),
	})
end

return TitleRow
