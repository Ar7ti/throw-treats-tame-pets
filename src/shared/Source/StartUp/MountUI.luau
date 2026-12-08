-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (returns the root; the HUD reaches the very top,
-- IgnoreGuiInset / DeviceSafeInsets instead of the TD CoreUISafeInsets, so no empty band under the Roblox top bar)
-- Mounts RootUI into PlayerGui.React. There is no loading screen of ours: the client entry
-- requires this module only after the player's data arrived, so the HUD never shows half-filled.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local RootUI = require(ReplicatedStorage.Shared.Source.Features.App.RootUI)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)

return function()
	local Player = Players.LocalPlayer
	local playerGui = Player:WaitForChild("PlayerGui")
	local container = Instance.new("ScreenGui")
	container.Name = "React"
	container.ResetOnSpawn = false
	container.IgnoreGuiInset = true
	container.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- notches stay safe, the top bar band does not
	container.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	container.DisplayOrder = HudConfig.DisplayOrder -- over Roblox's TouchGui (0): open windows take their taps (#219)
	container.Parent = playerGui
	local root = ReactRoblox.createRoot(container)
	root:render(React.createElement(RootUI))
	return root
end
