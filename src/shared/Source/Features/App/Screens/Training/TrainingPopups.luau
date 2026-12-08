--!strict
-- "+N XP" popups of dumbbell training (#51, #74): on every server rep (player attribute TrainReps changes) the
-- server-published gain (TrainGain) appears over the trainer's head, falls and fades (Config/Dumbbells.Popup).
-- Gold while the x2 boost runs (TrainBoost). At most Popup.MaxAtOnce on screen: the oldest goes first. Shows only
-- server values (invariant 5).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local OutlinedText = require(Common.OutlinedText)
local useUiScale = require(Common.useUiScale)
local Config = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Screen = require(script.Parent._Screen)

local e = React.createElement

type Item = { Id: number, Amount: number, Boosted: boolean, X: number, Y: number, Fan: number }

local random = Random.new()

local function Popup(props: { Item: Item, Scale: number, OnDone: () -> () })
	local ref = React.useRef(nil :: CanvasGroup?)
	local item = props.Item
	local height = Config.Popup.Height * props.Scale
	React.useEffect(function()
		local group = ref.current
		if not group then
			return
		end
		-- It FALLS (accelerating, like a dropped thing) for its whole life and only fades in the last part.
		local life = Config.Popup.FadeSeconds
		local hold = life * Config.Popup.HoldShare
		local tween = TweenService:Create(group, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(
				item.X + item.Fan * Config.Popup.FanPixels * props.Scale,
				item.Y + Config.Popup.FallPixels * props.Scale
			),
		})
		local fade = TweenService:Create(
			group,
			TweenInfo.new(life - hold, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, hold),
			{ GroupTransparency = 1 }
		)
		local done = tween.Completed:Connect(props.OnDone)
		tween:Play()
		fade:Play()
		return function()
			done:Disconnect()
			tween:Cancel()
			fade:Cancel()
		end
	end, {})
	return e("CanvasGroup", {
		ref = ref,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(item.X, item.Y),
		Size = UDim2.fromOffset(height * Config.Popup.Width, height),
		BackgroundTransparency = 1,
		ZIndex = 20,
	}, {
		Amount = e(OutlinedText, {
			Text = "+" .. Format.Xp(item.Amount) .. Config.Popup.Suffix,
			Color = Color3.fromHex(if item.Boosted then Config.Popup.BoostColor else Config.Popup.Color),
			Size = UDim2.fromScale(1, 0.92),
			Position = UDim2.fromScale(0, 0.04),
			StrokeThickness = Config.Popup.Stroke,
		}),
	})
end

local function TrainingPopups()
	local scale = useUiScale()
	local items, setItems = React.useState({} :: { Item })
	local nextId = React.useRef(0)

	React.useEffect(function()
		local player = Players.LocalPlayer
		local connection = player:GetAttributeChangedSignal("TrainReps"):Connect(function()
			local gain = player:GetAttribute("TrainGain")
			if player:GetAttribute("Training") ~= true or type(gain) ~= "number" or gain <= 0 then
				return
			end
			nextId.current += 1
			local point = Screen.PopupPoint()
			local jitter = Config.Popup.JitterPixels * scale
			local item: Item = {
				Id = nextId.current,
				Amount = Config.Xp(gain), -- TrainGain is saved Power; it shows as XP
				Boosted = player:GetAttribute("TrainBoost") == true,
				X = point.X + random:NextNumber(-jitter, jitter),
				Y = point.Y + random:NextNumber(-jitter, jitter) * 0.4,
				Fan = nextId.current % 3 - 1,
			}
			setItems(function(current)
				local updated = table.clone(current)
				table.insert(updated, item)
				while #updated > Config.Popup.MaxAtOnce do
					table.remove(updated, 1)
				end
				return updated
			end)
		end)
		return function()
			connection:Disconnect()
		end
	end, { scale })

	if #items == 0 then
		return nil
	end
	local children: { [string]: any } = {}
	for _, item in items do
		children["Popup" .. item.Id] = e(Popup, {
			Item = item,
			Scale = scale,
			OnDone = function()
				setItems(function(current)
					local updated = {}
					for _, other in current do
						if other.Id ~= item.Id then
							table.insert(updated, other)
						end
					end
					return updated
				end)
			end,
		})
	end
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, children)
end

return TrainingPopups
