--!strict
-- Flight rewards feedback (task D, 2026-11-25), client only, for the local player's own throw. Shows what the SERVER
-- decided, never decides anything (invariant 1 / 5):
-- ThrowPickup (a golden snowflake the server counted as caught) -> the "x2 LUCK" badge beside the "123 m" flight
-- counter until the gift / reveal, and a short gold sparkle on the flying treat. The catch sound is
-- already played by ThrowController (Config/Juice.ThrowSounds.Flake), so none is added here.
-- FlightReward (what a caught gift was: Coins / Food / Potion + the real cash) -> one popup under the flight
-- counter with honest text and a sound (Config/FlightRewards.Look).
-- Its own ScreenGui: during the throw cutscene RootUI draws only ThrowHud, so a React screen would not show. Rects
-- come from Logic/FlightRewards.Layout (tests/FlightRewards.spec: never over the treat or the other flight text).
-- Reads the throw store and the flying treat (workspace.ThrowEffects.Flight_<UserId>.Treat) without changing them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net.Net)
local Config = require(Shared.Config.FlightRewards)
local Snowflakes = require(Shared.Config.Snowflakes)
local Format = require(Shared.Logic.Format)
local FlightRewards = require(Shared.Logic.FlightRewards)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Store = require(Shared.Source.Features.App.Screens.Throw._ThrowStore)
local UiScale = require(Shared.Source.Features.App.Common.UiScale)

local FlightRewardsFx = { Priority = 70 }

local player = Players.LocalPlayer
local look = Config.Look
local FONT = Enum.Font.FredokaOne

local gui: ScreenGui? = nil
local badge: TextLabel? = nil
local flightKinds: { [number]: string } = {} -- pickup index -> kind of the own flight in the air
local flightId: number? = nil
local popupToken = 0

local function label(name: string, color: string, stroke: string): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Font = FONT
	item.TextScaled = true
	item.TextColor3 = Color3.fromHex(color)
	item.Visible = false
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.fromHex(stroke)
	outline.Thickness = 3
	outline.Parent = item
	return item
end

local function screen(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local made = Instance.new("ScreenGui")
	made.Name = "FlightRewards"
	made.ResetOnSpawn = false
	made.IgnoreGuiInset = true -- like the HUD
	made.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	made.DisplayOrder = 21 -- over the flight controls (20)
	made.Parent = player:WaitForChild("PlayerGui")
	local item = label("LuckBadge", look.Badge.Color, look.Badge.Stroke)
	item.Text = string.format(look.Badge.Text, Snowflakes.LuckMultiplier)
	item.Parent = made
	badge = item
	gui = made
	return made
end

-- a ScreenGui made this frame still has AbsoluteSize (0, 0); the first popup of a session was laid out with a
-- negative width and never seen ("a caught gift gives nothing"). Fall back to the camera viewport until it is laid out.
local function screenSize(root: ScreenGui): Vector2
	local size = root.AbsoluteSize
	if size.X > 1 and size.Y > 1 then
		return size
	end
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

local function place(item: GuiObject, key: string)
	local root = screen()
	local size = screenSize(root)
	local rect = FlightRewards.Layout(size.X, size.Y, UiScale.compute())[key]
	item.Position = UDim2.fromOffset(rect.X, rect.Y)
	item.Size = UDim2.fromOffset(rect.W, rect.H)
end

local function hideBadge()
	if badge then
		badge.Visible = false
	end
end

local function showBadge()
	screen()
	local item = badge :: TextLabel
	place(item, "Badge")
	item.Visible = true
	if Juice.Reduced() then
		return
	end
	local scale = item:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = item
	scale.Scale = 1.4
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

-- A short sparkle on the flying treat (bounded: stops emitting, then removed): gold for a golden snowflake, the
-- reward colour for a gift (a caught gift is seen on the treat too, not only in the popup).
local function sparkle(color: string?)
	if Juice.Reduced() then
		return
	end
	local effects = workspace:FindFirstChild("ThrowEffects")
	local folder = effects and effects:FindFirstChild("Flight_" .. tostring(player.UserId))
	local treat = folder and folder:FindFirstChild("Treat")
	if not treat or not treat:IsA("BasePart") then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "FlightRewardSparkle"
	emitter.Color = ColorSequence.new(Color3.fromHex(color or look.Badge.Color))
	emitter.LightEmission = 0.8
	emitter.Lifetime = NumberRange.new(0.3, 0.5)
	emitter.Rate = 40
	emitter.Speed = NumberRange.new(2, 5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.5, 0)
	emitter.Parent = treat
	task.delay(1.2, function()
		emitter.Enabled = false
	end)
	Debris:AddItem(emitter, 2)
end

local function rewardText(reward: { [string]: any }): string
	local cash = "+" .. Format.Cash(tonumber(reward.Cash) or 0)
	if reward.Kind == "Potion" then
		local minutes = math.floor(Config.Potion.Seconds / 60 + 0.5)
		return string.format("LUCK POTION x%s for %d min  %s", tostring(Config.Potion.Multiplier), minutes, cash)
	elseif reward.Kind == "Food" then
		local treat = if type(reward.Treat) == "string" then reward.Treat else nil
		return if treat then `FOOD MONEY {cash} for {treat}` else `FOOD MONEY {cash}`
	end
	return "GIFT " .. cash
end

local function showReward(reward: { [string]: any })
	local kind = reward.Kind
	if kind ~= "Coins" and kind ~= "Food" and kind ~= "Potion" then
		return
	end
	local root = screen()
	popupToken += 1
	local token = popupToken
	local old = root:FindFirstChild("RewardPopup")
	if old then
		old:Destroy()
	end
	local item = label("RewardPopup", (look.Colors :: any)[kind] or look.Popup.Color, look.Popup.Stroke)
	item.Text = rewardText(reward)
	place(item, "Popup")
	item.Visible = true
	item.Parent = root
	Juice.Sound((look.Sounds :: any)[kind] or "", look.Sounds.Gap)
	sparkle((look.Colors :: any)[kind])
	if not Juice.Reduced() then
		local scale = Instance.new("UIScale")
		scale.Scale = 0.6
		scale.Parent = item
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	task.delay(look.Popup.Seconds, function()
		if token ~= popupToken or not item.Parent then
			return
		end
		local stroke = item:FindFirstChildOfClass("UIStroke")
		local info = TweenInfo.new(look.Popup.FadeSeconds)
		TweenService:Create(item, info, { TextTransparency = 1 }):Play()
		if stroke then
			TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		end
	end)
	Debris:AddItem(item, look.Popup.Seconds + look.Popup.FadeSeconds)
end

function FlightRewardsFx:Start()
	screen() -- made (and laid out) before the first reward arrives
	Net.Event("ThrowLaunched").OnClientEvent:Connect(function(result)
		if type(result) ~= "table" or result.UserId ~= player.UserId then
			return
		end
		hideBadge()
		flightId = result.FlightId
		table.clear(flightKinds)
		if result.Super == true then
			showBadge() -- SUPER PERFECT: the server gave this throw x2 pet luck (Logic/SuperThrow.Luck)
		end
		if type(result.Pickups) == "table" then
			for index, pickup in result.Pickups do
				if type(pickup) == "table" and type(index) == "number" then
					flightKinds[index] = pickup.Kind
				end
			end
		end
	end)
	Net.Event("ThrowPickup").OnClientEvent:Connect(function(userId, id, index, caught)
		if userId ~= player.UserId or id ~= flightId or caught ~= true then
			return
		end
		if flightKinds[index] == "Flake" then
			showBadge()
			sparkle()
		end
	end)
	Net.Event("FlightReward").OnClientEvent:Connect(function(reward)
		if type(reward) == "table" then
			showReward(reward)
		end
	end)
	-- The badge belongs to the flight: gone once the gift / reveal starts or the throw ends.
	Store.Subscribe(function(state)
		local phase = state.Phase
		if phase ~= "Spin" and phase ~= "Flying" and phase ~= "Landed" then
			hideBadge()
		end
	end)
end

return FlightRewardsFx
