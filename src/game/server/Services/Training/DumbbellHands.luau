--!strict
-- Dumbbells in hand (#50): while a player trains (player attribute Training, set by DumbbellTraining) the server
-- welds one dumbbell of their saved tier to each hand, so every player sees them; a tier bought while training
-- swaps them at once; stopping, dying or leaving removes them. Models come BY NAME from Config through
-- Shared/Training/DumbbellModels (PrimaryPart = the grip), so real models need no code change.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Config = require(Shared.Config.Dumbbells)
local DumbbellModels = require(Shared.Training.DumbbellModels)
local PetInventory = require(script.Parent.Parent.PetInventory)

local DumbbellHands = { Priority = 60 }

local NAMES = { Right = "TrainDumbbellRight", Left = "TrainDumbbellLeft" }

local function clear(character: Model?)
	if not character then
		return
	end
	for _, name in NAMES do
		local old = character:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
end

local function attach(character: Model, side: "Right" | "Left", tier: number)
	local hand = character:FindFirstChild(Config.Hands[side])
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local model = DumbbellModels.Dumbbell(tier)
	local grip = model and model.PrimaryPart
	if not model or not grip then
		if model then
			model:Destroy()
		end
		return
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end
	local attachment = hand:FindFirstChild(Config.Hands.GripAttachment[side])
	local offset = if attachment and attachment:IsA("Attachment")
		then attachment.Position
		else Vector3.new(0, Config.Hands.FallbackGripY, 0)
	-- GripYaw turns the bar about the arm (#73: 90 = front-to-back, a hammer grip for the curl)
	local held = CFrame.new(offset) * CFrame.Angles(0, math.rad(Config.Hands.GripYaw), 0)
	model.Name = NAMES[side]
	model:SetAttribute("Tier", tier)
	model:PivotTo(hand.CFrame * held)
	local weld = Instance.new("Weld")
	weld.Name = "HandWeld"
	weld.Part0 = hand
	weld.Part1 = grip
	weld.C0 = held
	weld.Parent = grip
	model.Parent = character
end

local function refresh(player: Player)
	local character = player.Character
	clear(character)
	local data = Data[player]
	if not character or not data or player:GetAttribute("Training") ~= true then
		return
	end
	local _, tier = Config.Get(data.DumbbellTier())
	attach(character, "Right", tier)
	attach(character, "Left", tier)
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("Training"):Connect(function()
		-- #73: the hands hold the dumbbells, so a pet held in them goes back to the hotbar when training starts
		if player:GetAttribute("Training") == true then
			PetInventory:Hold(player, "")
		end
		refresh(player)
	end)
	player.CharacterAdded:Connect(function()
		refresh(player)
	end)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players then
		return
	end
	data.DumbbellTier.Changed(function()
		refresh(player)
	end)
	refresh(player)
end

function DumbbellHands:Start()
	DumbbellModels.Ready()
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return DumbbellHands
