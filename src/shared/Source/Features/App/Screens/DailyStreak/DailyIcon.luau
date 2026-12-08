--!strict
-- The daily streak's door in the Roblox top bar: a native TopbarPlus v3 icon on the RIGHT of the
-- bar (left: Roblox's buttons + the Settings gear; centre: the zone mastery pill). Tap -> the Daily window
-- (Shop/_State "Daily": the streak, or the Advent calendar in December); a red notice while the server says a reward is
-- claimable (DailyClaimable). Picture = AssetsIds/Ui.DailyStreak (assets/ui/daily-streak.png from the Codex image
-- generator); while that id is "" the icon shows the word Config/Rewards.Icon.Label instead (no drawn stand-in).
-- Like SettingsGear this component draws nothing itself: it owns the icon's life (gone in the throw cutscene).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Icon = require(ReplicatedStorage.Packages.TopbarPlus)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local usePlayerAttribute = require(script.Parent.Parent.Parent.Common.usePlayerAttribute)
local State = require(script.Parent.Parent.Shop._State)

local C = Rewards.Icon
local WINDOW = "Daily"

local function DailyIcon()
	local iconRef = React.useRef(nil :: any)
	local open = State.useCurrent() == WINDOW
	local claimable = usePlayerAttribute("DailyClaimable") == true

	React.useEffect(function()
		local icon = Icon.new()
		icon:setName(C.Name)
		if Ui.DailyStreak ~= "" then
			icon:setImage(Ui.DailyStreak)
			icon:setImageScale(C.ImageScale)
		else
			icon:setLabel(C.Label)
		end
		icon:setCaption(C.Caption)
		icon:setOrder(C.Order)
		icon:align(C.Align)
		icon.toggled:Connect(function(isSelected: boolean, fromSource: string?)
			if fromSource ~= "User" then
				return
			end
			if isSelected ~= (State.Current == WINDOW) then
				State.Toggle(WINDOW)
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

	React.useEffect(function()
		local icon = iconRef.current
		if not icon then
			return
		end
		icon:clearNotices()
		if claimable then
			icon:notify()
		end
	end, { claimable })

	return nil
end

return DailyIcon
