--!strict
-- The local player's side of dumbbell training (#49, #73). The server decides when training runs (player attribute
-- Training); this controller only presents it:
-- enter quick black fade (Controllers/_ScreenFade, the style of the throw-line cutscene) -> the character is
-- snapped on the plot's TrainCFrame (plot attribute: the middle of the ring, back to the plot) holding the
-- dumbbells -> fade in. The camera starts in front of the trainer at three quarters
-- (Config/Dumbbells.Camera) and stays the player's own orbit camera: it can be turned and zoomed.
-- while the player has NO control: no walking, no jumping (speed and jump are 0, the character cannot turn),
-- no touch thumbstick or jump button; the hotbar and its keys are hidden by
-- Screens/PetInventory.
-- stop only the STOP button (Screens/Training/TrainingHud -> local attribute TrainStopAsked) or the server
-- (death, leaving the ring by a teleport): Event "TrainStop", black fade, controls back, fade in.
-- Nothing here adds power: reps are counted by Services/Training/DumbbellTraining.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WalkInConfig = require(ReplicatedStorage.Shared.Config.WalkIn)
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local WindowState = require(ReplicatedStorage.Shared.Source.Features.App.Screens.Shop._State)
local ScreenFade = require(script.Parent.Parent._ScreenFade)

local DumbbellTraining = { Priority = 82 }

local RETRY_SECONDS = 0.25
local ZOOM_FRAMES = 3 -- frames the zoom is pinned to the starting distance before the player may zoom again

local player = Players.LocalPlayer

type Saved = {
	Humanoid: Humanoid,
	WalkSpeed: number,
	JumpPower: number,
	JumpHeight: number,
	AutoRotate: boolean,
	ZoomMin: number,
	ZoomMax: number,
}

local active = false -- controls are off (from the first frame of the enter fade to the middle of the leave fade)
local leaving = false
local stopAskedAt = 0 -- os.clock() of the last stop the player asked for
local saved: Saved? = nil
local connections: { RBXScriptConnection } = {}

local function ownPlot(): Instance?
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("Owner") == player.UserId then
			return plot
		end
	end
	return nil
end

local function trainCFrame(): (CFrame?, CFrame?)
	local plot = ownPlot()
	local spot = plot and plot:GetAttribute("TrainCFrame")
	local stand = plot and plot:GetAttribute("StandCFrame")
	return if typeof(spot) == "CFrame" then spot else nil, if typeof(stand) == "CFrame" then stand else nil
end

-- The default control module (keyboard, thumbstick, jump button). Off = no movement input at all.
-- The place has no PlayerModule under PlayerScripts (Roblox loads the default controls internally), so the control
-- module cannot be switched off from here. The character is held by the walk speed and jump locks below;
-- this only hides the touch thumbstick and jump button, so a phone shows nothing that looks like control.
local touchControlsWere: boolean? = nil
local function setControls(on: boolean)
	pcall(function()
		if not on then
			if touchControlsWere == nil then
				touchControlsWere = GuiService.TouchControlsEnabled
			end
			GuiService.TouchControlsEnabled = false
		elseif touchControlsWere ~= nil then
			GuiService.TouchControlsEnabled = touchControlsWere
			touchControlsWere = nil
		end
	end)
end

local function setZoom(min: number, max: number)
	-- min may never be above max, whichever order the two limits move in
	player.CameraMaxZoomDistance = math.max(max, player.CameraMinZoomDistance)
	player.CameraMinZoomDistance = min
	player.CameraMaxZoomDistance = max
end

-- Give everything back. Safe to call twice.
local function restore()
	if not active then
		return
	end
	active = false
	leaving = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	local was = saved
	saved = nil
	setControls(true)
	if was then
		setZoom(was.ZoomMin, was.ZoomMax)
		if was.Humanoid.Parent then
			was.Humanoid.WalkSpeed = was.WalkSpeed
			was.Humanoid.JumpPower = was.JumpPower
			was.Humanoid.JumpHeight = was.JumpHeight
			was.Humanoid.AutoRotate = was.AutoRotate
		end
	end
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if camera and humanoid then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
	end
end

-- Black fade, give the controls back while the screen is black, fade in.
local function leave()
	if not active or leaving then
		return
	end
	leaving = true
	local fade = Config.Fade
	ScreenFade.Through(fade.OutSeconds, fade.HoldSeconds, fade.InSeconds, restore)
end

-- The STOP button: tell the server at once (the reps stop), then leave through the fade.
function DumbbellTraining.RequestStop()
	if not active or leaving then
		return
	end
	stopAskedAt = os.clock()
	Net.Event("TrainStop"):FireServer()
	leave()
end

-- While the screen is black: stand on the spot and point the player's camera at the trainer's front. The character
-- is not anchored: an anchored part stops replicating, so the server and the other players would keep seeing the
-- trainer where they stood before the snap.
local function place(humanoid: Humanoid, root: BasePart, spot: CFrame, stand: CFrame?)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = spot + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)

	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local settings = Config.Camera
	-- on the side away from the stand, so the stand shows beside the trainer and not behind their back
	local side = settings.Side
	if stand and spot:PointToObjectSpace(stand.Position).X > 0 then
		side = -side
	end
	local eye = (spot * CFrame.new(side, settings.Up, -settings.Front)).Position
	local focus = (spot * CFrame.new(0, settings.LookUp, 0)).Position
	local distance = (eye - focus).Magnitude
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = humanoid
	-- The orbit camera keeps the direction of the CFrame it is given; its distance is pinned for a few frames
	-- through the zoom limits, then the player may zoom inside ZoomMin..ZoomMax.
	setZoom(distance, distance)
	camera.CFrame = CFrame.lookAt(eye, focus)
	local frames = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		frames += 1
		if frames <= ZOOM_FRAMES then
			local current = workspace.CurrentCamera
			if current then
				current.CFrame = CFrame.lookAt(eye, focus)
			end
			return
		end
		connection:Disconnect()
		if active and saved then
			setZoom(math.min(settings.ZoomMin, distance), math.max(settings.ZoomMax, distance))
		end
	end)
	table.insert(connections, connection)
end

local function begin()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local spot, stand = trainCFrame()
	if active or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or not spot then
		return
	end
	-- Only a character that really is in the ring is moved onto the spot. A late "Training" message for a character
	-- that has already left (teleport, fling) must not pull it back in: the server stops by itself.
	local away = Vector3.new(root.Position.X - spot.Position.X, 0, root.Position.Z - spot.Position.Z).Magnitude
	-- measured from the snap spot, which sits |Snap.Z| from the ring centre: allow the whole cylinder + the server's
	-- slack + that offset (a player on the far rim was refused here while the server had started: no training)
	local snap = Config.TrainPad.Snap
	local reach = WalkInConfig.Zones.TrainRing.Radius
		+ WalkInConfig.Rules.ServerMargin
		+ math.sqrt(snap.X * snap.X + snap.Z * snap.Z)
	if away > reach then
		return
	end
	active = true
	leaving = false
	saved = {
		Humanoid = humanoid,
		WalkSpeed = humanoid.WalkSpeed,
		JumpPower = humanoid.JumpPower,
		JumpHeight = humanoid.JumpHeight,
		AutoRotate = humanoid.AutoRotate,
		ZoomMin = player.CameraMinZoomDistance,
		ZoomMax = player.CameraMaxZoomDistance,
	}
	-- no control from the first frame, so nobody walks out of the ring during the fade
	setControls(false)
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.AutoRotate = false
	WindowState.Close() -- an open window is control too
	table.insert(connections, humanoid.Died:Connect(restore))

	local fade = Config.Fade
	ScreenFade.Through(fade.OutSeconds, fade.HoldSeconds, fade.InSeconds, function()
		if active and not leaving and saved and saved.Humanoid == humanoid and root.Parent then
			place(humanoid, root, spot, stand)
		end
	end)
end

function DumbbellTraining:Start()
	local function update()
		if player:GetAttribute("Training") == true then
			if os.clock() - stopAskedAt >= Config.TrainPad.StopGraceSeconds then
				begin()
			end
		else
			stopAskedAt = 0 -- the server confirmed the stop: the next "training" is a new one
			leave()
		end
	end
	-- The STOP button (Screens/Training/TrainingHud) asks through this local attribute.
	player:GetAttributeChangedSignal("TrainStopAsked"):Connect(DumbbellTraining.RequestStop)
	player:GetAttributeChangedSignal("Training"):Connect(update)
	player.CharacterRemoving:Connect(restore)
	-- The server may say "training" a moment before this client has the character or the plot's training spot:
	-- keep trying while it says so (begin() does nothing once it is active).
	task.spawn(function()
		while true do
			task.wait(RETRY_SECONDS)
			local asked = os.clock() - stopAskedAt < Config.TrainPad.StopGraceSeconds
			if player:GetAttribute("Training") == true and not active and not asked then
				begin()
			end
		end
	end)
	update()
end

return DumbbellTraining
