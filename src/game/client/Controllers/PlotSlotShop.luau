--!strict
-- The slot shop by every plot (B2, 2026-11-25), local side. The server builds Plot<N>.SlotShop (Services/PlotSlots:
-- sign board, yellow circle, hold-E prompt) and publishes plot attributes PlotSlots / PlotSlotsMax / SlotPrice
-- (0 = MAX). This controller only draws them, and only for the plot's OWNER (on every other plot the whole shop
-- is parked outside Workspace on this client, see `place`):
-- * the board (both faces; "the player just taps the green thing"): the tap-to-buy
-- card of Controllers/_UpgradeSignCard: "Upgrade Pen" / "Level N > Level N+1" / "5 > 6 pet slots" / a big BUY
-- button with the price, green when the owner's cash covers it (a tap buys, Services/UpgradeSigns), red when not
-- (a tap says how much is missing), grey MAX at the cap. Words from Logic/UpgradeSigns, look in
-- Config/UpgradeSigns;
-- * over the circle: only a drawn yellow arrow pointing down at it while a slot is for sale (fix round: the old
-- price + "+1 Pet Slot" billboard repeated the card in another style, two prices on screen); none at the cap;
-- * the prompt: off on other players' plots (only the owner may buy); the hold per input and the lit circle are
-- Controllers/UpgradeCircles.
-- Bounded: one connection set per plot; the owner's cash and the input kind re-draw only the own plot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Plot = require(ReplicatedStorage.Shared.Config.Plot)
local Signs = require(ReplicatedStorage.Shared.Logic.UpgradeSigns)
local SignCard = require(script.Parent._UpgradeSignCard)
local Theme = require(ReplicatedStorage.Shared.Source.Features.App.Common.Theme)

local PlotSlotShop = { Priority = 82 }

local Shop = Plot.SlotShop
local Look = Shop.Look
local MAP_WAIT_SECONDS = 30
local PIXELS_PER_STUD = 50 -- the board's SurfaceGui: Sign.Width x Sign.Height studs = 350 x 210 px
local CARD_STROKE = 3 -- px on the board's SurfaceGui

local HIDDEN_FOLDER = "HiddenSlotShops" -- ReplicatedStorage: other plots' shops, parked on this client

local player = Players.LocalPlayer
local bound: { [Model]: { RBXScriptConnection } } = {}
local shops: { [Model]: Instance } = {} -- each plot's SlotShop, also while it is parked
local hidden: Folder? = nil
local boardCards: { [BasePart]: SignCard.Card } = {} -- each board half's card (its gui lives in PlayerGui)
local cash: number? = nil -- the local player's cash (nil until the data arrives: never red before)

-- A filled triangle pointing down (same drawing as the dumbbell BUY billboard): two squares turned 45 degrees whose
-- upper halves a gradient hides.
local function downArrow(parent: Instance, position: UDim2, size: UDim2)
	local holder = Instance.new("Frame")
	holder.Name = "Arrow"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.BackgroundTransparency = 1
	holder.Position = position
	holder.Size = size
	holder.ZIndex = 2
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 2
	aspect.Parent = holder
	local function layer(name: string, color: Color3, scale: number, y: number, z: number)
		local square = Instance.new("Frame")
		square.Name = name
		square.AnchorPoint = Vector2.new(0.5, 0.5)
		square.Position = UDim2.fromScale(0.5, y)
		square.Size = UDim2.fromScale(0.7071 * scale, 1.4142 * scale)
		square.Rotation = 45
		square.BackgroundColor3 = color
		square.BorderSizePixel = 0
		square.ZIndex = z
		local cut = Instance.new("UIGradient")
		cut.Rotation = 45
		cut.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.499, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		cut.Parent = square
		square.Parent = holder
	end
	layer("Edge", Theme.Panel.Outline, 1.32, -0.12, 2)
	layer("Fill", Color3.fromHex(Look.ArrowColor), 1, 0, 3)
	holder.Parent = parent
end

-- The board text: one SurfaceGui on the Front face of each board half (Services/PlotSlots): Board (turned to the buy
-- circle) and BoardBack (seen from the plot).
local function boardGui(plot: Model, board: BasePart, name: string, face: Enum.NormalId): SignCard.Card
	local found = boardCards[board]
	if found and found.Gui.Parent then
		return found
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.LightInfluence = 0
	gui.MaxDistance = Look.MaxDistance
	gui.Active = true -- the BUY button takes clicks and taps
	local card = SignCard.Build(gui, "Slots", CARD_STROKE)
	boardCards[board] = card
	gui.Destroying:Connect(function()
		if boardCards[board] == card then
			boardCards[board] = nil
		end
	end)
	SignCard.Mount(gui, board, name, plot.Name)
	return card
end

local function priceGui(touch: BasePart): BillboardGui
	local found = touch:FindFirstChild("SlotPrice")
	if found and found:IsA("BillboardGui") then
		return found
	end
	local size = Look.Billboard
	local gui = Instance.new("BillboardGui")
	gui.Name = "SlotPrice"
	gui.Adornee = touch
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = Look.MaxDistance
	gui.Size = UDim2.fromScale(size.X, size.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, size.Up, 0)
	downArrow(gui, UDim2.fromScale(0.5, 0.1), UDim2.fromScale(0.9, 0.8))
	gui.Parent = touch
	return gui
end

local function promptOf(shop: Instance): ProximityPrompt?
	local touch = shop:FindFirstChild("Touch")
	local prompt = touch and touch:FindFirstChild(Shop.Prompt.Name)
	return if prompt and prompt:IsA("ProximityPrompt") then prompt else nil
end

-- The prompt as the local player may use it: only on their own plot (the hold per input: Controllers/UpgradeCircles).
local function fixPrompt(plot: Model, prompt: ProximityPrompt)
	if plot:GetAttribute("Owner") ~= player.UserId and prompt.Enabled then
		prompt.Enabled = false -- local only: the server refuses anybody but the owner anyway
	end
end

local function render(plot: Model, shop: Instance)
	local board = shop:FindFirstChild("Board")
	local touch = shop:FindFirstChild("Touch")
	if not board or not board:IsA("BasePart") or not touch or not touch:IsA("BasePart") then
		return
	end
	local sign = Signs.Slots(
		plot:GetAttribute("PlotSlots"),
		plot:GetAttribute("PlotSlotsMax"),
		plot:GetAttribute("SlotPrice"),
		cash
	)
	local offer = sign.Known and not sign.Max
	local mine = plot:GetAttribute("Owner") == player.UserId

	local boards = { boardGui(plot, board, "SlotSign", Enum.NormalId.Front) }
	local boardBack = shop:FindFirstChild("BoardBack")
	if boardBack and boardBack:IsA("BasePart") then
		table.insert(boards, boardGui(plot, boardBack, "SlotSignBack", Enum.NormalId.Front))
	end
	for _, card in boards do
		SignCard.Render(card, sign, mine and sign.Known)
		card.Gui.Enabled = mine and sign.Known -- only the plot's owner sees its upgrade sign
	end

	local gui = priceGui(touch)
	local arrow = gui:FindFirstChild("Arrow")
	if arrow and arrow:IsA("GuiObject") then
		arrow.Visible = offer
	end
	gui.Enabled = mine and offer

	local prompt = promptOf(shop)
	if prompt then
		fixPrompt(plot, prompt)
	end
end

-- Re-draw the local player's own shop (their cash changed).
local function renderOwn()
	for plot, shop in shops do
		if plot:GetAttribute("Owner") == player.UserId then
			render(plot, shop)
		end
	end
end

-- only the plot's owner sees their slot shop (board, circle, billboard, prompt). On every other
-- plot it is parked outside Workspace on this client, like the dumbbell stations (Controllers/PlotPresentation):
-- nobody sees, bumps into or triggers another player's shop. The server refuses them anyway (PlotSlots:Trigger / :Buy).
local function place(plot: Model, shop: Instance)
	local parent: Instance? = if plot:GetAttribute("Owner") == player.UserId then plot else hidden
	if parent and shop.Parent ~= parent then
		shop.Parent = parent
	end
end

local function bind(plot: Instance)
	if not plot:IsA("Model") or bound[plot] then
		return
	end
	local connections: { RBXScriptConnection } = {}
	bound[plot] = connections
	local function update()
		local shop = shops[plot]
		if shop then
			render(plot, shop)
			place(plot, shop)
		end
	end
	for _, name in { "Owner", "PlotSlots", "PlotSlotsMax", "SlotPrice" } do
		table.insert(connections, plot:GetAttributeChangedSignal(name):Connect(update))
	end
	local function watchShop(shop: Instance)
		-- parking and un-parking re-adds the same model: it is watched once
		if shop.Name ~= Shop.Model or shops[plot] ~= nil then
			return
		end
		shops[plot] = shop
		local touch = shop:WaitForChild("Touch", MAP_WAIT_SECONDS)
		local prompt = touch and touch:WaitForChild(Shop.Prompt.Name, MAP_WAIT_SECONDS)
		if prompt and prompt:IsA("ProximityPrompt") and bound[plot] == connections then
			-- the server turns it on/off for the owner; keep it off here on anybody else's plot
			table.insert(
				connections,
				prompt:GetPropertyChangedSignal("Enabled"):Connect(function()
					fixPrompt(plot, prompt)
				end)
			)
		end
		update()
	end
	table.insert(connections, plot.ChildAdded:Connect(watchShop))
	local shop = plot:FindFirstChild(Shop.Model)
	if shop then
		task.spawn(watchShop, shop)
	end
end

local function unbind(plot: Instance)
	local connections = bound[plot :: Model]
	if connections then
		bound[plot :: Model] = nil
		for _, connection in connections do
			connection:Disconnect()
		end
	end
	local shop = shops[plot :: Model]
	shops[plot :: Model] = nil
	if shop and shop.Parent == hidden then
		shop:Destroy() -- its plot is gone
	end
end

function PlotSlotShop:Start()
	local map = workspace:WaitForChild("Map", MAP_WAIT_SECONDS)
	local plots = map and map:WaitForChild("Plots", MAP_WAIT_SECONDS)
	if not plots then
		warn("[PlotSlotShop] Map.Plots not found: no slot signs")
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = HIDDEN_FOLDER
	folder.Parent = ReplicatedStorage
	hidden = folder
	plots.ChildAdded:Connect(bind)
	plots.ChildRemoved:Connect(unbind)
	for _, plot in plots:GetChildren() do
		bind(plot)
	end
	-- the price turns red / green with the owner's cash (Data.client yields until the data arrives)
	local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).client
	cash = Data.Cash()
	Data.Cash.Changed(function()
		local now = Data.Cash()
		local before = cash
		cash = now
		local price = nil
		for plot in shops do
			if plot:GetAttribute("Owner") == player.UserId then
				price = plot:GetAttribute("SlotPrice")
			end
		end
		-- re-draw only when the price's colour can change (income ticks every second)
		if type(price) == "number" and before ~= nil and (before >= price) == (now >= price) then
			return
		end
		renderOwn()
	end)
	renderOwn()
end

return PlotSlotShop
