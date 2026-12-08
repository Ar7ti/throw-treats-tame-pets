--!strict
-- The idempotent core of ProcessReceipt (pure, Lune-tested): a purchase id is granted at most once.
-- grant() runs only for an unseen id and must not yield; the id is recorded only after grant() succeeded, so a
-- failed grant is retried by Roblox later and a succeeded one is never repeated. Saving + PurchaseGranted are the
-- caller's job (Services/Monetization).
local Receipts = require("./Receipts")

local ReceiptFlow = {}

export type Outcome = "Granted" | "AlreadyGranted" | "GrantFailed"

function ReceiptFlow.Apply(history: { string }, purchaseId: string, cap: number, grant: () -> ()): (Outcome, string?)
	if Receipts.Seen(history, purchaseId) then
		return "AlreadyGranted", nil
	end
	local ok, err = pcall(grant)
	if not ok then
		return "GrantFailed", tostring(err)
	end
	Receipts.Record(history, purchaseId, cap)
	return "Granted", nil
end

return ReceiptFlow
