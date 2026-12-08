--!strict
-- Monetization: the ONLY MarketplaceService.ProcessReceipt in the game (Roblox allows one callback), the purchase
-- prompt guard and the PolicyService flag.
-- ProcessReceipt: product id -> Config/Products key (id 0 = SOON never matches) -> wait (bounded) for the buyer's
-- data -> Logic/ReceiptFlow (grant once per PurchaseId, recorded in ReceiptIds) -> profile:Save() -> wait until the
-- saved copy holds the id -> PurchaseGranted. An egg reveals its pets to the client (EggOpened, the hatch reel)
-- only after that save wait. Unknown product / player gone / save not confirmed = NotProcessedYet
-- (Roblox retries; the recorded id is never granted twice).
-- RequestPurchase(productKey) -> (ok, message): refuses SOON products, eggs without inventory room and random eggs
-- where paid random items are restricted, BEFORE the Robux prompt; then prompts from the server.
-- Player attribute PaidRandomRestricted (bool) from PolicyService.ArePaidRandomItemsRestricted (unknown = restricted).
-- (#11) A paid egg receipt always delivers, even if the inventory filled up between the prompt
-- and the receipt (PetGrant never refuses): the player paid, so the pets go over the cap rather than being lost.
-- Gifts: RequestGift(productKey | passKey, recipientUserId) checks Logic/Shop.GiftRefusal, remembers
-- the recipient for this buyer + product (Products.GiftPendingSeconds) and prompts; the receipt then grants to the
-- recipient (pass gifts: saved GiftedPasses via Passes:GrantGift). The purchase id is recorded in the BUYER's
-- ReceiptIds (Roblox retries per buyer), so a retry never grants twice. Recipient gone before the receipt: the buyer
-- gets it instead (a toast says so; a pass the buyer owns becomes a saved GiftCredits entry sent free later); nothing
-- paid is ever lost. One pending gift per buyer (a second RequestGift waits); it is used up only on Granted, and a
-- cancelled prompt clears it. Gift* products cannot be bought for yourself. The recipient's save lands before
-- PurchaseGranted (Process).
-- Passes: RequestPurchase(passKey) prompts the game pass (SOON while Id 0, refused when already owned).
-- Studio: DebugBridge Invoke("call", "Monetization", "TestReceipt", player, productKey, purchaseId) runs the same path;
-- "SetGiftTarget"(buyer, productKey, recipientUserId) stands in for the prompt of a gift.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Data = require(ReplicatedStorage.Shared.Features.Services.DataService.Data).server
local Events = require(script.Parent.Parent.Events.Events)
local EggOpen = require(script.Parent.Parent.Eggs._EggOpen)
local EggRoll = require(ReplicatedStorage.Shared.Logic.EggRoll)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Limits = require(ReplicatedStorage.Shared.Config.Limits)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)
local Packs = require(ReplicatedStorage.Shared.Logic.Packs)
local Passes = require(script.Parent.Passes)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.Shop)
local ServerLuck = require(ReplicatedStorage.Shared.Logic.ServerLuck)
local PetGrant = require(ServerScriptService.Game.Lib.PetGrant)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local ReceiptFlow = require(ReplicatedStorage.Shared.Logic.ReceiptFlow)
local Receipts = require(ReplicatedStorage.Shared.Logic.Receipts)
local CashCap = require(game:GetService("ReplicatedStorage").Shared.Logic.CashCap)

local Monetization = { Priority = 50 }

local POLL_SECONDS = 0.2

-- buyer -> the gift they asked for: product key, recipient UserId, os.clock() it expires.
local pendingGift: { [Player]: ShopLogic.PendingGift } = {}
-- purchase id -> the recipient's profile whose save must hold it before PurchaseGranted (a retry on this server
-- waits for it too). Bounded: one entry per gift receipt in flight, removed once saved.
local awaitingRecipient: { [string]: any } = {}
local Decision = Enum.ProductPurchaseDecision

-- Egg pets granted under a PurchaseId whose save is not confirmed yet (release fix 2026-11-26): the hatch reel waits
-- for the confirmed save, also on a later ProcessReceipt retry of the same id. If the server dies first, another
-- server grants (and rolls) them again, so the player never saw pets that could change. Cleared on leave (bounded).
local pending: { [string]: { Player: Player, Reveal: EggReveal } } = {}
local heldSave: { [Player]: boolean } = {} -- Studio only: DebugHoldSave makes the save look unconfirmed

export type EggReveal = { EggId: string, Pets: { EggOpen.Opened } }

-- Applies one product to the player's data. Must not yield (runs between the seen-check and the record).
-- An egg returns what it granted: Process shows it to the player only after the save.
function Monetization:Grant(player: Player, productKey: string): EggReveal?
	local data = Data[player]
	local product = Products.Products[productKey]
	assert(data and product, `Monetization: cannot grant {productKey}`)
	soundController:PlaySFX(Audio.Server.RobuxGrant, player)
	local kind = Packs.Kind(productKey)
	if kind == "Cash" then
		local amount = Packs.CashGrant(product, Packs.IncomePerSec(data.Pets(), data.Plot()))
		data.Cash(CashCap.Add(data.Cash(), amount))
		Notify:ShowSuccess(`+{Format.Cash(amount)}!`, player)
	elseif kind == "Power" then
		local amount = Packs.PowerGrant(product, data.Power())
		data.Power(data.Power() + amount)
		Notify:ShowSuccess(`+{Format.Short(amount)} power!`, player)
	elseif kind == "ServerLuck" then
		Events:BoostServerLuck(player, productKey)
	elseif kind == "GiftPass" then
		local passKey = product.GiftPass :: string
		Passes:GrantGift(player, passKey)
		Notify:ShowSuccess(`You got {Products.Passes[passKey].Name}!`, player)
	elseif kind == "Egg" then
		local egg = EggRoll.ForProduct(productKey)
		assert(egg, `Monetization: {productKey} is not an egg`)
		return { EggId = egg.Egg.Id, Pets = EggOpen.Open(player, egg.Egg, egg.Amount, egg.Direct, true) }
	else
		error(`Monetization: unknown product {productKey}`)
	end
	return nil
end

local function waitFor(condition: () -> boolean, seconds: number): boolean
	local deadline = os.clock() + seconds
	while not condition() and os.clock() < deadline do
		task.wait(POLL_SECONDS)
	end
	return condition()
end

local function savedHolds(profile: any, purchaseId: string): boolean
	local last = profile.LastSavedData
	return type(last) == "table" and type(last.ReceiptIds) == "table" and table.find(last.ReceiptIds, purchaseId) ~= nil
end

-- Saves `profile` (unless its saved copy already holds the id) and waits, bounded, until it does.
local function saveAndConfirm(profile: any, purchaseId: string): boolean
	if not savedHolds(profile, purchaseId) and profile:IsActive() then
		profile:Save()
	end
	return waitFor(function()
		return savedHolds(profile, purchaseId)
	end, Products.ReceiptSaveSeconds)
end

-- Returns the decision and a short outcome label (for logs and the Studio scenario).
-- Gifts: Logic/Shop.GiftTarget decides Recipient / Buyer / Credit. The purchase id is recorded in the buyer's AND
-- the recipient's ReceiptIds; PurchaseGranted only after the RECIPIENT's save holds it (saved first), then the
-- buyer's. The pending choice is used up only on outcome Granted (a GrantFailed retry keeps the same recipient).
function Monetization:Process(
	player: Player,
	productKey: string,
	purchaseId: string
): (Enum.ProductPurchaseDecision, string)
	local product = Products.Products[productKey]
	if not product then
		return Decision.NotProcessedYet, "UnknownProduct"
	end
	local loaded = waitFor(function()
		return Data[player] ~= nil or player.Parent ~= Players
	end, Products.ReceiptSaveSeconds)
	local data = Data[player]
	local profile = Data.Service:getProfile(player)
	if not loaded or not data or not profile or player.Parent ~= Players then
		return Decision.NotProcessedYet, "PlayerGone"
	end

	-- A gift: the recipient chosen for this product (if still here and loaded), else the buyer (or a credit).
	local gift = pendingGift[player]
	local passKey = product.GiftPass
	local recipient = if gift then Players:GetPlayerByUserId(gift.Recipient) else nil
	local recipientProfile = if recipient and Data[recipient] then Data.Service:getProfile(recipient) else nil
	local route, usesPending = ShopLogic.GiftTarget({
		Pending = gift,
		ProductKey = productKey,
		Now = os.clock(),
		RecipientHere = recipientProfile ~= nil and recipientProfile:IsActive(),
		RecipientOwnsPass = recipient ~= nil and passKey ~= nil and Passes:Has(recipient, passKey),
		BuyerOwnsPass = passKey ~= nil and Passes:Has(player, passKey),
	})
	local target = if route == "Recipient" and recipient then recipient else player

	-- Seen-check, grant and record happen with no yield in between.
	local history = table.clone(data.ReceiptIds())
	local reveal: EggReveal? = nil
	local outcome, err = ReceiptFlow.Apply(history, purchaseId, Limits.ReceiptHistory, function()
		if route == "Credit" and passKey then
			data.GiftCredits[passKey]((data.GiftCredits()[passKey] or 0) + 1)
			Notify:ShowSuccess(`Saved as a free gift of {Products.Passes[passKey].Name}: tap GIFT to send it`, player)
			return
		end
		reveal = self:Grant(target, productKey)
		if target ~= player then
			Notify:ShowSuccess(`{player.DisplayName} gifted you {product.Name}!`, target)
			Notify:ShowSuccess(`Gift sent to {target.DisplayName}!`, player)
		elseif usesPending then
			Notify:ShowInfo("They left: the gift is yours", player)
		end
	end)
	if outcome == "GrantFailed" then
		warn(`[Monetization] grant {productKey} for {player.Name} failed: {err}`)
		return Decision.NotProcessedYet, outcome
	end
	if outcome == "Granted" then
		data.ReceiptIds(history)
		if usesPending then
			pendingGift[player] = nil
		end
		if target ~= player and recipientProfile then
			local targetData = Data[target]
			local targetHistory = table.clone(targetData.ReceiptIds())
			Receipts.Record(targetHistory, purchaseId, Limits.ReceiptHistory)
			targetData.ReceiptIds(targetHistory)
			awaitingRecipient[purchaseId] = recipientProfile
		end
	end
	if reveal then
		pending[purchaseId] = { Player = target, Reveal = reveal }
	end

	-- The recipient's save first (this receipt or an earlier try of it on this server), then the buyer's.
	local recipientSave = awaitingRecipient[purchaseId]
	if recipientSave then
		if not saveAndConfirm(recipientSave, purchaseId) then
			return Decision.NotProcessedYet, outcome .. "RecipientNotSaved"
		end
		awaitingRecipient[purchaseId] = nil
	end
	local confirmed = not heldSave[player] and saveAndConfirm(profile, purchaseId)
	-- The hatch reel plays only on pets whose save is confirmed (this call or a later retry of the same id); a gifted
	-- egg opens for its recipient (`pending[id].Player` = the target).
	local waiting = pending[purchaseId]
	if confirmed then
		if waiting and waiting.Player.Parent == Players then
			pending[purchaseId] = nil
			EggOpen.Reveal(waiting.Player, waiting.Reveal.EggId, waiting.Reveal.Pets)
		end
		print(`[Monetization] {productKey} {purchaseId} for {player.Name} -> {target.Name}: {outcome}, saved`)
		return Decision.PurchaseGranted, outcome
	end
	if waiting then
		Notify:ShowSuccess(Products.ReceiptSavingText, player)
	end
	return Decision.NotProcessedYet, outcome .. "NotSaved"
end

-- Studio only: while on, the receipt save of this player never confirms (scenario hatch_reel_m..p).
function Monetization:DebugHoldSave(player: Player, on: boolean): boolean
	if not RunService:IsStudio() then
		return false
	end
	heldSave[player] = if on then true else nil
	return true
end

-- Studio only: how many egg reveals wait for a confirmed save.
function Monetization:DebugPending(): number
	local n = 0
	for _ in pending do
		n += 1
	end
	return n
end

function Monetization:TestReceipt(player: Player, productKey: string, purchaseId: string): (string, string)
	local decision, outcome = self:Process(player, productKey, purchaseId)
	return decision.Name, outcome
end

local function restricted(player: Player): boolean
	return player:GetAttribute("PaidRandomRestricted") ~= false
end

-- Prompt guard: everything that can be refused is refused before Robux are asked for.
function Monetization:RequestPurchase(player: Player, productKey: any): (boolean, string)
	local pass = if type(productKey) == "string" then Products.Passes[productKey] else nil
	if pass then
		if pass.Id == 0 then
			return false, "SOON"
		end
		if Passes:Has(player, productKey) then
			return false, "You own it already"
		end
		MarketplaceService:PromptGamePassPurchase(player, pass.Id)
		return true, "Prompted"
	end
	local product = if type(productKey) == "string" then Products.Products[productKey] else nil
	if not product then
		return false, "Unknown product"
	end
	if product.GiftPass then
		return false, "Use GIFT to send it" -- gift products are only bought for another player
	end
	-- Server Luck ladder: only the server's next step is offered (a receipt that races another buyer is still honoured
	-- by Logic/ServerLuck.Purchase)
	if ServerLuck.StepFor(productKey) then
		local nextStep = ServerLuck.NextStep(Events:LuckLevel())
		if not nextStep then
			return false, "Server luck is at the max"
		end
		if nextStep.ProductKey ~= productKey then
			return false, "Server luck just changed, try again"
		end
	end
	if product.Id == 0 then
		return false, "SOON"
	end
	local gift = pendingGift[player]
	if gift and gift.Key == productKey and gift.Expires >= os.clock() then
		return false, "Wait for your gift to finish" -- the receipt would be ambiguous
	end
	local egg = EggRoll.ForProduct(productKey)
	if egg then
		if not egg.Direct and restricted(player) then
			return false, "Not available in your region"
		end
		if not PetGrant:HasRoom(player, egg.Amount) then
			Notify:ShowError("Inventory full! Place or release pets first", player)
			return false, "Inventory full"
		end
	end
	MarketplaceService:PromptProductPurchase(player, product.Id)
	return true, "Prompted"
end

-- The gift checks of Logic/Shop with this server's facts: (refusal reason | nil, product key, recipient).
function Monetization:CheckGift(player: Player, key: any, recipientId: any): (string?, string?, Player?)
	if type(key) ~= "string" or type(recipientId) ~= "number" then
		return "This can't be gifted", nil, nil
	end
	local productKey = ShopLogic.GiftProductFor(key)
	if not productKey then
		return "This can't be gifted", nil, nil
	end
	local recipient = Players:GetPlayerByUserId(recipientId)
	local product = Products.Products[productKey]
	local egg = EggRoll.ForProduct(productKey)
	local passKey = product and product.GiftPass
	local reason = ShopLogic.GiftRefusal({
		ProductKey = productKey,
		BuyerId = player.UserId,
		RecipientId = recipientId,
		RecipientLoaded = recipient ~= nil and Data[recipient] ~= nil,
		RecipientOwnsPass = recipient ~= nil and passKey ~= nil and Passes:Has(recipient, passKey),
		RecipientRestricted = recipient ~= nil and restricted(recipient),
		BuyerRestricted = restricted(player),
		RandomEgg = egg ~= nil and not egg.Direct,
	})
	if not reason and egg and recipient and not PetGrant:HasRoom(recipient, egg.Amount) then
		reason = "Their inventory is full"
	end
	return reason, productKey, recipient
end

function Monetization:SetGiftTarget(player: Player, productKey: string, recipientId: number)
	pendingGift[player] =
		{ Key = productKey, Recipient = recipientId, Expires = os.clock() + Products.GiftPendingSeconds }
end

-- A saved gift credit (Logic/Shop.GiftTarget "Credit") sends the pass with no prompt: it was paid already.
function Monetization:SendCredit(player: Player, recipient: Player, passKey: string): boolean
	local data, targetData = Data[player], Data[recipient]
	local credits = if data then data.GiftCredits()[passKey] or 0 else 0
	if credits <= 0 or not targetData then
		return false
	end
	data.GiftCredits[passKey](credits - 1)
	Passes:GrantGift(recipient, passKey)
	for _, who in { recipient, player } do
		local profile = Data.Service:getProfile(who)
		if profile and profile:IsActive() then
			profile:Save()
		end
	end
	Notify:ShowSuccess(`{player.DisplayName} gifted you {Products.Passes[passKey].Name}!`, recipient)
	Notify:ShowSuccess(`Gift sent to {recipient.DisplayName}!`, player)
	return true
end

function Monetization:RequestGift(player: Player, key: any, recipientId: any): (boolean, string)
	local busy = ShopLogic.PendingRefusal(pendingGift[player], os.clock())
	if busy then
		return false, busy
	end
	local reason, productKey, recipient = self:CheckGift(player, key, recipientId)
	if reason or not productKey or not recipient then
		return false, reason or "This can't be gifted"
	end
	local passKey = Products.Products[productKey].GiftPass
	if passKey and self:SendCredit(player, recipient, passKey) then
		return true, "Sent"
	end
	self:SetGiftTarget(player, productKey, recipient.UserId)
	MarketplaceService:PromptProductPurchase(player, Products.Products[productKey].Id)
	return true, "Prompted"
end

-- Studio: show the non-random alternative without a restricted account.
function Monetization:SetPolicyRestricted(player: Player, value: boolean)
	player:SetAttribute("PaidRandomRestricted", value == true)
end

local function resolvePolicy(player: Player)
	for _ = 1, Products.PolicyTries do
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if player.Parent ~= Players then
			return
		end
		if ok and type(info) == "table" then
			player:SetAttribute("PaidRandomRestricted", info.ArePaidRandomItemsRestricted == true)
			return
		end
		task.wait(1)
	end
	warn(`[Monetization] PolicyService failed for {player.Name}: random paid eggs hidden`)
	player:SetAttribute("PaidRandomRestricted", true)
end

function Monetization:Init()
	Net.Handle("RequestPurchase", function(player, productKey)
		return self:RequestPurchase(player, productKey)
	end, Products.PromptRequestsPerSecond)
	Net.Handle("RequestGift", function(player, key, recipientId)
		return self:RequestGift(player, key, recipientId)
	end, Products.PromptRequestsPerSecond)
end

function Monetization:Start()
	Players.PlayerRemoving:Connect(function(player)
		heldSave[player] = nil
		for id, entry in pending do
			if entry.Player == player then
				pending[id] = nil
			end
		end
	end)
	MarketplaceService.ProcessReceipt = function(info)
		local productKey = Packs.KeyForId(info.ProductId)
		local player = Players:GetPlayerByUserId(info.PlayerId)
		if not productKey or not player then
			return Decision.NotProcessedYet
		end
		local ok, decision = pcall(self.Process, self, player, productKey, tostring(info.PurchaseId))
		if not ok then
			warn(`[Monetization] ProcessReceipt failed: {decision}`)
			return Decision.NotProcessedYet
		end
		return decision
	end
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, _: number, bought: boolean)
		local buyer = Players:GetPlayerByUserId(userId)
		if buyer and not bought then
			pendingGift[buyer] = nil -- cancelled: the next purchase is for yourself
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		pendingGift[player] = nil
		task.delay(Products.ReceiptSaveSeconds * 4, function() -- its release save has landed or failed by then
			for purchaseId, profile in awaitingRecipient do
				if not profile:IsActive() then
					awaitingRecipient[purchaseId] = nil
				end
			end
		end)
	end)
	task.spawn(function()
		while true do -- forget stale gift choices (one entry per player at most)
			task.wait(10)
			local now = os.clock()
			for buyer, gift in pendingGift do
				if gift.Expires < now then
					pendingGift[buyer] = nil
				end
			end
		end
	end)
	Players.PlayerAdded:Connect(resolvePolicy)
	for _, player in Players:GetPlayers() do
		task.spawn(resolvePolicy, player)
	end
end

return Monetization
