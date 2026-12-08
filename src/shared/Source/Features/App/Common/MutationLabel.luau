--!strict
-- The mutation tag of a pet card (#76, ): the mutation's short label (Config/Mutations.Label:
-- GOLD, FROST, AURORA, CRYSTAL, RAINBOW) in its own colour with a dark outline; Rainbow is drawn with all the
-- colours side by side. Renders nothing for a pet without a mutation. Shown wherever a pet card is: the hotbar, the
-- Inventory grid, My Animals.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local React = require(ReplicatedStorage.Packages.React)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local Theme = require(script.Parent.Theme)

local e = React.createElement

export type Props = {
	Mutation: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	XAlignment: Enum.TextXAlignment?,
	StrokeThickness: number?,
	ZIndex: number?,
	MinTextSize: number?, -- #219: screen px floor; a tag that does not fit at it shows its Short form
}

local rainbow: ColorSequence? = nil
local function rainbowSequence(): ColorSequence
	if not rainbow then
		local points = {}
		local colours = Mutations.RainbowLabel
		for index, hex in colours do
			table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#colours - 1), Color3.fromHex(hex)))
		end
		rainbow = ColorSequence.new(points)
	end
	return rainbow :: ColorSequence
end

-- A mutation with its own Gradient (the fusion-only Shiny, ) is drawn with those colours.
local gradients: { [string]: ColorSequence } = {}
local function gradientOf(id: string, colours: { string }): ColorSequence
	local cached = gradients[id]
	if not cached then
		local points = {}
		for index, hex in colours do
			table.insert(
				points,
				ColorSequenceKeypoint.new((index - 1) / math.max(1, #colours - 1), Color3.fromHex(hex))
			)
		end
		cached = ColorSequence.new(points)
		gradients[id] = cached
	end
	return cached
end

local function MutationLabel(props: Props)
	local textWidth, setTextWidth = React.useState(0)
	local boxWidth, setBoxWidth = React.useState(0)
	local mutation = props.Mutation and Mutations.ById[props.Mutation]
	if not mutation or mutation.Label == "" then
		return nil
	end
	local text = mutation.Label
	if props.MinTextSize and boxWidth > 0 then
		local full = TextService:GetTextSize(text, math.ceil(props.MinTextSize), Theme.Font, Vector2.new(1e4, 1e4))
		if full.X > boxWidth then
			text = mutation.Short or string.sub(text, 1, 3)
		end
	end
	local colour = if mutation.Color and not mutation.Gradient
		then Color3.fromHex(mutation.Color)
		else Color3.new(1, 1, 1)
	-- Icy only: the owner's crystal picture just left of the word (measured text width), a square
	-- as tall as the label.
	local alignment = props.XAlignment or Enum.TextXAlignment.Center
	local start = if alignment == Enum.TextXAlignment.Left
		then 0
		elseif alignment == Enum.TextXAlignment.Right then 1
		else 0.5
	local icy = mutation.Id == "Icy"
	local icon = icy
		and e("ImageLabel", {
			Image = Ui.MutationIcy,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(start, -textWidth * start, 0.5, 0),
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = props.ZIndex,
		})
	return e("TextLabel", {
		Text = text,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextScaled = true,
		TextColor3 = colour,
		TextXAlignment = alignment,
		ZIndex = props.ZIndex,
		[React.Change.AbsoluteSize] = if props.MinTextSize
			then function(rbx: TextLabel)
				setBoxWidth(rbx.AbsoluteSize.X)
			end
			else nil,
		[React.Change.TextBounds] = if icy
			then function(rbx: TextLabel)
				setTextWidth(rbx.TextBounds.X)
			end
			else nil,
	}, {
		Stroke = e("UIStroke", {
			Color = Theme.Panel.Outline,
			Thickness = props.StrokeThickness or 2,
			LineJoinMode = Enum.LineJoinMode.Round,
		}),
		-- no Color = the Rainbow mutation: every colour across the word
		Rainbow = not mutation.Color and e("UIGradient", { Color = rainbowSequence() }),
		Shine = mutation.Gradient and e("UIGradient", { Color = gradientOf(mutation.Id, mutation.Gradient) }),
		Icon = icon,
		MinSize = props.MinTextSize and e("UITextSizeConstraint", {
			MinTextSize = math.ceil(props.MinTextSize),
			MaxTextSize = 100,
		}),
	})
end

return MutationLabel
