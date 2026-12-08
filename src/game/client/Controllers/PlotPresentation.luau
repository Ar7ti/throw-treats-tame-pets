--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Plot = require(ReplicatedStorage.Shared.Config.Plot)
local Dumbbells = require(ReplicatedStorage.Shared.Config.Dumbbells)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Signs = require(ReplicatedStorage.Shared.Logic.UpgradeSigns)
local TrainLevel = require(ReplicatedStorage.Shared.Logic.TrainLevel)
local SignConfig = require(ReplicatedStorage.Shared.Config.UpgradeSigns)
local SignCard = require(script.Parent._UpgradeSignCard)
local Theme = require(ReplicatedStorage.Shared.Source.Features.App.Common.Theme)

local PlotPresentation = {}
local player = Players.LocalPlayer
local signs: { [BillboardGui]: BasePart } = {}
local SIGN_REFRESH_SECONDS = 0.1

local CARD_STROKE = 2 -- px on the dumbbell sign's BillboardGui
local stationCards: { [BasePart]: SignCard.Card } = {}
local cash: number? = nil -- the local player's cash (nil until the data arrives: never red before)
local power: number? = nil -- the local player's Power: the XP / rep of the top tier grows with the level
local updates: { [() -> ()]: true } = {} -- every plot's update, re-run when the price colour may change

local function label(
	parent: Instance,
	name: string,
	text: string,
	color: Color3,
	position: UDim2,
	size: UDim2
): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.BackgroundTransparency = 1
	item.Font = Theme.Font
	item.Text = text
	item.TextColor3 = color
	item.TextScaled = true
	item.ZIndex = 2
	item.Position = position
	item.Size = size
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 2
	stroke.Parent = item
	item.Parent = parent
	return item
end

local function billboard(anchor: BasePart, name: string, size: UDim2, maxDistance: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = anchor
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = maxDistance
	gui.Size = size
	gui.Parent = anchor
	return gui
end

local function backing(gui: BillboardGui, position: UDim2, size: UDim2)
	local panel = Instance.new("Frame")
	panel.Name = "Backdrop"
	panel.Position = position
	panel.Size = size
	panel.BackgroundColor3 = Theme.Panel.Outline
	panel.BackgroundTransparency = 0.2
	panel.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = panel
	panel.Parent = gui
end

local function ownerSign(anchor: BasePart, owner: number): BillboardGui
	local studs = Plot.OwnerSign.Studs
	local gui = billboard(anchor, "PlotOwnerBillboard", UDim2.fromScale(studs, studs), Plot.OwnerSign.MaxDistance)
	signs[gui] = anchor
	gui.Destroying:Connect(function()
		signs[gui] = nil
	end)
	local ring = Instance.new("Frame")
	ring.Name = "GoldRing"
	ring.AnchorPoint = Vector2.new(0.5, 0)
	ring.Position = UDim2.fromScale(0.5, 0.02)
	ring.Size = UDim2.fromScale(0.52, 0.52)
	ring.BackgroundColor3 = Theme.Panel.FaceBottom
	ring.Parent = gui
	local circle = Instance.new("UICorner")
	circle.CornerRadius = UDim.new(0.5, 0)
	circle.Parent = ring
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.fromHex("#FFD361")
	outline.Thickness = 5
	outline.Parent = ring

	local head = Instance.new("ImageLabel")
	head.Name = "Headshot"
	head.BackgroundTransparency = 1
	head.Size = UDim2.fromScale(1, 1)
	head.Parent = ring
	circle:Clone().Parent = head
	backing(gui, UDim2.fromScale(0, 0.565), UDim2.fromScale(1, 0.22))
	label(gui, "OwnerName", "", Color3.new(1, 1, 1), UDim2.fromScale(0, 0.58), UDim2.fromScale(1, 0.19))
	label(gui, "IncomeRate", "", Color3.fromHex("#A0FF73"), UDim2.fromScale(0, 0.77), UDim2.fromScale(1, 0.2))

	task.spawn(function()
		for _ = 1, 3 do
			if not gui.Parent then
				return
			end
			local ok, url, ready = pcall(
				Players.GetUserThumbnailAsync,
				Players,
				owner,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size150x150
			)
			if ok and ready and gui.Parent then
				head.Image = url
				return
			end
			task.wait(1)
		end
	end)
	return gui
end

local function showStation(plot: Model, station: Model, visible: boolean, hidden: Folder)
	if not visible then
		station.Parent = hidden
		return
	end
	station.Parent = plot
	-- The equipment itself is the dumbbell stand of the owner's tier (Controllers/Training/DumbbellStands, #47).
	-- Station signs (#48, #68): sizes from Config/Dumbbells.Signs; text kept inside the plate; both hide while the
	-- owner trains (the training camera looks straight at them and they covered the owner sign behind).
	local config = Dumbbells.Signs
	local training = player:GetAttribute("Training") == true
	local anchor = station:FindFirstChild("PriceAnchor")
	if anchor and anchor:IsA("BasePart") then
		-- the tap-to-buy card of
		-- Controllers/_UpgradeSignCard over the BUY circle: "Upgrade Dumbbells" / "Level N > Level N+1" / the XP per
		-- rep now -> next / a big BUY button with the next tier's price, green when the owner's cash covers it (a
		-- tap buys it, Services/UpgradeSigns), red when not, grey MAX at the last tier.
		local card = stationCards[anchor]
		if not card then
			local size = SignConfig.DumbbellCard
			local gui = billboard(anchor, "StationPrice", UDim2.fromScale(size.X, size.Y), config.MaxDistance)
			gui.StudsOffsetWorldSpace = Vector3.new(0, size.Up, 0)
			gui.Active = true
			local built = SignCard.Build(gui, "Dumbbell", CARD_STROKE)
			SignCard.Mount(gui, anchor, "StationPrice", plot.Name)
			stationCards[anchor] = built
			gui.Destroying:Connect(function()
				stationCards[anchor] = nil
			end)
			card = built
		end
		if card then
			local sign = Signs.Dumbbell(plot:GetAttribute("DumbbellTier"), cash, power)
			local mine = plot:GetAttribute("Owner") == player.UserId
			SignCard.Render(card, sign, mine)
			-- another player's upgrade sign is never shown on this client
			card.Gui.Enabled = mine and not training
		end
	end
	-- The sign over the blue ring says what the ring is for.
	local ring = station:FindFirstChild(Dumbbells.TrainPad.Anchor)
	if ring and ring:IsA("BasePart") then
		local train = ring:FindFirstChild("StationTrain")
		if not train then
			local created = billboard(
				ring,
				"StationTrain",
				UDim2.fromScale(config.TrainStuds.X, config.TrainStuds.Y),
				config.MaxDistance
			)
			created.StudsOffsetWorldSpace = Vector3.new(0, config.TrainHeight, 0)
			backing(created, UDim2.new(), UDim2.fromScale(1, 1))
			label(
				created,
				"Text",
				config.TrainText,
				Color3.fromHex("#8FD8FF"),
				UDim2.fromScale(0.08, 0.1),
				UDim2.fromScale(0.84, 0.8)
			)
			train = created
		end
		if train:IsA("BillboardGui") then
			train.Enabled = not training
		end
	end
end

local function watch(plot: Model, hidden: Folder): () -> ()
	local sign: BillboardGui? = nil
	local signOwner: number? = nil
	local station: Model? = nil

	local function update()
		local owner = plot:GetAttribute("Owner")
		local anchor = plot:FindFirstChild("OwnerSign")
		if sign and (owner ~= signOwner or sign.Parent ~= anchor) then
			sign:Destroy()
			sign = nil
		end
		if anchor and anchor:IsA("BasePart") and type(owner) == "number" and owner > 0 then
			if not sign then
				sign = ownerSign(anchor, owner)
				signOwner = owner
			end
			local name = plot:GetAttribute("OwnerName")
			local rate = plot:GetAttribute("IncomeRate")
			local ownerLabel = sign:FindFirstChild("OwnerName") :: TextLabel
			ownerLabel.Text = if type(name) == "string" then name else ""
			local incomeLabel = sign:FindFirstChild("IncomeRate") :: TextLabel
			incomeLabel.Text = Format.Cash(if type(rate) == "number" then rate else 0) .. "/s"
		end

		local child = plot:FindFirstChild("Station")
		if child and child:IsA("Model") then
			station = child
		end
		if station and station.Parent then
			showStation(plot, station, owner == player.UserId, hidden)
		end
	end

	local connections = {}
	for _, name in { "Owner", "OwnerName", "IncomeRate", "DumbbellTier" } do
		table.insert(connections, plot:GetAttributeChangedSignal(name):Connect(update))
	end
	table.insert(connections, player:GetAttributeChangedSignal("Training"):Connect(update))
	table.insert(
		connections,
		plot.DescendantAdded:Connect(function(child)
			if child.Name == "Station" or child.Name == "OwnerSign" or child.Name == "PriceAnchor" then
				update()
			end
		end)
	)
	update()
	updates[update] = true
	return function()
		updates[update] = nil
		for _, connection in connections do
			connection:Disconnect()
		end
		if sign then
			sign:Destroy()
		end
		if station and station.Parent == hidden then
			station.Parent = plot
		end
	end
end

function PlotPresentation:Start()
	local map = workspace:WaitForChild("Map", 10)
	local plots = map and map:WaitForChild("Plots", 10)
	if not plots then
		return
	end
	-- Keep owner signs from filling the screen up close: inside FullSizeStuds the sign scales with the distance,
	-- so its on-screen size stays as it is at FullSizeStuds.
	local nextRefresh = 0
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local camera = workspace.CurrentCamera
		if now < nextRefresh or not camera then
			return
		end
		nextRefresh = now + SIGN_REFRESH_SECONDS
		local cfg = Plot.OwnerSign
		for gui, anchor in signs do
			local distance = (camera.CFrame.Position - anchor.Position).Magnitude
			local studs = cfg.Studs * math.clamp(distance / cfg.FullSizeStuds, 0.15, 1)
			gui.Size = UDim2.fromScale(studs, studs)
		end
	end)
	local hidden = Instance.new("Folder")
	hidden.Name = "HiddenPlotStations"
	hidden.Parent = ReplicatedStorage

	local cleanups: { [Instance]: () -> () } = {}
	local function bind(child: Instance)
		if child:IsA("Model") and not cleanups[child] then
			cleanups[child] = watch(child, hidden)
		end
	end
	plots.ChildAdded:Connect(bind)
	plots.ChildRemoved:Connect(function(child)
		if cleanups[child] then
			cleanups[child]()
			cleanups[child] = nil
		end
	end)
	for _, child in plots:GetChildren() do
		bind(child)
	end

	-- the BUY price turns red / green with the owner's cash (Data.client yields until the data arrives); it is
	-- re-drawn only when the colour can change (income ticks every second).
	local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).client
	local function nextPrice(): number?
		for plot in cleanups do
			if plot:GetAttribute("Owner") == player.UserId then
				local nextTier = Dumbbells.Next(plot:GetAttribute("DumbbellTier"))
				return nextTier and nextTier.Price
			end
		end
		return nil
	end
	local function redraw()
		for update in updates do
			update()
		end
	end
	power = Data.Power()
	Data.Power.Changed(function()
		local before, now = power, Data.Power()
		power = now
		-- only a level-up changes the top tier's XP / rep
		if type(before) == "number" and type(now) == "number" and TrainLevel.Of(before) == TrainLevel.Of(now) then
			return
		end
		redraw()
	end)
	cash = Data.Cash()
	Data.Cash.Changed(function()
		local before, now = cash, Data.Cash()
		cash = now
		local price = nextPrice()
		if price and type(before) == "number" and type(now) == "number" and (before >= price) == (now >= price) then
			return
		end
		redraw()
	end)
	redraw()
end

return PlotPresentation
