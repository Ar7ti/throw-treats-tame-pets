--!strict
-- The two yellow upgrade circles of the local player's plot ("the circle does not react
-- right away"): the slot circle (Plot<N>.SlotShop.Touch.<Config/Plot.SlotShop.Prompt.Name>, Services/PlotSlots) and
-- the dumbbell BUY pad (Station.BuyPad.Touch.<Config/Dumbbells.Prompt.Name>, Services/Training/DumbbellPrompts).
-- The server owns the prompts (who may buy, what they say, when they are on: the prompt's ServerEnabled attribute,
-- Config/WalkIn.Rules). This controller:
-- * shows each prompt only while the character is inside
-- that circle's cylinder (Shared/Zones/WalkIn: Config/WalkIn.Zones.SlotCircle drawn here; the BUY pad's cylinder
-- is drawn and tested by Controllers/DumbbellRack, read through its DumbbellRackWithin attribute). Its local
-- Enabled = ServerEnabled and inside, re-checked every Rules.PromptPollSeconds and whenever the server flips it;
-- * the hold follows the input the prompt is shown for: TouchHoldSeconds (a tap) for touch, HoldSeconds for a key
-- or a gamepad;
-- * the circle's Top part lights up (Config ActiveTop) until the prompt hides.
-- Bounded: one poll over the own plot's two circles; one Enabled watcher per prompt (dropped with it); a lit part is
-- restored on hide or forgotten when it leaves the game.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dumbbells = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Plot = require(ReplicatedStorage.Shared.Config.Plot)
local WalkIn = require(ReplicatedStorage.Shared.Zones.WalkIn)
local WalkInConfig = require(ReplicatedStorage.Shared.Config.WalkIn)

local UpgradeCircles = { Priority = 81 }

type Circle = { Hold: number, TouchHold: number, Glow: Color3 }

local CIRCLES: { [string]: Circle } = {
	[Plot.SlotShop.Prompt.Name] = {
		Hold = Plot.SlotShop.Prompt.HoldSeconds,
		TouchHold = Plot.SlotShop.Prompt.TouchHoldSeconds,
		Glow = Color3.fromHex(Plot.SlotShop.Look.ActiveTop),
	},
	[Dumbbells.Prompt.Name] = {
		Hold = Dumbbells.Prompt.HoldSeconds,
		TouchHold = Dumbbells.Prompt.TouchHoldSeconds,
		Glow = Color3.fromHex(Dumbbells.Signs.ActiveTop),
	},
}

local RULES = WalkInConfig.Rules
local SLOT_ZONE = WalkInConfig.Zones.SlotCircle

local player = Players.LocalPlayer
local lit: { [BasePart]: Color3 } = {}
local inside: { [ProximityPrompt]: boolean } = {} -- the prompts gated by a cylinder, and whether we stand in it

local function topOf(prompt: ProximityPrompt): BasePart?
	local touch = prompt.Parent
	local circle = touch and touch.Parent
	local top = circle and circle:FindFirstChild("Top")
	return if top and top:IsA("BasePart") then top else nil
end

local function restore(top: BasePart)
	local color = lit[top]
	if color then
		lit[top] = nil
		top.Color = color
	end
end

-- the local Enabled: the server's own value (attribute; none = not ours to gate) and standing inside (always false
-- for a prompt on someone else's plot: hideOthers)
local function apply(prompt: ProximityPrompt)
	local server = prompt:GetAttribute(RULES.ServerEnabledAttribute)
	if type(server) ~= "boolean" then
		return
	end
	local want = server and inside[prompt] == true
	if prompt.Enabled ~= want then
		prompt.Enabled = want
	end
end

local function gate(prompt: Instance?, within: boolean)
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	if inside[prompt] == nil then
		-- the server re-sets Enabled (a price or tier change): gate it again at once, not on the next poll
		local changed = prompt:GetPropertyChangedSignal("Enabled"):Connect(function()
			apply(prompt)
		end)
		local attribute = prompt:GetAttributeChangedSignal(RULES.ServerEnabledAttribute):Connect(function()
			apply(prompt)
		end)
		prompt.Destroying:Once(function()
			changed:Disconnect()
			attribute:Disconnect()
			inside[prompt] = nil
		end)
	end
	inside[prompt] = within
	apply(prompt)
end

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

local function promptsOf(plot: Instance): (Instance?, Instance?)
	local shop = plot:FindFirstChild(Plot.SlotShop.Model)
	local touch = shop and shop:FindFirstChild("Touch")
	local station = plot:FindFirstChild("Station")
	local model = station and station:FindFirstChild(Dumbbells.BuyPad.Model)
	local pad = model and model:FindFirstChild(Dumbbells.BuyPad.Part)
	return touch and touch:FindFirstChild(Plot.SlotShop.Prompt.Name), pad and pad:FindFirstChild(Dumbbells.Prompt.Name)
end

-- Release fix 2026-11-26: another player's slot / dumbbell prompt is
-- never shown on this client, whatever the server's ServerEnabled says (that is for the plot's owner).
local function hideOthers(own: Instance?)
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		if plot ~= own then
			local slotPrompt, dumbbellPrompt = promptsOf(plot)
			gate(slotPrompt, false)
			gate(dumbbellPrompt, false)
		end
	end
end

local function poll(slotWithin: boolean): boolean
	local plot = ownPlot()
	hideOthers(plot)
	if not plot then
		return false
	end
	local shop = plot:FindFirstChild(Plot.SlotShop.Model)
	local touch = shop and shop:FindFirstChild("Touch")
	local slot = false
	if touch and touch:IsA("BasePart") then
		WalkIn.Draw(touch, SLOT_ZONE)
		slot = WalkIn.Contains(player, touch, SLOT_ZONE, if slotWithin then RULES.StayMargin else 0)
		WalkIn.SetActive(touch, slot)
		gate(touch:FindFirstChild(Plot.SlotShop.Prompt.Name), slot)
	end
	local station = plot:FindFirstChild("Station")
	local model = station and station:FindFirstChild(Dumbbells.BuyPad.Model)
	local pad = model and model:FindFirstChild(Dumbbells.BuyPad.Part)
	if pad then
		gate(pad:FindFirstChild(Dumbbells.Prompt.Name), player:GetAttribute("DumbbellRackWithin") == true)
	end
	if player:GetAttribute("SlotCircleWithin") ~= slot then
		player:SetAttribute("SlotCircleWithin", slot) -- read by the Studio scenario walkin_a_client
	end
	return slot
end

function UpgradeCircles:Start()
	task.spawn(function()
		local slotWithin = false
		while true do
			task.wait(RULES.PromptPollSeconds)
			local ok, result = pcall(poll, slotWithin)
			slotWithin = ok and result == true
		end
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType)
		local circle = CIRCLES[prompt.Name]
		if not circle then
			return
		end
		local hold = if input == Enum.ProximityPromptInputType.Touch then circle.TouchHold else circle.Hold
		if prompt.HoldDuration ~= hold then
			prompt.HoldDuration = hold
		end
		local top = topOf(prompt)
		if top and not lit[top] then
			lit[top] = top.Color
			top.Color = circle.Glow
			top.AncestryChanged:Once(function()
				if not top:IsDescendantOf(game) then
					lit[top] = nil
				end
			end)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if CIRCLES[prompt.Name] then
			local top = topOf(prompt)
			if top then
				restore(top)
			end
		end
	end)
end

return UpgradeCircles
