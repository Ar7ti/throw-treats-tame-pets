--!nocheck
-- Asset load errors (Creator Dashboard: "Failed to load object" / "User is not authorized to access
-- Asset"): the owner-built Workspace.Leaderboards.LuckiestCatch header icon used rbxassetid://119335327644321, a
-- "Clover" image owned by group 670988975, which this experience may not load. It now shows the owner's own clover
-- (AssetsIds/Ui.ShopLuck, assets/ui/shop/serverluck.png, uploaded under user 824298538). Run in Edit mode:
-- py -I tools/studio/studio_mcp.py luau tools/build/LeaderboardIcon.luau
local Ui = require(game:GetService("ReplicatedStorage").Shared.Source.Game.AssetsIds.Ui)
local BROKEN = "119335327644321"
local fixed = {}
local boards = workspace:FindFirstChild("Leaderboards")
for _, d in (boards and boards:GetDescendants() or {}) do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and string.find(d.Image, BROKEN, 1, true) then
		d.Image = Ui.ShopLuck
		table.insert(fixed, d:GetFullName())
	end
end
return `fixed {#fixed}: {table.concat(fixed, ", ")}`
