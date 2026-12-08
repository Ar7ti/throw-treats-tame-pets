-- HUD icons (block C): the owner's uploaded image from AssetsIds/Ui when its id is set (block D), else a simple
-- built-in shape so every button reads before the art exists. Names: Pets, Index, Shop, Power, Cash, Gear, Backpack.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local Theme = require(script.Parent.Theme)

local e = React.createElement
local NAVY = Color3.fromRGB(10, 22, 52)
local SNOW = Color3.fromRGB(255, 255, 255)

type Box = {
	Position: UDim2,
	Size: UDim2,
	Color: Color3,
	Rotation: number?,
	Corner: UDim?,
	ZIndex: number?,
	Stroke: number?,
}

local function box(props: Box, children: any?)
	local content = {
		Corner = e("UICorner", { CornerRadius = props.Corner or UDim.new(0.2, 0) }),
		Stroke = e("UIStroke", {
			Color = NAVY,
			Thickness = props.Stroke or 2.5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	}
	for key, child in children or {} do
		content[key] = child
	end
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = props.Position,
		Size = props.Size,
		Rotation = props.Rotation,
		BackgroundColor3 = props.Color,
		ZIndex = props.ZIndex,
	}, content)
end

local function strip(position: UDim2, size: UDim2, color: Color3, round: boolean?)
	return e("Frame", {
		Position = position,
		Size = size,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, { Corner = round and e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
end

local shapes = {}

function shapes.Pets()
	local pads = {}
	for index, at in { { 0.22, 0.44 }, { 0.4, 0.24 }, { 0.6, 0.24 }, { 0.78, 0.44 }, { 0.5, 0.7 } } do
		local big = index == 5
		pads["Pad" .. index] = box({
			Position = UDim2.fromScale(at[1], at[2]),
			Size = if big then UDim2.fromScale(0.44, 0.4) else UDim2.fromScale(0.19, 0.26),
			Color = Color3.fromRGB(90, 180, 255),
			Corner = UDim.new(0.5, 0),
		})
	end
	pads.Cap = box({
		Position = UDim2.fromScale(0.5, 0.12),
		Size = UDim2.fromScale(0.52, 0.13),
		Color = SNOW,
		Corner = UDim.new(0.5, 0),
		ZIndex = 2,
	})
	return pads
end

function shapes.Index()
	return {
		Pages = box({
			Position = UDim2.fromScale(0.55, 0.52),
			Size = UDim2.fromScale(0.6, 0.78),
			Rotation = -8,
			Color = SNOW,
		}),
		Cover = box({
			Position = UDim2.fromScale(0.46, 0.5),
			Size = UDim2.fromScale(0.58, 0.78),
			Rotation = -8,
			Color = Color3.fromRGB(58, 140, 255),
			ZIndex = 2,
		}, {
			Spine = strip(UDim2.new(), UDim2.fromScale(0.16, 1), Color3.fromRGB(30, 90, 200)),
			Ribbon = strip(UDim2.fromScale(0.62, 0.7), UDim2.fromScale(0.14, 0.42), Color3.fromRGB(240, 60, 80)),
			Snow = strip(UDim2.fromScale(0.05, -0.06), UDim2.fromScale(0.9, 0.16), SNOW, true),
		}),
	}
end

function shapes.Shop()
	return {
		Handle = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			Size = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", { Color = Color3.fromRGB(150, 20, 40), Thickness = 5 }),
		}),
		Body = box({
			Position = UDim2.fromScale(0.5, 0.68),
			Size = UDim2.fromScale(0.82, 0.48),
			Color = Color3.fromRGB(240, 64, 84),
			Corner = UDim.new(0.18, 0),
			ZIndex = 2,
		}, {
			Band = strip(UDim2.fromScale(0, 0.42), UDim2.fromScale(1, 0.16), Color3.fromRGB(255, 140, 150)),
		}),
		Snow = box({
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromScale(0.9, 0.12),
			Color = SNOW,
			Corner = UDim.new(0.5, 0),
			ZIndex = 3,
		}),
	}
end

function shapes.Gear()
	local parts: { [string]: any } = {}
	for index = 1, 8 do
		local angle = (index - 1) * math.pi / 4
		parts["Tooth" .. index] = box({
			Position = UDim2.fromScale(0.5 + math.sin(angle) * 0.36, 0.5 - math.cos(angle) * 0.36),
			Size = UDim2.fromScale(0.2, 0.22),
			Rotation = math.deg(angle),
			Color = SNOW,
			Corner = UDim.new(0.25, 0),
		})
	end
	parts.Ring = box({
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.66, 0.66),
		Color = SNOW,
		Corner = UDim.new(0.5, 0),
		ZIndex = 2,
	})
	parts.Hole = box({
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.26, 0.26),
		Color = Color3.fromRGB(40, 110, 220),
		Corner = UDim.new(0.5, 0),
		ZIndex = 3,
	})
	return parts
end

-- Backpack: an icy bag
-- with a strap, a flap and a front pocket.
function shapes.Backpack()
	local ICE = Color3.fromRGB(120, 200, 255)
	return {
		Strap = box({
			Position = UDim2.fromScale(0.5, 0.2),
			Size = UDim2.fromScale(0.4, 0.22),
			Color = Color3.fromRGB(70, 140, 220),
			Corner = UDim.new(0.5, 0),
		}),
		Body = box({
			Position = UDim2.fromScale(0.5, 0.6),
			Size = UDim2.fromScale(0.74, 0.66),
			Color = ICE,
			Corner = UDim.new(0.28, 0),
		}),
		Flap = box({
			Position = UDim2.fromScale(0.5, 0.4),
			Size = UDim2.fromScale(0.74, 0.24),
			Color = SNOW,
			Corner = UDim.new(0.4, 0),
			ZIndex = 2,
		}),
		Pocket = box({
			Position = UDim2.fromScale(0.5, 0.72),
			Size = UDim2.fromScale(0.42, 0.24),
			Color = SNOW,
			Corner = UDim.new(0.3, 0),
			ZIndex = 2,
		}),
	}
end

function shapes.Sell()
	return {
		Tag = box({
			Position = UDim2.fromScale(0.5, 0.55),
			Size = UDim2.fromScale(0.72, 0.53),
			Rotation = -16,
			Color = Color3.fromRGB(74, 217, 174),
		}, {
			Tie = strip(UDim2.fromScale(0.07, 0.38), UDim2.fromScale(0.14, 0.24), NAVY, true),
			Mark = e("TextLabel", {
				Position = UDim2.fromScale(0.24, 0),
				Size = UDim2.fromScale(0.68, 1),
				BackgroundTransparency = 1,
				Text = "$",
				TextScaled = true,
				TextColor3 = NAVY,
				Font = Theme.Font,
			}),
		}),
	}
end

local EMOJI = { Power = "💪", Cash = "💵" }

export type Props = { Name: string, Size: UDim2?, Position: UDim2?, AnchorPoint: Vector2?, ZIndex: number? }

local function MenuIcon(props: Props)
	local id = (Ui :: any)[props.Name]
	local frame: { [string]: any } = {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex,
	}
	if type(id) == "string" and id ~= "" then
		frame.Image = id
		frame.ScaleType = Enum.ScaleType.Fit
		return e("ImageLabel", frame)
	end
	if EMOJI[props.Name] then
		frame.Text = EMOJI[props.Name]
		frame.TextScaled = true
		frame.Font = Theme.Font
		frame.TextColor3 = SNOW
		return e("TextLabel", frame)
	end
	local shape = shapes[props.Name]
	local inner = {
		Aspect = e("UIAspectRatioConstraint", { AspectRatio = 1 }),
	}
	if shape then
		for key, child in shape() do
			inner[key] = child
		end
	end
	return e("Frame", frame, inner)
end

return MenuIcon
