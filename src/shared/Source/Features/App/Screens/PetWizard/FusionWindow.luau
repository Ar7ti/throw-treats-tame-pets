--!strict
-- Frosty's fusion window: left, every pet group the
-- player owns (same pet + mutation; ready groups with 5+ free pets first, a count badge, plot pets counted apart);
-- right, the chosen group's preview: 5 x the pet -> the result with the next mutation, the real chances (next step
-- vs SHINY), the cash fee, the level it keeps and a FUSE button. The server decides (Net PetFuse with the uids and
-- the fee shown here). A success plays the fusion: the five cards fly together spinning, a white flash, the result
-- pops in (ReducedMotion: the result at once). Window "Fusion" in Shop/_State, closes by walking away from Frosty.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local MutationLabel = require(Common.MutationLabel)
local OutlinedText = require(Common.OutlinedText)
local PetIcon = require(Common.PetIcon)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local EggIncome = require(Shared.Logic.EggIncome)
local Format = require(Shared.Logic.Format)
local Fusion = require(Shared.Logic.Fusion)
local FusionConfig = require(Shared.Config.Fusion)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Mutations = require(Shared.Config.Mutations)
local Notify = require(Shared.Features.Services.Notify.Notify)
local PetEconomy = require(Shared.Logic.PetEconomy)
local Pets = require(Shared.Config.Pets)
local Rarities = require(Shared.Config.Rarities)
local Ui = require(Shared.Source.Game.AssetsIds.Ui)
local Wizard = require(Shared.Config.PetWizard)
local soundController = require(Shared.Features.Services.SoundController.soundController)
local Kit = require(script.Parent.Parent.Shop._Kit)
local State = require(script.Parent.Parent.Shop._State)
local TitleRow = require(script.Parent._TitleRow)

local e = React.createElement
local LOOK = Wizard.Look
local ANIM = FusionConfig.Animation
local MAX_GROUPS = 60
local CELL = 170

local function petName(id: string): string
	local pet = Pets.ById[id]
	return if pet then pet.Name else id
end

local function mutationName(id: string): string
	local mutation = Mutations.ById[id]
	return if mutation and mutation.Name ~= "" then mutation.Name else "Normal"
end

local function GroupCard(props: { Group: Fusion.Group, Order: number, Selected: boolean, OnClick: () -> () })
	local group = props.Group
	local total = #group.Uids + group.OnPlot
	local pet = Pets.ById[group.Id]
	local rarity = pet and Rarities.ById[pet.Rarity]
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = props.Order,
		BackgroundColor3 = Theme.Style.Card.Face,
		BackgroundTransparency = if props.Selected then 0.05 else Theme.Style.Card.FaceTransparency,
		[React.Event.Activated] = props.OnClick,
	}, {
		Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Card }),
		Stroke = e("UIStroke", {
			Color = if props.Selected
				then Color3.fromHex(LOOK.NameColor)
				elseif rarity then Color3.fromHex(rarity.Color)
				else Theme.Style.Stroke.Rim,
			Thickness = if props.Selected then 5 else 3,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		Pet = e(PetIcon, {
			PetId = group.Id,
			Mutation = group.Mutation,
			Size = UDim2.fromScale(0.86, 0.66),
			Position = UDim2.fromScale(0.07, 0.08),
		}),
		Count = e(OutlinedText, {
			Text = `x{total}`,
			Color = if group.Ready then Color3.fromHex(LOOK.Money) else Theme.TextMuted,
			Size = UDim2.fromScale(0.5, 0.22),
			Position = UDim2.fromScale(0.95, 0.03),
			AnchorPoint = Vector2.new(1, 0),
			XAlignment = Enum.TextXAlignment.Right,
			ZIndex = 3,
		}),
		Mutation = e(MutationLabel, {
			Mutation = group.Mutation,
			Size = UDim2.fromScale(0.9, 0.18),
			Position = UDim2.fromScale(0.05, 0.78),
			ZIndex = 3,
		}),
	})
end

type Fx = { Id: string, From: string, To: string, Level: number, Serial: number }

-- The fusion moment over the window: five cards fly in spinning, a flash, the result pops (alpha 0..1).
local function FusionFx(props: { Fx: Fx, OnDone: () -> () })
	local fx = props.Fx
	local alpha, setAlpha = React.useBinding(0)
	local finished, setFinished = React.useState(false)
	local total = ANIM.GatherSeconds + ANIM.FlashSeconds + ANIM.RevealSeconds
	local gatherEnd = ANIM.GatherSeconds / total
	local flashEnd = (ANIM.GatherSeconds + ANIM.FlashSeconds) / total
	local shiny = fx.To == FusionConfig.ShinyId
	React.useEffect(function()
		if Juice.Reduced() then
			setAlpha(1)
			setFinished(true)
			soundController:PlaySFX(if shiny then Wizard.Sounds.Shiny else Wizard.Sounds.Fuse)
			return
		end
		local flashed = false
		return Juice.Animate(total, function(a: number)
			setAlpha(a)
			if not flashed and a >= gatherEnd then
				flashed = true
				soundController:PlaySFX(Wizard.Sounds.Flash)
			end
			if a >= 1 then
				soundController:PlaySFX(if shiny then Wizard.Sounds.Shiny else Wizard.Sounds.Fuse)
				setFinished(true)
			end
		end)
	end, { fx.Serial })

	local cards: { [string]: any } = {}
	for index = 1, FusionConfig.Count do
		local startX = 0.1 + (index - 1) * 0.2
		cards["Card" .. index] = e("Frame", {
			Size = alpha:map(function(a: number)
				local t = math.clamp(a / gatherEnd, 0, 1)
				local s = 150 * (1 - 0.5 * t)
				return UDim2.fromOffset(s, s)
			end),
			Position = alpha:map(function(a: number)
				local t = math.clamp(a / gatherEnd, 0, 1)
				local ease = t * t
				return UDim2.fromScale(startX + (0.5 - startX) * ease, 0.32 + 0.12 * ease)
			end),
			Rotation = alpha:map(function(a: number)
				return ANIM.Spin * math.clamp(a / gatherEnd, 0, 1) * (if index % 2 == 0 then -1 else 1)
			end),
			Visible = alpha:map(function(a: number)
				return a < gatherEnd
			end),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Style.Card.Face,
			ZIndex = 52,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Card }),
			Stroke = e("UIStroke", { Color = Theme.Style.Stroke.Rim, Thickness = 3 }),
			Pet = e(PetIcon, {
				PetId = fx.Id,
				Mutation = fx.From,
				Size = UDim2.fromScale(0.9, 0.9),
				Position = UDim2.fromScale(0.05, 0.05),
			}),
		})
	end
	local title = if shiny then "SHINY!" else `{string.upper(mutationName(fx.To))}!`
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(6, 10, 24),
		BackgroundTransparency = 0.02,
		ZIndex = 50,
		[React.Event.Activated] = function()
			if finished then
				props.OnDone()
			end
		end,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) }),
		Cards = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 51 }, cards),
		Flash = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = if shiny then Color3.fromHex(LOOK.Shiny) else Color3.new(1, 1, 1),
			BackgroundTransparency = alpha:map(function(a: number)
				if a < gatherEnd then
					return 1
				end
				local t = math.clamp((a - gatherEnd) / math.max(1e-3, 1 - gatherEnd), 0, 1)
				return math.clamp(0.1 + t * 1.2, 0, 1)
			end),
			ZIndex = 60,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0, 24) }) }),
		Result = e("Frame", {
			Size = alpha:map(function(a: number)
				local t = math.clamp((a - flashEnd) / math.max(1e-3, 1 - flashEnd), 0, 1)
				local over = 1 + 0.18 * math.sin(t * math.pi) -- a little overshoot
				local s = 300 * t * over
				return UDim2.fromOffset(s, s)
			end),
			Position = UDim2.fromScale(0.5, 0.44),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Style.Card.Face,
			ZIndex = 55,
		}, {
			Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Card }),
			Stroke = e("UIStroke", {
				Color = if shiny then Color3.fromHex(LOOK.Shiny) else Color3.fromHex(LOOK.NameColor),
				Thickness = 6,
			}),
			Pet = e(PetIcon, {
				PetId = fx.Id,
				Mutation = fx.To,
				Size = UDim2.fromScale(0.9, 0.9),
				Position = UDim2.fromScale(0.05, 0.05),
			}),
		}),
		Title = finished and e(OutlinedText, {
			Text = title,
			Color = if shiny then Color3.fromHex(LOOK.Shiny) else Color3.fromHex(LOOK.NameColor),
			Size = UDim2.new(0.8, 0, 0, 80),
			Position = UDim2.fromScale(0.5, 0.06),
			AnchorPoint = Vector2.new(0.5, 0),
			StrokeThickness = 6,
			ZIndex = 61,
		}),
		Name = finished and e(OutlinedText, {
			Text = `{mutationName(fx.To)} {petName(fx.Id)}` .. (if fx.Level > 1 then `  Lv {fx.Level}` else ""),
			Size = UDim2.new(0.8, 0, 0, 56),
			Position = UDim2.fromScale(0.5, 0.7),
			AnchorPoint = Vector2.new(0.5, 0),
			ZIndex = 61,
		}),
		Ok = finished and e(Kit.Button, {
			Text = "NICE!",
			Colors = Theme.Colors.Green,
			Size = UDim2.fromOffset(300, 112),
			Position = UDim2.new(0.5, 0, 1, -16),
			AnchorPoint = Vector2.new(0.5, 1),
			OnClick = props.OnDone,
		}),
	})
end

local function OpenWindow()
	local pets = useDataValue({ "Pets" }) or {}
	local plot = useDataValue({ "Plot" }) or {}
	local cash = useDataValue({ "Cash" }) or 0
	local selectedKey, setSelectedKey = React.useState(nil :: string?)
	local busy, setBusy = React.useState(false)
	local fx, setFx = React.useState(nil :: Fx?)
	local serial = React.useRef(0)

	local groups = Fusion.Groups(pets, plot)
	local selected: Fusion.Group? = nil
	for _, group in groups do
		if group.Key == selectedKey then
			selected = group
		end
	end
	if not selected then
		selected = groups[1]
	end

	local grid: { [string]: any } = {
		Grid = e("UIGridLayout", {
			CellSize = UDim2.fromOffset(CELL, CELL),
			CellPadding = UDim2.fromOffset(14, 14),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Padding = e("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6) }),
	}
	for index = 1, math.min(#groups, MAX_GROUPS) do
		local group = groups[index]
		grid[group.Key] = e(GroupCard, {
			Group = group,
			Order = index,
			Selected = selected ~= nil and group.Key == selected.Key,
			OnClick = function()
				setSelectedKey(group.Key)
			end,
		})
	end

	local preview: { [string]: any } = {}
	if selected then
		local group = selected
		local best = EggIncome.BestRate(pets)
		local fee = Fusion.Fee(PetEconomy.PetRate(group.Id, group.Mutation, best, 1))
		local odds = Fusion.Odds(group.Mutation)
		local picked = Fusion.Pick(group.Uids, pets)
		local keepLevel = if picked then Fusion.ResultLevel(pets, picked) else 1
		local nextId = group.Next
		local status: string, colours: Theme.ColorSet, canFuse: boolean
		if not nextId then
			status = if Mutations.ById[group.Mutation] and table.find(FusionConfig.Ladder, group.Mutation)
				then "MAX"
				else "EVENT PET"
			colours, canFuse = Theme.Colors.Gray, false
		elseif #group.Uids < FusionConfig.Count then
			status = if #group.Uids + group.OnPlot >= FusionConfig.Count
				then "PICK UP FROM PLOT"
				else `NEED {FusionConfig.Count - #group.Uids} MORE`
			colours, canFuse = Theme.Colors.Gray, false
		elseif cash < fee then
			status, colours, canFuse = `FUSE {Format.Cash(fee)}`, Theme.Colors.Red, false
		else
			status, colours, canFuse = `FUSE {Format.Cash(fee)}`, Theme.Colors.Green, true
		end
		local chanceText = ""
		if odds then
			local parts = {}
			for _, entry in odds do
				local pct = entry.Weight * 100
				local shown = if pct >= 10 or pct == math.floor(pct)
					then string.format("%d%%", math.floor(pct + 0.5))
					else string.format("%.1f%%", pct)
				table.insert(parts, `{shown} {string.upper(mutationName(entry.Value))}`)
			end
			chanceText = table.concat(parts, "  |  ")
		end
		local inputs: { [string]: any } = {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 6),
			}),
		}
		for index = 1, FusionConfig.Count do
			local have = index <= #group.Uids
			inputs["In" .. index] = e("Frame", {
				LayoutOrder = index,
				Size = UDim2.fromOffset(84, 84),
				BackgroundColor3 = Theme.Style.Card.Face,
				BackgroundTransparency = if have then 0.2 else 0.6,
			}, {
				Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Card }),
				Stroke = e("UIStroke", {
					Color = if have then Color3.fromHex(LOOK.Money) else Theme.Style.Stroke.Color,
					Thickness = 3,
				}),
				Pet = e(PetIcon, {
					PetId = group.Id,
					Mutation = group.Mutation,
					Silhouette = not have,
					Size = UDim2.fromScale(0.9, 0.9),
					Position = UDim2.fromScale(0.05, 0.05),
				}),
			})
		end
		preview = {
			Name = e(OutlinedText, {
				Text = if group.Mutation == "None"
					then petName(group.Id)
					else `{mutationName(group.Mutation)} {petName(group.Id)}`,
				Size = UDim2.new(1, 0, 0, 50),
				Position = UDim2.fromOffset(0, 4),
			}),
			Inputs = e("Frame", {
				Size = UDim2.new(1, 0, 0, 84),
				Position = UDim2.fromOffset(0, 66),
				BackgroundTransparency = 1,
			}, inputs),
			Arrow = e(OutlinedText, {
				Text = "\u{25BC}",
				Color = Color3.fromHex(LOOK.NameColor),
				Size = UDim2.new(1, 0, 0, 40),
				Position = UDim2.fromOffset(0, 158),
			}),
			Result = e("Frame", {
				Size = UDim2.fromOffset(170, 170),
				Position = UDim2.new(0.5, 0, 0, 204),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Theme.Style.Card.Face,
				BackgroundTransparency = 0.1,
			}, {
				Corner = e("UICorner", { CornerRadius = Theme.Style.Corner.Card }),
				Stroke = e("UIStroke", { Color = Color3.fromHex(LOOK.NameColor), Thickness = 4 }),
				Pet = e(PetIcon, {
					PetId = group.Id,
					Mutation = nextId or group.Mutation,
					Size = UDim2.fromScale(0.86, 0.7),
					Position = UDim2.fromScale(0.07, 0.06),
				}),
				Mutation = e(MutationLabel, {
					Mutation = nextId or group.Mutation,
					Size = UDim2.fromScale(0.9, 0.2),
					Position = UDim2.fromScale(0.05, 0.77),
				}),
			}),
			Chance = e(OutlinedText, {
				Text = if odds then chanceText else "Already at the top!",
				Color = Color3.fromHex(LOOK.Shiny),
				Size = UDim2.new(1, 0, 0, 40),
				Position = UDim2.fromOffset(0, 386),
			}),
			Keeps = e(OutlinedText, {
				Text = if keepLevel > 1
					then `Keeps the best level: Lv {keepLevel}`
					else "5 identical pets -> 1 better pet",
				Color = Theme.TextMuted,
				Size = UDim2.new(1, 0, 0, 34),
				Position = UDim2.fromOffset(0, 432),
				StrokeThickness = 2,
			}),
			Fuse = e(Kit.Button, {
				Text = if busy then "..." else status,
				Colors = colours,
				Size = UDim2.new(1, -20, 0, 112),
				Position = UDim2.new(0.5, 0, 1, -4),
				AnchorPoint = Vector2.new(0.5, 1),
				OnClick = function()
					if busy or not picked then
						return
					end
					if not canFuse then
						if cash < fee and nextId and #group.Uids >= FusionConfig.Count then
							Notify:ShowError(`Need {Format.Cash(fee - cash)} more`)
						end
						return
					end
					setBusy(true)
					local fromMutation = group.Mutation
					Kit.Invoke("PetFuse", function(ok, message, _uid, mutation, level)
						setBusy(false)
						if ok and type(mutation) == "string" then
							serial.current += 1
							setFx({
								Id = group.Id,
								From = fromMutation,
								To = mutation,
								Level = if type(level) == "number" then level else 1,
								Serial = serial.current,
							})
						else
							Notify:ShowError(message or "Fusion failed. Try again.")
						end
					end, picked, fee)
				end,
			}),
		}
	end

	return e(Kit.Window, {
		Name = Wizard.Windows.Fusion,
		Title = "", -- drawn by _TitleRow: the icon left of the text
		Width = LOOK.FusionWidth,
		Height = LOOK.FusionHeight,
		MaxScreen = 0.94,
	}, {
		TitleRow = e(TitleRow, { Text = "PET FUSION", Icon = Ui.Fusion }),
		Empty = #groups == 0 and e(OutlinedText, {
			Text = "You have no pets yet. Throw a treat to find some!",
			Color = Theme.TextMuted,
			Size = UDim2.new(1, 0, 0, 50),
			Position = UDim2.fromScale(0, 0.4),
		}),
		Groups = #groups > 0 and e("ScrollingFrame", {
			Size = UDim2.new(0, 3 * CELL + 2 * 14 + 30, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 10,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, grid),
		Preview = selected and e("Frame", {
			Size = UDim2.new(1, -(3 * CELL + 2 * 14 + 50), 1, 0),
			Position = UDim2.fromScale(1, 0),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = Theme.Panel.FaceBottom,
			BackgroundTransparency = 0.3,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 20) }),
			Padding = e("UIPadding", {
				PaddingTop = UDim.new(0, 10),
				PaddingBottom = UDim.new(0, 14),
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 10),
			}),
			Content = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, preview),
		}),
		Fx = fx and e(FusionFx, {
			Fx = fx,
			OnDone = function()
				setFx(nil)
			end,
		}),
	})
end

local function FusionWindow()
	if State.useCurrent() == Wizard.Windows.Fusion then
		return e(OpenWindow)
	end
	return nil
end

return FusionWindow
