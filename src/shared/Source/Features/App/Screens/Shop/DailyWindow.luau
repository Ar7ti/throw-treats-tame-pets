--!strict
-- Daily login streak window: "DAY N" of the
-- streak, the rule ("Miss a day = back to Day 1"), the 7 days of this streak week with what each pays at the player's
-- income now (server attribute DailyTiles), today's tile highlighted, CLAIM while the server says DailyClaimable, else
-- a real countdown to DailyNextAt (UTC midnight, server time), and the real time left to keep the streak
-- (DailyResetAt). Opened from the top-bar icon (Screens/DailyStreak/DailyIcon). In December: the Advent calendar.
-- (#20) It no longer opens on join over the throw meter / reveal / offline window: the DAILY
-- button's "!" badge is the hint, and it opens by itself at most once per session, after the player's first throw,
-- once the HUD has been calm for Config/Hud.DailyAutoOpen.CalmSeconds (Logic/HudLayout.ShouldAutoOpenDaily).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local Potion = require(ReplicatedStorage.Shared.Config.FlightRewards).Potion
local Ui = require(ReplicatedStorage.Shared.Source.Game.AssetsIds.Ui)
local AdventWindow = require(script.Parent._AdventWindow)
local Kit = require(script.Parent._Kit)
local State = require(script.Parent._State)

local e = React.createElement

local Look = Rewards.Window
local TILE = Look.TileW
local autoOpened = false -- once per session (module state survives re-renders)

-- The Codex art is fetched at join, so the window never opens on blank tiles.
task.spawn(function()
	local ids = {}
	for _, key in { Look.Art.Image, Look.Tile, Look.TileToday, Look.Check } do
		local id = (Ui :: any)[key]
		if type(id) == "string" and id ~= "" then
			table.insert(ids, id)
		end
	end
	for _, keys in Look.Icons do
		for _, key in keys do
			local id = (Ui :: any)[key]
			if type(id) == "string" and id ~= "" then
				table.insert(ids, id)
			end
		end
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(ids)
	end)
end)

local function art(key: string): string
	local id = (Ui :: any)[key]
	return if type(id) == "string" then id else ""
end

local function calm(): boolean
	local player = Players.LocalPlayer
	-- first-time tutorial (2026-11-27): no Daily auto-open while it runs; it may open after the tutorial ends
	local tutorial = player:GetAttribute("TutorialStep")
	if type(tutorial) == "string" and tutorial ~= "" then
		return false
	end
	local onTreadmill = player:GetAttribute("OnTreadmill")
	return HudLayout.IsCalm({
		Window = State.Current,
		Overlay = Hud.HasOverlay(),
		ThrowPhase = Hud.ThrowPhase(),
		OnThrowLine = Hud.OnThrowLine(),
		OnTreadmill = type(onTreadmill) == "string" and onTreadmill ~= "",
	})
end

type Tile = { Day: number, Cash: number, Power: number, Luck: number }

local function decode(json: any): (number, { Tile })
	if type(json) ~= "string" then
		return 1, {}
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(value) ~= "table" or type(value.Tiles) ~= "table" then
		return 1, {}
	end
	return tonumber(value.Bonus) or 1, value.Tiles
end

type Part = { Kind: string, Text: string, Icon: string }

-- what a tile pays, one entry per reward kind: its words and its picture (the n-th tile of a kind in the week gets
-- the n-th picture of Look.Icons[kind], so the later days look bigger)
local function rewardParts(tile: Tile, seen: { [string]: number }): { Part }
	local parts = {}
	local function add(kind: string, text: string)
		seen[kind] = (seen[kind] or 0) + 1
		local icons = Look.Icons[kind]
		table.insert(parts, { Kind = kind, Text = text, Icon = art(icons[math.min(seen[kind], #icons)]) })
	end
	if (tile.Cash or 0) > 0 then
		add("Cash", Format.Cash(tile.Cash))
	end
	if (tile.Power or 0) > 0 then
		add("Power", `+{Format.Short(tile.Power)} XP`)
	end
	if (tile.Luck or 0) > 0 then
		add("Luck", `x{Potion.Multiplier} luck {tile.Luck // 60}m`)
	end
	return parts
end

-- One day card: the Codex tile (golden for today), "Day N", the reward picture(s) with the amount in the reward's
-- colour, and a green check over a greyed card once claimed. Scenarios read the TextLabels as before (Day / Gives).
local function DayTile(props: { Tile: Tile, Index: number, Parts: { Part }, Today: boolean, Done: boolean })
	local tile, parts = props.Tile, props.Parts
	local tileArt = art(if props.Today then Look.TileToday else Look.Tile)
	local two = #parts > 1
	local iconSize = if two then Look.IconSmall else Look.IconSize
	local rewards: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		}),
	}
	local words = {}
	for i, part in parts do
		-- on the golden card every amount is white (orange XP would vanish on orange)
		local color = if props.Today then "#FFFFFF" else Rewards.Colors[part.Kind]
		table.insert(words, `<font color="{color}">{part.Text}</font>`)
		if part.Icon ~= "" then
			rewards["Icon" .. i] = e("ImageLabel", {
				LayoutOrder = i,
				Size = UDim2.fromOffset(iconSize, iconSize),
				BackgroundTransparency = 1,
				Image = part.Icon,
				ImageTransparency = if props.Done then 0.45 else 0,
				ScaleType = Enum.ScaleType.Fit,
			})
		end
	end
	local icons = e("Frame", {
		Size = UDim2.new(1, 0, 0, iconSize),
		Position = UDim2.fromOffset(0, if two then 64 else 52),
		BackgroundTransparency = 1,
	}, rewards)
	local textTop = if two then 64 + iconSize else 52 + iconSize
	return e(if tileArt ~= "" then "ImageLabel" else "Frame", {
		LayoutOrder = props.Index,
		Size = UDim2.fromOffset(TILE, Look.TileH),
		BackgroundColor3 = if props.Today then Color3.fromHex(Rewards.Colors.Today) else Theme.Panel.FaceBottom,
		BackgroundTransparency = if tileArt ~= "" then 1 elseif props.Done then 0.6 else 0.1,
		Image = if tileArt ~= "" then tileArt else nil,
		ImageColor3 = if tileArt ~= "" and props.Done then Color3.fromHex(Look.ClaimedTint) else nil,
		ScaleType = if tileArt ~= "" then Enum.ScaleType.Stretch else nil,
	}, {
		Corner = tileArt == "" and e("UICorner", { CornerRadius = Theme.Style.Corner.Card }),
		Stroke = tileArt == "" and props.Today and e("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 4 }),
		Day = e(OutlinedText, {
			Text = `Day {tile.Day}`,
			Size = UDim2.new(1, -24, 0, 40),
			Position = UDim2.fromOffset(12, 14),
		}),
		Icons = icons,
		Gives = e(OutlinedText, {
			-- a claimed day shows its pictures (dimmed) under the green check, not the amount
			Text = if props.Done and art(Look.Check) ~= "" then "" else table.concat(words, "\n"),
			RichText = true,
			Size = UDim2.new(1, -20, 0, if two then 50 else 40),
			Position = UDim2.fromOffset(10, textTop),
			StrokeThickness = Theme.Style.Stroke.TextSmall,
		}),
		State = e(OutlinedText, {
			-- a claimed day with the check picture says nothing: the check is the word
			Text = if props.Done
				then (if art(Look.Check) ~= "" then "" else "CLAIMED")
				elseif props.Today then Look.Today
				else "",
			Size = UDim2.new(1, -40, 0, 26),
			Position = UDim2.new(0.5, 0, 1, -12),
			AnchorPoint = Vector2.new(0.5, 1),
			Color = if props.Done then Theme.TextMuted else Theme.Text,
			StrokeThickness = Theme.Style.Stroke.TextSmall,
		}),
		Check = props.Done and art(Look.Check) ~= "" and e("ImageLabel", {
			Size = UDim2.fromOffset(Look.CheckSize, Look.CheckSize),
			Position = UDim2.new(0.5, 0, 1, -8),
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundTransparency = 1,
			Image = art(Look.Check),
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 3,
		}),
	})
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
end

local function DailyWindow()
	local current = State.useCurrent()
	local adventDay = usePlayerAttribute("AdventDay") or 0
	local adventMask = usePlayerAttribute("AdventMask") or 0
	local adventTeaser = usePlayerAttribute("AdventTeaser") or 0
	local adventLuckUntil = usePlayerAttribute("AdventLuckUntil") or 0
	local claimable = usePlayerAttribute("DailyClaimable")
	local streakDay = usePlayerAttribute("DailyStreakDay") or 1
	local resetAt = usePlayerAttribute("DailyResetAt") or 0
	local bonus, week = decode(usePlayerAttribute("DailyTiles"))
	local nextAt = usePlayerAttribute("DailyNextAt") or 0
	local throws = useDataValue({ "Stats", "Throws" }) or 0
	local now, setNow = React.useState(Workspace:GetServerTimeNow())

	-- Calm watch: runs only while a reward is claimable and the auto-open is still unused; stops on change/unmount.
	React.useEffect(function()
		local rule = HudConfig.DailyAutoOpen
		if claimable ~= true or autoOpened or throws < rule.AfterThrows then
			return
		end
		local running = true
		task.spawn(function()
			local calmSince: number? = nil
			while running and not autoOpened do
				if calm() then
					calmSince = calmSince or os.clock()
				else
					calmSince = nil
				end
				local calmFor = if calmSince then os.clock() - calmSince else 0
				if HudLayout.ShouldAutoOpenDaily(true, autoOpened, throws, calmFor, rule) then
					autoOpened = true
					State.Open("Daily")
				end
				task.wait(rule.CheckSeconds)
			end
		end)
		return function()
			running = false
		end
	end, { claimable, throws } :: { any })

	React.useEffect(function()
		if current ~= "Daily" then
			return
		end
		local running = true
		task.spawn(function()
			while running do
				setNow(Workspace:GetServerTimeNow())
				task.wait(1)
			end
		end)
		return function()
			running = false
		end
	end, { current })

	if current ~= "Daily" then
		return nil
	end

	if adventDay > 0 then
		return e(AdventWindow, {
			Day = adventDay,
			Mask = adventMask,
			LuckSeconds = math.max(0, adventLuckUntil - now),
		})
	end

	local tiles: { [string]: any } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	}
	local seen: { [string]: number } = {}
	for index, tile in week do
		local isToday = tile.Day == streakDay
		tiles["Day" .. index] = e(DayTile, {
			Tile = tile,
			Index = index,
			Parts = rewardParts(tile, seen),
			Today = isToday,
			Done = tile.Day < streakDay or (isToday and claimable ~= true),
		})
	end

	local waitSeconds = nextAt - now
	local resetSeconds = resetAt - now
	local header = string.format(Look.Streak, streakDay)
	if bonus > 1 then
		header ..= "   " .. string.format(Look.Week, (streakDay - 1) // #Rewards.Daily + 1, tostring(bonus))
	end
	return e(Kit.Window, {
		Name = "Daily",
		Title = Look.Title,
		Width = HudConfig.Windows.Daily.Width,
		Height = HudConfig.Windows.Daily.Height,
		Art = {
			Image = art(Look.Art.Image),
			Slice = Look.Art.Slice,
			SliceScale = Look.Art.SliceScale,
			Inset = Look.Art.Inset,
		},
	}, {
		Streak = e(OutlinedText, {
			Text = header,
			Color = Color3.fromHex(Rewards.Colors.Today),
			Size = UDim2.new(0.42, 0, 0, 52),
			XAlignment = Enum.TextXAlignment.Left,
		}),
		Rule = e(OutlinedText, {
			Text = Look.Rule,
			Size = UDim2.new(0.56, 0, 0, 40),
			Position = UDim2.new(0.44, 0, 0, 6),
			XAlignment = Enum.TextXAlignment.Right,
			StrokeThickness = Theme.Style.Stroke.TextSmall,
		}),
		Tiles = e(
			"Frame",
			{ Size = UDim2.new(1, 0, 0, Look.TileH), Position = UDim2.fromOffset(0, 62), BackgroundTransparency = 1 },
			tiles
		),
		Keep = resetSeconds > 0 and e(OutlinedText, {
			Text = string.format(Look.Keep, clock(resetSeconds)),
			Size = UDim2.new(1, 0, 0, 42),
			Position = UDim2.fromOffset(0, 62 + Look.TileH + 8),
			StrokeThickness = Theme.Style.Stroke.TextSmall,
		}),
		Teaser = adventTeaser > 0 and e(OutlinedText, {
			Text = `Advent Calendar opens in {adventTeaser} {if adventTeaser == 1 then "day" else "days"}`,
			Size = UDim2.new(1, 0, 0, 40),
			Position = UDim2.fromOffset(0, 62 + Look.TileH + 54),
			StrokeThickness = Theme.Style.Stroke.TextSmall,
		}),
		Claim = e(Kit.Button, {
			Text = if claimable then "CLAIM!" else string.format(Look.Next, clock(waitSeconds)),
			Colors = if claimable then Theme.Colors.Green else Theme.Colors.Gray,
			Size = UDim2.fromOffset(560, 120),
			Position = UDim2.new(0.5, 0, 1, -10),
			AnchorPoint = Vector2.new(0.5, 1),
			OnClick = function()
				if claimable then
					Kit.Invoke("ClaimDaily", function(ok)
						if ok then
							State.Close("Daily")
						end
					end)
				end
			end,
		}),
	})
end

return DailyWindow
