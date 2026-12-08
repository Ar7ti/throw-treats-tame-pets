--!strict
-- Treadmills, client side: while the server says the local player stands on an OWNED treadmill (attributes
-- OnTreadmill / TreadmillOwned), the avatar runs in place: the belt becomes a local conveyor (anchored part
-- velocity, client physics only) and Humanoid:Move pushes forward after the control script. Purple fire on every
-- player whose server attribute Dashing is true. Steps and power are counted by the server, never here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Treadmills = require(ReplicatedStorage.Shared.Config.Treadmills)

local player = Players.LocalPlayer
local TreadmillController = { Priority = 65 }

local RUN_BIND = "TreadmillRun"
local FIRE_NAME = "DashFire"

local activeBelt: BasePart? = nil

local function beltFor(id: string): BasePart?
	local map = workspace:FindFirstChild("Map")
	local folder = map and map:FindFirstChild("Treadmills")
	if not folder then
		return nil
	end
	for _, model in folder:GetChildren() do
		if model:GetAttribute("TreadmillId") == id then
			local belt = model:FindFirstChild("Belt")
			return if belt and belt:IsA("BasePart") then belt else nil
		end
	end
	return nil
end

local function stopRunning()
	RunService:UnbindFromRenderStep(RUN_BIND)
	if activeBelt then
		activeBelt.AssemblyLinearVelocity = Vector3.zero
		activeBelt = nil
	end
end

local function startRunning(belt: BasePart)
	stopRunning()
	activeBelt = belt
	-- Run toward the belt's LookVector; the belt carries the runner back at the same speed.
	belt.AssemblyLinearVelocity = -belt.CFrame.LookVector * Treadmills.BeltSpeed
	RunService:BindToRenderStep(RUN_BIND, Enum.RenderPriority.Input.Value + 1, function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:Move(belt.CFrame.LookVector, false)
		end
	end)
end

local function refresh()
	local id = player:GetAttribute("OnTreadmill")
	local owned = player:GetAttribute("TreadmillOwned") == true
	if type(id) == "string" and id ~= "" and owned then
		local belt = beltFor(id)
		if belt and belt ~= activeBelt then
			startRunning(belt)
		end
	else
		stopRunning()
	end
end

-- Purple fire on a dashing player (any player; the server sets the attribute).
local function updateFire(other: Player)
	local character = other.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local fire = root:FindFirstChild(FIRE_NAME)
	if other:GetAttribute("Dashing") == true then
		if not fire then
			local effect = Instance.new("Fire")
			effect.Name = FIRE_NAME
			effect.Color = Color3.fromHex(Treadmills.Dash.FireColor)
			effect.SecondaryColor = Color3.fromRGB(255, 120, 255)
			effect.Size = 7
			effect.Heat = 12
			effect.Parent = root
		end
	elseif fire then
		fire:Destroy()
	end
end

-- Per watched player: the Dashing and CharacterAdded connections (dropped when the player leaves).
local watched: { [Player]: { RBXScriptConnection } } = {}

local function watchPlayer(other: Player)
	if watched[other] then
		return
	end
	watched[other] = {
		other:GetAttributeChangedSignal("Dashing"):Connect(function()
			updateFire(other)
		end),
		-- A respawn (or a character that loads after the attribute) mid-dash gets the fire too (#24).
		other.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 5)
			updateFire(other)
		end),
	}
	updateFire(other)
end

local function unwatchPlayer(other: Player)
	for _, connection in watched[other] or {} do
		connection:Disconnect()
	end
	watched[other] = nil
end

function TreadmillController:Start()
	player:GetAttributeChangedSignal("OnTreadmill"):Connect(refresh)
	player:GetAttributeChangedSignal("TreadmillOwned"):Connect(refresh)
	player.CharacterAdded:Connect(function()
		stopRunning()
		task.defer(refresh)
	end)
	refresh()
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(unwatchPlayer)
	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
end

return TreadmillController
