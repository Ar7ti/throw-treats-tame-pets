--!strict
-- "While you were away": the offline plot income the server already
-- added on join (player attributes OfflineEarned / OfflineSeconds, Services/IncomeService). In the game's own style
-- big white outlined text, the money in green, one green button to collect, a small bounce.
-- It shows ONCE per session: on join, only when the earnings are above zero. Collecting it, or starting a throw or
-- a training, puts it away for the rest of the session: it never comes back after a throw, a reveal, a respawn or
-- a rebuild of the UI (the "seen" mark lives in this module, not in the component).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Config = require(ReplicatedStorage.Shared.Config.Income)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Common = script.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local useUiScale = require(Common.useUiScale)

local e = React.createElement

local LOOK = Config.OfflineWindow
local BLACK = Color3.new(0, 0, 0)

-- The grant this session has already shown (the amount of the OfflineEarned attribute). The server sets the
-- attribute once per join; Studio scenarios clear it before they grant again, which is the only way to see a
-- second window in one session.
local seenAmount: number? = nil
do
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("OfflineEarned"):Connect(function()
		if player:GetAttribute("OfflineEarned") == nil then
			seenAmount = nil
		end
	end)
end

local function duration(seconds: number): string
	local hours = seconds // 3600
	local minutes = (seconds % 3600) // 60
	if hours > 0 then
		return `{hours}h {minutes}m`
	end
	return `{math.max(1, minutes)}m`
end

local function OfflineIncome()
	local s = useUiScale()
	local earned = usePlayerAttribute("OfflineEarned")
	local seconds = usePlayerAttribute("OfflineSeconds")
	local training = usePlayerAttribute("Training") == true
	local phase = Hud.useThrowPhase()
	local seen, setSeen = React.useState(seenAmount)
	local popRef = React.useRef(nil :: UIScale?)
	local amount: number = if type(earned) == "number" then earned else 0
	local shown = amount > 0 and seen ~= amount and seenAmount ~= amount
	local function putAway()
		seenAmount = amount
		setSeen(amount)
	end

	-- a throw or a training takes the screen: the window is done for this session, it does not come back after
	local busy = training or phase ~= "Idle"
	React.useEffect(function()
		if shown and busy then
			putAway()
		end
	end, { shown, busy } :: { any })

	-- pops in with a small bounce
	React.useEffect(function()
		local pop = popRef.current
		if not shown or not pop then
			return
		end
		pop.Scale = 0.5
		local tween = TweenService:Create(
			pop,
			TweenInfo.new(LOOK.PopSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		tween:Play()
		return function()
			tween:Cancel()
		end
	end, { shown })

	-- Daily never opens over it (#20).
	Hud.useOverlayFlag("Offline", shown and not busy)
	if not shown or busy then
		return nil
	end
	local width = math.max(LOOK.MinWidth, LOOK.Width * s)
	local height = math.max(LOOK.MinHeight, LOOK.Height * s)
	local buttonH = math.max(48, LOOK.ButtonHeight * s)
	local away = if type(seconds) == "number" and seconds > 0 then duration(seconds) else nil
	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, LOOK.CentreY),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Color3.fromHex(LOOK.BackColor),
		BackgroundTransparency = LOOK.BackTransparency,
		BorderSizePixel = 0,
		ZIndex = 20,
	}, {
		Pop = e("UIScale", { ref = popRef }),
		Corner = e("UICorner", { CornerRadius = UDim.new(0.12, 0) }),
		Stroke = e("UIStroke", { Color = BLACK, Thickness = math.max(3, 4 * s) }),
		Title = e(OutlinedText, {
			Text = LOOK.Title,
			Size = UDim2.new(1, -24, 0.2, 0),
			Position = UDim2.new(0, 12, 0.06, 0),
			StrokeColor = BLACK,
			StrokeThickness = math.max(3, 5 * s),
			ZIndex = 21,
		}),
		Amount = e(OutlinedText, {
			Text = "+" .. Format.Cash(amount),
			Color = Color3.fromHex(LOOK.MoneyColor),
			Size = UDim2.new(1, -24, 0.32, 0),
			Position = UDim2.new(0, 12, 0.25, 0),
			StrokeColor = BLACK,
			StrokeThickness = math.max(4, 7 * s),
			ZIndex = 21,
		}),
		Detail = e(OutlinedText, {
			Text = if away then string.format(LOOK.Detail, away) else LOOK.DetailShort,
			Size = UDim2.new(1, -32, 0.12, 0),
			Position = UDim2.new(0, 16, 0.58, 0),
			StrokeColor = BLACK,
			StrokeThickness = math.max(2, 3 * s),
			ZIndex = 21,
		}),
		Collect = e(GameButton, {
			Colors = Theme.Colors.Green,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -math.max(10, 16 * s)),
			Size = UDim2.fromOffset(math.max(170, LOOK.ButtonWidth * s), buttonH),
			CornerRadius = UDim.new(0.3, 0),
			OnClick = putAway,
		}, {
			Label = e(OutlinedText, {
				Text = LOOK.Button,
				Size = UDim2.fromScale(0.86, 0.7),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeThickness = 3,
			}),
		}),
	})
end

return OfflineIncome
