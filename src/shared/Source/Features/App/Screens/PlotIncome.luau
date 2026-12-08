-- Plot income drip: a coin pill with the server-published $/s
-- (player attribute IncomeRate) at the bottom of the HUD right column (slot Income in Logic/HudLayout: under PETS and
-- POWER, above the touch jump button; #28: it sat under the treadmill/throw buttons at the bottom centre), and a
-- "+$12" that floats up on its left on every server IncomeDrip. Shows nothing until the plot earns; steps aside
-- while the throw meter is up.
-- #80: drips arrive every second, so they are summed (Logic/Juice batch) and shown at most once per
-- Config/Juice.Income.BatchSeconds, at most MaxPopups at once, no sound; each shown "+$N" pulses the cash row.
-- with the block C HUD the batch only pulses the cash
-- row (its count-up stays, Screens/Stats); the dark-outlined "+$N" beside it is no longer drawn. The legacy $/s pill
-- (Config/Hud.LegacyHud) keeps its own "+$N".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local JuiceConfig = require(ReplicatedStorage.Shared.Config.Juice)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local JuiceLogic = require(ReplicatedStorage.Shared.Logic.Juice)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Hud = require(script.Parent.Parent.Common.Hud)
local OutlinedText = require(script.Parent.Parent.Common.OutlinedText)
local Theme = require(script.Parent.Parent.Common.Theme)
local usePlayerAttribute = require(script.Parent.Parent.Common.usePlayerAttribute)

local e = React.createElement

local MAX_POPUPS = JuiceConfig.Income.MaxPopups
local POPUP_SECONDS = JuiceConfig.Income.PopupSeconds
local BATCH_SECONDS = JuiceConfig.Income.BatchSeconds
local GOLD = Color3.fromHex("#FFD34D")

local function Popup(props: { Amount: number, Scale: number, OnDone: () -> () })
	local ref = React.useRef(nil :: TextLabel?)
	React.useEffect(function()
		local label = ref.current
		if not label then
			return
		end
		local tween =
			TweenService:Create(label, TweenInfo.new(POPUP_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(0, -70 * props.Scale),
				TextTransparency = 1,
			})
		local done = tween.Completed:Connect(props.OnDone)
		tween:Play()
		return function()
			done:Disconnect()
			tween:Cancel()
		end
	end, {})
	return e("TextLabel", {
		ref = ref,
		Size = UDim2.new(1, 0, 0, 40 * props.Scale),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextScaled = true,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "+" .. Format.Cash(props.Amount),
	}, {
		Stroke = e("UIStroke", { Thickness = 2.5, Color = Theme.Panel.Outline }),
	})
end

local function PlotIncome()
	local slots, s = Hud.useSlots()
	local hidden = Hud.useRightHidden()
	local rate = usePlayerAttribute("IncomeRate") or 0
	local popups, setPopups = React.useState({} :: { { id: number, amount: number } })
	local nextId = React.useRef(0)

	React.useEffect(function()
		local conn: RBXScriptConnection? = nil
		local alive = true
		local batch = JuiceLogic.NewBatch()
		local flushing: thread? = nil
		task.spawn(function()
			local remote = Net.Event("IncomeDrip")
			if not alive then
				return
			end
			local function show(amount: number)
				Juice.Pulse("Cash")
				if not HudConfig.LegacyHud then
					return
				end
				nextId.current += 1
				local id = nextId.current
				setPopups(function(current)
					local updated = table.clone(current)
					table.insert(updated, { id = id, amount = amount })
					while #updated > MAX_POPUPS do
						table.remove(updated, 1)
					end
					return updated
				end)
			end
			conn = remote.OnClientEvent:Connect(function(amount: number)
				if type(amount) ~= "number" or amount <= 0 then
					return
				end
				local due = JuiceLogic.BatchAdd(batch, amount, os.clock(), BATCH_SECONDS)
				if due then
					show(due)
				elseif not flushing then
					-- One timer per window shows what was collected if no drip arrives at the window's end.
					flushing = task.delay(math.max(batch.NextAt - os.clock(), 0), function()
						flushing = nil
						local rest = JuiceLogic.BatchFlush(batch, os.clock(), BATCH_SECONDS)
						if rest and alive then
							show(rest)
						end
					end)
				end
			end)
		end)
		return function()
			alive = false
			if conn then
				conn:Disconnect()
			end
			if flushing then
				task.cancel(flushing)
			end
		end
	end, {})

	if (hidden and HudConfig.LegacyHud) or (rate <= 0 and #popups == 0) then
		return nil
	end

	local floating: { [string]: any } = {}
	for _, popup in popups do
		floating["Popup" .. popup.id] = e(Popup, {
			Amount = popup.amount,
			Scale = s,
			OnDone = function()
				setPopups(function(current)
					local updated = {}
					for _, item in current do
						if item.id ~= popup.id then
							table.insert(updated, item)
						end
					end
					return updated
				end)
			end,
		})
	end

	if not HudConfig.LegacyHud then
		-- Block C: no $/s pill, and since no "+$N" either: the cash row pulses and counts up (Screens/Stats).
		return nil
	end

	local slot = slots.Income
	return e("Frame", {
		Position = UDim2.fromOffset(slot.X, slot.Y),
		Size = UDim2.fromOffset(slot.W, slot.H),
		BackgroundColor3 = Theme.Panel.Face,
		BackgroundTransparency = 0.15,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", { Thickness = 3, Color = Theme.Panel.Outline }),
		Coin = e("Frame", {
			Size = UDim2.fromOffset(slot.H * 0.78, slot.H * 0.78),
			Position = UDim2.fromOffset(slot.H * 0.11, slot.H * 0.11),
			BackgroundColor3 = GOLD,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", { Thickness = 2, Color = Color3.fromHex("#B8860B") }),
			Sign = e(
				OutlinedText,
				{ Text = "$", Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1) }
			),
		}),
		Rate = e(OutlinedText, {
			Text = Format.Cash(rate) .. "/s",
			Size = UDim2.new(1, -slot.H * 1.1, 0.7, 0),
			Position = UDim2.new(0, slot.H, 0.15, 0),
			XAlignment = Enum.TextXAlignment.Left,
		}),
		-- "+$N" rises on the pill's left, clear of POWER and PETS above it.
		Floating = e("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromOffset(-8 * s, 0),
			Size = UDim2.fromOffset(200 * s, 40 * s),
			BackgroundTransparency = 1,
		}, floating),
	})
end

return PlotIncome
