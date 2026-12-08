--!strict
-- One pet card (hotbar slot and Inventory grid cell; owner reference 2026-11-24, #76): a NEUTRAL dark translucent
-- card (no rarity colour fill), "$56K/s" on top, the 3D pet (Common/PetIcon), the slot number bottom-left and the
-- mutation tag at the bottom in its own colour (Common/MutationLabel). The held pet gets a thick gold outline.
-- Frosty's pet level: "Lv N" in gold top-right under the income once a pet is past Lv 1.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local MutationLabel = require(script.Parent.MutationLabel)
local OutlinedText = require(script.Parent.OutlinedText)
local PetIcon = require(script.Parent.PetIcon)
local Theme = require(script.Parent.Theme)

local e = React.createElement
local HELD = Color3.fromRGB(255, 226, 77) -- bright gold outline on the held pet
local CARD = Color3.fromRGB(14, 20, 34) -- the neutral card
-- NO box behind a pet's picture (the faint translucent card is gone); the stroke, the labels and
-- a light hover tint stay.
local CARD_TRANSPARENCY = 1
local HOVER_TRANSPARENCY = 0.82
local HOVER = Color3.fromRGB(38, 52, 82)
local EDGE = Color3.fromRGB(6, 10, 20)
local INCOME = Color3.fromHex("#A1FF82")
local LEVEL = Color3.fromHex("#FFE45C")

type Props = {
	Index: number,
	Label: string?, -- slot key shown bottom-left (default the index; the tenth hotbar slot shows "0"); "" = none
	Size: number,
	Id: string?,
	Mutation: string?,
	Rate: number?,
	Level: number?, -- saved OwnedPet.Level (nil / 1 = no badge)
	Selected: boolean?,
	Equipped: boolean?,
	OnClick: (() -> ())?,
}

local function PetSlot(props: Props)
	local hovered, setHovered = React.useState(false)
	local enabled = props.OnClick ~= nil
	local numbered = props.Label ~= ""
	return e(if enabled then "TextButton" else "Frame", {
		Size = UDim2.fromOffset(props.Size, props.Size),
		LayoutOrder = props.Index,
		BackgroundTransparency = 1,
		Text = if enabled then "" else nil,
		AutoButtonColor = if enabled then false else nil,
		[React.Event.Activated] = props.OnClick,
		[React.Event.MouseEnter] = enabled and function()
			setHovered(true)
		end or nil,
		[React.Event.MouseLeave] = enabled and function()
			setHovered(false)
		end or nil,
	}, {
		Card = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if hovered then HOVER else CARD,
			BackgroundTransparency = if hovered then HOVER_TRANSPARENCY else CARD_TRANSPARENCY,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.16, 0) }),
			Stroke = e("UIStroke", {
				Color = if props.Equipped then HELD elseif props.Selected then Theme.Panel.Inner else EDGE,
				Thickness = if props.Equipped or props.Selected then 4 else 2.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			Pet = props.Id and e(PetIcon, {
				PetId = props.Id,
				Mutation = props.Mutation or "None",
				Hovered = hovered,
				Size = UDim2.fromScale(0.9, 0.62),
				Position = UDim2.fromScale(0.05, 0.2),
			}),
		}),
		Income = props.Rate ~= nil and e(OutlinedText, {
			Text = Format.Cash(props.Rate) .. "/s",
			Color = INCOME,
			Size = UDim2.new(1, -6, 0.24, 0),
			Position = UDim2.fromOffset(3, 2),
			StrokeThickness = 2,
			ZIndex = 3,
			MinTextSize = HudConfig.MinTextPx, -- #219: was 7 px on a 44 px phone slot
		}),
		Level = props.Id and (props.Level or 1) > 1 and e(OutlinedText, {
			Text = `Lv {math.floor(props.Level or 1)}`,
			Color = LEVEL,
			Size = UDim2.fromScale(0.42, 0.19),
			Position = UDim2.fromScale(0.55, 0.24),
			XAlignment = Enum.TextXAlignment.Right,
			StrokeThickness = 2,
			ZIndex = 3,
			MinTextSize = HudConfig.MinTextPx,
		}),
		Number = numbered and e(OutlinedText, {
			Text = props.Label or tostring(props.Index),
			Size = UDim2.fromScale(0.26, 0.26),
			Position = UDim2.fromScale(0.07, 0.72),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2,
			ZIndex = 3,
			MinTextSize = HudConfig.MinTextPx,
		}),
		-- beside the number on the hotbar, across the whole card in the grid
		Mutation = props.Id and e(MutationLabel, {
			Mutation = props.Mutation,
			Size = if numbered then UDim2.fromScale(0.62, 0.2) else UDim2.fromScale(0.9, 0.2),
			Position = if numbered then UDim2.fromScale(0.34, 0.77) else UDim2.fromScale(0.05, 0.77),
			XAlignment = if numbered then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center,
			ZIndex = 3,
			MinTextSize = HudConfig.MinTextPx, -- #219: RAINBOW was 6 px; too narrow -> RBW
		}),
	})
end

return PetSlot
