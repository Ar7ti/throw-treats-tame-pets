--!strict
-- Cash coins (#80, ): when cash rises by more than plot income explains (SELL, Daily, a cash pack,
-- offline earnings), Config/Juice.Coins.Count coins fly from around the screen centre into the cash row of the
-- bottom-left stats (slot Stats in Logic/HudLayout), one "CoinCollect" sound, and the row pulses ("Cash") as they
-- land. Income drips (Net "IncomeDrip") are subtracted first (Logic/Juice gains), so they never fly coins.
-- Looks only: reads the replicated Cash, the IncomeDrip event and the IncomeRate attribute; calls no remote.
-- Bounded: coins come from one pool of Coins.Pool ImageLabels; ReducedMotion = no flight, sound + pulse only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Config = require(ReplicatedStorage.Shared.Config.Juice)
local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).client
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local JuiceLogic = require(ReplicatedStorage.Shared.Logic.Juice)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local Hud = require(script.Parent.Parent.Common.Hud)

local e = React.createElement
local Coins = Config.Coins

local function CashCoins()
	local slots, s = Hud.useSlots()
	local layer = React.useRef(nil :: Frame?)
	-- Where the coins land: the cash icon of the stats (second row), in screen px. Kept in a ref for the listeners.
	local target = React.useRef(Vector2.zero)
	local stats = slots.Stats
	local cashRow = stats.H - slots.StatsRow -- Screens/Stats: power row on top, the cash row (icon first) under it
	target.current = Vector2.new(stats.X + cashRow * 0.45, stats.Y + slots.StatsRow + cashRow * 0.5)
	local scale = React.useRef(s)
	scale.current = s

	React.useEffect(function()
		local alive = true
		local gains = JuiceLogic.NewGains()
		local pool: { ImageLabel } = {}
		local busy: { [ImageLabel]: boolean } = {}
		local tweens: { [Tween]: boolean } = {}
		local timers: { thread } = {}
		local pending = 0
		local judging: thread? = nil
		local connections: { any } = {}

		local function coin(): ImageLabel?
			for _, label in pool do
				if not busy[label] then
					return label
				end
			end
			local frame = layer.current
			if not frame or #pool >= Coins.Pool then
				return nil
			end
			local label = Instance.new("ImageLabel")
			label.Name = "Coin"
			label.BackgroundTransparency = 1
			label.Image = Ui.Cash
			label.ScaleType = Enum.ScaleType.Fit
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Visible = false
			label.Parent = frame
			table.insert(pool, label)
			return label
		end

		local function flyOne(index: number)
			local label = coin()
			if not label then
				return
			end
			busy[label] = true
			local frame = layer.current :: Frame
			local origin = frame.AbsoluteSize / 2
			local spread = Coins.Spread * scale.current
			local start = origin + Vector2.new((math.random() - 0.5) * 2 * spread, (math.random() - 0.5) * 2 * spread)
			local size = Coins.Size * scale.current
			label.Position = UDim2.fromOffset(start.X, start.Y)
			label.Size = UDim2.fromOffset(size, size)
			label.ImageTransparency = 0
			label.Visible = true
			local goal = target.current
			local tween = TweenService:Create(
				label,
				TweenInfo.new(Coins.Seconds, Enum.EasingStyle.Back, Enum.EasingDirection.In),
				{ Position = UDim2.fromOffset(goal.X, goal.Y), Size = UDim2.fromOffset(size * 0.6, size * 0.6) }
			)
			tweens[tween] = true
			tween.Completed:Once(function()
				tweens[tween] = nil
				label.Visible = false
				busy[label] = nil
				if index == 1 then
					Juice.Pulse("Cash")
				end
			end)
			tween:Play()
		end

		local function celebrate()
			Juice.Sound(Coins.Sound, Coins.SoundGap)
			if Juice.Reduced() or not layer.current then
				Juice.Pulse("Cash")
				return
			end
			for i = 1, Coins.Count do
				-- The row pulses when the first coin (index 1) lands.
				table.insert(
					timers,
					task.delay((i - 1) * Coins.Stagger, function()
						if alive then
							flyOne(i)
						end
					end)
				)
			end
			while #timers > Coins.Count * 2 do
				table.remove(timers, 1)
			end
		end

		local function judge()
			judging = nil
			local delta = pending
			pending = 0
			local extra = JuiceLogic.GainsExtra(gains, delta, os.clock())
			local rate = (Players.LocalPlayer:GetAttribute("IncomeRate") :: number?) or 0
			if extra >= 1 and extra > rate * Coins.MinOfRate then
				celebrate()
			end
		end

		local last = Data.Cash() :: number
		table.insert(
			connections,
			Data.Cash.Changed(function()
				local now = Data.Cash() :: number
				local delta = now - last
				last = now
				if not alive or delta <= 0 then
					return
				end
				pending += delta
				if not judging then
					judging = task.delay(Coins.SettleSeconds, judge)
				end
			end)
		)
		task.spawn(function()
			local drip = Net.Event("IncomeDrip")
			if not alive then
				return
			end
			table.insert(
				connections,
				drip.OnClientEvent:Connect(function(amount: number)
					if type(amount) == "number" then
						JuiceLogic.GainsDrip(gains, amount, os.clock(), Coins.DripKeepSeconds)
					end
				end)
			)
		end)

		return function()
			alive = false
			for _, connection in connections do
				-- Data.Changed hands back a function or a connection-like object (see Common/useDataValue).
				if type(connection) == "function" then
					connection()
				elseif typeof(connection) == "RBXScriptConnection" or type(connection) == "table" then
					connection:Disconnect()
				end
			end
			if judging then
				task.cancel(judging)
			end
			for _, timer in timers do
				pcall(task.cancel, timer)
			end
			for tween in tweens do
				tween:Cancel()
			end
			for _, label in pool do
				label:Destroy()
			end
		end
	end, {})

	return e("Frame", {
		ref = layer,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 50, -- over the windows: SELL and CLAIM happen inside them
	})
end

return CashCoins
