--!nocheck
-- One-shot (Edit mode, idempotent): every SurfaceAppearance under ReplicatedStorage.Assets keeps only its ColorMap
-- (live error report: 91 x "Failed to load object. PBR textures may not be visible in game." on
-- phones). The 112 Rodin texture sets had 4 maps each (448 fetches); metalness / roughness / normal barely change the
-- cartoon look (side-by-side check), so they go and each set is 1 fetch. tools/pets/assemble*.luau do the same for
-- every new pet. Run: py -I tools/studio/studio_mcp.py luau tools/build/PetsColorMapOnly.luau
local count, cleared = 0, 0
for _, d in game:GetService("ReplicatedStorage"):WaitForChild("Assets"):GetDescendants() do
	if d:IsA("SurfaceAppearance") then
		count += 1
		if d.MetalnessMap ~= "" or d.RoughnessMap ~= "" or d.NormalMap ~= "" then
			d.MetalnessMap, d.RoughnessMap, d.NormalMap = "", "", ""
			cleared += 1
		end
	end
end
return string.format("SurfaceAppearance %d, cleared %d (ColorMap only now)", count, cleared)
