--!nocheck
-- tools/build/RemoveLoading.luau — removes the game's own loading screen from the place (#77:
-- "remove the loading screen completely"). Run once in the Edit datamodel; idempotent. The Rojo tree no longer has
-- src/loading, so nothing puts it back. Roblox's default loading screen is used again (the removed script was the
-- only caller of ReplicatedFirst:RemoveDefaultLoadingScreen).
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local loading = ReplicatedFirst:FindFirstChild("Loading")
if not loading then
	return "loading screen: already gone"
end
local scripts = 0
for _, item in loading:GetDescendants() do
	if item:IsA("LuaSourceContainer") then
		scripts += 1
	end
end
loading:Destroy()
return ("loading screen: removed ReplicatedFirst.Loading (%d scripts)"):format(scripts)
