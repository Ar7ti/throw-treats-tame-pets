-- Power label (throw power from treadmills): the server-published Power attribute (Services/DataProbe), in the HUD
-- right column under PETS (slot Power in Logic/HudLayout; #28: it used to cover the EGGS button). Steps aside while
-- the throw meter is up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local Theme = require(Common.Theme)
local OutlinedText = require(Common.OutlinedText)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)

local e = React.createElement

local function PowerHud()
	local slots = Hud.useSlots()
	local hidden = Hud.useRightHidden()
	local power = usePlayerAttribute("Power")
	local dashing = usePlayerAttribute("Dashing")
	if hidden or not HudConfig.LegacyHud then
		return nil
	end
	local slot = slots.Power
	return e("Frame", {
		Position = UDim2.fromOffset(slot.X, slot.Y),
		Size = UDim2.fromOffset(slot.W, slot.H),
		BackgroundColor3 = Theme.Panel.Face,
		BackgroundTransparency = 0.2,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", { Thickness = 3, Color = Theme.Panel.Outline }),
		PowerLabel = e(OutlinedText, {
			Text = "POWER " .. Format.Short(power or 0),
			Position = UDim2.fromScale(0.06, 0.14),
			Size = UDim2.fromScale(0.88, 0.72),
			Color = if dashing then Color3.fromRGB(214, 140, 255) else Color3.fromRGB(255, 226, 92),
		}),
	})
end

return PowerHud
