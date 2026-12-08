-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0
-- The factor that turns 1080p pixel sizes into the current screen size (see useUiScale, the React
-- hook around it). Imperative UI (e.g. MatchHud/EliteAlerts) calls UiScale.compute() directly.
-- the formula and its numbers (touch / HUD boosts, width cap, the
-- global shrink Config/Hud.UiScale) moved to the pure Logic/HudLayout.Scale, so tests check the very same numbers.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local Theme = require(script.Parent.Theme)
local IsTouch = require(script.Parent.useIsTouch)

-- The screen size the HUD lays out for. Studio only: the phone preview (tools/studio/phone_preview.py) sets
-- Workspace attribute UiPreviewViewport to stand in for a phone screen.
local function viewport(): Vector2
	if RunService:IsStudio() then
		local previewed = Workspace:GetAttribute("UiPreviewViewport")
		if typeof(previewed) == "Vector2" then
			return previewed
		end
	end
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1920, Theme.ReferenceHeight)
end

-- The player's "Interface size" setting (SettingsDefaults.ui_size, 0..1) as a factor: 0 -> 80%, 0.5 -> 100%, 1 -> 120%.
local function sizeFactor(value: number?): number
	return 0.8 + 0.4 * math.clamp(tonumber(value) or 0.5, 0, 1)
end

-- GameSettings mirrors ui_size into this local-player attribute (client only, not replicated), so this module needs
-- no require of the player data (tools and stories require it without any).
local function userFactor(): number
	local player = game:GetService("Players").LocalPlayer
	local value = player and player:GetAttribute("UiSize")
	return sizeFactor(if type(value) == "number" then value else nil)
end

local function compute(): number
	local screen = viewport()
	return HudLayout.Scale(screen.X, screen.Y, IsTouch.isTouch(), userFactor())
end

-- Screen px at the top no centred window reaches into (phone pass #219): Roblox's top bar row, at least
-- Config/Hud.WindowTop.
local function windowTop(): number
	return math.max(HudConfig.WindowTop, GuiService.TopbarInset.Max.Y)
end

-- Scale and centre of a centred window of w x h reference px (Logic/HudLayout.WindowFit on this screen).
local function windowFit(w: number, h: number, scale: number, share: number?, marginX: number?): HudLayout.WindowFit
	local screen = viewport()
	return HudLayout.WindowFit(screen.X, screen.Y, w, h, scale, share, windowTop(), marginX)
end

return {
	compute = compute,
	viewport = viewport,
	sizeFactor = sizeFactor,
	windowTop = windowTop,
	windowFit = windowFit,
}
