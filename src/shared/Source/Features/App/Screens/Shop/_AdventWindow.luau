--!strict
-- Advent calendar window (#97; art restyle "make it much prettier, generate everything with
-- ChatGPT"). Every picture is generated art (gpt-image via the owner's ChatGPT account, PNGs in assets/ui/advent/,
-- ids in AssetsIds/Ui.Advent*): a wooden candy-cane board, a red title ribbon, and one door picture per state
-- (closed red, today gold, frozen future, opened niche, a present for Dec 24). The day number sits in the door's
-- round plaque; the reward icon peeks from the door's corner and pops out in the niche when the door opens.
-- Logic and remotes are unchanged (Logic/Advent.Status, Net "ClaimAdvent"); look numbers live in Config/Advent.Look.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local React = require(ReplicatedStorage.Packages.React)
local Shared = ReplicatedStorage.Shared
local Advent = require(Shared.Logic.Advent)
local Config = require(Shared.Config.Advent)
local Eggs = require(Shared.Config.Eggs)
local Format = require(Shared.Logic.Format)
local Notify = require(Shared.Features.Services.Notify.Notify)
local Pets = require(Shared.Config.Pets)
local Sound = require(Shared.Features.Services.SoundController.soundController)
local Treats = require(Shared.Config.Treats)
local Ui = require(Shared.Source.Game.AssetsIds.Ui)
local Juice = require(Shared.Features.Services.Juice.Juice)
local Common = script.Parent.Parent.Parent.Common
local Hud = require(Common.Hud)
local IconButton = require(Common.IconButton)
local OutlinedText = require(Common.OutlinedText)
local Theme = require(Common.Theme)
local UiScale = require(Common.UiScale)
local useUiScale = require(Common.useUiScale)
local Kit = require(script.Parent._Kit)
local State = require(script.Parent._State)

local e = React.createElement
local Look = Config.Look

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

-- Short reward line under an opened door (the door itself is small: two short lines at most).
local function rewardText(reward: Config.Reward): string
	if reward.Extra and reward.Extra.Kind == "Egg" then
		return `Pet + {Eggs.ById[reward.Extra.Id or ""].Name}`
	end
	local amount = reward.Amount or 1
	local id = reward.Id or ""
	if reward.Kind == "Cash" then
		return `{amount // 60}:{string.format("%02d", amount % 60)} cash`
	elseif reward.Kind == "Luck" then
		return `x{Config.LuckMultiplier} Luck {amount // 60}m`
	elseif reward.Kind == "Egg" then
		return `{amount}x {Eggs.ById[id].Name}`
	elseif reward.Kind == "Treat" then
		return if reward.Id then Treats.ById[id].Name else "Next food"
	elseif reward.Kind == "ZonePet" then
		local mutation = if reward.Mutation then reward.Mutation .. " " else ""
		return `{mutation}Top pet`
	end
	return Pets.ById[id].Name
end

-- The tooltip-free long form for the closed door's reward (Accessible text on the button).
local function rewardDetail(reward: Config.Reward): string
	if reward.Kind == "Cash" then
		local amount = reward.Amount or 0
		return `{amount // 60}:{string.format("%02d", amount % 60)} of plot income (min. {Format.Cash(Config.MinCash)})`
	elseif reward.Kind == "Treat" then
		return if reward.Id
			then `{Treats.ById[reward.Id].Name} (or cash if owned)`
			else "The next food you don't own yet (or cash if you own them all)"
	elseif reward.Kind == "ZonePet" then
		local mutation = if reward.Mutation then `{reward.Mutation} ` else ""
		return `A {mutation}rank {reward.Rank} pet of your best zone`
	end
	local text = if reward.Kind == "Pet" then Pets.ById[reward.Id or ""].Name else rewardText(reward)
	if reward.Extra then
		text ..= ` + {rewardDetail(reward.Extra)}`
	end
	return text
end

local function rewardIcon(reward: Config.Reward, props: { [string]: any })
	local kind = if reward.Kind == "ZonePet" then "Pet" else reward.Kind
	props.Image = (Ui :: any)["Advent" .. kind] or ""
	props.BackgroundTransparency = 1
	props.ScaleType = Enum.ScaleType.Fit
	return e("ImageLabel", props)
end

local function doorImage(number: number, status: Advent.Status, today: boolean): string
	if status == "Opened" then
		return Ui.AdventDoorOpen
	elseif number == Config.LastDoor then
		return Ui.AdventDoor24
	elseif today then
		return Ui.AdventDoorToday
	elseif status == "Locked" then
		return Ui.AdventDoorLocked
	end
	return Ui.AdventDoorClosed
end

-- A small rounded label at the bottom of a door (CLAIM! / OPEN! / the reward of an opened door).
local function Pill(props: { Text: string, Color: string, Name: string?, ZIndex: number })
	return e("Frame", {
		Size = UDim2.fromScale(Look.Pill.Width, Look.Pill.Height),
		Position = UDim2.fromScale(0.5, Look.Pill.Y),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = hex(props.Color),
		ZIndex = props.ZIndex,
	}, {
		Round = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Stroke = e("UIStroke", { Color = hex(Look.Outline), Thickness = 2.5 }),
		Text = e(OutlinedText, {
			Text = props.Text,
			Size = UDim2.fromScale(0.9, 0.86),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			StrokeThickness = 2,
			ZIndex = props.ZIndex + 1,
		}),
	})
end

local function Door(props: { Day: number, Number: number, Status: Advent.Status, OnClick: () -> () })
	local closed = React.useRef(nil :: ImageLabel?)
	local pop = React.useRef(nil :: UIScale?)
	local bob = React.useRef(nil :: UIScale?)
	local previous = React.useRef(props.Status)
	local today = props.Number == props.Day and props.Status == "Free"
	local open = props.Status == "Opened"
	local claimable = Advent.Claimable(props.Status)
	React.useEffect(function()
		local face = closed.current
		local reward = pop.current
		local breathe = bob.current
		local wasOpened = previous.current == "Opened"
		previous.current = props.Status
		if not face or not reward or not breathe then
			return
		end
		if open and not wasOpened then
			-- The closed door swings away (squeezed to its hinge on the left) and the reward pops out of the niche.
			Sound:PlaySFX(Config.OpenSound)
			face.Visible = true
			face.Size = UDim2.fromScale(1, 1)
			face.ImageTransparency = 0
			reward.Scale = 0.3
			local swing = TweenService:Create(face, TweenInfo.new(Look.OpenSeconds, Enum.EasingStyle.Quad), {
				Size = UDim2.fromScale(0, 1),
				ImageTransparency = 0.4,
			})
			local out = TweenService:Create(
				reward,
				TweenInfo.new(Look.PopSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.12),
				{ Scale = 1 }
			)
			swing:Play()
			out:Play()
			local done = swing.Completed:Connect(function()
				face.Visible = false
			end)
			return function()
				done:Disconnect()
				swing:Cancel()
				out:Cancel()
			end
		elseif claimable and not Juice.Reduced() then
			-- A claimable door breathes (today a bit more) so the eye finds it.
			local amount = if today then Look.TodayPulse else Look.MissedPulse
			local pulse = TweenService:Create(
				breathe,
				TweenInfo.new(Look.PulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Scale = 1 + amount }
			)
			pulse:Play()
			return function()
				pulse:Cancel()
				breathe.Scale = 1
			end
		end
		return nil
	end, { props.Status, today } :: { any })

	local reward = Config.Rewards[props.Number]
	local plaque = if props.Number == Config.LastDoor then Look.Plaque24 else Look.Plaque
	local locked = props.Status == "Locked"
	-- SOON only for future dates; a passed date not opened yet is claimable late.
	local status = if open then "" elseif locked then "SOON" elseif props.Status == "Missed" then "CLAIM!" else "OPEN!"
	local z = 31
	return e("TextButton", {
		LayoutOrder = props.Number,
		Text = "",
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = claimable,
		[React.Event.Activated] = props.OnClick,
		ZIndex = z,
	}, {
		Breathe = e("UIScale", { ref = bob }),
		-- The niche: always there under the closed door, so the swing reveals it.
		Opened = e("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = Ui.AdventDoorOpen,
			ScaleType = Enum.ScaleType.Fit,
			Visible = open,
			ZIndex = z,
		}, {
			Reward = e("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = z + 1,
			}, {
				Pop = e("UIScale", { ref = pop }),
				Icon = rewardIcon(reward, {
					Size = UDim2.fromScale(Look.OpenIcon, Look.OpenIcon),
					Position = UDim2.fromScale(0.52, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					ZIndex = z + 2,
				}),
			}),
			Date = e(OutlinedText, {
				Text = tostring(props.Number),
				Size = UDim2.fromScale(0.34, 0.22),
				Position = UDim2.fromScale(0.08, 0.2),
				StrokeThickness = 2,
				ZIndex = z + 3,
			}),
			Prize = open and e(Pill, { Text = rewardText(reward), Color = Look.OpenedPill, ZIndex = z + 3 }),
		}),
		Closed = e("ImageLabel", {
			ref = closed,
			Size = UDim2.fromScale(if open then 0 else 1, 1),
			BackgroundTransparency = 1,
			Image = doorImage(props.Number, props.Status, today),
			ImageColor3 = if props.Status == "Missed" then hex(Look.MissedTint) else Color3.new(1, 1, 1),
			ScaleType = Enum.ScaleType.Stretch,
			Visible = not open,
			ZIndex = z + 4,
		}, {
			-- the day in the round plaque of the door picture
			Number = e("TextLabel", {
				Text = tostring(props.Number),
				Size = UDim2.fromScale(plaque.Size, plaque.Size * 0.78),
				Position = UDim2.fromScale(plaque.X, plaque.Y),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Font = Theme.Font,
				TextScaled = true,
				TextColor3 = hex(if locked then Look.LockedNumber else Look.Number),
				ZIndex = z + 5,
			}),
			-- what is behind the door, peeking from its lower right corner
			Peek = rewardIcon(reward, {
				Size = UDim2.fromScale(Look.PeekIcon, Look.PeekIcon),
				Position = UDim2.fromScale(0.97, 0.97),
				AnchorPoint = Vector2.new(1, 1),
				ImageTransparency = if locked then 0.35 else 0,
				ZIndex = z + 6,
			}),
			Status = e("TextLabel", {
				-- kept for the Studio scenario: the text of the door's state
				Text = status,
				Visible = false,
				BackgroundTransparency = 1,
			}),
			Tag = (not locked and status ~= "") and e(Pill, {
				Text = status,
				Color = if today then Look.TodayPill else Look.MissedPill,
				ZIndex = z + 6,
			}),
		}),
		RewardText = e("StringValue", { Value = rewardDetail(reward) }),
	})
end

local function AdventWindow(props: { Day: number, Mask: number, LuckSeconds: number })
	local busy = React.useRef(false)
	local scale = useUiScale()
	local screen = UiScale.viewport()
	scale = math.min(scale, Look.MaxScreen * screen.X / Look.Width, Look.MaxScreen * screen.Y / Look.Height)
	local popIn = Juice.usePopIn()
	local egg = Hud.useOverlay("Egg")

	local tiles: { [string]: any } = {
		Grid = e("UIGridLayout", {
			FillDirectionMaxCells = Look.Columns, -- 8 x 3: cells stay >= 44 px on a 667x330 phone at 70% of the screen
			SortOrder = Enum.SortOrder.LayoutOrder,
			CellSize = UDim2.fromOffset(Look.Cell, Look.Cell),
			CellPadding = UDim2.fromOffset(Look.Gap.X, Look.Gap.Y),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	}
	local missed = 0
	for door = 1, Config.LastDoor do
		local status = Advent.Status(props.Day, props.Mask, door)
		missed += if status == "Missed" then 1 else 0
		tiles["Door" .. door] = e(Door, {
			Day = props.Day,
			Number = door,
			Status = status,
			OnClick = function()
				if busy.current or not Advent.Claimable(status) then
					return
				end
				busy.current = true
				Kit.Invoke("ClaimAdvent", function(ok, message)
					busy.current = false
					if not ok and message then
						Notify:ShowError(message)
					end
				end, door)
			end,
		})
	end

	local minutes = math.ceil(props.LuckSeconds / 60)
	local footer = if minutes > 0
		then `x{Config.LuckMultiplier} Luck active - {minutes} min left`
		elseif missed > 0 then `{missed} missed {if missed == 1 then "door" else "doors"} - claim them now!`
		elseif props.Day > Config.LastDoor then "Catch up through December 31 (UTC)."
		else "A new door opens at midnight UTC."

	return e("Frame", {
		Visible = not egg,
		Size = UDim2.fromOffset(Look.Width, Look.Height),
		Position = UDim2.fromScale(0.5, 0.54),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 30,
	}, {
		Scale = e("UIScale", {
			Scale = popIn:map(function(p: number)
				return scale * p
			end),
		}),
		Board = e("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = Ui.AdventPanel,
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(Look.Slice.Left, Look.Slice.Top, Look.Slice.Right, Look.Slice.Bottom),
			SliceScale = Look.Slice.Scale,
			ZIndex = 30,
		}, {
			Inner = e("Frame", {
				Size = UDim2.fromScale(Look.Inner.W, Look.Inner.H),
				Position = UDim2.fromScale(Look.Inner.X, Look.Inner.Y),
				BackgroundTransparency = 1,
				ZIndex = 31,
			}, {
				AdventDoors = e("Frame", {
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, Look.DoorsShare),
					ZIndex = 31,
				}, tiles),
				Footer = e(OutlinedText, {
					Text = footer,
					Size = UDim2.fromScale(0.9, 1 - Look.DoorsShare - 0.01),
					Position = UDim2.fromScale(0.5, 1),
					AnchorPoint = Vector2.new(0.5, 1),
					Color = hex(if minutes > 0 then Look.LuckText else Look.FooterText),
					ZIndex = 32,
				}),
			}),
		}),
		Banner = e("ImageLabel", {
			Size = UDim2.fromOffset(Look.Banner.W, Look.Banner.H),
			Position = UDim2.new(0.5, 0, 0, Look.Banner.Y),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Image = Ui.AdventBanner,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 40,
		}, {
			Title = e(OutlinedText, {
				Text = "Advent Calendar",
				Size = UDim2.fromScale(Look.Banner.TextW, Look.Banner.TextH),
				Position = UDim2.fromScale(0.5, Look.Banner.TextY),
				AnchorPoint = Vector2.new(0.5, 0.5),
				StrokeThickness = 4,
				ZIndex = 41,
			}),
		}),
		-- a layer above the board so the X is never drawn under the art (IconButton has no ZIndex prop)
		CloseLayer = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 45 }, {
			Close = e(IconButton, {
				Icon = "Close",
				-- the calendar can scale below 0.39: the close button still stays >= 44 px (invariant 6)
				Size = UDim2.fromOffset(math.max(112, math.ceil(46 / scale)), math.max(112, math.ceil(46 / scale))),
				Position = UDim2.new(1, 10, 0, Look.CloseY),
				AnchorPoint = Vector2.new(1, 0),
				OnClick = function()
					State.Close("Daily")
				end,
			}),
		}),
	})
end

return AdventWindow
