--!strict
-- Shared client pieces of the boost items (Config/Boosts): helper ("_"), not a screen.
-- BoostKit.Icon(props) the item's Codex PNG (AssetsIds/Ui[item.Icon]); while its id is "" a disc in the
-- item colour with the multiplier ("x2") on it
-- BoostKit.useUntils() Kind -> os.time the boost ends, from the server-published player attributes
-- BoostKit.useNow(seconds) the server clock, refreshed every `seconds` while mounted (bounded)
-- BoostKit.useRate() the $/s the server prices items with (player attribute BoostRate)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local OutlinedText = require(Common.OutlinedText)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Config = require(ReplicatedStorage.Shared.Config.Boosts)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)

local e = React.createElement

local BoostKit = {}

function BoostKit.Icon(props: {
	Item: Config.Item,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	ZIndex: number?,
	Muted: boolean?,
})
	local image = (Ui :: any)[props.Item.Icon] or ""
	local z = props.ZIndex or 1
	if image ~= "" then
		return e("ImageLabel", {
			Image = image,
			Size = props.Size,
			Position = props.Position,
			AnchorPoint = props.AnchorPoint,
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			ImageTransparency = if props.Muted then 0.45 else 0,
			ZIndex = z,
		})
	end
	return e("Frame", {
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundColor3 = Color3.fromHex(props.Item.Color),
		BackgroundTransparency = if props.Muted then 0.45 else 0,
		ZIndex = z,
	}, {
		Aspect = e("UIAspectRatioConstraint", { AspectRatio = 1 }),
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2.5 }),
		Times = e(OutlinedText, {
			Text = props.Item.Short,
			Size = UDim2.fromScale(0.8, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			StrokeThickness = 2,
			ZIndex = z + 1,
		}),
	})
end

local function attributeOf(kind: string): string
	return if kind == "Luck" then "LuckPotionUntil" else Config.AttributePrefix .. kind
end
BoostKit.AttributeOf = attributeOf

function BoostKit.useUntils(): { [string]: number }
	-- fixed hook order: one per item in Config order
	local untils: { [string]: number } = {}
	for _, item in Config.List do
		untils[item.Kind] = tonumber(usePlayerAttribute(attributeOf(item.Kind))) or 0
	end
	return untils
end

function BoostKit.useNow(seconds: number): number
	local now, setNow = React.useState(workspace:GetServerTimeNow())
	React.useEffect(function()
		local alive = true
		task.spawn(function()
			while alive do -- bounded: ends on unmount
				setNow(workspace:GetServerTimeNow())
				task.wait(seconds)
			end
		end)
		return function()
			alive = false
		end
	end, { seconds })
	return now
end

function BoostKit.useRate(): number
	return tonumber(usePlayerAttribute(Config.RateAttribute)) or 0
end

-- Studio scenarios read the same attributes directly.
function BoostKit.Until(kind: string): number
	return tonumber(Players.LocalPlayer:GetAttribute(attributeOf(kind))) or 0
end

return BoostKit
