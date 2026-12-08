--!strict
-- Training HUD (#49, #74; owner reference 2026-11-24): while the server says the player is training (player
-- attribute Training) the bottom centre shows a big pink STOP button and, under it, the level bar: "Level N" on the
-- left, "current / needed XP" on the right, the fill = the share of the level done (Logic/HudLayout slots
-- TrainingStop / TrainingLevel; the hotbar is hidden meanwhile). Nothing else: the "+N XP" popups, the x2 circle and
-- the LEVEL UP moment are their own screens. The level comes from the server-published Power (Logic/TrainLevel).
-- STOP asks to end the training through the local attribute TrainStopAsked: Controllers/Training/DumbbellTraining
-- tells the server and fades out. While the x2 boost runs (TrainBoost) the bar's rim and fill turn gold.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local TrainLevel = require(ReplicatedStorage.Shared.Logic.TrainLevel)
local DumbbellLogic = require(ReplicatedStorage.Shared.Logic.Dumbbells)

local e = React.createElement

local BAR = Config.LevelBar
local FILL_TOP, FILL_BOTTOM = Color3.fromHex(BAR.FillTop), Color3.fromHex(BAR.FillBottom)
local GOLD_TOP, GOLD_BOTTOM = Color3.fromHex(BAR.BoostTop), Color3.fromHex(BAR.BoostBottom)
local TRACK = Color3.fromHex(BAR.Track)
local RIM = Color3.fromHex(BAR.Rim)

-- The fill glides to its new width; a new level starts again from empty.
local function Fill(props: { Share: number, Level: number, Boosted: boolean })
	local ref = React.useRef(nil :: Frame?)
	local shownLevel = React.useRef(nil :: number?)
	React.useEffect(function()
		local fill = ref.current
		if not fill then
			return
		end
		local goal = UDim2.fromScale(math.clamp(props.Share, 0, 1), 1)
		local previous = shownLevel.current
		shownLevel.current = props.Level
		if previous == nil then
			fill.Size = goal -- first draw: no glide from empty
			return
		end
		if previous ~= props.Level then
			fill.Size = UDim2.fromScale(0, 1)
		end
		local tween = TweenService:Create(fill, TweenInfo.new(BAR.FillSeconds, Enum.EasingStyle.Quad), { Size = goal })
		tween:Play()
		return function()
			tween:Cancel()
		end
	end, { props.Share, props.Level } :: { any })
	return e("Frame", {
		ref = ref,
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Gradient = e("UIGradient", {
			Rotation = 90,
			Color = if props.Boosted
				then ColorSequence.new(GOLD_TOP, GOLD_BOTTOM)
				else ColorSequence.new(FILL_TOP, FILL_BOTTOM),
		}),
	})
end

local function TrainingHud()
	local slots = Hud.useSlots()
	local training = usePlayerAttribute("Training")
	local power = usePlayerAttribute("Power")
	local boosted = usePlayerAttribute("TrainBoost") == true
	local dumbbell = usePlayerAttribute("DumbbellTier") -- published by Services/Training/DumbbellStands
	if training ~= true then
		return nil
	end
	local stop, bar = slots.TrainingStop, slots.TrainingLevel
	local level, xp, need = TrainLevel.Progress(power)
	-- economy v3: "Level 205 / 210" up to the dumbbell's MaxLevel, "Level 210 MAX" past it (buy the next one)
	local levelText, maxed = DumbbellLogic.HudLevel(dumbbell, power)
	local pad = bar.H * 0.14
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		Stop = e(GameButton, {
			Colors = Theme.Colors.HotPink,
			Size = UDim2.fromOffset(stop.W, stop.H),
			Position = UDim2.fromOffset(stop.X, stop.Y),
			CornerRadius = UDim.new(0.3, 0),
			OnClick = function()
				-- Controllers/Training/DumbbellTraining tells the server and gives the controls back
				Players.LocalPlayer:SetAttribute("TrainStopAsked", os.clock())
			end,
		}, {
			Label = e(OutlinedText, {
				Text = "STOP",
				Size = UDim2.fromScale(0.8, 0.72),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeThickness = 4,
			}),
		}),
		Level = e("Frame", {
			Position = UDim2.fromOffset(bar.X, bar.Y),
			Size = UDim2.fromOffset(bar.W, bar.H),
			BackgroundColor3 = RIM,
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", {
				Color = if boosted then GOLD_TOP else Theme.Panel.Outline,
				Thickness = math.max(2, bar.H * 0.06),
			}),
			Track = e("Frame", {
				Position = UDim2.fromOffset(pad, pad),
				Size = UDim2.new(1, -2 * pad, 1, -2 * pad),
				BackgroundColor3 = TRACK,
				BorderSizePixel = 0,
				ClipsDescendants = true,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				Fill = e(Fill, { Share = xp / need, Level = level, Boosted = boosted }),
			}),
			LevelText = e(OutlinedText, {
				Text = levelText,
				Color = if maxed then Color3.fromHex(Config.Cap.MaxedColor) else nil,
				Size = UDim2.fromScale(0.42, 0.7),
				Position = UDim2.new(0, pad * 2.4, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				XAlignment = Enum.TextXAlignment.Left,
				StrokeThickness = 3,
				ZIndex = 2,
			}),
			XpText = e(OutlinedText, {
				Text = Format.Xp(math.floor(xp)) .. "/" .. Format.Xp(math.ceil(need)),
				Size = UDim2.fromScale(0.5, 0.62),
				Position = UDim2.new(1, -pad * 2.4, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				XAlignment = Enum.TextXAlignment.Right,
				StrokeThickness = 3,
				ZIndex = 2,
			}),
		}),
	})
end

return TrainingHud
