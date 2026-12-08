--!strict
-- Buyable pet slots (B2, 2026-11-25). Server-authoritative (invariant 1):
-- * saved `PlotSlots` = slots from cash (Config/Plot.StartSlots..MaxSlots); on every load it becomes
-- Logic/PlotSlots.Migrate(saved, pets placed, pass) so nobody loses a placed pet;
-- * the ExtraSlots pass (Config/Products.Passes, checked only once it has a real Id) adds Plot.PassSlots on top;
-- * `:Total(player)` is the limit Services/PetInventory enforces when a pet goes onto the plot;
-- * `:Buy(player)` sells exactly one slot at Plot.SlotPrices (check + spend + raise in one step, no yield) to the
-- plot's owner the server sees on the yellow circle of their own plot. Not enough cash -> "Not enough money" toast.
-- Builds Plot<N>.SlotShop in code (Config/Plot.SlotShop: sign board on two posts, yellow circle, invisible Touch part
-- with a hold-E ProximityPrompt), same flow as the dumbbell BUY circle (Services/Training/DumbbellPrompts). Publishes
-- plot attributes PlotSlots (N), PlotSlotsMax (M), SlotPrice (0 = MAX) for the sign (Controllers/PlotSlotShop) and
-- player attribute PlotSlots (the My Animals panel).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Data = require(Shared.Features.Services.DataService.Data).server
local Notify = require(Shared.Features.Services.Notify.Notify)
local Plot = require(Shared.Config.Plot)
local Passes = require(script.Parent.Monetization.Passes)
local Products = require(Shared.Config.Products)
local Rules = require(Shared.Logic.PlotSlots)
local Signs = require(Shared.Logic.UpgradeSigns)
local WalkIn = require(Shared.Zones.WalkIn)
local WalkInConfig = require(Shared.Config.WalkIn)
local soundController = require(Shared.Features.Services.SoundController.soundController)

local PlotSlots = { Priority = 42 }

local Shop = Plot.SlotShop
local MAP_WAIT_SECONDS = 30
local FACES = { "Top", "Bottom", "Left", "Right", "Front", "Back" }

local hasPass: { [Player]: boolean } = {}
local loaded: { [Player]: boolean } = {}
local bound: { [Model]: { RBXScriptConnection } } = {}

-- ---------------------------------------------------------------- the shop parts (built in code, invariant 8 bricks)
local function brick(parent: Instance, name: string, size: Vector3, cf: CFrame, color: string, solid: boolean): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = Color3.fromHex(color)
	part.Material = Enum.Material.Plastic
	for _, face in FACES do
		(part :: any)[face .. "Surface"] = Enum.SurfaceType.Studs
	end
	part.CastShadow = false
	part.CanCollide = solid
	part.CanTouch = false
	part.Parent = parent
	return part
end

-- Highest visible surface under the points (x, z) near the plot floor height; invisible parts (triggers, zones) are
-- looked through. Falls back to 0.5 under the plot floor (tools/build/Plots.luau lobby floor). Bounded rays.
local function surfaceY(base: BasePart, points: { Vector2 }, ignore: { Instance }): number
	local top = base.Position.Y + base.Size.Y / 2
	local range = Shop.GroundRange
	local best: number? = nil
	for _, point in points do
		local skip = table.clone(ignore)
		for _ = 1, 4 do
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(Vector3.new(point.X, top + 20, point.Y), Vector3.new(0, -40, 0), params)
			if not hit then
				break
			end
			if hit.Instance.Transparency >= 1 then
				table.insert(skip, hit.Instance)
			else
				local y = hit.Position.Y
				if y >= top - range and y <= top + range and (best == nil or y > best) then
					best = y
				end
				break
			end
		end
	end
	return best or top - 0.5
end

-- Centre + rim samples of a disc, and centre + corners of a rectangle footprint.
local function discPoints(c: Vector3, radius: number): { Vector2 }
	local points = { Vector2.new(c.X, c.Z) }
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		table.insert(points, Vector2.new(c.X + math.cos(a) * radius, c.Z + math.sin(a) * radius))
	end
	return points
end

local function boxPoints(c: Vector3, halfX: number, halfZ: number): { Vector2 }
	local points = { Vector2.new(c.X, c.Z) }
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			table.insert(points, Vector2.new(c.X + sx * halfX, c.Z + sz * halfZ))
		end
	end
	return points
end

-- Visible parts of the place inside a box (the shop's own parts and characters do not count). The Studio scenario
-- plot_slots_a_server runs the same test (Config/Plot.SlotShop.Clearance) on the built circle.
local function blockers(cf: CFrame, size: Vector3, ignore: { Instance }): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local found: { BasePart } = {}
	for _, part in workspace:GetPartBoundsInBox(cf, size, params) do
		if part.Transparency < 1 then
			table.insert(found, part)
		end
	end
	return found
end

local TOP_LIFT = 0.3 -- the yellow Top part's centre above the ground under the circle

-- Circle centre and board foot for one Config shift, each on the highest ground under its footprint.
local function spots(base: BasePart, shift: { number }, ignore: { Instance }): (Vector3, Vector3)
	local c = base.CFrame:PointToWorldSpace(Vector3.new(Shop.Circle.X + shift[1], 0, Shop.Circle.Z + shift[2]))
	local b = base.CFrame:PointToWorldSpace(Vector3.new(Shop.Sign.X + shift[1], 0, Shop.Sign.Z + shift[2]))
	local cy = surfaceY(base, discPoints(c, Shop.Circle.Diameter / 2), ignore)
	local by = surfaceY(base, boxPoints(b, Shop.Sign.Width / 2, 0.7), ignore)
	return Vector3.new(c.X, cy, c.Z), Vector3.new(b.X, by, b.Z)
end

-- The board's turn: its Front face (the SlotSign text) points at Sign.FaceFrom studs behind the circle (away from the
-- plot), so a player on the circle facing the plot, camera behind them, reads it; the Back face (SlotSignBack) faces
-- the plot. `y` = the board centre's height.
local function boardCFrame(base: BasePart, c: Vector3, b: Vector3, y: number): CFrame
	local viewer = c + base.CFrame.LookVector * Shop.Sign.FaceFrom -- LookVector = the plot front (spawn side)
	local at = Vector3.new(b.X, y, b.Z)
	return CFrame.lookAt(at, Vector3.new(viewer.X, y, viewer.Z))
end

-- The first Config shift where nothing visible pokes into the circle's clearance box or the board (else the first
-- one). Returns the shift, its spots and the names of what made earlier spots unusable (Studio console / scenario).
local function clearShift(base: BasePart, ignore: { Instance }): ({ number }, Vector3, Vector3, { string })
	local s = Shop.Sign
	local box = Shop.Clearance
	local seen: { string } = {}
	for _, shift in Shop.Shifts do
		local c, b = spots(base, shift, ignore)
		local hits = blockers(
			CFrame.new(c + Vector3.new(0, TOP_LIFT + box.Up, 0)),
			Vector3.new(box.Size, box.Height, box.Size),
			ignore
		)
		for _, hit in
			blockers(
				boardCFrame(base, c, b, b.Y + 0.3 + (s.Raise + s.Height) / 2),
				Vector3.new(s.Width + 2, s.Raise + s.Height - 0.6, 1.5), -- board + the posts at its ends
				ignore
			)
		do
			table.insert(hits, hit)
		end
		if #hits == 0 then
			return shift, c, b, seen
		end
		for _, hit in hits do
			local name = hit:GetFullName()
			if not table.find(seen, name) then
				table.insert(seen, name)
			end
		end
	end
	local c, b = spots(base, Shop.Shifts[1], ignore)
	return Shop.Shifts[1], c, b, seen
end

local function build(plot: Model): Model?
	local found = plot:FindFirstChild(Shop.Model)
	if found and found:IsA("Model") then
		return found
	end
	local base = plot:FindFirstChild("Base")
	if not base or not base:IsA("BasePart") then
		return nil
	end
	local ignore: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local look = Shop.Look
	local shop = Instance.new("Model")
	shop.Name = Shop.Model

	local shift, c, b, avoided = clearShift(base, ignore)
	if #avoided > 0 then
		shop:SetAttribute("Avoided", table.concat(avoided, ", "))
		print(
			`[PlotSlots] {plot.Name}: slot shop moved by ({shift[1]}, {shift[2]}) away from {table.concat(avoided, ", ")}`
		)
	end
	local center = c
	local d = Shop.Circle.Diameter
	local cyl = CFrame.Angles(0, 0, math.rad(90))
	local rim =
		brick(shop, "Rim", Vector3.new(0.4, d, d), CFrame.new(center + Vector3.new(0, 0.2, 0)) * cyl, look.Rim, false)
	rim.Shape = Enum.PartType.Cylinder
	local top = brick(
		shop,
		"Top",
		Vector3.new(0.5, d - 0.8, d - 0.8),
		CFrame.new(center + Vector3.new(0, TOP_LIFT, 0)) * cyl,
		look.Top,
		false
	)
	top.Shape = Enum.PartType.Cylinder
	local touch = brick(
		shop,
		"Touch",
		Vector3.new(d - 0.6, 2, d - 0.6),
		CFrame.new(center + Vector3.new(0, 1, 0)),
		look.Top,
		false
	)
	touch.Transparency = 1
	touch.CanQuery = false

	local s = Shop.Sign
	local by = b.Y
	local postHeight = s.Raise + s.Height
	local boardCf = boardCFrame(base, c, b, by + s.Raise + s.Height / 2)
	for side = -1, 1, 2 do -- posts beside the board's ends, so they cover no text from either side
		local foot = boardCf * CFrame.new(side * (s.Width / 2 + 0.4), 0, 0)
		brick(
			shop,
			"Post",
			Vector3.new(0.8, postHeight, 0.8),
			foot.Rotation + Vector3.new(foot.X, by + postHeight / 2, foot.Z),
			look.Post,
			true
		)
	end
	-- Two back-to-back halves, each with its text on its OWN Front face (Controllers/PlotSlotShop): Board faces the
	-- circle, BoardBack faces the plot. A SurfaceGui on the Back face of one part did not show in Studio (#117).
	local half = Vector3.new(s.Width, s.Height, 0.3)
	brick(shop, "Board", half, boardCf * CFrame.new(0, 0, -0.15), look.Board, true)
	brick(shop, "BoardBack", half, boardCf * CFrame.new(0, 0, 0.15) * CFrame.Angles(0, math.pi, 0), look.Board, true)
	shop.PrimaryPart = touch

	local settings = Shop.Prompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = settings.Name
	prompt.ActionText = settings.ActionText
	prompt.ObjectText = settings.ObjectText
	prompt.HoldDuration = settings.HoldSeconds
	prompt.MaxActivationDistance = settings.MaxDistance
	prompt.KeyboardKeyCode = (Enum.KeyCode :: any)[settings.Key] or Enum.KeyCode.E
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Enabled = false
	prompt.Parent = touch
	prompt.Triggered:Connect(function(player: Player)
		PlotSlots:Trigger(plot, player)
	end)

	shop.Parent = plot
	return shop
end

local function promptOf(plot: Model): ProximityPrompt?
	local shop = plot:FindFirstChild(Shop.Model)
	local touch = shop and shop:FindFirstChild("Touch")
	local prompt = touch and touch:FindFirstChild(Shop.Prompt.Name)
	return if prompt and prompt:IsA("ProximityPrompt") then prompt else nil
end

local function plotOf(player: Player): Model?
	for plot in bound do
		if plot:GetAttribute("Owner") == player.UserId then
			return plot
		end
	end
	return nil
end

-- ---------------------------------------------------------------- publishing
-- The server's on/off of the prompt, also as an attribute: the owner's client shows it only inside the circle's
-- cylinder (Controllers/UpgradeCircles writes its local Enabled from this and the cylinder).
local function setPrompt(prompt: ProximityPrompt, on: boolean)
	prompt:SetAttribute(WalkInConfig.Rules.ServerEnabledAttribute, on)
	prompt.Enabled = on
end

local function refresh(plot: Model)
	local owner = plot:GetAttribute("Owner")
	local player = if type(owner) == "number" and owner ~= 0 then Players:GetPlayerByUserId(owner) else nil
	local data = player and loaded[player] and Data[player]
	local prompt = promptOf(plot)
	if not player or not data then
		plot:SetAttribute("PlotSlots", nil)
		plot:SetAttribute("PlotSlotsMax", nil)
		plot:SetAttribute("SlotPrice", nil)
		if prompt then
			setPrompt(prompt, false)
		end
		return
	end
	local owned = Rules.Owned(data.PlotSlots())
	local pass = hasPass[player] == true
	local price = Rules.NextPrice(owned)
	plot:SetAttribute("PlotSlots", Rules.Total(owned, pass))
	plot:SetAttribute("PlotSlotsMax", Rules.Cap(pass))
	plot:SetAttribute("SlotPrice", price or 0)
	player:SetAttribute("PlotSlots", Rules.Total(owned, pass))
	if prompt then
		setPrompt(prompt, price ~= nil)
	end
end

local function refreshPlayer(player: Player)
	local plot = plotOf(player)
	if plot then
		refresh(plot)
	else
		local data = loaded[player] and Data[player]
		if data then
			player:SetAttribute("PlotSlots", Rules.Total(data.PlotSlots(), hasPass[player] == true))
		end
	end
end

local function checkPass(player: Player): boolean
	if Passes:Has(player, "ExtraSlots") then
		return true -- a gifted pass (saved GiftedPasses) or one Passes already saw
	end
	local id = Products.Passes.ExtraSlots.Id
	if id == 0 then
		return false -- SOON: no real pass yet
	end
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
	return ok and owns == true
end

local function onJoin(player: Player)
	local data = Data.Service:waitForData(player)
	if not data or player.Parent ~= Players then
		return
	end
	hasPass[player] = checkPass(player)
	if player.Parent ~= Players or not Data[player] then
		return
	end
	-- the load rule (after the pass check: a pass owner's placed pets count against the bonus first)
	local migrated = Rules.Migrate(data.PlotSlots(), Rules.Placed(data.Plot()), hasPass[player])
	if migrated ~= data.PlotSlots() then
		data.PlotSlots(migrated)
	end
	loaded[player] = true
	refreshPlayer(player)
end

-- ---------------------------------------------------------------- API
-- Slots the player's plot holds now (cash slots + pass bonus).
function PlotSlots:Total(player: Player): number
	local data = Data[player]
	if not data then
		return Plot.StartSlots
	end
	return Rules.Total(data.PlotSlots(), hasPass[player] == true)
end

-- Does the server see the player standing on the yellow circle of their own plot?
function PlotSlots:OnCircle(player: Player): boolean
	local plot = plotOf(player)
	local shop = plot and plot:FindFirstChild(Shop.Model)
	local touch = shop and shop:FindFirstChild("Touch")
	if not touch or not touch:IsA("BasePart") then
		return false
	end
	-- the same cylinder rule as every walk-in zone (the character's body, not only its root)
	return WalkIn.ServerContains(player, touch, WalkInConfig.Zones.SlotCircle)
end

-- One more slot for cash. Returns (ok, reason): Ok -> "Bought"; else NoData, NoPlot, NotOnCircle, Max, NotEnoughCash.
-- `source` "Sign" = a tap on the board's BUY button: Services/UpgradeSigns has checked the owner and
-- the reach to the board, so the circle is not needed; a short tap says how much is missing.
function PlotSlots:Buy(player: Player, source: ("Circle" | "Sign")?): (boolean, string)
	local data = Data[player]
	if not data or not loaded[player] then
		return false, "NoData"
	end
	if not plotOf(player) then
		return false, "NoPlot"
	end
	if source ~= "Sign" and not self:OnCircle(player) then
		Notify:ShowError(Shop.Messages.NotOnCircle, player)
		return false, "NotOnCircle"
	end
	local cash = data.Cash()
	local owned = Rules.Owned(data.PlotSlots())
	local ok, reason, price = Rules.CanBuy(cash, owned)
	if not ok or not price then
		if reason == "NotEnoughCash" then
			local text = if source == "Sign" and price then Signs.ShortText(cash, price) else Shop.Messages.NotEnough
			Notify:ShowError(text, player)
		end
		return false, reason
	end
	-- pay, then apply, no yield in between (invariant 1)
	data.Cash(cash - price)
	data.PlotSlots(owned + 1)
	refreshPlayer(player)
	if Shop.Sound ~= "" then
		soundController:PlaySFX(Shop.Sound, player)
	end
	Notify:ShowSuccess(Shop.Messages.Bought, player)
	return true, "Bought"
end

-- What a finished hold on `plot`'s circle does (the engine fires Triggered with the player who held it): only the
-- plot's owner buys (anybody else gets NotOwner, and :Buy checks the buyer is on THEIR OWN circle again).
function PlotSlots:Trigger(plot: Model, player: Player): (boolean, string)
	local owner = plot:GetAttribute("Owner")
	if type(owner) ~= "number" or owner == 0 or owner ~= player.UserId then
		return false, "NotOwner"
	end
	return self:Buy(player)
end

-- ---------------------------------------------------------------- Studio scenarios (DebugBridge)
function PlotSlots:DebugState(player: Player)
	local data = Data[player]
	local plot = plotOf(player)
	local prompt = plot and promptOf(plot)
	return {
		Saved = if data then data.PlotSlots() else -1,
		Total = self:Total(player),
		Pass = hasPass[player] == true,
		Loaded = loaded[player] == true,
		PlotSlots = plot and plot:GetAttribute("PlotSlots"),
		PlotSlotsMax = plot and plot:GetAttribute("PlotSlotsMax"),
		SlotPrice = plot and plot:GetAttribute("SlotPrice"),
		PlayerAttr = player:GetAttribute("PlotSlots"),
		Enabled = prompt ~= nil and prompt.Enabled,
		ObjectText = if prompt then prompt.ObjectText else "",
		ActionText = if prompt then prompt.ActionText else "",
		HoldSeconds = if prompt then prompt.HoldDuration else -1,
		OnCircle = self:OnCircle(player),
	}
end

function PlotSlots:DebugBuy(player: Player)
	local ok, reason = self:Buy(player)
	return { Ok = ok, Reason = reason }
end

-- A finished hold on a plot's circle (the player's own plot without `plotIndex`): the same :Trigger the prompt calls.
function PlotSlots:DebugTrigger(player: Player, plotIndex: number?)
	for plot in bound do
		local mine = plot:GetAttribute("Owner") == player.UserId
		if (plotIndex and plot:GetAttribute("PlotIndex") == plotIndex) or (not plotIndex and mine) then
			local ok, reason = self:Trigger(plot, player)
			return { Ok = ok, Reason = reason }
		end
	end
	return { Ok = false, Reason = "NoPlot" }
end

-- Run the load rule again on the current data (a scenario sets an old-style save first), as a rejoin would.
function PlotSlots:DebugReload(player: Player, pass: boolean?)
	local data = Data[player]
	if not data then
		return -1
	end
	hasPass[player] = pass == true
	data.PlotSlots(Rules.Migrate(data.PlotSlots(), Rules.Placed(data.Plot()), hasPass[player]))
	refreshPlayer(player)
	return data.PlotSlots()
end

-- ---------------------------------------------------------------- lifecycle
local function bind(plot: Instance)
	if not plot:IsA("Model") or bound[plot] or type(plot:GetAttribute("PlotIndex")) ~= "number" then
		return
	end
	if not build(plot) then
		warn(`[PlotSlots] {plot.Name} has no Base: no slot shop`)
	end
	local function update()
		refresh(plot)
	end
	bound[plot] = { plot:GetAttributeChangedSignal("Owner"):Connect(update) }
	update()
end

local function unbind(plot: Instance)
	local connections = bound[plot :: Model]
	if connections then
		for _, connection in connections do
			connection:Disconnect()
		end
		bound[plot :: Model] = nil
	end
end

function PlotSlots:Start()
	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(function(player: Player)
		hasPass[player] = nil
		loaded[player] = nil
	end)
	Passes.OnChanged(function(player: Player, key: string)
		if key == "ExtraSlots" and loaded[player] and Passes:Has(player, key) and not hasPass[player] then
			hasPass[player] = true
			refreshPlayer(player)
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, id: number, bought: boolean)
		if bought and id ~= 0 and id == Products.Passes.ExtraSlots.Id and player.Parent == Players then
			hasPass[player] = true
			refreshPlayer(player)
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoin, player)
	end
	local map = workspace:WaitForChild("Map", MAP_WAIT_SECONDS)
	local plots = map and map:WaitForChild("Plots", MAP_WAIT_SECONDS)
	if not plots then
		warn("[PlotSlots] Map.Plots not found: no slot shops")
		return
	end
	plots.ChildAdded:Connect(bind)
	plots.ChildRemoved:Connect(unbind)
	for _, plot in plots:GetChildren() do
		bind(plot)
	end
end

return PlotSlots
