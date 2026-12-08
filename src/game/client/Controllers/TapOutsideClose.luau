--!strict
-- Tap outside a window closes it: while any
-- Screens/Shop/_State window is open (My Animals, Index, Shop, Inventory, Daily, ...), a short tap / left click on
-- the screen that lands on none of our drawn UI (the window, the HUD) closes it, like its X. A camera drag, a
-- button press (Roblox marks it processed), the thumbstick and the tap that opened the window never close anything.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Logic = require(ReplicatedStorage.Shared.Logic.TapOutside)
local State = require(ReplicatedStorage.Shared.Source.Features.App.Screens.Shop._State)

local TapOutsideClose = { Priority = 100 }

-- something the player can SEE at this point: a filled frame, a picture, text or a 3D view (transparent layout
-- frames that span the whole screen do not count)
local function drawn(object: GuiObject): boolean
	if not object.Visible then
		return false
	end
	if object.BackgroundTransparency < 0.95 or object:IsA("ViewportFrame") or object:IsA("GuiButton") then
		return true
	end
	if (object:IsA("ImageLabel") or object:IsA("ImageButton")) and object.Image ~= "" then
		return object.ImageTransparency < 0.95
	end
	return object:IsA("TextLabel") and object.Text ~= "" and object.TextTransparency < 0.95
end

local function hitsUi(position: Vector2): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return true
	end
	-- the input position and the gui space can differ by the top bar inset (IgnoreGuiInset ScreenGuis): test both,
	-- so a tap near a window's edge keeps it open rather than closing it by mistake
	local inset = GuiService:GetGuiInset()
	for _, point in { position, position + inset } do
		for _, object in playerGui:GetGuiObjectsAtPosition(point.X, point.Y) do
			if drawn(object) then
				return true
			end
		end
	end
	return false
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function TapOutsideClose:Start()
	local down: { [InputObject]: { At: number, Position: Vector2, Open: string?, Processed: boolean } } = {}
	UserInputService.InputBegan:Connect(function(input, processed)
		if isPress(input) and State.Current ~= nil then
			down[input] = {
				At = os.clock(),
				Position = Vector2.new(input.Position.X, input.Position.Y),
				Open = State.Current,
				Processed = processed,
			}
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local press = down[input]
		down[input] = nil
		if not press then
			return
		end
		local position = Vector2.new(input.Position.X, input.Position.Y)
		if not Logic.IsTap(os.clock() - press.At, (position - press.Position).Magnitude) then
			return
		end
		if Logic.ShouldClose(press.Open, State.Current, hitsUi(position), press.Processed) then
			State.Close(press.Open)
		end
	end)
end

return TapOutsideClose
