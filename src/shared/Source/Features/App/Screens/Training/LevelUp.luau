--!strict
-- The LEVEL UP moment on the HUD (#74, owner reference 2026-11-24): when the server says the local trainer gained a
-- level (player attribute TrainLevelUps changes; TrainLevelGain = the Throw Power gained, set just before it), the
-- screen flashes light blue and a big yellow "LEVEL UP!" with "Throw Power +N" under it pops in at the top, holds
-- for a moment, then fades while it floats up (Config/Dumbbells.LevelUp). The camera punch and the sound are in
-- Controllers/Training/LevelUpPunch. Shows only server values (invariant 5).
-- the banner never covers the trainer's head and overhead name (_Screen.LevelUpPlacement), and
-- level-ups within LevelUp.MergeSeconds join one banner "LEVEL UP x N" with the gains summed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local OutlinedText = require(Common.OutlinedText)
local Hud = require(Common.Hud)
local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local LevelUpLayout = require(ReplicatedStorage.Shared.Logic.LevelUpLayout)
local Screen = require(script.Parent._Screen)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)

local e = React.createElement

local SETTINGS = Config.LevelUp

type Moment = { Id: number, Count: number, Gain: number, Place: LevelUpLayout.Placement }

local function Tint()
	local ref = React.useRef(nil :: Frame?)
	React.useEffect(function()
		local frame = ref.current
		if not frame then
			return
		end
		frame.BackgroundTransparency = SETTINGS.TintTransparency
		local tween = TweenService:Create(
			frame,
			TweenInfo.new(SETTINGS.TintSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 1 }
		)
		tween:Play()
		return function()
			tween:Cancel()
		end
	end, {})
	return e("Frame", {
		ref = ref,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex(SETTINGS.TintColor),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = false,
		ZIndex = 29,
	})
end

local function Banner(props: { Moment: Moment, Scale: number, OnDone: () -> () })
	local groupRef = React.useRef(nil :: CanvasGroup?)
	local scaleRef = React.useRef(nil :: UIScale?)
	local moment = props.Moment
	local rect = moment.Place.Rect
	local shrink = moment.Place.Shrink
	local titleH = SETTINGS.TitleHeight * props.Scale * shrink
	local gainH = SETTINGS.GainHeight * props.Scale * shrink
	local pad = SETTINGS.StrokePad * props.Scale * shrink -- the outlines stay inside the placed rect
	local rest = UDim2.fromOffset(rect.X + rect.W / 2, rect.Y)
	-- A new banner pops from 0.4; a merged level-up (Count goes up) pops it again from MergePopFrom and restarts
	-- the hold, so the banner stays while the burst goes on.
	React.useEffect(function()
		local group, pop = groupRef.current, scaleRef.current
		if not group or not pop then
			return
		end
		local alive = true
		local tweens: { Tween } = {}
		group.GroupTransparency = 0
		group.Position = rest
		pop.Scale = if moment.Count > 1 then SETTINGS.MergePopFrom else 0.4
		local popIn = TweenService:Create(
			pop,
			TweenInfo.new(SETTINGS.PopSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		table.insert(tweens, popIn)
		popIn:Play()
		task.delay(SETTINGS.PopSeconds + SETTINGS.HoldSeconds, function()
			if not alive then
				return
			end
			local away = TweenService:Create(
				group,
				TweenInfo.new(SETTINGS.FadeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{
					GroupTransparency = 1,
					Position = rest - UDim2.fromOffset(0, SETTINGS.RisePixels * props.Scale),
				}
			)
			table.insert(tweens, away)
			away.Completed:Connect(function()
				if alive then
					props.OnDone()
				end
			end)
			away:Play()
		end)
		return function()
			alive = false
			for _, tween in tweens do
				tween:Cancel()
			end
		end
	end, { moment.Count })
	return e("CanvasGroup", {
		ref = groupRef,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = rest,
		Size = UDim2.fromOffset(rect.W, rect.H),
		BackgroundTransparency = 1,
		ZIndex = 30,
	}, {
		Pop = e("UIScale", { ref = scaleRef }),
		-- an icon left of the title, the title's height, inside the banner rect (so it keeps the
		-- same no-overlap rules); the art comes from AssetsIds/Ui.LevelUp
		Icon = e("ImageLabel", {
			Image = Ui.LevelUp,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(titleH, titleH),
			Position = UDim2.fromOffset(pad, pad),
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 31,
		}),
		Title = e(OutlinedText, {
			Text = LevelUpLayout.Title(moment.Count, SETTINGS.Title, SETTINGS.MultiTitle),
			Color = Color3.fromHex(SETTINGS.TitleColor),
			Size = UDim2.new(1, -titleH - 2 * pad, 0, titleH),
			Position = UDim2.fromOffset(pad + titleH, pad),
			StrokeThickness = math.max(4, 7 * props.Scale * shrink),
		}),
		Gain = e(OutlinedText, {
			Text = "Throw Power +" .. Format.Commas(moment.Gain),
			Color = Color3.fromHex(SETTINGS.GainColor),
			Size = UDim2.new(1, -2 * pad, 0, gainH),
			Position = UDim2.fromOffset(pad, pad + titleH * 0.94),
			StrokeThickness = math.max(3, 5 * props.Scale * shrink),
		}),
	})
end

local function LevelUp()
	local slots, scale = Hud.useSlots()
	local moment, setMoment = React.useState(nil :: Moment?)
	local burst = React.useRef(nil :: LevelUpLayout.Burst?)
	local nextId = React.useRef(0)
	local layout = React.useRef({ Slots = slots, Scale = scale })
	layout.current = { Slots = slots, Scale = scale }

	React.useEffect(function()
		local player = Players.LocalPlayer
		local connection = player:GetAttributeChangedSignal("TrainLevelUps"):Connect(function()
			local gain = player:GetAttribute("TrainLevelGain")
			if type(gain) ~= "number" or gain <= 0 then
				return
			end
			-- within MergeSeconds of the last level-up: the same banner, "LEVEL UP x N", gains summed
			nextId.current += 1
			local merged = LevelUpLayout.Merge(burst.current, gain, os.clock(), SETTINGS.MergeSeconds, nextId.current)
			burst.current = merged
			setMoment({
				Id = merged.Id,
				Count = merged.Count,
				Gain = merged.Gain,
				Place = Screen.LevelUpPlacement(layout.current.Scale, layout.current.Slots),
			})
		end)
		return function()
			connection:Disconnect()
		end
	end, {})

	if not moment then
		return nil
	end
	local id = moment.Id
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 29 }, {
		-- keyed by the burst: a new burst remounts both (the pop and the flash start again); a merge keeps them
		["Tint" .. id] = e(Tint),
		["Banner" .. id] = e(Banner, {
			Moment = moment,
			Scale = scale,
			OnDone = function()
				setMoment(function(current: Moment?)
					return if current and current.Id == id then nil else current
				end)
			end,
		}),
	})
end

return LevelUp
