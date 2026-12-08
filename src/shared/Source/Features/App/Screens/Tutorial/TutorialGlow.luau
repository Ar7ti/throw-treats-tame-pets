--!strict
-- First-time tutorial: the glow on a HUD button. While the current step (player
-- attribute TutorialStep) names a HUD button (Config/Tutorial step `Gui`: a path under PlayerGui.React, e.g.
-- { "MenuButtons", "Index" }), a soft rounded rim pulses just OUTSIDE that button (Logic/Tutorial.GlowRect: the stroke
-- never covers it, the button stays tappable): a bright inner rim and a wide faint halo. The card says what to do.
-- Nothing is drawn while the button is not on screen (the PLACE button only exists on touch while a pet is held).
-- Look only: no input, no remotes. One set of frames per step (made on the step, destroyed on the next / the end).
-- ReducedMotion: the glow stands still. The whole HUD hides in the throw cutscene (RootUI), so does this.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Config = require(ReplicatedStorage.Shared.Config.Tutorial)
local Logic = require(ReplicatedStorage.Shared.Logic.Tutorial)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Common = script.Parent.Parent.Parent.Common
local usePlayerAttribute = require(Common.usePlayerAttribute)

local e = React.createElement

local GLOW = Config.Glow

local function stepOf(id: any): { [string]: any }?
	local index = if type(id) == "string" then Logic.Index(id) else nil
	return if index then Config.Steps[index] else nil
end

-- The target GuiObject when it is really on screen (visible all the way up, non-zero size).
local function find(gui: Instance, path: { string }): GuiObject?
	local node: Instance? = gui
	for _, name in path do
		node = node and node:FindFirstChild(name)
	end
	if not node or not node:IsA("GuiObject") or node.AbsoluteSize.X < 1 then
		return nil
	end
	local walk: Instance? = node
	while walk and walk ~= gui do
		if walk:IsA("GuiObject") and not walk.Visible then
			return nil
		end
		walk = walk.Parent
	end
	return node
end

local function rim(name: string, parent: Instance, thickness: number): (Frame, UIStroke)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Interactable = false
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex(GLOW.Color)
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = frame
	frame.Parent = parent
	return frame, stroke
end

local function TutorialGlow()
	local stepId = usePlayerAttribute("TutorialStep")
	local layer = React.useRef(nil :: Frame?)
	local step = stepOf(stepId)
	local path = step and step.Gui

	React.useEffect(function()
		local root = layer.current
		if not root or not path then
			return
		end
		local gui = root:FindFirstAncestorOfClass("ScreenGui")
		if not gui then
			return
		end
		local ring, ringStroke = rim("Ring", root, GLOW.Thickness)
		local halo, haloStroke = rim("Halo", root, GLOW.Thickness * 3)
		local started = os.clock()
		local connection = RunService.RenderStepped:Connect(function()
			local target = find(gui, path)
			if not target then
				ring.Visible, halo.Visible = false, false
				return
			end
			local at = target.AbsolutePosition - root.AbsolutePosition
			local rect = { X = at.X, Y = at.Y, W = target.AbsoluteSize.X, H = target.AbsoluteSize.Y }
			local wave = if Juice.Reduced()
				then 0.5
				else 0.5 + 0.5 * math.sin((os.clock() - started) / GLOW.Period * 2 * math.pi)
			local inner = Logic.GlowRect(rect, GLOW.Grow * 0.5)
			local outer = Logic.GlowRect(rect, GLOW.Grow + wave * GLOW.Grow)
			ring.Position, ring.Size = UDim2.fromOffset(inner.X, inner.Y), UDim2.fromOffset(inner.W, inner.H)
			halo.Position, halo.Size = UDim2.fromOffset(outer.X, outer.Y), UDim2.fromOffset(outer.W, outer.H)
			local span = GLOW.MaxTransparency - GLOW.MinTransparency
			ringStroke.Transparency = GLOW.MinTransparency + (1 - wave) * span * 0.5
			haloStroke.Transparency = 0.55 + (1 - wave) * 0.4
			ring.Visible, halo.Visible = true, true
		end)
		return function()
			connection:Disconnect()
			ring:Destroy()
			halo:Destroy()
		end
	end, { path } :: { any })

	if not path then
		return nil
	end
	return e("Frame", {
		ref = layer,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Interactable = false,
		ZIndex = 30,
	})
end

return TutorialGlow
