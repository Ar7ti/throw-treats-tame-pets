-- Pet portrait card of the My Animals rows: the 3D pet (Common/PetIcon) on a NEUTRAL dark translucent card with a
-- dark outline (#78: no coloured box behind a pet's picture anywhere; it used to be a rarity
-- gradient with stripes). The same look as the hotbar / Inventory card (Common/PetSlot).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local PetIcon = require(script.Parent.PetIcon)

local e = React.createElement

local CARD = Color3.fromRGB(14, 20, 34)
local CARD_TRANSPARENCY = 1 -- no box behind a pet's picture, only the outline
local EDGE = Color3.fromRGB(6, 10, 20)

export type Props = {
	PetId: string?,
	Mutation: string?,
	Size: UDim2?,
	Position: UDim2?,
	Hovered: boolean?,
	Corner: UDim?,
	Outline: Color3?,
	OutlineThickness: number?,
	IconSize: UDim2?,
	IconPosition: UDim2?,
	ZIndex: number?,
	children: any?,
}

local function PetPortrait(props: Props)
	local children: { [string]: any } = {
		Corner = e("UICorner", { CornerRadius = props.Corner or UDim.new(0.16, 0) }),
		Stroke = e("UIStroke", {
			Color = props.Outline or EDGE,
			Thickness = props.OutlineThickness or 3,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Icon = props.PetId and e(PetIcon, {
			PetId = props.PetId,
			Mutation = props.Mutation or "None",
			Size = props.IconSize,
			Position = props.IconPosition,
			Hovered = props.Hovered,
		}),
	}
	for key, child in props.children or {} do
		children[key] = child
	end
	return e("Frame", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		BackgroundColor3 = CARD,
		BackgroundTransparency = CARD_TRANSPARENCY,
		BorderSizePixel = 0,
		ZIndex = props.ZIndex,
	}, children)
end

return PetPortrait
