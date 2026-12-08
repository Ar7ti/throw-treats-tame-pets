--!strict
-- Per-player server caps (invariant 4). Net.Allow(player, remoteName) uses RequestsPerSecond[remoteName] or Default.

local Limits = {
	-- Feature PRs add per-remote overrides here, e.g. TreadmillTap = 8.
	RequestsPerSecond = {
		Default = 8,
	} :: { [string]: number },
	InventoryCap = 200, -- pets in inventory (not counting the plot)
	ReceiptHistory = 100, -- purchase ids kept for idempotent ProcessReceipt (Logic/Receipts)
	RemoteWaitSeconds = 30, -- the client waits this long for a server remote before erroring
}

return Limits
