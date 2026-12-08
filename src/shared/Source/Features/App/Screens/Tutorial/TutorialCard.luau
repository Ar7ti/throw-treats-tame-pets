--!strict
-- First-time tutorial: the step card and the payoff.
-- Card (Logic/HudLayout slot Tutorial, top centre): the current step's 2-5 words (Config/Tutorial.Steps, from the
-- server's player attribute TutorialStep), progress dots, the gift note on the first step, and SKIP (two taps: SKIP
-- -> SURE? -> Net function TutorialSkip). It pops in on every new step and steps aside while a window, an overlay or
-- the throw cutscene owns the screen; a NEW EQUIPMENT banner (higher ZIndex) simply draws over it.
-- Payoff: on the server's Event TutorialReward the done word, "+$N" and confetti burst in the upper middle with a
-- sound; it waits for the throw cutscene to end (the first pet's reward lands during its reveal). The last step
-- shows Config/Tutorial.Complete. ReducedMotion: no pop, no confetti (the words and the sound stay).
-- The last step ("Ack"): opening the Pet Index (Shop/_State window) tells the server (Net function TutorialAck).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Config = require(ReplicatedStorage.Shared.Config.Tutorial)
local IndexConfig = require(ReplicatedStorage.Shared.Config.IndexRewards)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Logic = require(ReplicatedStorage.Shared.Logic.Tutorial)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local ShopState = require(script.Parent.Parent.Shop._State)

local e = React.createElement

local CARD = Config.Card
local CELEBRATE = Config.Celebrate

type Payoff = { Id: number, Word: string, Cash: number, Finished: boolean, Line: string? }

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local function Dots(props: { Index: number, Count: number, Height: number })
	local children: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, math.max(3, props.Height * 0.45)),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for i = 1, props.Count do
		children["Dot" .. i] = e("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(props.Height, props.Height),
			BackgroundColor3 = hex(if i <= props.Index then CARD.Dot else CARD.DotOff),
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Pill }),
			Stroke = e("UIStroke", { Color = Theme.Style.Stroke.Color, Thickness = 1.5 }),
		})
	end
	return e("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, children)
end

local function Card(props: { Step: { [string]: any }, Index: number, Rect: any })
	local rect = props.Rect
	local confirm, setConfirm = React.useState(false)
	local scaleRef = React.useRef(nil :: UIScale?)

	-- pops in on every new step
	React.useEffect(function()
		setConfirm(false)
		local uiScale = scaleRef.current
		if not uiScale or Juice.Reduced() then
			return
		end
		uiScale.Scale = 0.7
		local tween = TweenService:Create(
			uiScale,
			TweenInfo.new(CARD.PopSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		tween:Play()
		return function()
			tween:Cancel()
		end
	end, { props.Index })

	-- SURE? goes back to SKIP after a moment
	React.useEffect(function()
		if not confirm then
			return
		end
		local alive = true
		task.delay(Config.Skip.ConfirmSeconds, function()
			if alive then
				setConfirm(false)
			end
		end)
		return function()
			alive = false
		end
	end, { confirm })

	local pad = math.max(6, rect.H * 0.1)
	local skipSide = math.max(44, rect.H - pad * 2)
	local skipW = math.max(skipSide, skipSide * 1.35)
	local textW = rect.W - skipW - pad * 3
	local note = if props.Index == 1 then Config.GiftNote else nil
	local dotH = math.max(6, rect.H * 0.11)
	return e("Frame", {
		Position = UDim2.fromOffset(rect.X, rect.Y),
		Size = UDim2.fromOffset(rect.W, rect.H),
		BackgroundColor3 = hex(CARD.Face),
		BackgroundTransparency = CARD.FaceTransparency,
		BorderSizePixel = 0,
		ZIndex = CARD.ZIndex,
	}, {
		Scale = e("UIScale", { ref = scaleRef }),
		Corner = e("UICorner", { CornerRadius = UDim.new(0, math.max(10, rect.H * 0.22)) }),
		Rim = e("UIStroke", {
			Color = hex(CARD.Rim),
			Thickness = Theme.Style.Stroke.Card + 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Words = e(OutlinedText, {
			Text = string.upper(props.Step.Text),
			Color = hex(CARD.Text),
			Size = UDim2.fromOffset(textW, rect.H * (if note then 0.5 else 0.62)),
			Position = UDim2.fromOffset(pad * 1.4, pad * 0.6),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = Theme.Style.Stroke.Text,
		}),
		Note = note and e(OutlinedText, {
			Text = note,
			Color = hex(CARD.Note),
			Size = UDim2.fromOffset(textW, rect.H * 0.22),
			Position = UDim2.fromOffset(pad * 1.4, pad * 0.6 + rect.H * 0.5),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = Theme.Style.Stroke.TextSmall,
		}),
		Progress = e("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, pad * 1.4, 1, -pad * 0.7 - dotH),
			Size = UDim2.fromOffset(textW, dotH),
		}, {
			Dots = e(Dots, { Index = props.Index, Count = Logic.Count, Height = dotH }),
		}),
		Skip = e(GameButton, {
			Colors = if confirm then Theme.Colors.Red else Theme.Colors.Gray,
			Size = UDim2.fromOffset(skipW, skipSide),
			Position = UDim2.new(1, -pad, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			CornerRadius = Theme.Style.Corner.Button,
			OnClick = function()
				if not confirm then
					setConfirm(true)
					return
				end
				setConfirm(false)
				task.spawn(function()
					pcall(function()
						Net.Function("TutorialSkip"):InvokeServer()
					end)
				end)
			end,
		}, {
			Label = e(OutlinedText, {
				Text = if confirm then Config.Skip.Confirm else Config.Skip.Text,
				Size = UDim2.fromScale(0.82, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeThickness = Theme.Style.Stroke.TextSmall,
			}),
		}),
	})
end

-- A burst of falling confetti across the upper screen (pooled in one frame, destroyed with it).
local function Confetti(props: { Seed: number })
	local ref = React.useRef(nil :: Frame?)
	React.useEffect(function()
		local root = ref.current
		if not root or Juice.Reduced() then
			return
		end
		local rng = Random.new(props.Seed)
		local tweens = {}
		for i = 1, CELEBRATE.Confetti do
			local bit = Instance.new("Frame")
			bit.Name = "Bit" .. i
			bit.BorderSizePixel = 0
			bit.AnchorPoint = Vector2.new(0.5, 0.5)
			bit.BackgroundColor3 = hex(CELEBRATE.Colors[rng:NextInteger(1, #CELEBRATE.Colors)])
			bit.Size = UDim2.fromOffset(rng:NextInteger(8, 14), rng:NextInteger(12, 20))
			bit.Position = UDim2.fromScale(0.5 + rng:NextNumber(-0.08, 0.08), 0.3)
			bit.Rotation = rng:NextNumber(0, 360)
			bit.Parent = root
			local tween = TweenService:Create(
				bit,
				TweenInfo.new(
					CELEBRATE.Seconds * rng:NextNumber(0.7, 1),
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.Out
				),
				{
					Position = UDim2.fromScale(0.5 + rng:NextNumber(-0.45, 0.45), rng:NextNumber(0.55, 0.95)),
					Rotation = bit.Rotation + rng:NextNumber(-540, 540),
					BackgroundTransparency = 1,
				}
			)
			tween:Play()
			table.insert(tweens, tween)
		end
		return function()
			for _, tween in tweens do
				tween:Cancel()
			end
		end
	end, {})
	return e("Frame", { ref = ref, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Interactable = false })
end

local function Celebration(props: { Payoff: Payoff, Rect: any })
	local payoff = props.Payoff
	local scaleRef = React.useRef(nil :: UIScale?)
	React.useEffect(function()
		local uiScale = scaleRef.current
		local sound = if payoff.Finished then CELEBRATE.CompleteSound else CELEBRATE.Sound
		if sound ~= "" then
			soundController:PlaySFX(sound)
		end
		if not uiScale or Juice.Reduced() then
			return
		end
		uiScale.Scale = 0.4
		local tween = TweenService:Create(
			uiScale,
			TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		tween:Play()
		return function()
			tween:Cancel()
		end
	end, {})
	local rect = props.Rect
	local width = math.max(rect.W, 260)
	local wordH = math.max(36, rect.H * 0.75)
	local cashH = math.max(30, rect.H * 0.6)
	local top = rect.Y + rect.H + 8
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Interactable = false,
		ZIndex = 40,
	}, {
		Confetti = e(Confetti, { Seed = payoff.Id }),
		Group = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, top),
			Size = UDim2.fromOffset(width, wordH + cashH + (if payoff.Line then cashH * 0.7 else 0)),
			BackgroundTransparency = 1,
		}, {
			Scale = e("UIScale", { ref = scaleRef }),
			Word = payoff.Word ~= "" and e(OutlinedText, {
				Text = payoff.Word,
				Color = Theme.Colors.Gold.Top,
				Size = UDim2.new(1, 0, 0, wordH),
				StrokeThickness = Theme.Style.Stroke.Text + 1,
			}),
			Cash = payoff.Cash > 0 and e(OutlinedText, {
				Text = "+" .. Format.Cash(payoff.Cash),
				Color = hex(CELEBRATE.Cash),
				Size = UDim2.new(1, 0, 0, cashH),
				Position = UDim2.fromOffset(0, wordH),
				StrokeThickness = Theme.Style.Stroke.Text,
			}),
			Line = payoff.Line and e(OutlinedText, {
				Text = payoff.Line,
				Size = UDim2.new(1, 0, 0, cashH * 0.7),
				Position = UDim2.fromOffset(0, wordH + cashH),
				StrokeThickness = Theme.Style.Stroke.TextSmall,
			}),
		}),
	})
end

local function TutorialCard()
	local slots = Hud.useSlots()
	local phase = Hud.useThrowPhase()
	local overlay = Hud.useOverlay()
	local window = ShopState.useCurrent()
	local stepId = usePlayerAttribute("TutorialStep")
	local index = if type(stepId) == "string" then Logic.Index(stepId) else nil
	local step = if index then Config.Steps[index] else nil
	local queue, setQueue = React.useState({} :: { Payoff })
	local nextId = React.useRef(0)

	-- the server's payoff of each done step
	React.useEffect(function()
		local alive = true
		local connection: RBXScriptConnection? = nil
		task.spawn(function()
			local remote = Net.Event("TutorialReward")
			if not alive then
				return
			end
			connection = remote.OnClientEvent:Connect(function(payload: any)
				if type(payload) ~= "table" then
					return
				end
				nextId.current += 1
				local finished = payload.Finished == true
				local cash = (tonumber(payload.Cash) or 0) + (tonumber(payload.Complete) or 0)
				local item: Payoff = {
					Id = nextId.current,
					Word = if finished then Config.Complete.Title else tostring(payload.Word or ""),
					Cash = cash,
					Finished = finished,
					Line = if finished then Config.Complete.Line else nil,
				}
				setQueue(function(current: { Payoff })
					local updated = table.clone(current)
					table.insert(updated, item)
					return updated
				end)
			end)
		end)
		return function()
			alive = false
			if connection then
				connection:Disconnect()
			end
		end
	end, {})

	-- one payoff at a time, after the throw cutscene
	local showing = if phase == "Idle" then queue[1] else nil
	React.useEffect(function()
		if not showing then
			return
		end
		local id = showing.Id
		local alive = true
		task.delay(if showing.Finished then CELEBRATE.CompleteSeconds else CELEBRATE.Seconds, function()
			if alive then
				setQueue(function(current: { Payoff })
					if current[1] and current[1].Id == id then
						local updated = table.clone(current)
						table.remove(updated, 1)
						return updated
					end
					return current
				end)
			end
		end)
		return function()
			alive = false
		end
	end, { showing and showing.Id } :: { any })

	-- the last step: opening the Pet Index counts
	React.useEffect(function()
		if not step or step.Kind ~= "Ack" or window ~= IndexConfig.Window.Name then
			return
		end
		local id = step.Id
		task.spawn(function()
			pcall(function()
				Net.Function("TutorialAck"):InvokeServer(id)
			end)
		end)
		return nil
	end, { step and step.Id, window } :: { any })

	local cardShown = step ~= nil and index ~= nil and phase == "Idle" and window == nil and not overlay
	-- a plain (not Active) full-screen frame: taps go through to the game and the HUD under it
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		Card = cardShown and e(Card, { Step = step :: any, Index = index :: number, Rect = slots.Tutorial }),
		["Payoff" .. (if showing then showing.Id else 0)] = showing
			and e(Celebration, { Payoff = showing, Rect = slots.Tutorial }),
	})
end

return TutorialCard
