--!strict
-- The event tray ("a cell the events go into, in the bottom-RIGHT corner; an event looks like just
-- an icon with the time under it, and sometimes it says the time until the event"). ONE fixed cell in slot Weather of
-- Logic/HudLayout: the right edge above the touch jump button (mouse: the very corner). It holds one tile per running
-- thing, right-aligned:
-- weather: the event's own icon + the real time left (WeatherEndsAt); in the calm the NEXT event's icon greyed out,
-- a "NEXT" tag on it and the real time until it starts (WeatherNextStartsAt)
-- luck: Server Luck while someone's boost runs (workspace ServerLuckMultiplier > 1): "x2" + the real time until
-- that multiplier drops (ServerLuckEnds); a tap opens the shop
-- lucky: the daily Lucky Hour: while it runs its icon (or a green "x2
-- LUCK" disc while the icon id is "") + the real time left (LuckyHourEndsAt); otherwise the same greyed with
-- "NEXT" and the real time until it starts (LuckyHourStartsAt); a tap shows what it does
-- boosts: the player's own running boost items (2026-11-27, Config/Boosts: Luck / Super Luck / Cash / XP potions,
-- server-published LuckPotionUntil + BoostUntil_<Kind>): ONE tile showing one running boost at a time in
-- turn (Boosts.Look.CycleSeconds), its icon + the real time left, "+N" when more run; a tap lists them all
-- No pill, no name on the HUD: the event name and effect are in the description, which hover (mouse) or a tap on the
-- weather tile opens up-left of the tray (HudLayout.WeatherInfo; Logic/EventRotation.Widget writes it from Config).
-- Timers are server-published only. It is part of the right column: it hides while the throw meter is up, and the
-- Inventory panel slides it out to the right with the Animals button.
-- Scenario contract: Frame `EventTray`; TextButton `WeatherWidget` = the weather tile (StringValues `WeatherEventId` =
-- the shown event or "" in the calm, `WeatherTitle` = the event name or "Next event in"), its `WeatherIcon` /
-- `WeatherTime`; TextButton `LuckTile` with `LuckTime`; TextButton `LuckyHourTile` (StringValue `LuckyHourState` =
-- "On" / "Next") with `LuckyHourTime`; TextButton `BoostTile` (StringValue `BoostShown` = the shown item id) with
-- `BoostTime`; the description `WeatherInfo` / `WeatherInfoText`.
-- Studio: LocalPlayer attribute DebugEventInfo = true holds the description open (scenarios events_b / ws5_hud_d).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage.Packages.React)
local Config = require(ReplicatedStorage.Shared.Config.Events)
local ShopConfig = require(ReplicatedStorage.Shared.Config.Shop)
local EventRotation = require(ReplicatedStorage.Shared.Logic.EventRotation)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local LuckyHour = require(ReplicatedStorage.Shared.Logic.LuckyHour)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.Shop)
local Common = script.Parent.Parent.Common
local Hud = require(Common.Hud)
local IsTouch = require(Common.useIsTouch)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local SignStore = require(script.Parent.UpgradeSign._SignStore)
local BoostKit = require(script.Parent.Boosts._BoostKit)
local BoostsConfig = require(ReplicatedStorage.Shared.Config.Boosts)
local BoostLogic = require(ReplicatedStorage.Shared.Logic.Boosts)
local ShopState = require(script.Parent.Shop._State)

local e = React.createElement
local widget = Config.Widget
local style = Theme.Style

type Shown = { Id: string, Left: number, NextId: string }
type Luck = { Multiplier: number, Clock: string }
type Lucky = { Active: boolean, Multiplier: number, Clock: string }

-- The running event as the server published it (Id "" = calm, counting down to the next event); nil before the
-- server published anything.
local function read(): Shown?
	local now = workspace:GetServerTimeNow()
	local id = workspace:GetAttribute("WeatherId")
	local ends = workspace:GetAttribute("WeatherEndsAt")
	local nextId = workspace:GetAttribute("WeatherNextId")
	local nextAt = workspace:GetAttribute("WeatherNextStartsAt")
	if type(id) == "string" and Config.ById[id] and type(ends) == "number" and now < ends then
		return {
			Id = id,
			Left = EventRotation.Left(now, ends),
			NextId = if type(nextId) == "string" then nextId else "",
		}
	end
	if type(nextId) == "string" and Config.ById[nextId] and type(nextAt) == "number" then
		return { Id = "", Left = EventRotation.Left(now, nextAt), NextId = nextId }
	end
	return nil
end

-- Server Luck while it is above x1 and its drop time is still ahead; nil otherwise.
local function readLuck(): Luck?
	local multiplier = workspace:GetAttribute("ServerLuckMultiplier")
	local ends = workspace:GetAttribute("ServerLuckEnds")
	if type(multiplier) ~= "number" or multiplier <= 1 or type(ends) ~= "number" then
		return nil
	end
	local left, clock = ShopLogic.TimeLeft(ends, workspace:GetServerTimeNow())
	if left <= 0 then
		return nil
	end
	return { Multiplier = multiplier, Clock = clock }
end

-- The daily Lucky Hour as the server published it: running (time left) or the next one (time until it); nil before
-- the server published anything.
local function readLucky(): Lucky?
	local multiplier = workspace:GetAttribute("LuckyHourMultiplier")
	local startsAt = workspace:GetAttribute("LuckyHourStartsAt")
	local endsAt = workspace:GetAttribute("LuckyHourEndsAt")
	if type(multiplier) ~= "number" or type(startsAt) ~= "number" or type(endsAt) ~= "number" then
		return nil
	end
	local now = workspace:GetServerTimeNow()
	local active = multiplier > 1 and now < endsAt
	return {
		Active = active,
		Multiplier = Config.LuckyHour.Multiplier,
		Clock = LuckyHour.Clock(if active then endsAt - now else startsAt - now),
	}
end

-- The time line under a tile's icon.
local function TimeLine(props: { Text: string, Muted: boolean, Tile: number, H: number })
	return e(OutlinedText, {
		Text = props.Text,
		Position = UDim2.fromOffset(-props.Tile * 0.15, props.Tile),
		Size = UDim2.fromOffset(props.Tile * 1.3, props.H),
		Color = if props.Muted then Theme.TextMuted else Theme.Text,
		StrokeColor = style.Stroke.Color,
		StrokeThickness = style.Stroke.TextSmall,
		ZIndex = 1,
	})
end

-- The Codex panels load once when the HUD mounts, so the first description / mastery hint never shows a blank card
-- (white text on snow) while its image is still downloading.
task.spawn(function()
	local ids = {}
	for _, id in { Ui.PanelEventInfo, Ui.PanelMastery, Ui.Mastery, Ui.LuckyHour } do
		if id ~= "" then
			table.insert(ids, id)
		end
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(ids)
	end)
end)

-- The description card: a Codex-drawn frosty panel (AssetsIds/Ui.PanelEventInfo, 9-slice; a navy
-- card while it is ""), the event icon, its name in the event colour, a time chip ("STARTS IN 17:16"), the effect and
-- what follows. Scenarios read WeatherInfo / WeatherInfoTitle / WeatherInfoStatus / WeatherInfoText / WeatherInfoNext.
local function InfoCard(props: { Rect: any, Position: any, Scale: number, Color: Color3, Card: any, Info: string })
	local rect, card = props.Rect, props.Card
	local panel = Ui.PanelEventInfo
	local pad = math.max(10, rect.H * 0.12)
	local iconSize = math.min(rect.H * 0.42, rect.W * 0.24)
	local textX = pad + iconSize + pad * 0.6
	local titleH = math.max(16, rect.H * 0.2)
	local chipH = math.max(14, rect.H * 0.15)
	local nextH = if card.Next ~= "" then math.max(12, rect.H * 0.13) else 0
	local bodyTop = pad + titleH + chipH + 6
	return e(if panel ~= "" then "ImageLabel" else "Frame", {
		Position = props.Position,
		Size = UDim2.fromOffset(rect.W, rect.H),
		BackgroundColor3 = style.Card.Face,
		BackgroundTransparency = if panel ~= "" then 1 else math.min(style.Card.FaceTransparency, 0.08),
		Image = if panel ~= "" then panel else nil,
		ScaleType = if panel ~= "" then Enum.ScaleType.Slice else nil,
		SliceCenter = if panel ~= "" then Rect.new(table.unpack(widget.InfoSlice)) else nil,
		SliceScale = if panel ~= "" then math.clamp(rect.H / 512 * widget.InfoSliceScale, 0.15, 1) else nil,
		ZIndex = 20,
	}, {
		Corner = panel == "" and e("UICorner", { CornerRadius = UDim.new(0, math.max(10, 16 * props.Scale)) }) or nil,
		Stroke = panel == "" and e("UIStroke", {
			Color = props.Color,
			Thickness = math.max(2.5, style.Stroke.Card * props.Scale),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}) or nil,
		WeatherInfoFull = e("StringValue", { Value = props.Info }),
		WeatherInfoIcon = card.Icon ~= "" and e("ImageLabel", {
			Position = UDim2.fromOffset(pad, pad),
			Size = UDim2.fromOffset(iconSize, iconSize),
			BackgroundTransparency = 1,
			Image = card.Icon,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 21,
		}) or nil,
		WeatherInfoTitle = e(OutlinedText, {
			Text = string.upper(card.Title),
			Color = props.Color,
			Position = UDim2.fromOffset(textX, pad),
			Size = UDim2.new(1, -textX - pad, 0, titleH),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2.5,
			ZIndex = 21,
		}),
		WeatherInfoStatus = e("Frame", {
			Position = UDim2.fromOffset(textX, pad + titleH + 2),
			Size = UDim2.fromOffset(math.min(rect.W - textX - pad, chipH * 6.2), chipH),
			BackgroundColor3 = props.Color,
			BackgroundTransparency = 0.15,
			ZIndex = 21,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", { Color = style.Stroke.Color, Thickness = 1.5 }),
			Text = e(OutlinedText, {
				Text = card.Status,
				Position = UDim2.fromScale(0.06, 0.08),
				Size = UDim2.fromScale(0.88, 0.84),
				StrokeThickness = 1.5,
				ZIndex = 22,
			}),
		}),
		WeatherInfoText = e("TextLabel", {
			Position = UDim2.fromOffset(pad, bodyTop + math.max(0, iconSize - titleH - chipH - 6)),
			Size = UDim2.new(1, -2 * pad, 1, -(bodyTop + math.max(0, iconSize - titleH - chipH - 6)) - pad - nextH),
			BackgroundTransparency = 1,
			Text = card.Body,
			TextColor3 = Theme.Text,
			TextScaled = true,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Font = Theme.Font,
			ZIndex = 21,
		}, {
			Size = e("UITextSizeConstraint", { MaxTextSize = math.max(14, math.floor(26 * props.Scale)) }),
			Stroke = e("UIStroke", { Color = style.Stroke.Color, Thickness = 1.2 }),
		}),
		WeatherInfoNext = card.Next ~= "" and e("TextLabel", {
			Position = UDim2.new(0, pad, 1, -pad - nextH),
			Size = UDim2.new(1, -2 * pad, 0, nextH),
			BackgroundTransparency = 1,
			Text = card.Next,
			TextColor3 = Color3.fromHex(widget.InfoMuted),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Theme.Font,
			ZIndex = 21,
		}) or nil,
	})
end

local function WeatherStatus()
	local slots, scale = Hud.useSlots()
	local touch = IsTouch.use()
	local slide = Hud.useSideSlide()
	local rightHidden = Hud.useRightHidden()
	local training = usePlayerAttribute("Training") == true
	-- fix round: while the on-screen sign BUY pill is up (the owner by an upgrade sign) a mid-screen
	-- tray (phones) steps aside, so it covers neither the BUY pill nor the sign card in the world
	local nearSign, setNearSign = React.useState(SignStore.Get().Shown)
	React.useEffect(function()
		setNearSign(SignStore.Get().Shown)
		return SignStore.Subscribe(function(state)
			setNearSign(state.Shown)
		end)
	end, {})
	local shown, setShown = React.useState(read)
	local luck, setLuck = React.useState(readLuck)
	local lucky, setLucky = React.useState(readLucky)
	local infoKind, setInfoKind = React.useState("Weather") -- which tile the description is about
	local hovered, setHovered = React.useState(false)
	local tapped, setTapped = React.useState(0) -- os.clock() of the tap that opened it, 0 = closed
	local debugOpen, setDebugOpen = React.useState(false)
	local untils = BoostKit.useUntils()

	React.useEffect(function()
		local alive = true
		local function refresh()
			setShown(read())
			setLuck(readLuck())
			setLucky(readLucky())
		end
		-- A server change (DebugStart, a phase boundary, a luck boost) is shown on the next frame, not the next poll:
		-- the attributes of one change arrive together, read after the batch (deferred) so a half-applied state is
		-- never shown.
		local connections = {}
		for _, name in
			{
				"WeatherId",
				"WeatherStartsAt",
				"WeatherEndsAt",
				"WeatherNextId",
				"WeatherNextStartsAt",
				"ServerLuckMultiplier",
				"ServerLuckEnds",
				"LuckyHourMultiplier",
				"LuckyHourStartsAt",
				"LuckyHourEndsAt",
			}
		do
			table.insert(
				connections,
				workspace:GetAttributeChangedSignal(name):Connect(function()
					task.defer(function()
						if alive then
							refresh()
						end
					end)
				end)
			)
		end
		task.spawn(function()
			while alive do -- bounded: ends on unmount
				refresh()
				setDebugOpen(Players.LocalPlayer:GetAttribute("DebugEventInfo") == true)
				task.wait(widget.PollSeconds)
			end
		end)
		return function()
			alive = false
			for _, connection in connections do
				connection:Disconnect()
			end
		end
	end, {})
	-- a tap-opened description closes by itself
	React.useEffect(function()
		if tapped == 0 then
			return
		end
		local thread = task.delay(widget.InfoSeconds, function()
			setTapped(0)
		end)
		return function()
			task.cancel(thread)
		end
	end, { tapped })

	local slot = slots.Weather
	local calm = shown ~= nil and shown.Id == ""
	local event = shown and Config.ById[if calm then shown.NextId else shown.Id]
	-- the player's running boosts (the poll above re-renders the tray, so the clocks tick)
	local nowServer = workspace:GetServerTimeNow()
	-- (none while Config/Boosts.Enabled is false: the potions are postponed, )
	local running = if BoostsConfig.Enabled then BoostLogic.Running(untils, nowServer) else {}
	local boost = running[(math.floor(nowServer / BoostsConfig.Look.CycleSeconds) % math.max(1, #running)) + 1]
	if (not event and not luck and not lucky and not boost) or slot.W <= 0 then
		return nil
	end
	-- the tray steps aside for the sign BUY pill if they ever share a spot
	if nearSign and HudLayout.Overlaps(slot, slots.SignBuy) then
		return nil
	end
	-- part of the right column: it hides while the throw meter is up (HudLayout.RightColumnHidden)
	if rightHidden or (slots.WeatherUnderTraining and training) then
		return nil
	end

	local tile, timeH, pad, gap = slots.EventTile, slots.EventTimeH, slots.EventPad, slots.EventGap
	-- a cramped tray (small phones: room for 3 tiles) drops the "next Lucky Hour" countdown while a boost runs
	if boost and lucky and not lucky.Active and event and luck and slots.EventSlots < 4 then
		lucky = nil
	end
	local count = (if event then 1 else 0)
		+ (if luck then 1 else 0)
		+ (if lucky then 1 else 0)
		+ (if boost then 1 else 0)
	local trayW = 2 * pad + count * tile + (count - 1) * gap
	-- the Inventory panel slides the right-side buttons off to the right (#76); the tray and its description go too
	local away = slots.Screen.W - slot.X + 24
	local function slid(rect: HudLayout.Rect)
		return slide:map(function(t: number)
			return UDim2.fromOffset(rect.X + t * away, rect.Y)
		end)
	end
	local children: { [string]: any } = {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, math.max(8, 14 * scale)) }),
		Stroke = e("UIStroke", {
			Color = style.Stroke.Rim,
			Transparency = widget.CalmRimTransparency,
			Thickness = math.max(1.5, style.Stroke.Card * scale * 0.75),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	}
	local x = pad
	local info, color = "", style.Stroke.Rim
	-- the description card: icon, name, a time chip, the effect
	local card = { Icon = "", Title = "", Status = "", Body = "", Next = "" }
	if event and shown then
		local title, clock, text = EventRotation.Widget(shown)
		info = text
		color = Color3.fromHex(event.Color)
		local calmMinutes = Config.CalmSeconds // 60
		local following = Config.ById[shown.NextId]
		card = {
			Icon = (Ui :: any)[event.Icon] or "",
			Title = event.Name,
			Status = string.format(if calm then widget.InfoStarts else widget.InfoEnds, clock),
			Body = EventRotation.Describe(if calm then shown.NextId else shown.Id),
			Next = if not calm and following then string.format(widget.InfoThen, calmMinutes, following.Name) else "",
		}
		children.WeatherWidget = e("TextButton", {
			Position = UDim2.fromOffset(x, pad),
			Size = UDim2.fromOffset(tile, tile + timeH),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 1,
			[React.Event.Activated] = function()
				setInfoKind("Weather")
				setTapped(if tapped == 0 or infoKind ~= "Weather" then os.clock() else 0)
			end,
			[React.Event.MouseEnter] = function()
				setInfoKind("Weather")
				setHovered(true)
			end,
			[React.Event.MouseLeave] = function()
				setHovered(false)
			end,
		}, {
			-- read by the Studio scenarios: the event the tile shows ("" = calm) and its title (name / "Next event in")
			WeatherEventId = e("StringValue", { Value = shown.Id }),
			WeatherTitle = e("StringValue", { Value = title }),
			-- the owner's event PNG (AssetsIds/Ui); never an emoji or a drawn icon
			WeatherIcon = e("ImageLabel", {
				Size = UDim2.fromOffset(tile, tile),
				BackgroundTransparency = 1,
				Image = (Ui :: any)[event.Icon] or "",
				ImageColor3 = if calm then Color3.fromHex(widget.CalmIconTint) else Color3.new(1, 1, 1),
				ImageTransparency = if calm then widget.CalmIconTransparency else 0,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 1,
			}),
			-- the calm: "NEXT" over the greyed icon, so the clock under it reads as the time until the event
			NextTag = calm and e(OutlinedText, {
				Text = widget.CalmTag,
				Position = UDim2.fromOffset(0, tile * 0.62),
				Size = UDim2.fromOffset(tile, tile * 0.34),
				Color = Theme.Text,
				StrokeColor = style.Stroke.Color,
				StrokeThickness = style.Stroke.TextSmall,
				ZIndex = 2,
			}) or nil,
			WeatherTime = e(TimeLine, { Text = clock, Muted = calm, Tile = tile, H = timeH }),
		})
		x += tile + gap
	end
	if luck then
		children.LuckTile = e("TextButton", {
			Position = UDim2.fromOffset(x, pad),
			Size = UDim2.fromOffset(tile, tile + timeH),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 1,
			[React.Event.Activated] = function()
				ShopState.Open(ShopConfig.Window.Name)
			end,
		}, {
			Badge = e("Frame", {
				Size = UDim2.fromOffset(tile, tile),
				BackgroundColor3 = Color3.fromHex(ShopConfig.LuckPill.Color),
				ZIndex = 1,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
				Stroke = e("UIStroke", {
					Color = Color3.new(1, 1, 1),
					Thickness = math.max(1.5, 2.5 * scale),
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				Times = e(OutlinedText, {
					Text = `x{luck.Multiplier}`,
					Position = UDim2.fromScale(0.5, 0.4),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromScale(0.85, 0.55),
					StrokeThickness = 2,
					ZIndex = 2,
				}),
				Word = e(OutlinedText, {
					Text = ShopConfig.LuckPill.Word,
					Position = UDim2.fromScale(0.5, 0.8),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromScale(0.85, 0.26),
					StrokeThickness = 1.5,
					ZIndex = 2,
				}),
			}),
			LuckTime = e(TimeLine, { Text = luck.Clock, Muted = false, Tile = tile, H = timeH }),
		})
		x += tile + gap
	end
	if lucky then
		local look = Config.LuckyHour
		local icon = (Ui :: any)[look.Icon] or ""
		local off = not lucky.Active
		children.LuckyHourTile = e("TextButton", {
			Position = UDim2.fromOffset(x, pad),
			Size = UDim2.fromOffset(tile, tile + timeH),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 1,
			[React.Event.Activated] = function()
				setInfoKind("Lucky")
				setTapped(if tapped == 0 or infoKind ~= "Lucky" then os.clock() else 0)
			end,
			[React.Event.MouseEnter] = function()
				setInfoKind("Lucky")
				setHovered(true)
			end,
			[React.Event.MouseLeave] = function()
				setHovered(false)
			end,
		}, {
			LuckyHourState = e("StringValue", { Value = if off then "Next" else "On" }),
			-- the green disc carries "x2 LUCK" while the Codex icon has no uploaded id yet
			Disc = e("Frame", {
				Size = UDim2.fromOffset(tile, tile),
				BackgroundColor3 = Color3.fromHex(look.Color),
				BackgroundTransparency = if icon ~= "" then 1 elseif off then widget.CalmIconBackTransparency else 0,
				ZIndex = 1,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				Times = icon == "" and e(OutlinedText, {
					Text = `x{lucky.Multiplier}`,
					Position = UDim2.fromScale(0.5, 0.4),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromScale(0.8, 0.5),
					Color = if off then Color3.fromHex(widget.CalmIconTint) else Theme.Text,
					StrokeThickness = 2,
					ZIndex = 2,
				}) or nil,
				Word = icon == "" and not off and e(OutlinedText, {
					Text = look.Word,
					Position = UDim2.fromScale(0.5, 0.78),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = UDim2.fromScale(0.8, 0.26),
					StrokeThickness = 1.5,
					ZIndex = 2,
				}) or nil,
			}),
			LuckyHourIcon = icon ~= "" and e("ImageLabel", {
				Size = UDim2.fromOffset(tile, tile),
				BackgroundTransparency = 1,
				Image = icon,
				ImageColor3 = if off then Color3.fromHex(widget.CalmIconTint) else Color3.new(1, 1, 1),
				ImageTransparency = if off then widget.CalmIconTransparency else 0,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 1,
			}) or nil,
			NextTag = off and e(OutlinedText, {
				Text = widget.CalmTag,
				Position = UDim2.fromOffset(0, tile * 0.62),
				Size = UDim2.fromOffset(tile, tile * 0.34),
				Color = Theme.Text,
				StrokeColor = style.Stroke.Color,
				StrokeThickness = style.Stroke.TextSmall,
				ZIndex = 3,
			}) or nil,
			LuckyHourTime = e(TimeLine, { Text = lucky.Clock, Muted = off, Tile = tile, H = timeH }),
		})
		x += tile + gap
	end
	if boost then
		children.BoostTile = e("TextButton", {
			Position = UDim2.fromOffset(x, pad),
			Size = UDim2.fromOffset(tile, tile + timeH),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 1,
			[React.Event.Activated] = function()
				setInfoKind("Boosts")
				setTapped(if tapped == 0 or infoKind ~= "Boosts" then os.clock() else 0)
			end,
			[React.Event.MouseEnter] = function()
				setInfoKind("Boosts")
				setHovered(true)
			end,
			[React.Event.MouseLeave] = function()
				setHovered(false)
			end,
		}, {
			BoostShown = e("StringValue", { Value = boost.Item.Id }),
			Icon = e(BoostKit.Icon, { Item = boost.Item, Size = UDim2.fromOffset(tile, tile), ZIndex = 1 }),
			More = #running > 1 and e(OutlinedText, {
				Text = `+{#running - 1}`,
				Position = UDim2.fromOffset(tile * 0.55, -tile * 0.08),
				Size = UDim2.fromOffset(tile * 0.5, tile * 0.32),
				StrokeThickness = style.Stroke.TextSmall,
				ZIndex = 3,
			}) or nil,
			BoostTime = e(TimeLine, { Text = BoostLogic.Clock(boost.Left), Muted = false, Tile = tile, H = timeH }),
		})
	end
	if infoKind == "Boosts" and boost then
		local lines = {}
		for _, entry in running do
			table.insert(lines, `{entry.Item.Name} {entry.Item.Short}: {BoostLogic.Clock(entry.Left)}`)
		end
		info = table.concat(lines, "\n")
		color = Color3.fromHex(boost.Item.Color)
		card = {
			Icon = (Ui :: any)[boost.Item.Icon] or "",
			Title = BoostsConfig.Look.TrayInfo,
			Status = string.format(widget.InfoEnds, BoostLogic.Clock(boost.Left)),
			Body = info,
			Next = "",
		}
	end
	if infoKind == "Lucky" and lucky then
		local look = Config.LuckyHour
		info = if lucky.Active then `{look.Effect} {lucky.Clock} left.` else string.format(look.Soon, lucky.Clock)
		color = Color3.fromHex(look.Color)
		card = {
			Icon = Ui.LuckyHour,
			Title = look.Name,
			Status = string.format(if lucky.Active then widget.InfoEnds else widget.InfoStarts, lucky.Clock),
			Body = look.Info,
			Next = "",
		}
	end

	local open = (event ~= nil or (infoKind == "Lucky" and lucky ~= nil) or (infoKind == "Boosts" and boost ~= nil))
		and (debugOpen or tapped ~= 0 or (hovered and not touch))
	local infoW = math.max(widget.InfoMinW, widget.InfoW * scale)
	local infoH = math.max(widget.InfoMinH, widget.InfoH * scale)
	local infoRect = HudLayout.WeatherInfo(slots, infoW, infoH)

	return e(React.Fragment, nil, {
		-- ZIndex 0..2: the few-second NEW EQUIPMENT banner and windows win over it.
		EventTray = e("Frame", {
			-- right-aligned in its slot: the tiles fill it from the corner
			Position = slid({ X = slot.X + slot.W - trayW, Y = slot.Y, W = trayW, H = slot.H }),
			Size = UDim2.fromOffset(trayW, slot.H),
			BackgroundColor3 = style.Card.Muted,
			BackgroundTransparency = style.Card.MutedTransparency,
			ZIndex = 0,
		}, children),
		-- The description: up-right of the tray, inside the screen, above the rest of the HUD while open.
		WeatherInfo = open and e(InfoCard, {
			Rect = infoRect,
			Position = slid(infoRect),
			Scale = scale,
			Color = color,
			Card = card,
			Info = info,
		}) or nil,
	})
end

return WeatherStatus
