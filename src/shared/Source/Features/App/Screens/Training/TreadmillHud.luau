-- Treadmill HUD: on an owned treadmill a big "TAP! X2" button (each tap asks the server for an X2 dash; purple
-- fire while Dashing) and LEAVE; on a locked one a BUY button with the Config price. Shows only server-published
-- attributes (OnTreadmill, TreadmillOwned, Dashing). Mobile first: buttons >= 44 px, bottom centre, one thumb.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Theme = require(script.Parent.Parent.Parent.Common.Theme)
local GameButton = require(script.Parent.Parent.Parent.Common.GameButton)
local OutlinedText = require(script.Parent.Parent.Parent.Common.OutlinedText)
local useUiScale = require(script.Parent.Parent.Parent.Common.useUiScale)
local usePlayerAttribute = require(script.Parent.Parent.Parent.Common.usePlayerAttribute)

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local Format = require(Shared.Logic.Format)
local Treadmills = require(Shared.Config.Treadmills)

local e = React.createElement

-- Step off to the side of the belt (the run-in-place keeps pushing forward otherwise).
local function leave(id: string)
	local map = workspace:FindFirstChild("Map")
	local folder = map and map:FindFirstChild("Treadmills")
	local character = Players.LocalPlayer.Character
	if not folder or not character then
		return
	end
	for _, model in folder:GetChildren() do
		local belt = model:FindFirstChild("Belt")
		if model:GetAttribute("TreadmillId") == id and belt and belt:IsA("BasePart") then
			local side = belt.CFrame * CFrame.new(belt.Size.X / 2 + 5, 3, 0)
			character:PivotTo(CFrame.lookAt(side.Position, side.Position - belt.CFrame.RightVector))
			return
		end
	end
end

local function label(text: string)
	return e(OutlinedText, { Text = text, Size = UDim2.fromScale(0.88, 0.7) })
end

local function TreadmillHud()
	local scale = useUiScale()
	local id = usePlayerAttribute("OnTreadmill")
	local owned = usePlayerAttribute("TreadmillOwned")
	local dashing = usePlayerAttribute("Dashing")
	local treadmill = if type(id) == "string" then Treadmills.ById[id] else nil
	if not treadmill then
		return nil
	end

	local children: { [string]: any } = { Scale = e("UIScale", { Scale = scale }) }
	if owned then
		children.DashButton = e(GameButton, {
			Colors = Theme.Colors.Purple,
			Size = UDim2.fromOffset(300, 130),
			Position = UDim2.new(0.5, 0, 1, -40),
			AnchorPoint = Vector2.new(0.5, 1),
			OnClick = function()
				Net.Event("TreadmillTap"):FireServer()
			end,
		}, { Label = label(if dashing then "X2 DASH!" else "TAP! X2") })
		children.LeaveButton = e(GameButton, {
			Colors = Theme.Colors.Gray,
			Size = UDim2.fromOffset(170, math.max(90, 46 / scale)), -- >= 44 screen px on small phones (invariant 6)
			Position = UDim2.new(0.5, -190, 1, -40),
			AnchorPoint = Vector2.new(1, 1),
			OnClick = function()
				leave(treadmill.Id)
			end,
		}, { Label = label("LEAVE") })
		children.Info = e(OutlinedText, {
			Text = string.format(
				"%s: +%s power / step%s",
				treadmill.Name,
				Format.Short(treadmill.PowerPerStep),
				if dashing then "  (X2)" else ""
			),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -180),
			Size = UDim2.fromOffset(640, 46),
			Color = if dashing then Color3.fromHex(Treadmills.Dash.FireColor) else Theme.Text,
		})
	else
		children.BuyButton = e(GameButton, {
			Colors = Theme.Colors.Green,
			Size = UDim2.fromOffset(420, 120),
			Position = UDim2.new(0.5, 0, 1, -40),
			AnchorPoint = Vector2.new(0.5, 1),
			OnClick = function()
				task.spawn(function()
					Net.Function("BuyTreadmill"):InvokeServer(treadmill.Id)
				end)
			end,
		}, { Label = label(`BUY {Format.Cash(treadmill.Price)}`) })
		children.Info = e(OutlinedText, {
			Text = `{treadmill.Name}: +{Format.Short(treadmill.PowerPerStep)} power / step`,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -170),
			Size = UDim2.fromOffset(640, 46),
		})
	end

	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		Canvas = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1 / scale, 1 / scale),
			BackgroundTransparency = 1,
		}, children),
	})
end

return TreadmillHud
