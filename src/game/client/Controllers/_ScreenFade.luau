--!strict
-- Helper (not a controller): a black fade over the whole screen, in the style of the throw-line cutscene
-- (Controllers/Throw/ThrowController: its own ScreenGui above everything, a black frame, a Quad tween).
-- ScreenFade.To(alpha, seconds) 0 = clear, 1 = black
-- ScreenFade.Through(out, hold, back, midway) to black in `out` s, run midway() while it is black, stay
-- black `hold` s, back in `back` s. Does not block the caller.
-- A newer Through replaces a running one (its midway still runs, so nothing is left half done).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ScreenFade = {}

local GUI_NAME = "ScreenFade"
local frame: Frame? = nil
local run = 0

local function ensure(): Frame
	local existing = frame
	if existing and existing.Parent then
		return existing
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	local created = Instance.new("Frame")
	created.Name = "Black"
	created.Size = UDim2.fromScale(1, 1)
	created.BackgroundColor3 = Color3.new(0, 0, 0)
	created.BackgroundTransparency = 1
	created.BorderSizePixel = 0
	created.Active = false
	created.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	frame = created
	return created
end

function ScreenFade.To(alpha: number, seconds: number)
	local target = ensure()
	local goal = { BackgroundTransparency = 1 - math.clamp(alpha, 0, 1) }
	if seconds <= 0 then
		target.BackgroundTransparency = goal.BackgroundTransparency
		return
	end
	TweenService:Create(target, TweenInfo.new(seconds, Enum.EasingStyle.Quad), goal):Play()
end

function ScreenFade.Through(out: number, hold: number, back: number, midway: () -> ())
	run += 1
	local mine = run
	task.spawn(function()
		ScreenFade.To(1, out)
		task.wait(out + 0.02)
		local ok, problem = pcall(midway)
		if not ok then
			warn("[ScreenFade] midway failed: " .. tostring(problem))
		end
		if mine ~= run then
			return -- a newer fade owns the screen now
		end
		task.wait(hold)
		if mine == run then
			ScreenFade.To(0, back)
		end
	end)
end

return ScreenFade
