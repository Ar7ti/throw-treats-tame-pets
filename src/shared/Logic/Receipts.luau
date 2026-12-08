--!strict
-- Purchase-id history for idempotent ProcessReceipt (AGENTS.md: never grant a purchase id twice; save first, then
-- PurchaseGranted). A bounded FIFO list stored in the profile (Data key ReceiptIds).

local Receipts = {}

function Receipts.Seen(history: { string }, purchaseId: string): boolean
	return table.find(history, purchaseId) ~= nil
end

-- Records the id, dropping the oldest beyond `cap`. Returns false if it was already there (do not grant again).
function Receipts.Record(history: { string }, purchaseId: string, cap: number): boolean
	if Receipts.Seen(history, purchaseId) then
		return false
	end
	table.insert(history, purchaseId)
	while #history > cap do
		table.remove(history, 1)
	end
	return true
end

return Receipts
