-- Pet Index:
-- zone list on the left (our 6 zones, zone colour panels, n/8), the zone's 8 cards in rarity colours (3D PetIcon
-- when discovered, a dark silhouette + "???" when not), the progress bar, a detail panel (model, name, rarity, $/s,
-- Rewards: cash + power, CLAIM!) and CLAIM ALL (N)! at the bottom. Rewards and rules: Config/IndexRewards +
-- Logic/IndexRewards; the server pays (Services/IndexRewards: IndexClaim / IndexClaimAll), the window only asks.
-- Zone complete (2026-11-27, Config/ZoneComplete, Logic/ZoneComplete): a zone with all 8 pets found turns gold on
-- its button ("CLAIM" + badge, then "COMPLETE"), its progress bar becomes the gold ZONE COMPLETE! CLAIM button (Net
-- IndexClaimZone: cash + a boost item, from zone 7 + 5% income) and, once claimed, a gold bar; the title bar shows the total "Zone bonus +N% income"
-- (player attribute ZoneBonus, server-published).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Common = script.Parent.Parent.Parent.Common
local GameButton = require(Common.GameButton)
local MenuIcon = require(Common.MenuIcon)
local OutlinedText = require(Common.OutlinedText)
local PetIcon = require(Common.PetIcon)
local Theme = require(Common.Theme)
local useDataValue = require(Common.useDataValue)
local usePlayerAttribute = require(Common.usePlayerAttribute)
local ZoneConfig = require(ReplicatedStorage.Shared.Config.ZoneComplete)
local ZoneLogic = require(ReplicatedStorage.Shared.Logic.ZoneComplete)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local Config = require(ReplicatedStorage.Shared.Config.IndexRewards)
local HudConfig = require(ReplicatedStorage.Shared.Config.Hud)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Logic = require(ReplicatedStorage.Shared.Logic.IndexRewards)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local Kit = require(script.Parent.Parent.Shop._Kit)
local ShopKit = require(script.Parent.Parent.Shop._ShopKit)
local State = require(script.Parent.Parent.Shop._State)

local e = React.createElement
local W = Config.Window
local GAP = 12
local ZLOOK = ZoneConfig.Look
local GOLD = Color3.fromHex(ZLOOK.Gold)
local GOLD_COLORS = {
	Top = Color3.fromHex(ZLOOK.Gold2),
	Bottom = GOLD,
	Lip = Color3.fromHex(ZLOOK.GoldDark),
	Outline = Theme.Panel.Outline,
	TextStroke = Theme.Panel.Outline,
}

local function rarityColor(id: string): Color3
	local rarity = Rarities.ById[id]
	return if rarity then Color3.fromHex(rarity.Color) else Theme.Text
end

-- A zone panel: a little scene (sky in the zone colour, snowy hills) with the zone's best discovered pet rendered big
-- on the right (Common/PetIcon, the real model; a silhouette of its first pet while nothing is found), the name and
-- n/8 on the left.
local function ZoneButton(
	props: {
		Zone: any,
		Found: number,
		Total: number,
		Pending: number,
		Selected: boolean,
		Height: number,
		LayoutOrder: number,
		ShowPet: string?,
		Silhouette: boolean,
		Complete: string?, -- "Claim" (all found, not claimed) | "Done" (claimed) | nil
		OnClick: () -> (),
	}
)
	local color = Color3.fromHex(props.Zone.Color)
	local art = Config.ZoneArt[props.Zone.Id] or {}
	local sky = Color3.fromHex(art.Sky or props.Zone.Color)
	local ground = Color3.fromHex(art.Ground or "#FFFFFF")
	return e(GameButton, {
		Colors = {
			Top = color,
			Bottom = color:Lerp(Color3.fromRGB(20, 40, 90), 0.45),
			Lip = color:Lerp(Color3.new(0, 0, 0), 0.5),
			Outline = if props.Selected
				then Color3.new(1, 1, 1)
				elseif props.Complete then GOLD
				else Theme.Panel.Outline,
			TextStroke = Theme.Panel.Outline,
		},
		Size = UDim2.new(1, -14, 0, props.Height),
		LayoutOrder = props.LayoutOrder,
		Badge = if props.Pending > 0 then tostring(props.Pending) else nil,
		OnClick = props.OnClick,
	}, {
		Scene = e("Frame", {
			Size = UDim2.new(1, -10, 1, -14),
			Position = UDim2.fromOffset(5, 5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ClipsDescendants = true,
			ZIndex = 5,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 14) }),
			Sky = e("UIGradient", {
				Color = ColorSequence.new(sky:Lerp(Color3.fromRGB(30, 50, 120), 0.35), sky),
				Rotation = 90,
			}),
			HillBack = e("Frame", {
				Size = UDim2.fromScale(0.9, 0.7),
				Position = UDim2.fromScale(0.75, 0.82),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = ground:Lerp(sky, 0.35),
				ZIndex = 0, -- siblings: under the pet viewport (ZIndex 1)
			}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
			HillFront = e("Frame", {
				Size = UDim2.fromScale(1.1, 0.7),
				Position = UDim2.fromScale(0.2, 0.74),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = ground,
				ZIndex = 0,
			}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
			Pet = props.ShowPet and e(PetIcon, {
				PetId = props.ShowPet,
				Mutation = "None",
				Silhouette = props.Silhouette,
				Size = UDim2.fromScale(0.5, 1),
				Position = UDim2.fromScale(0.5, 0),
			}),
		}),
		Name_ = e(OutlinedText, {
			Text = props.Zone.Name,
			Size = UDim2.fromScale(0.88, 0.4), -- over the scene: the pet sits lower right
			Position = UDim2.fromScale(0.06, 0.08),
			XAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 4,
			ZIndex = 8,
		}),
		-- zone complete: a gold rim inside the scene and a gold word under the count
		GoldRim = props.Complete and e("Frame", {
			Size = UDim2.new(1, -10, 1, -14),
			Position = UDim2.fromOffset(5, 5),
			BackgroundTransparency = 1,
			ZIndex = 7,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 14) }),
			Stroke = e("UIStroke", { Color = GOLD, Thickness = 5 }),
		}),
		Complete = props.Complete and e("Frame", {
			Size = UDim2.fromScale(0.5, 0.26),
			Position = UDim2.fromScale(0.04, 0.88),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = if props.Complete == "Claim" then GOLD else Color3.fromHex(ZLOOK.GoldDark),
			ZIndex = 8,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", { Color = Theme.Panel.Outline, Thickness = 2 }),
			Label = e(OutlinedText, {
				Text = if props.Complete == "Claim" then ZLOOK.Claim else ZLOOK.Complete,
				Size = UDim2.fromScale(0.9, 0.8),
				Position = UDim2.fromScale(0.05, 0.1),
				StrokeThickness = 2,
				ZIndex = 9,
			}),
		}),
		Count = e(OutlinedText, {
			Text = `{props.Found}/{props.Total}`,
			Size = UDim2.fromScale(0.36, if props.Complete then 0.22 else 0.32),
			Position = UDim2.fromScale(0.06, if props.Complete then 0.42 else 0.54),
			XAlignment = Enum.TextXAlignment.Left,
			Color = if props.Found >= props.Total then Color3.fromRGB(255, 226, 60) else Theme.Text,
			StrokeThickness = 4,
			ZIndex = 8,
		}),
	})
end

local function PetCard(
	props: {
		Pet: any,
		Discovered: boolean,
		Claimable: boolean,
		Selected: boolean,
		Width: number,
		Height: number,
		LayoutOrder: number,
		MinText: number, -- #219: Config/Hud.MinTextPx (screen px) for the rarity band; names keep fitting their card
		OnClick: () -> (),
	}
)
	local color = rarityColor(props.Pet.Rarity)
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.fromOffset(props.Width, props.Height),
		BackgroundColor3 = Color3.new(1, 1, 1),
		[React.Event.Activated] = props.OnClick,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 16) }),
		Stroke = e("UIStroke", {
			Color = if props.Selected then Color3.new(1, 1, 1) else color:Lerp(Color3.new(1, 1, 1), 0.25),
			Thickness = if props.Selected then 7 else 5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		-- inner glow in the rarity colour so grey / green / blue / purple read apart at a glance
		Glow = e("Frame", {
			Size = UDim2.new(1, -10, 1, -10),
			Position = UDim2.fromOffset(5, 5),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 12) }),
			Stroke = e("UIStroke", {
				Color = color:Lerp(Color3.new(1, 1, 1), 0.55),
				Thickness = 3,
				Transparency = 0.35,
			}),
		}),
		RarityBand = e("Frame", {
			Size = UDim2.new(1, -16, 0, 34),
			Position = UDim2.new(0, 8, 1, -8),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.55),
			BackgroundTransparency = 0.15,
			ZIndex = 3,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Label = e(OutlinedText, {
				Text = props.Pet.Rarity,
				Size = UDim2.fromScale(0.9, 0.86),
				Position = UDim2.fromScale(0.05, 0.07),
				Color = color:Lerp(Color3.new(1, 1, 1), 0.35),
				ZIndex = 4,
				MinTextSize = props.MinText,
			}),
		}),
		Gradient = e("UIGradient", {
			Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.2), color:Lerp(Color3.new(0, 0, 0), 0.45)),
			Rotation = 90,
		}),
		Icon = e(PetIcon, {
			PetId = props.Pet.Id,
			Mutation = "None",
			Silhouette = not props.Discovered,
			Size = UDim2.new(1, -16, 1, -96),
			Position = UDim2.fromOffset(8, 50),
		}),
		Name_ = e(OutlinedText, {
			Text = if props.Discovered then props.Pet.Name else W.Hidden,
			Size = UDim2.new(1, -12, 0, 42),
			Position = UDim2.fromOffset(6, 6),
			ZIndex = 3,
		}),
		Badge = props.Claimable and e("Frame", {
			Size = UDim2.fromOffset(44, 44),
			Position = UDim2.new(1, -6, 1, -46),
			AnchorPoint = Vector2.new(1, 1),
			BackgroundColor3 = Theme.Badge.Face,
			ZIndex = 4,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Stroke = e("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 3 }),
			Label = e(OutlinedText, {
				Text = "!",
				Size = UDim2.fromScale(0.7, 0.7),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				ZIndex = 5,
			}),
		}),
	})
end

local function RewardChip(props: { Icon: string, Text: string, LayoutOrder: number })
	return e("Frame", {
		LayoutOrder = props.LayoutOrder,
		Size = UDim2.fromOffset(150, 120),
		BackgroundColor3 = Theme.Panel.FaceBottom,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 14) }),
		Stroke = e("UIStroke", { Color = Theme.Style.Stroke.Rim, Thickness = 2 }),
		Icon = e(MenuIcon, {
			Name = props.Icon,
			Size = UDim2.fromScale(0.62, 0.6),
			Position = UDim2.fromScale(0.19, 0.04),
		}),
		Label = e(OutlinedText, {
			Text = props.Text,
			Size = UDim2.fromScale(0.94, 0.32),
			Position = UDim2.fromScale(0.03, 0.64),
			ZIndex = 3,
		}),
	})
end

local function IndexBody()
	local scale = ShopKit.useWindowScale(W.Width, W.Height, 0.96)
	local index = useDataValue({ "Index" }) or {}
	local claimed = useDataValue({ "IndexClaimed" }) or {}
	local zonesClaimed = useDataValue({ "ZoneComplete" }) or {}
	local zoneBonus = tonumber(usePlayerAttribute(ZoneConfig.Attribute)) or 0
	local zone, setZone = React.useState(1)
	local selected, setSelected = React.useState(nil :: string?)
	local busy = React.useRef(false)
	local pop = Juice.usePopIn()

	local buttonH = ShopKit.atLeast(110, 46, scale)
	local contentW, contentH = W.Width - 44, W.Height - 152
	local zonesW, detailW = 300, 400
	local gridW = contentW - zonesW - detailW - 2 * GAP
	local pets = Logic.ZonePets(zone)
	local cols = 4
	local cardW = math.floor((gridW - (cols - 1) * GAP) / cols)
	local barH = 64
	local gridH = contentH - buttonH - barH - 3 * GAP
	local cardH = math.floor((gridH - GAP) / 2)
	local pending = Logic.Pending(index, claimed)

	local selectedId = selected
	if not selectedId or not Logic.InIndex(selectedId) then
		selectedId = pets[1] and pets[1].Id
	end

	local function claim(petId: string)
		if busy.current then
			return
		end
		busy.current = true
		Kit.Invoke("IndexClaim", function()
			busy.current = false
		end, petId)
	end

	local zoneList: { [string]: any } = {
		Layout = e("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }),
	}
	for zoneIndex, info in Zones.List do
		local found, total = Logic.Progress(index, zoneIndex)
		-- the zone's best discovered pet, else a silhouette of its first one
		local zonePets = Logic.ZonePets(zoneIndex)
		local showPet, silhouette = zonePets[1] and zonePets[1].Id, true
		for i = #zonePets, 1, -1 do
			if Logic.Discovered(index, zonePets[i].Id) then
				showPet, silhouette = zonePets[i].Id, false
				break
			end
		end
		local zonePending = 0
		for _, petId in pending do
			if Pets.ById[petId].Zone == zoneIndex then
				zonePending += 1
			end
		end
		local zoneState = ZoneLogic.CanClaim(index, zonesClaimed, info.Id)
		if zoneState == "Ok" then
			zonePending += 1
		end
		zoneList["Z" .. zoneIndex] = e(ZoneButton, {
			Zone = info,
			Found = found,
			Total = total,
			Pending = zonePending,
			Selected = zoneIndex == zone,
			ShowPet = showPet,
			Silhouette = silhouette,
			Complete = if zoneState == "Ok" then "Claim" elseif zoneState == "Claimed" then "Done" else nil,
			Height = math.max(buttonH, 140),
			LayoutOrder = zoneIndex,
			OnClick = function()
				setZone(zoneIndex)
				setSelected(nil)
			end,
		})
	end

	local grid: { [string]: any } = {
		Grid = e("UIGridLayout", {
			CellSize = UDim2.fromOffset(cardW, cardH),
			CellPadding = UDim2.fromOffset(GAP, GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for rank, pet in pets do
		local discovered = Logic.Discovered(index, pet.Id)
		grid[pet.Id] = e(PetCard, {
			Pet = pet,
			Discovered = discovered,
			Claimable = Logic.CanClaim(index, claimed, pet.Id) == "Ok",
			Selected = pet.Id == selectedId,
			Width = cardW,
			Height = cardH,
			MinText = HudConfig.MinTextPx,
			LayoutOrder = rank,
			OnClick = function()
				setSelected(pet.Id)
			end,
		})
	end
	local found, total = Logic.Progress(index, zone)
	local zoneInfo = Zones.List[zone]
	local zoneState = if zoneInfo then ZoneLogic.CanClaim(index, zonesClaimed, zoneInfo.Id) else "NoZone"

	-- Detail panel
	local detail: { [string]: any } = {}
	local pet = selectedId and Pets.ById[selectedId]
	if pet then
		local discovered = Logic.Discovered(index, pet.Id)
		local reward = Logic.Reward(pet.Id)
		local state = Logic.CanClaim(index, claimed, pet.Id)
		detail.View = e(PetIcon, {
			PetId = pet.Id,
			Mutation = "None",
			Silhouette = not discovered,
			Size = UDim2.new(1, -20, 0, 210),
			Position = UDim2.fromOffset(10, 8),
		})
		detail.Name_ = e(OutlinedText, {
			Text = if discovered then pet.Name else W.Hidden,
			Size = UDim2.new(1, -20, 0, 50),
			Position = UDim2.fromOffset(10, 220),
			StrokeThickness = 4,
		})
		detail.Rarity = e(OutlinedText, {
			Text = pet.Rarity,
			Size = UDim2.new(1, -20, 0, 40),
			Position = UDim2.fromOffset(10, 270),
			Color = rarityColor(pet.Rarity),
		})
		detail.Rate = e(OutlinedText, {
			Text = `{Format.Cash(pet.IncomePerSec)}/s`,
			Size = UDim2.new(1, -20, 0, 42),
			Position = UDim2.fromOffset(10, 312),
			Color = Color3.fromRGB(110, 255, 110),
		})
		detail.RewardsTitle = e(OutlinedText, {
			Text = "Rewards:",
			Size = UDim2.new(1, -20, 0, 34),
			Position = UDim2.fromOffset(10, 360),
			XAlignment = Enum.TextXAlignment.Left,
		})
		detail.Rewards = reward
			and e("Frame", {
				Size = UDim2.new(1, -20, 0, 120),
				Position = UDim2.fromOffset(10, 398),
				BackgroundTransparency = 1,
			}, {
				Layout = e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 12),
				}),
				Cash = e(RewardChip, { Icon = "Cash", Text = Format.Cash(reward.Cash), LayoutOrder = 1 }),
				Power = e(RewardChip, { Icon = "Power", Text = "+" .. Format.Short(reward.Power), LayoutOrder = 2 }),
			})
		detail.Claim = e(Kit.Button, {
			Text = if state == "Ok" then "CLAIM!" elseif state == "Claimed" then "CLAIMED" else "NOT FOUND",
			Colors = if state == "Ok" then Theme.Colors.Green else Theme.Colors.Gray,
			Size = UDim2.new(1, -30, 0, buttonH),
			Position = UDim2.new(0.5, 0, 1, -12),
			AnchorPoint = Vector2.new(0.5, 1),
			OnClick = function()
				if state == "Ok" then
					claim(pet.Id)
				end
			end,
		})
	end

	return e(ShopKit.HeaderWindow, {
		Name = W.Name,
		Title = W.Title,
		Width = W.Width,
		Height = W.Height,
		MaxScreen = 0.96,
		Color = W.HeaderColor,
		Color2 = W.HeaderColor2,
		Scale = scale,
		-- the total zone bonus, only once there is one (server attribute ZoneBonus)
		HeaderButton = zoneBonus > 0 and e("Frame", {
			Size = UDim2.fromOffset(ShopKit.atLeast(430, 46, scale), ShopKit.atLeast(80, 30, scale)),
			BackgroundColor3 = GOLD,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Stroke = e("UIStroke", { Color = Theme.Panel.Outline, Thickness = 3 }),
			ZoneBonusLabel = e(OutlinedText, {
				Text = string.format(ZLOOK.HeaderBonus, ZoneLogic.Percent(zoneBonus)),
				Size = UDim2.fromScale(0.9, 0.7),
				Position = UDim2.fromScale(0.05, 0.15),
				StrokeThickness = 3,
			}),
		}) or nil,
	}, {
		Zones = e("ScrollingFrame", {
			Size = UDim2.new(0, zonesW, 1, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 8,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
		}, {
			Pad = e("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 4) }),
			List = e(
				"Frame",
				{ Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 },
				zoneList
			),
		}),
		Grid = e("Frame", {
			Size = UDim2.fromOffset(gridW, gridH),
			Position = UDim2.fromOffset(zonesW + GAP, 0),
			BackgroundTransparency = 1,
		}, {
			Scale = e("UIScale", {
				Scale = pop:map(function(p: number)
					return 0.92 + 0.08 * p
				end),
			}),
			Cards = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, grid),
		}),
		ZoneClaim = zoneState == "Ok" and e(Kit.Button, {
			Text = string.format(ZLOOK.ClaimButton, ZoneLogic.RewardText(zone)),
			Colors = GOLD_COLORS,
			Size = UDim2.fromOffset(gridW, barH),
			Position = UDim2.fromOffset(zonesW + GAP, gridH + GAP),
			OnClick = function()
				if busy.current or not zoneInfo then
					return
				end
				busy.current = true
				Kit.Invoke("IndexClaimZone", function()
					busy.current = false
				end, zoneInfo.Id)
			end,
		}),
		Bar = zoneState ~= "Ok" and e("Frame", {
			Size = UDim2.fromOffset(gridW, barH),
			Position = UDim2.fromOffset(zonesW + GAP, gridH + GAP),
			BackgroundColor3 = Color3.fromRGB(10, 14, 26),
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 14) }),
			Fill = e("Frame", {
				Size = UDim2.fromScale(if total > 0 then found / total else 0, 1),
				BackgroundColor3 = if zoneState == "Claimed" then GOLD else Color3.fromRGB(70, 210, 70),
			}, { Corner = e("UICorner", { CornerRadius = UDim.new(0, 14) }) }),
			Label = e(OutlinedText, {
				-- one line: "ZONE COMPLETE! Got $177K + Cash Potion" (+ "+5% income" from zone 7), wide enough to read
				Text = if zoneState ~= "Claimed"
					then `{found}/{total}`
					else string.format(ZLOOK.Claimed, ZoneLogic.RewardText(zone)),
				Size = if zoneState == "Claimed" then UDim2.fromScale(0.94, 0.72) else UDim2.fromScale(0.5, 0.8),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				ZIndex = 3,
			}),
		}),
		ClaimAll = e(Kit.Button, {
			Text = if #pending > 0 then `CLAIM ALL ({#pending})!` else "CLAIM ALL",
			Colors = if #pending > 0 then Theme.Colors.Blue else Theme.Colors.Gray,
			Size = UDim2.fromOffset(gridW, buttonH),
			Position = UDim2.fromOffset(zonesW + GAP, contentH - buttonH),
			OnClick = function()
				if #pending > 0 and not busy.current then
					busy.current = true
					Kit.Invoke("IndexClaimAll", function()
						busy.current = false
					end)
				end
			end,
		}),
		Detail = e("Frame", {
			Size = UDim2.fromOffset(detailW, contentH),
			Position = UDim2.fromScale(1, 0),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = Color3.fromRGB(22, 52, 40),
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 18) }),
			Stroke = e("UIStroke", { Color = Color3.fromRGB(60, 200, 90), Thickness = 4 }),
			Body = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, detail),
		}),
	})
end

local function IndexWindow()
	local current = State.useCurrent()
	if current ~= W.Name then
		return nil
	end
	return e(IndexBody)
end

return IndexWindow
