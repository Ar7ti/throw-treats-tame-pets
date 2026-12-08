-- Contract sample screen (Studio only): proves the Screens/ auto-render and useDataValue replication.
-- Shows the server-published Cash / Power and whether this session saves. Renders nothing on live servers.
-- A real screen follows the same shape: `return function() ... return e(...) end`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Theme = require(script.Parent.Parent.Common.Theme)
local useDataValue = require(script.Parent.Parent.Common.useDataValue)
local usePlayerAttribute = require(script.Parent.Parent.Common.usePlayerAttribute)
local Format = require(ReplicatedStorage.Shared.Logic.Format)

local e = React.createElement
local IS_STUDIO = RunService:IsStudio()

local function StudioDataBadge()
	local cash = useDataValue({ "Cash" })
	local power = useDataValue({ "Power" })
	local mock = usePlayerAttribute("DataMock")
	if not IS_STUDIO then
		return nil
	end
	return e("TextLabel", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.fromOffset(260, 30),
		BackgroundColor3 = Theme.Panel.Face,
		BackgroundTransparency = 0.25,
		Font = Theme.Font,
		TextColor3 = Theme.Text,
		TextSize = 16,
		Text = string.format(
			"DEV  %s  |  %s power  |  %s",
			Format.Cash(cash or 0),
			Format.Short(power or 0),
			if mock then "NoProgress" else "SAVING"
		),
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 8) }),
	})
end

return StudioDataBadge
