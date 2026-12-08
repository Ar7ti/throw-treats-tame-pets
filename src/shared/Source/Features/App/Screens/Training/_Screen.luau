--!strict
-- Helper (not a screen): the size of the HUD's ScreenGui in screen pixels (the safe area the layout works in), else
-- the viewport. Used by the training screens that place things by Logic/HudLayout rects.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local LevelUpLayout = require(ReplicatedStorage.Shared.Logic.LevelUpLayout)

local Screen = {}

function Screen.Size(): Vector2
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local root = gui and gui:FindFirstChild("React")
	if root and root:IsA("ScreenGui") and root.AbsoluteSize.X > 0 then
		return root.AbsoluteSize
	end
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

-- Screen point where the "+N XP" popups of the local trainer start: over the character's head, else a spot above
-- the middle of the screen.
function Screen.PopupPoint(): Vector2
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	if camera and head and head:IsA("BasePart") then
		local offset = Config.Popup.HeadOffset
		local world = head.Position + camera.CFrame.RightVector * offset.Right + Vector3.new(0, offset.Up, 0)
		local point, visible = camera:WorldToViewportPoint(world)
		if visible then
			return Vector2.new(point.X, point.Y)
		end
	end
	local size = Screen.Size()
	return Vector2.new(size.X * 0.5, size.Y * 0.3)
end

-- The screen area the popups use at UI scale `scale` (start jitter, popup size, fall), as { X, Y, W, H }. A popup
-- is centred on its point.
function Screen.PopupArea(scale: number): { X: number, Y: number, W: number, H: number }
	local popup = Config.Popup
	local point = Screen.PopupPoint()
	local jitter = popup.JitterPixels * scale
	local height = popup.Height * scale
	local width = height * popup.Width
	local fan = popup.FanPixels * scale
	return {
		X = point.X - jitter - fan - width / 2,
		Y = point.Y - jitter * 0.4 - height / 2,
		W = jitter * 2 + fan * 2 + width,
		H = jitter * 0.8 + height + popup.FallPixels * scale,
	}
end

-- The local trainer's head + Roblox's overhead name on screen, as { X, Y, W, H } (Config/Dumbbells.LevelUp.HeadArea),
-- or nil when the head is not on screen.
function Screen.HeadArea(): { X: number, Y: number, W: number, H: number }?
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	if not camera or not head or not head:IsA("BasePart") then
		return nil
	end
	local area = Config.LevelUp.HeadArea
	local half = head.Size.Y / 2
	local top, topVisible = camera:WorldToViewportPoint(head.Position + Vector3.new(0, half + area.UpStuds, 0))
	local bottom, bottomVisible = camera:WorldToViewportPoint(head.Position - Vector3.new(0, half, 0))
	if not topVisible and not bottomVisible then
		return nil
	end
	local side = camera:WorldToViewportPoint(head.Position + camera.CFrame.RightVector * area.HalfWidthStuds)
	local centreX = (top.X + bottom.X) / 2
	local halfW = math.max(math.abs(side.X - bottom.X), area.NameHalfPixels)
	local y = math.min(top.Y, bottom.Y) - area.NamePixels
	return { X = centreX - halfW, Y = y, W = 2 * halfW, H = math.max(top.Y, bottom.Y) - y }
end

-- An owner billboard (Controllers/PlotPresentation: headshot, name, $/s over every plot) as the screen rect it
-- really covers: a BillboardGui sized in studs (Size scale = studs, offset = px) centred on its adornee plus its
-- studs offsets, facing the camera. Nil when it is off, out of MaxDistance or behind the camera.
local function billboardArea(gui: BillboardGui, camera: Camera): { X: number, Y: number, W: number, H: number }?
	local adornee = gui.Adornee or gui.Parent
	if not gui.Enabled or not adornee or not adornee:IsA("BasePart") then
		return nil
	end
	local view = camera.CFrame
	local centre = adornee.Position
		+ gui.StudsOffsetWorldSpace
		+ view:VectorToWorldSpace(gui.StudsOffset)
		+ view:VectorToWorldSpace(gui.ExtentsOffset)
	if (view.Position - centre).Magnitude > gui.MaxDistance then
		return nil
	end
	local halfW, halfH = gui.Size.X.Scale / 2, gui.Size.Y.Scale / 2
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for _, corner in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		local world = centre + view.RightVector * corner.X * halfW + view.UpVector * corner.Y * halfH
		local point = camera:WorldToViewportPoint(world)
		if point.Z <= 0 then
			return nil
		end
		minX, minY = math.min(minX, point.X), math.min(minY, point.Y)
		maxX, maxY = math.max(maxX, point.X), math.max(maxY, point.Y)
	end
	local padX, padY = gui.Size.X.Offset / 2, gui.Size.Y.Offset / 2
	return { X = minX - padX, Y = minY - padY, W = maxX - minX + 2 * padX, H = maxY - minY + 2 * padY }
end

-- Everything the LEVEL UP banner must never cover, in screen px: the trainer's head + overhead name and every owner
-- billboard (headshot + name + $/s) on screen.
function Screen.NameAreas(): { { X: number, Y: number, W: number, H: number } }
	local areas = {}
	local head = Screen.HeadArea()
	if head then
		table.insert(areas, head)
	end
	local camera = workspace.CurrentCamera
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	if camera and plots then
		local size = Screen.Size()
		for _, plot in plots:GetChildren() do
			local anchor = plot:FindFirstChild("OwnerSign")
			local gui = anchor and anchor:FindFirstChild(Config.LevelUp.OwnerBillboard)
			local area = gui and gui:IsA("BillboardGui") and billboardArea(gui, camera)
			if area and area.X < size.X and area.X + area.W > 0 and area.Y < size.Y and area.Y + area.H > 0 then
				table.insert(areas, area)
			end
		end
	end
	return areas
end

-- The banner box at UI scale `scale` before any shrink: icon + title, the gain line under it, and room for the text
-- outlines on every side (StrokePad), so every child of the banner is inside it.
function Screen.LevelUpBox(scale: number): Vector2
	local settings = Config.LevelUp
	local titleH = settings.TitleHeight * scale
	local pad = settings.StrokePad * scale
	return Vector2.new(titleH * settings.Width + 2 * pad, titleH + settings.GainHeight * scale + 2 * pad)
end

-- The x2 button's size in screen px at UI scale `scale` (never under 64 px).
function Screen.BoostSize(scale: number): number
	return math.max(64, Config.Boost.ButtonSize * scale)
end

-- Where the LEVEL UP banner goes at UI scale `scale` with the HUD `slots` (Logic/LevelUpLayout.Place: never over
-- NameAreas, and leaving a row for the x2 button above STOP).
function Screen.LevelUpPlacement(scale: number, slots: HudLayout.Slots): LevelUpLayout.Placement
	local settings = Config.LevelUp
	local size = Screen.Size()
	local box = Screen.LevelUpBox(scale)
	return LevelUpLayout.Place(size.X, size.Y, {
		Width = box.X,
		Height = box.Y,
		Top = settings.Top * size.Y,
		Rise = settings.RisePixels * scale,
		Overshoot = settings.Overshoot,
		Gutter = settings.GutterPixels,
		MinShrink = settings.MinShrink,
		Bottom = HudLayout.AboveBoostRow(slots, Screen.BoostSize(scale)),
	}, Screen.NameAreas())
end

-- The whole screen rect a LEVEL UP banner would use right now (pop-in + float-up): the x2 circle keeps out of it.
function Screen.LevelUpArea(scale: number, slots: HudLayout.Slots): { X: number, Y: number, W: number, H: number }
	local placement = Screen.LevelUpPlacement(scale, slots)
	return LevelUpLayout.Area(placement.Rect, Config.LevelUp.RisePixels * scale, Config.LevelUp.Overshoot)
end

return Screen
