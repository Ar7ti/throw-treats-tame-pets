--!strict
-- The Settings gear in the Roblox top bar. It is a
-- native TopbarPlus v3 icon (Packages.TopbarPlus, MPL-2.0): Roblox's own size, shape, spacing, hover and selected
-- look on PC, phone and console, placed right after Roblox's buttons. Tap -> the Settings window (Shop/_State); the
-- icon shows "selected" while that window is open, whoever opened or closed it. This component draws nothing itself:
-- it owns the icon's life, so the icon goes away with the rest of the HUD in the throw cutscene and comes back after.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Icon = require(ReplicatedStorage.Packages.TopbarPlus)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local Config = require(ReplicatedStorage.Shared.Config.Settings)
local State = require(script.Parent.Parent.Shop._State)

local G = Config.Gear

local function SettingsGear()
	local iconRef = React.useRef(nil :: any)
	local open = State.useCurrent() == Config.Window.Name

	React.useEffect(function()
		local icon = Icon.new()
		icon:setName(G.Name)
		icon:setImage(Ui.Gear)
		icon:setImageScale(G.ImageScale)
		icon:setCaption(G.Caption)
		icon:setOrder(G.Order)
		-- Only a tap of the player toggles the window; select / deselect from the window state below must not.
		icon.toggled:Connect(function(isSelected: boolean, fromSource: string?)
			if fromSource ~= "User" then
				return
			end
			local isOpen = State.Current == Config.Window.Name
			if isSelected ~= isOpen then
				State.Toggle(Config.Window.Name)
			end
		end)
		iconRef.current = icon
		return function()
			iconRef.current = nil
			icon:destroy()
		end
	end, {})

	React.useEffect(function()
		local icon = iconRef.current
		if not icon then
			return
		end
		if open and not icon.isSelected then
			icon:select()
		elseif not open and icon.isSelected then
			icon:deselect()
		end
	end, { open })

	return nil
end

return SettingsGear
