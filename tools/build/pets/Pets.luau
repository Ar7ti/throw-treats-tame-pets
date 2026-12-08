--!nocheck
-- Rebuilds ReplicatedStorage.Assets.Pets from committed data-- place's ReplicatedStorage.DemoPets by tools/build/pets/Dump.luau). Idempotent: replaces only Assets.Pets.
-- Run in Edit mode: py -I tools/studio/studio_mcp.py luau tools/build/pets/Pets.luau
-- Every pet model: PrimaryPart "Root" (anchored, pivot at the feet), invisible joint parts + Motor6D rig
-- (PetAnimator drives Motor6D.Transform), WeldConstraints, FX attachments/emitters, AnimationController.
-- Attributes written here: AnimScale (scale the poses were authored at), VisibleHeight (studs, visible blocks only).
-- Data rows: { ClassName, Name, parent row (0 = model), { property = value } }; Part CFrames are relative to Root.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local V, V2, NR, H = Vector3.new, Vector2.new, NumberRange.new, Color3.fromHex
local function C(...)
	return CFrame.new(...):Orthonormalize()
end
local function E(enumType, name)
	return (Enum :: any)[enumType][name]
end
local function NS(flat)
	local keys = {}
	for i = 1, #flat, 3 do
		table.insert(keys, NumberSequenceKeypoint.new(flat[i], flat[i + 1], flat[i + 2]))
	end
	return NumberSequence.new(keys)
end
local function CS(flat)
	local keys = {}
	for i = 1, #flat, 2 do
		table.insert(keys, ColorSequenceKeypoint.new(flat[i], Color3.fromHex(flat[i + 1])))
	end
	return ColorSequence.new(keys)
end
local function R(index)
	return { Ref = index }
end

local PETS = {
	FrostFox_Studs = {
		SourceScale = 11.0639,
		Count = 218,
		Size = V(37.8164, 58.7825, 32.3508),
		-- stylua: ignore
		Rows = {
			{ "Model", "FrostFox_Studs", 0, {  } },
			{ "Part", "Root", 1, { Size=V(11.0639,11.0639,11.0639), Transparency=1, CanCollide=false, Anchored=true, CFrame=C(0,0,0,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "body", 2, { Part0=R(2), Part1=R(10), C0=C(0,6.6383,0,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "leg_BR", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(-4.6468,6.8596,3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "head", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(0,19.3618,-1.1064,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "ear_L", 5, { Part0=R(5), Part1=R(9), C0=C(6.1958,15.4895,1.2392,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "ear_R", 5, { Part0=R(5), Part1=R(25), C0=C(-6.1958,15.4895,1.2392,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "arm_R", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(-7.966,15.4895,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "ear_L", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(6.1958,34.8513,0.1328,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "body", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(0,6.6383,0,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "leg_BR", 10, { Part0=R(10), Part1=R(4), C0=C(-4.6468,0.2213,3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "head", 10, { Part0=R(10), Part1=R(5), C0=C(0,12.7235,-1.1064,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "arm_R", 10, { Part0=R(10), Part1=R(8), C0=C(-7.966,8.8511,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "leg_FR", 10, { Part0=R(10), Part1=R(19), C0=C(-4.2043,0.2213,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "leg_FL", 10, { Part0=R(10), Part1=R(20), C0=C(4.2043,0.2213,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "leg_BL", 10, { Part0=R(10), Part1=R(24), C0=C(4.6468,0.2213,3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "arm_L", 10, { Part0=R(10), Part1=R(26), C0=C(7.966,8.8511,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "tail1", 10, { Part0=R(10), Part1=R(27), C0=C(-4.4256,0.5532,7.1915,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "leg_FR", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(-4.2043,6.8596,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "leg_FL", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(4.2043,6.8596,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "tail3", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(-16.0427,26.5534,11.0639,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "tail2", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(-13.2767,13.2767,11.0639,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "tail3", 22, { Part0=R(22), Part1=R(21), C0=C(-2.766,13.2767,0,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "leg_BL", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(4.6468,6.8596,3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "ear_R", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(-6.1958,34.8513,0.1328,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "arm_L", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(7.966,15.4895,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "tail1", 1, { Size=V(2.2128,2.2128,2.2128), Transparency=1, CanCollide=false, Massless=true, CFrame=C(-4.4256,7.1915,7.1915,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "tail2", 27, { Part0=R(27), Part1=R(22), C0=C(-8.8511,6.0851,3.8724,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "body_blk", 1, { Size=V(13.2767,13.2767,13.2767), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(0,11.6171,0,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 29, { Part0=R(10), Part1=R(29) } },
			{ "Part", "body_blk", 1, { Size=V(8.8511,8.8511,0.8851), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(0,11.6171,-5.8639,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 31, { Part0=R(10), Part1=R(31) } },
			{ "Part", "body_blk", 1, { Size=V(13.5422,1.7702,13.5422), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(0,6.0851,0,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 33, { Part0=R(10), Part1=R(33) } },
			{ "AnimationController", "AnimationController", 1, {  } },
			{ "Animator", "Animator", 35, {  } },
			{ "Part", "tail3_blk", 1, { Size=V(1.7702,1.7702,1.7702), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-15.1797,45.539,7.0256,0.03682,-0.07897,0.9962,-0.42101,0.90286,0.08713,-0.90631,-0.42261,0) } },
			{ "WeldConstraint", "WeldConstraint", 37, { Part0=R(21), Part1=R(37) } },
			{ "Part", "tail3_blk", 1, { Size=V(1.7702,4.4256,1.7702), Color=H"33b8f5", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-14.9363,42.8173,8.2979,0.99619,-0.07903,-0.03685,0.0872,0.90287,0.42098,0,-0.42259,0.90632) } },
			{ "WeldConstraint", "WeldConstraint", 39, { Part0=R(21), Part1=R(39) } },
			{ "Part", "tail3_blk", 1, { Size=V(1.7702,1.7702,1.7702), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-11.086,46.236,12.1814,0.10939,0.40823,0.9063,0.23454,0.87543,-0.42263,-0.96593,0.2588,0.00002) } },
			{ "WeldConstraint", "WeldConstraint", 41, { Part0=R(21), Part1=R(41) } },
			{ "Part", "tail3_blk", 1, { Size=V(1.7702,4.4256,1.7702), Color=H"33b8f5", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-12.5022,43.2045,11.2852,0.90631,0.40821,-0.10937,-0.42261,0.87543,-0.23456,0,0.25881,0.96593) } },
			{ "WeldConstraint", "WeldConstraint", 43, { Part0=R(21), Part1=R(43) } },
			{ "Part", "tail3_blk", 1, { Size=V(1.7702,1.7702,1.7702), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-18.532,46.9773,10.2452,-0.17365,-0.41619,0.89254,-0.00001,0.90631,0.42261,-0.98481,0.07338,-0.15739) } },
			{ "WeldConstraint", "WeldConstraint", 45, { Part0=R(21), Part1=R(45) } },
			{ "Part", "tail3_blk", 1, { Size=V(1.7702,4.4256,1.7702), Color=H"33b8f5", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-16.9278,43.4811,9.9575,0.89253,-0.41619,0.17368,0.42262,0.90631,0,-0.15741,0.0734,0.9848) } },
			{ "WeldConstraint", "WeldConstraint", 47, { Part0=R(21), Part1=R(47) } },
			{ "Part", "tail3_blk", 1, { Size=V(4.4256,4.4256,4.4256), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-14.715,51.0378,10.5107,0,0,1,0,1,0,-1,0,0) } },
			{ "WeldConstraint", "WeldConstraint", 49, { Part0=R(21), Part1=R(49) } },
			{ "Part", "tail3_blk", 1, { Size=V(2.6553,8.8511,2.6553), Color=H"33b8f5", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-14.715,45.3067,10.5107,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 51, { Part0=R(21), Part1=R(51) } },
			{ "Part", "tail3_blk", 1, { Size=V(8.8511,2.6553,8.8511), Color=H"9fd3f7", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-14.715,40.0513,10.5107,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 53, { Part0=R(21), Part1=R(53) } },
			{ "Part", "leg_BR_blk", 1, { Size=V(4.9566,0.8851,2.6553), Color=H"ffffff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.6468,3.983,0.3319,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 55, { Part0=R(4), Part1=R(55) } },
			{ "Part", "leg_BR_blk", 1, { Size=V(0.8851,0.8851,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-7.2469,2.6553,3.0979,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 57, { Part0=R(4), Part1=R(57) } },
			{ "Part", "body_blk", 1, { Size=V(8.8511,4.4256,0.8851), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(0,15.7107,-6.8596,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 59, { Part0=R(10), Part1=R(59) } },
			{ "Part", "body_blk", 1, { Size=V(4.5583,2.6553,0.8851), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-0.0664,12.9448,-7.3022,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 61, { Part0=R(10), Part1=R(61) } },
			{ "Part", "body_blk", 1, { Size=V(4.5583,2.6553,0.8851), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(0.0664,10.5107,-7.7447,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 63, { Part0=R(10), Part1=R(63) } },
			{ "Part", "body_blk", 1, { Size=V(1.7702,1.7702,0.8851), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(0,8.6298,-8.0766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 65, { Part0=R(10), Part1=R(65) } },
			{ "Part", "head_blk", 1, { Size=V(17.7022,17.7022,17.7022), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(0,26.7968,-1.1064,1,0,0,0,1,0,0,0,1), Attr={Face=false} } },
			{ "WeldConstraint", "WeldConstraint", 67, { Part0=R(5), Part1=R(67) } },
			{ "Part", "head_blk", 1, { Size=V(17.9678,2.6553,17.9678), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(0,33.8555,-1.1064,1,0,0,0,1,0,0,0,1), Attr={Face=false} } },
			{ "WeldConstraint", "WeldConstraint", 69, { Part0=R(5), Part1=R(69) } },
			{ "Part", "head_blk", 1, { Size=V(2.6553,4.4256,13.2767), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-10.6545,23.0793,-2.1021,1,0,0,0,1,0,0,0,1), Attr={Face=false} } },
			{ "WeldConstraint", "WeldConstraint", 71, { Part0=R(5), Part1=R(71) } },
			{ "Part", "head_blk", 1, { Size=V(2.6553,4.4256,8.8511), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-12.635,21.8401,-2.9651,1,0,0,0,1,0,0,0,1), Attr={Face=false} } },
			{ "WeldConstraint", "WeldConstraint", 73, { Part0=R(5), Part1=R(73) } },
			{ "Part", "head_blk", 1, { Size=V(1.7702,2.6553,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-14.2503,20.601,-3.5847,1,0,0,0,1,0,0,0,1), Attr={Face=false} } },
			{ "WeldConstraint", "WeldConstraint", 75, { Part0=R(5), Part1=R(75) } },
			{ "Part", "head_blk", 1, { Size=V(2.6553,4.4256,13.2767), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(10.6545,23.0793,-2.1021,1,0,0,0,1,0,0,0,1), Attr={Face=false} } },
			{ "WeldConstraint", "WeldConstraint", 77, { Part0=R(5), Part1=R(77) } },
			{ "Part", "head_blk", 1, { Size=V(2.6553,4.4256,8.8511), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(12.635,21.8401,-2.9651,1,0,0,0,1,0,0,0,1), Attr={Face=false} } },
			{ "WeldConstraint", "WeldConstraint", 79, { Part0=R(5), Part1=R(79) } },
			{ "Part", "head_blk", 1, { Size=V(1.7702,2.6553,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(14.2503,20.601,-3.5847,1,0,0,0,1,0,0,0,1), Attr={Face=false} } },
			{ "WeldConstraint", "WeldConstraint", 81, { Part0=R(5), Part1=R(81) } },
			{ "Part", "head_blk", 1, { Size=V(8.9175,5.2,5.5762), Color=H"f2f5ff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(0,23.4555,-12.5907,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 83, { Part0=R(5), Part1=R(83) } },
			{ "Part", "head_blk", 1, { Size=V(5.2,3.2196,1.4826), Color=H"23263d", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(0,24.6946,-15.5669,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 85, { Part0=R(5), Part1=R(85) } },
			{ "Part", "head_blk", 1, { Size=V(1.737,1.9804,0.874), Color=H"23263d", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(0,22.0835,-15.3788,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 87, { Part0=R(5), Part1=R(87) } },
			{ "Part", "head_blk", 1, { Size=V(3.7175,0.874,0.874), Color=H"23263d", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(0,21.1542,-15.5116,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 89, { Part0=R(5), Part1=R(89) } },
			{ "Part", "head_blk", 1, { Size=V(5.6979,5.9524,0.7413), Color=H"151826", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-4.9566,28.0359,-10.732,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 91, { Part0=R(5), Part1=R(91) } },
			{ "Part", "head_blk", 1, { Size=V(4.7132,4.9566,0.7413), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-4.9566,28.0359,-10.9865,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 93, { Part0=R(5), Part1=R(93) } },
			{ "Part", "head_blk", 1, { Size=V(2.7217,3.7175,0.6196), Color=H"33b8f5", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-5.3328,27.538,-11.2299,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 95, { Part0=R(5), Part1=R(95) } },
			{ "Part", "head_blk", 1, { Size=V(1.4826,1.9804,0.6196), Color=H"151826", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-5.4545,27.2946,-11.4179,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 97, { Part0=R(5), Part1=R(97) } },
			{ "Part", "head_blk", 1, { Size=V(0.863,0.863,0.5532), Color=H"ffffff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-4.2153,29.0317,-11.5397,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 99, { Part0=R(5), Part1=R(99) } },
			{ "Part", "head_blk", 1, { Size=V(4.9566,1.1175,0.9958), Color=H"a99be0", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(-4.9566,32.1296,-10.8648,0.99026,0.1392,0,-0.1392,0.99026,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 101, { Part0=R(5), Part1=R(101) } },
			{ "Part", "head_blk", 1, { Size=V(5.6979,5.9524,0.7413), Color=H"151826", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(4.9566,28.0359,-10.732,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 103, { Part0=R(5), Part1=R(103) } },
			{ "Part", "head_blk", 1, { Size=V(4.7132,4.9566,0.7413), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(4.9566,28.0359,-10.9865,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 105, { Part0=R(5), Part1=R(105) } },
			{ "Part", "head_blk", 1, { Size=V(2.7217,3.7175,0.6196), Color=H"33b8f5", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(5.3328,27.538,-11.2299,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 107, { Part0=R(5), Part1=R(107) } },
			{ "Part", "head_blk", 1, { Size=V(1.4826,1.9804,0.6196), Color=H"151826", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(5.4545,27.2946,-11.4179,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 109, { Part0=R(5), Part1=R(109) } },
			{ "Part", "head_blk", 1, { Size=V(0.863,0.863,0.5532), Color=H"ffffff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(4.2153,29.0317,-11.5397,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 111, { Part0=R(5), Part1=R(111) } },
			{ "Part", "head_blk", 1, { Size=V(4.9566,1.1175,0.9958), Color=H"a99be0", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(4.9566,32.1296,-10.8648,0.99026,-0.1392,0,0.1392,0.99026,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 113, { Part0=R(5), Part1=R(113) } },
			{ "Part", "tail3_blk", 1, { Size=V(8.8511,8.8511,8.8511), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-14.9363,35.4045,10.5107,0.99418,0.1077,0,-0.1077,0.99418,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 115, { Part0=R(21), Part1=R(115) } },
			{ "Part", "leg_BL_blk", 1, { Size=V(4.6911,4.4256,4.4256), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.6468,5.0894,3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 117, { Part0=R(24), Part1=R(117) } },
			{ "Part", "leg_BL_blk", 1, { Size=V(4.9566,0.8851,4.6911), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.6468,4.9124,3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 119, { Part0=R(24), Part1=R(119) } },
			{ "Part", "leg_BL_blk", 1, { Size=V(4.4256,2.7881,8.8511), Color=H"3d8bea", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.6468,2.7217,2.766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 121, { Part0=R(24), Part1=R(121) } },
			{ "Part", "leg_BL_blk", 1, { Size=V(4.6911,1.0179,9.1167), Color=H"f4f7ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.6468,1.1506,2.766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 123, { Part0=R(24), Part1=R(123) } },
			{ "Part", "leg_BL_blk", 1, { Size=V(4.9566,0.8851,2.6553), Color=H"ffffff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.6468,3.983,0.3319,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 125, { Part0=R(24), Part1=R(125) } },
			{ "Part", "leg_BL_blk", 1, { Size=V(0.8851,0.8851,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(7.2469,2.6553,3.0979,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 127, { Part0=R(24), Part1=R(127) } },
			{ "Part", "tail3_blk", 1, { Size=V(8.8511,13.2767,8.8511), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-16.0427,29.3193,11.0639,0.99418,0.1077,0,-0.1077,0.99418,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 129, { Part0=R(21), Part1=R(129) } },
			{ "Part", "arm_R_blk", 1, { Size=V(2.6553,4.4256,2.6553), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-7.966,12.7235,-2.766,0.99452,0.02705,0.10094,0,0.96592,-0.25883,-0.1045,0.25741,0.96063) } },
			{ "WeldConstraint", "WeldConstraint", 131, { Part0=R(8), Part1=R(131) } },
			{ "Part", "arm_R_blk", 1, { Size=V(4.4256,2.6553,4.4256), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-8.1873,9.7362,-4.0936,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 133, { Part0=R(8), Part1=R(133) } },
			{ "Part", "arm_L_blk", 1, { Size=V(2.6553,4.4256,2.6553), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(7.966,12.7235,-2.766,0.99452,-0.02705,-0.10094,0,0.96592,-0.25883,0.1045,0.25741,0.96063) } },
			{ "WeldConstraint", "WeldConstraint", 135, { Part0=R(26), Part1=R(135) } },
			{ "Part", "arm_L_blk", 1, { Size=V(4.4256,2.6553,4.4256), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(8.1873,9.7362,-4.0936,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 137, { Part0=R(26), Part1=R(137) } },
			{ "Part", "tail1_blk", 1, { Size=V(4.4256,8.8511,4.4256), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-5.5319,7.7447,8.2979,0.80316,-0.59577,0,0.59577,0.80316,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 139, { Part0=R(27), Part1=R(139) } },
			{ "Part", "tail1_blk", 1, { Size=V(8.8511,8.8511,8.8511), Color=H"a99be0", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-10.5107,10.5107,10.5107,0.93361,-0.3583,0,0.3583,0.93361,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 141, { Part0=R(27), Part1=R(141) } },
			{ "Part", "tail2_blk", 1, { Size=V(13.2767,13.2767,8.8511), Color=H"a99be0", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-16.0427,22.681,11.6171,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 143, { Part0=R(22), Part1=R(143) } },
			{ "Part", "tail2_blk", 1, { Size=V(13.2767,13.2767,8.8511), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-14.3831,16.0427,11.6171,0.98921,-0.1465,0,0.1465,0.98921,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 145, { Part0=R(22), Part1=R(145) } },
			{ "Part", "head_blk", 1, { Size=V(2.4783,2.4783,1.2392), Color=H"33b8f5", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(0,32.8708,-10.8648,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 147, { Part0=R(5), Part1=R(147) } },
			{ "Part", "head_blk", 1, { Size=V(1.2392,3.9609,1.5047), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CanCollide=false, Massless=true, CFrame=C(0,35.4709,-10.8648,1,0,0,0,1,0,0,0,1), Attr={Face=true} } },
			{ "WeldConstraint", "WeldConstraint", 149, { Part0=R(5), Part1=R(149) } },
			{ "Part", "ear_R_blk", 1, { Size=V(8.8511,4.4256,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-6.1958,36.71,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 151, { Part0=R(25), Part1=R(151) } },
			{ "Part", "ear_R_blk", 1, { Size=V(4.4256,4.6911,1.1506), Color=H"7cc8f2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-5.9524,36.71,-1.2392,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 153, { Part0=R(25), Part1=R(153) } },
			{ "Part", "ear_R_blk", 1, { Size=V(4.4256,4.4256,4.6911), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-6.9371,40.4275,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 155, { Part0=R(25), Part1=R(155) } },
			{ "Part", "ear_R_blk", 1, { Size=V(4.4256,4.6911,1.1506), Color=H"7cc8f2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-6.6937,40.4275,-1.1064,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 157, { Part0=R(25), Part1=R(157) } },
			{ "Part", "ear_R_blk", 1, { Size=V(4.4256,4.4256,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-7.6783,44.0233,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 159, { Part0=R(25), Part1=R(159) } },
			{ "Part", "ear_R_blk", 1, { Size=V(1.7702,4.6911,1.1506), Color=H"7cc8f2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-7.4349,44.0233,-1.2392,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 161, { Part0=R(25), Part1=R(161) } },
			{ "Part", "ear_R_blk", 1, { Size=V(4.4256,2.6553,4.6911), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-8.4307,47.2429,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 163, { Part0=R(25), Part1=R(163) } },
			{ "Part", "ear_R_blk", 1, { Size=V(0.8851,2.9209,1.1506), Color=H"7cc8f2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-8.1762,47.2429,-1.1064,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 165, { Part0=R(25), Part1=R(165) } },
			{ "Part", "ear_R_blk", 1, { Size=V(1.7702,2.6553,4.4256), Color=H"a99be0", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-9.172,49.9646,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 167, { Part0=R(25), Part1=R(167) } },
			{ "Part", "ear_L_blk", 1, { Size=V(8.8511,4.4256,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(6.1958,36.71,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 169, { Part0=R(9), Part1=R(169) } },
			{ "Part", "ear_L_blk", 1, { Size=V(4.4256,4.6911,1.1506), Color=H"7cc8f2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(5.9524,36.71,-1.2392,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 171, { Part0=R(9), Part1=R(171) } },
			{ "Part", "ear_L_blk", 1, { Size=V(4.4256,4.4256,4.6911), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(6.9371,40.4275,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 173, { Part0=R(9), Part1=R(173) } },
			{ "Part", "ear_L_blk", 1, { Size=V(4.4256,4.6911,1.1506), Color=H"7cc8f2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(6.6937,40.4275,-1.1064,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 175, { Part0=R(9), Part1=R(175) } },
			{ "Part", "ear_L_blk", 1, { Size=V(4.4256,4.4256,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(7.6783,44.0233,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 177, { Part0=R(9), Part1=R(177) } },
			{ "Part", "ear_L_blk", 1, { Size=V(1.7702,4.6911,1.1506), Color=H"7cc8f2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(7.4349,44.0233,-1.2392,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 179, { Part0=R(9), Part1=R(179) } },
			{ "Part", "ear_L_blk", 1, { Size=V(4.4256,2.6553,4.6911), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(8.4307,47.2429,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 181, { Part0=R(9), Part1=R(181) } },
			{ "Part", "ear_L_blk", 1, { Size=V(0.8851,2.9209,1.1506), Color=H"7cc8f2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(8.1762,47.2429,-1.1064,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 183, { Part0=R(9), Part1=R(183) } },
			{ "Part", "ear_L_blk", 1, { Size=V(1.7702,2.6553,4.4256), Color=H"a99be0", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(9.172,49.9646,0.7523,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 185, { Part0=R(9), Part1=R(185) } },
			{ "Part", "leg_FR_blk", 1, { Size=V(4.6911,4.4256,4.4256), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.2043,5.0894,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 187, { Part0=R(19), Part1=R(187) } },
			{ "Part", "leg_FR_blk", 1, { Size=V(5.0894,0.8851,4.6911), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.2707,4.9124,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 189, { Part0=R(19), Part1=R(189) } },
			{ "Part", "leg_FR_blk", 1, { Size=V(4.4256,2.7881,8.8511), Color=H"3d8bea", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.2043,2.589,-3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 191, { Part0=R(19), Part1=R(191) } },
			{ "Part", "leg_FR_blk", 1, { Size=V(4.6911,1.0179,9.1167), Color=H"f4f7ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.2043,1.2834,-3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 193, { Part0=R(19), Part1=R(193) } },
			{ "Part", "leg_FR_blk", 1, { Size=V(4.9566,0.8851,2.6553), Color=H"ffffff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.2043,3.983,-6.0851,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 195, { Part0=R(19), Part1=R(195) } },
			{ "Part", "leg_FR_blk", 1, { Size=V(0.8851,0.8851,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-6.8043,2.6553,-3.3192,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 197, { Part0=R(19), Part1=R(197) } },
			{ "Part", "leg_FL_blk", 1, { Size=V(4.6911,4.4256,4.4256), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.2043,5.0894,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 199, { Part0=R(20), Part1=R(199) } },
			{ "Part", "leg_FL_blk", 1, { Size=V(5.0894,0.8851,4.6911), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.2707,4.9124,-2.766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 201, { Part0=R(20), Part1=R(201) } },
			{ "Part", "leg_FL_blk", 1, { Size=V(4.4256,2.7881,8.8511), Color=H"3d8bea", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.2043,2.589,-3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 203, { Part0=R(20), Part1=R(203) } },
			{ "Part", "leg_FL_blk", 1, { Size=V(4.6911,1.0179,9.1167), Color=H"f4f7ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.2043,1.2834,-3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 205, { Part0=R(20), Part1=R(205) } },
			{ "Part", "leg_FL_blk", 1, { Size=V(4.9566,0.8851,2.6553), Color=H"ffffff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(4.2043,3.983,-6.0851,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 207, { Part0=R(20), Part1=R(207) } },
			{ "Part", "leg_FL_blk", 1, { Size=V(0.8851,0.8851,4.4256), Color=H"f2f5ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(6.8043,2.6553,-3.3192,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 209, { Part0=R(20), Part1=R(209) } },
			{ "Part", "leg_BR_blk", 1, { Size=V(4.6911,4.4256,4.4256), Color=H"dce4f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.6468,5.0894,3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 211, { Part0=R(4), Part1=R(211) } },
			{ "Part", "leg_BR_blk", 1, { Size=V(4.9566,0.8851,4.6911), Color=H"c9c2ee", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.6468,4.9124,3.6511,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 213, { Part0=R(4), Part1=R(213) } },
			{ "Part", "leg_BR_blk", 1, { Size=V(4.4256,2.7881,8.8511), Color=H"3d8bea", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.6468,2.7217,2.766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 215, { Part0=R(4), Part1=R(215) } },
			{ "Part", "leg_BR_blk", 1, { Size=V(4.6911,1.0179,9.1167), Color=H"f4f7ff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, Massless=true, CFrame=C(-4.6468,1.1506,2.766,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 217, { Part0=R(4), Part1=R(217) } },
		},
	},
	GlacierShark = {
		SourceScale = 3.446,
		Count = 197,
		Size = V(38.3514, 57.2654, 80.2421),
		-- stylua: ignore
		Rows = {
			{ "Model", "GlacierShark", 0, { Attr={Tier="Mythic"} } },
			{ "Part", "Root", 1, { Size=V(3.446,3.446,3.446), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Anchored=true, CFrame=C(0,0,0,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "body", 2, { Part0=R(2), Part1=R(12), C0=C(0,33.0811,0,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "Motor6D", "leg_L", 2, { Part0=R(2), Part1=R(24), C0=C(-6.8919,27.7399,-1.3784,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "leg_R", 2, { Part0=R(2), Part1=R(27), C0=C(6.8919,27.7399,-1.3784,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "arm_L", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-10.6808,36.6623,-6.8226,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "Part", "head", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.002,43.1965,-9.5889,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "Part", "arm_R", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(10.6841,36.6623,-6.8226,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "Part", "tail3", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0009,20.4964,30.3286,1,0,0,0,0.89879,0.43837,0,-0.43837,0.89879) } },
			{ "Attachment", "FX_Tail", 9, { CFrame=C(0,15.8514,11.7162,1,0,0,0,1,0,0,0,1) } },
			{ "ParticleEmitter", "TailGlow", 10, { Color=CS{0,"46f0ff",1,"46f0ff"}, Size=NS{0,1.723,0,1,0,0}, Lifetime=NR(0.8,1.2), Rate=14, Speed=NR(3.446,6.8919), LightEmission=1 } },
			{ "Part", "body", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0015,33.0811,0,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "Attachment", "FX_Aura", 12, {  } },
			{ "ParticleEmitter", "FrostSparkles", 13, { Color=CS{0,"8cf0ff",1,"ffffff"}, Size=NS{0,2.7568,0,1,0,0}, Lifetime=NR(1.5,2.5), Rate=35, Speed=NR(6.8919,13.7838), SpreadAngle=V2(180,180), LightEmission=1 } },
			{ "PointLight", "PointLight", 13, { Color=H"5adcff", Brightness=1.5, Range=16 } },
			{ "Attachment", "FX_Head", 12, { CFrame=C(0,31.3582,8.9595,1,0,0,0,1,0,0,0,1) } },
			{ "ParticleEmitter", "FinGlow", 16, { Color=CS{0,"46f0ff",1,"46f0ff"}, Size=NS{0,1.723,0,1,0,0}, Lifetime=NR(0.8,1.2), Rate=14, Speed=NR(3.446,6.8919), LightEmission=1 } },
			{ "Attachment", "FX_Feet", 12, { CFrame=C(0,-26.3738,18.8563,1,0,0,0,1,0,0,0,1) } },
			{ "ParticleEmitter", "ColdMist", 18, { Color=CS{0,"c8f0ff",1,"c8f0ff"}, Size=NS{0,10.3379,0,1,24.1217,0}, Transparency=NS{0,1,0,0.3,0.7,0,1,1,0}, Texture="rbxasset://textures/particles/smoke_main.dds", Lifetime=NR(2,3), Rate=8, Speed=NR(1.723,5.1689), SpreadAngle=V2(80,80), LightEmission=0.3 } },
			{ "Motor6D", "arm_L", 12, { Part0=R(12), Part1=R(6), C0=C(-10.6824,-1.3784,-7.5811,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "head", 12, { Part0=R(12), Part1=R(7), C0=C(0,2.0676,-13.7838,1,0,0,0,0.89879,0.43837,0,-0.43837,0.89879) } },
			{ "Motor6D", "arm_R", 12, { Part0=R(12), Part1=R(8), C0=C(10.6824,-1.3784,-7.5811,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "tail1", 12, { Part0=R(12), Part1=R(28), C0=C(0,1.0338,15.1622,1,0,0,0,0.9703,0.24192,0,-0.24192,0.9703) } },
			{ "Part", "leg_L", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-6.8906,27.7398,-1.3784,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "tail2", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0009,20.4963,21.7137,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "tail3", 25, { Part0=R(25), Part1=R(9), C0=C(0,0,8.6149,1,0,0,0,0.89879,0.43837,0,-0.43837,0.89879) } },
			{ "Part", "leg_R", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(6.8932,27.7398,-1.3784,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "tail1", 1, { Size=V(0.6892,0.6892,0.6892), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0011,24.5609,12.5844,1,0,0,0,0.91355,-0.40674,0,0.40674,0.91355) } },
			{ "Motor6D", "tail2", 28, { Part0=R(28), Part1=R(25), C0=C(0,0,9.9933,1,0,0,0,0.91355,0.40674,0,-0.40674,0.91355) } },
			{ "Part", "body_blk", 1, { Size=V(20.6757,15.8514,20.6757), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0017,36.5603,-1.6547,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 30, { Part0=R(12), Part1=R(30) } },
			{ "Part", "body_blk", 1, { Size=V(22.0541,5.5135,18.6081), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0014,30.8579,-6.11,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 32, { Part0=R(12), Part1=R(32) } },
			{ "Part", "body_blk", 1, { Size=V(17.2298,3.446,17.3331), Color=H"eef3fa", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0013,28.3271,-9.0275,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 34, { Part0=R(12), Part1=R(34) } },
			{ "Part", "body_blk", 1, { Size=V(17.2298,13.7838,10.3379), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0013,27.5311,8.7828,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 36, { Part0=R(12), Part1=R(36) } },
			{ "Part", "body_blk", 1, { Size=V(18.6081,4.8243,8.9595), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.001,22.6433,4.964,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 38, { Part0=R(12), Part1=R(38) } },
			{ "Part", "body_blk", 1, { Size=V(13.7838,2.7568,7.5811), Color=H"eef3fa", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0009,20.4115,2.7831,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 40, { Part0=R(12), Part1=R(40) } },
			{ "Part", "body_blk", 1, { Size=V(4.1351,5.5135,16.5406), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0019,42.4324,8.1806,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 42, { Part0=R(12), Part1=R(42) } },
			{ "Part", "body_blk", 1, { Size=V(4.1351,5.5135,11.7162), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.002,44.6555,14.2905,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 44, { Part0=R(12), Part1=R(44) } },
			{ "Part", "body_blk", 1, { Size=V(3.446,5.5135,7.5811), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0022,47.303,19.8573,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 46, { Part0=R(12), Part1=R(46) } },
			{ "Part", "body_blk", 1, { Size=V(3.1014,4.8243,4.1351), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0023,50.1033,24.6689,1,0,0,0,0.78801,-0.61566,0,0.61566,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 48, { Part0=R(12), Part1=R(48) } },
			{ "Part", "body_blk", 1, { Size=V(2.4122,3.446,2.4122), Color=H"5fcdff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0015,32.2322,15.0794,0.70712,0.00002,0.7071,0.43533,0.788,-0.43536,-0.5572,0.61568,0.5572) } },
			{ "WeldConstraint", "WeldConstraint", 50, { Part0=R(12), Part1=R(50) } },
			{ "Part", "body_blk", 1, { Size=V(2.0676,3.1014,2.0676), Color=H"5fcdff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(5.5156,46.4719,-0.9077,0.68303,-0.18299,0.7071,0.62444,0.64848,-0.43536,-0.37887,0.73891,0.5572) } },
			{ "WeldConstraint", "WeldConstraint", 52, { Part0=R(12), Part1=R(52) } },
			{ "Part", "body_blk", 1, { Size=V(2.0676,3.1014,2.0676), Color=H"5fcdff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-5.5114,46.4719,-0.9077,0.68302,0.18303,0.7071,0.21655,0.87382,-0.43536,-0.69756,0.45048,0.5572) } },
			{ "WeldConstraint", "WeldConstraint", 54, { Part0=R(12), Part1=R(54) } },
			{ "Part", "head_blk", 1, { Size=V(19.2973,11.027,17.2298), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0022,48.3583,-17.299,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 56, { Part0=R(7), Part1=R(56) } },
			{ "Part", "head_blk", 1, { Size=V(20.3311,3.446,15.8514), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.002,44.3135,-18.1588,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 58, { Part0=R(7), Part1=R(58) } },
			{ "Part", "head_blk", 1, { Size=V(15.1622,9.6487,4.8243), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0023,49.9768,-28.2285,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 60, { Part0=R(7), Part1=R(60) } },
			{ "Part", "head_blk", 1, { Size=V(11.027,7.5811,4.1351), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0023,50.2342,-32.7536,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 62, { Part0=R(7), Part1=R(62) } },
			{ "Part", "head_blk", 1, { Size=V(6.8919,5.5135,2.7568), Color=H"6294cd", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0023,50.4451,-36.2317,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 64, { Part0=R(7), Part1=R(64) } },
			{ "Part", "head_blk", 1, { Size=V(17.2298,4.8243,20.6757), Color=H"eef3fa", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0018,39.3715,-23.0846,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 66, { Part0=R(7), Part1=R(66) } },
			{ "Part", "head_blk", 1, { Size=V(15.8514,2.0676,19.2973), Color=H"6e1834", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0019,42.8138,-22.7052,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 68, { Part0=R(7), Part1=R(68) } },
			{ "Part", "head_blk", 1, { Size=V(14.473,0.5169,0.5169), Color=H"aa3250", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.002,43.9733,-32.5519,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 70, { Part0=R(7), Part1=R(70) } },
			{ "Part", "head_blk", 1, { Size=V(1.5507,1.5507,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-6.2006,45.2897,-31.867,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 72, { Part0=R(7), Part1=R(72) } },
			{ "Part", "head_blk", 1, { Size=V(1.5507,1.5507,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-3.0993,45.2897,-31.867,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 74, { Part0=R(7), Part1=R(74) } },
			{ "Part", "head_blk", 1, { Size=V(1.5507,1.5507,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0021,45.2897,-31.867,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 76, { Part0=R(7), Part1=R(76) } },
			{ "Part", "head_blk", 1, { Size=V(1.5507,1.5507,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(3.1034,45.2897,-31.867,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 78, { Part0=R(7), Part1=R(78) } },
			{ "Part", "head_blk", 1, { Size=V(1.5507,1.5507,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(6.2048,45.2897,-31.867,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 80, { Part0=R(7), Part1=R(80) } },
			{ "Part", "head_blk", 1, { Size=V(1.0338,1.5507,1.5507), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(7.5831,44.5374,-28.3278,1,0,0,0,0.54464,-0.83867,0,0.83867,0.54464) } },
			{ "WeldConstraint", "WeldConstraint", 82, { Part0=R(7), Part1=R(82) } },
			{ "Part", "head_blk", 1, { Size=V(1.0338,1.5507,1.5507), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-7.5791,44.5373,-28.3278,1,0,0,0,0.54464,-0.83867,0,0.83867,0.54464) } },
			{ "WeldConstraint", "WeldConstraint", 84, { Part0=R(7), Part1=R(84) } },
			{ "Part", "head_blk", 1, { Size=V(1.0338,1.5507,1.5507), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(7.5831,43.8209,-24.9572,1,0,0,0,0.54464,-0.83867,0,0.83867,0.54464) } },
			{ "WeldConstraint", "WeldConstraint", 86, { Part0=R(7), Part1=R(86) } },
			{ "Part", "head_blk", 1, { Size=V(1.0338,1.5507,1.5507), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-7.5791,43.8209,-24.9572,1,0,0,0,0.54464,-0.83867,0,0.83867,0.54464) } },
			{ "WeldConstraint", "WeldConstraint", 88, { Part0=R(7), Part1=R(88) } },
			{ "Part", "head_blk", 1, { Size=V(1.0338,1.5507,1.5507), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(7.5831,43.1044,-21.5865,1,0,0,0,0.54464,-0.83867,0,0.83867,0.54464) } },
			{ "WeldConstraint", "WeldConstraint", 90, { Part0=R(7), Part1=R(90) } },
			{ "Part", "head_blk", 1, { Size=V(1.0338,1.5507,1.5507), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-7.5791,43.1044,-21.5865,1,0,0,0,0.54464,-0.83867,0,0.83867,0.54464) } },
			{ "WeldConstraint", "WeldConstraint", 92, { Part0=R(7), Part1=R(92) } },
			{ "Part", "head_blk", 1, { Size=V(1.3784,1.3784,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-4.65,43.8635,-31.2894,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 94, { Part0=R(7), Part1=R(94) } },
			{ "Part", "head_blk", 1, { Size=V(1.3784,1.3784,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-1.5487,43.8635,-31.2894,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 96, { Part0=R(7), Part1=R(96) } },
			{ "Part", "head_blk", 1, { Size=V(1.3784,1.3784,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(1.5527,43.8635,-31.2894,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 98, { Part0=R(7), Part1=R(98) } },
			{ "Part", "head_blk", 1, { Size=V(1.3784,1.3784,1.0338), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(4.654,43.8635,-31.2894,0.70712,-0.70709,0,0.69164,0.69167,-0.20791,0.14701,0.14702,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 100, { Part0=R(7), Part1=R(100) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,5.1689,5.1689), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(9.7199,50.5663,-21.0573,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 102, { Part0=R(7), Part1=R(102) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,3.9628,3.9628), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(9.9266,50.5663,-21.0573,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 104, { Part0=R(7), Part1=R(104) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,2.7568,2.0676), Color=H"5fcdff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(10.1334,50.4083,-21.9717,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 106, { Part0=R(7), Part1=R(106) } },
			{ "Part", "head_blk", 1, { Size=V(0.2757,1.5507,1.1027), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(10.3057,50.3114,-22.3445,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 108, { Part0=R(7), Part1=R(108) } },
			{ "Part", "head_blk", 1, { Size=V(0.2068,0.7581,0.7581), Color=H"ffffff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(10.4091,51.3373,-20.5411,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 110, { Part0=R(7), Part1=R(110) } },
			{ "Part", "head_blk", 1, { Size=V(1.0338,1.2061,6.5473), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(9.9957,53.5999,-20.4125,1,0,0,0,0.99756,0.06976,0,-0.06976,0.99756) } },
			{ "WeldConstraint", "WeldConstraint", 112, { Part0=R(7), Part1=R(112) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,5.8581,0.7581), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(9.7196,45.6487,-11.1814,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 114, { Part0=R(7), Part1=R(114) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,5.8581,0.7581), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(9.7197,46.0786,-13.2038,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 116, { Part0=R(7), Part1=R(116) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,5.8581,0.7581), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(9.7197,46.5085,-15.2261,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 118, { Part0=R(7), Part1=R(118) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,5.1689,5.1689), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-9.7153,50.5663,-21.0573,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 120, { Part0=R(7), Part1=R(120) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,3.9628,3.9628), Color=H"ffffff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-9.922,50.5663,-21.0573,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 122, { Part0=R(7), Part1=R(122) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,2.7568,2.0676), Color=H"5fcdff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-10.1288,50.4083,-21.9717,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 124, { Part0=R(7), Part1=R(124) } },
			{ "Part", "head_blk", 1, { Size=V(0.2757,1.5507,1.1027), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-10.3011,50.3114,-22.3445,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 126, { Part0=R(7), Part1=R(126) } },
			{ "Part", "head_blk", 1, { Size=V(0.2068,0.7581,0.7581), Color=H"ffffff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-10.4044,51.3373,-20.5411,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 128, { Part0=R(7), Part1=R(128) } },
			{ "Part", "head_blk", 1, { Size=V(1.0338,1.2061,6.5473), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-9.9908,53.5999,-20.4125,1,0,0,0,0.99756,0.06976,0,-0.06976,0.99756) } },
			{ "WeldConstraint", "WeldConstraint", 130, { Part0=R(7), Part1=R(130) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,5.8581,0.7581), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-9.7155,45.6487,-11.1814,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 132, { Part0=R(7), Part1=R(132) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,5.8581,0.7581), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-9.7155,46.0787,-13.2038,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 134, { Part0=R(7), Part1=R(134) } },
			{ "Part", "head_blk", 1, { Size=V(0.3446,5.8581,0.7581), Color=H"121626", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-9.7155,46.5085,-15.2261,1,0,0,0,0.97815,-0.20791,0,0.20791,0.97815) } },
			{ "WeldConstraint", "WeldConstraint", 136, { Part0=R(7), Part1=R(136) } },
			{ "Part", "arm_R_blk", 1, { Size=V(4.1351,15.8514,10.3379), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(13.7852,31.2314,-11.0657,0.92719,-0.3746,0,0.29519,0.73063,-0.61566,0.23063,0.57083,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 138, { Part0=R(8), Part1=R(138) } },
			{ "Part", "arm_R_blk", 1, { Size=V(1.3784,10.3379,6.2027), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(15.8528,31.8933,-9.674,0.92719,-0.3746,0,0.29519,0.73063,-0.61566,0.23063,0.57083,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 140, { Part0=R(8), Part1=R(140) } },
			{ "Part", "arm_R_blk", 1, { Size=V(3.1014,4.4797,4.8243), Color=H"5fcdff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(16.7141,26.4964,-15.6397,0.86603,-0.49999,0,0.394,0.68244,-0.61566,0.30783,0.53318,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 142, { Part0=R(8), Part1=R(142) } },
			{ "Part", "arm_R_blk", 1, { Size=V(1.723,2.4122,1.723), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(17.4032,24.9605,-18.1516,0.61239,-0.35354,0.7071,0.771,0.46477,-0.43536,-0.17472,0.81179,0.5572) } },
			{ "WeldConstraint", "WeldConstraint", 144, { Part0=R(8), Part1=R(144) } },
			{ "Part", "arm_L_blk", 1, { Size=V(4.1351,15.8514,10.3379), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-13.7824,31.2314,-11.0657,0.92718,0.37461,0,-0.2952,0.73063,-0.61566,-0.23063,0.57083,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 146, { Part0=R(6), Part1=R(146) } },
			{ "Part", "arm_L_blk", 1, { Size=V(1.3784,10.3379,6.2027), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-15.8499,31.8933,-9.674,0.92718,0.37461,0,-0.2952,0.73063,-0.61566,-0.23063,0.57083,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 148, { Part0=R(6), Part1=R(148) } },
			{ "Part", "arm_L_blk", 1, { Size=V(3.1014,4.4797,4.8243), Color=H"5fcdff", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-16.7116,26.4964,-15.6397,0.86602,0.50001,0,-0.39401,0.68243,-0.61566,-0.30784,0.53318,0.78801) } },
			{ "WeldConstraint", "WeldConstraint", 150, { Part0=R(6), Part1=R(150) } },
			{ "Part", "arm_L_blk", 1, { Size=V(1.723,2.4122,1.723), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-17.4009,24.9605,-18.1516,0.61237,0.35357,0.7071,-0.01699,0.90009,-0.43536,-0.79039,0.25459,0.5572) } },
			{ "WeldConstraint", "WeldConstraint", 152, { Part0=R(6), Part1=R(152) } },
			{ "Part", "tail1_blk", 1, { Size=V(13.0946,11.7162,10.3379), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.001,22.4585,17.3065,1,0,0,0,0.91355,-0.40674,0,0.40674,0.91355) } },
			{ "WeldConstraint", "WeldConstraint", 154, { Part0=R(28), Part1=R(154) } },
			{ "Part", "tail1_blk", 1, { Size=V(13.7838,3.446,8.9595), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0008,17.7365,15.2041,1,0,0,0,0.91355,-0.40674,0,0.40674,0.91355) } },
			{ "WeldConstraint", "WeldConstraint", 156, { Part0=R(28), Part1=R(156) } },
			{ "Part", "tail1_blk", 1, { Size=V(10.3379,2.0676,7.5811), Color=H"eef3fa", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0007,15.9878,14.0484,1,0,0,0,0.91355,-0.40674,0,0.40674,0.91355) } },
			{ "WeldConstraint", "WeldConstraint", 158, { Part0=R(28), Part1=R(158) } },
			{ "Part", "tail2_blk", 1, { Size=V(8.9595,8.2703,8.9595), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0009,20.4963,26.1935,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 160, { Part0=R(25), Part1=R(160) } },
			{ "Part", "tail2_blk", 1, { Size=V(9.6487,2.7568,7.5811), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0008,16.7058,26.1935,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 162, { Part0=R(25), Part1=R(162) } },
			{ "Part", "tail3_blk", 1, { Size=V(4.8243,6.2027,4.8243), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.001,21.4027,32.187,1,0,0,0,0.89879,0.43837,0,-0.43837,0.89879) } },
			{ "WeldConstraint", "WeldConstraint", 164, { Part0=R(9), Part1=R(164) } },
			{ "Part", "tail3_blk", 1, { Size=V(2.7568,14.473,5.5135), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0014,30.4009,32.399,1,0,0,0,0.98769,-0.15643,0,0.15643,0.98769) } },
			{ "WeldConstraint", "WeldConstraint", 166, { Part0=R(9), Part1=R(166) } },
			{ "Part", "tail3_blk", 1, { Size=V(2.7568,8.9595,4.8243), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0008,17.3483,37.0015,1,0,0,0,0.48481,0.87462,0,-0.87462,0.48481) } },
			{ "WeldConstraint", "WeldConstraint", 168, { Part0=R(9), Part1=R(168) } },
			{ "Part", "tail3_blk", 1, { Size=V(2.0676,4.1351,3.1014), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.0018,39.0335,33.7479,1,0,0,0,0.98769,-0.15643,0,0.15643,0.98769) } },
			{ "WeldConstraint", "WeldConstraint", 170, { Part0=R(9), Part1=R(170) } },
			{ "Part", "leg_R_blk", 1, { Size=V(10.3379,11.7162,10.3379), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(6.8929,22.2263,-1.3784,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 172, { Part0=R(27), Part1=R(172) } },
			{ "Part", "leg_R_blk", 1, { Size=V(8.2703,9.6487,8.2703), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(6.8925,12.5777,-1.0338,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 174, { Part0=R(27), Part1=R(174) } },
			{ "Part", "leg_R_blk", 1, { Size=V(9.6487,2.0676,9.6487), Color=H"64ace2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(6.8922,7.0642,-1.0338,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 176, { Part0=R(27), Part1=R(176) } },
			{ "Part", "leg_R_blk", 1, { Size=V(11.027,5.1689,15.1622), Color=H"a0dcf8", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(6.892,3.1014,-3.446,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 178, { Part0=R(27), Part1=R(178) } },
			{ "Part", "leg_R_blk", 1, { Size=V(11.7162,1.3784,15.8514), Color=H"64ace2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(6.8919,0.6892,-3.446,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 180, { Part0=R(27), Part1=R(180) } },
			{ "Part", "leg_R_blk", 1, { Size=V(3.1014,3.446,2.0676), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(6.8921,3.6183,-11.5439,0.70712,-0.70709,0,0.70709,0.70712,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 182, { Part0=R(27), Part1=R(182) } },
			{ "Part", "leg_L_blk", 1, { Size=V(10.3379,11.7162,10.3379), Color=H"2e548c", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-6.8909,22.2263,-1.3784,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 184, { Part0=R(24), Part1=R(184) } },
			{ "Part", "leg_L_blk", 1, { Size=V(8.2703,9.6487,8.2703), Color=H"4678b6", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-6.8913,12.5777,-1.0338,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 186, { Part0=R(24), Part1=R(186) } },
			{ "Part", "leg_L_blk", 1, { Size=V(9.6487,2.0676,9.6487), Color=H"64ace2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-6.8916,7.0642,-1.0338,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 188, { Part0=R(24), Part1=R(188) } },
			{ "Part", "leg_L_blk", 1, { Size=V(11.027,5.1689,15.1622), Color=H"a0dcf8", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-6.8918,3.1014,-3.446,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 190, { Part0=R(24), Part1=R(190) } },
			{ "Part", "leg_L_blk", 1, { Size=V(11.7162,1.3784,15.8514), Color=H"64ace2", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-6.8919,0.6892,-3.446,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 192, { Part0=R(24), Part1=R(192) } },
			{ "Part", "leg_L_blk", 1, { Size=V(3.1014,3.446,2.0676), Color=H"46f0ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-6.8917,3.6183,-11.5439,0.70712,-0.70709,0,0.70709,0.70712,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 194, { Part0=R(24), Part1=R(194) } },
			{ "AnimationController", "AnimationController", 1, {  } },
			{ "Animator", "Animator", 196, {  } },
		},
	},
	ScarfPenguin = {
		SourceScale = 0.72,
		Count = 102,
		Size = V(5.4688, 10.08, 5.0065),
		-- stylua: ignore
		Rows = {
			{ "Model", "ScarfPenguin", 0, { Attr={Tier="Rare"} } },
			{ "Part", "Root", 1, { Size=V(0.72,0.72,0.72), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Anchored=true, CFrame=C(0,0,0,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "leg_L", 2, { Part0=R(2), Part1=R(14), C0=C(-0.864,1.008,-0.144,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "leg_R", 2, { Part0=R(2), Part1=R(15), C0=C(0.864,1.008,-0.144,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "body", 2, { Part0=R(2), Part1=R(16), C0=C(0,1.008,0,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "arm_L", 1, { Size=V(0.144,0.144,0.144), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-1.8,4.752,0,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "tail1", 1, { Size=V(0.144,0.144,0.144), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,1.296,1.584,1,0,0,0,1,0,0,0,1) } },
			{ "Attachment", "FX_Tail", 7, { CFrame=C(0,-0.072,0.792,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "head", 1, { Size=V(0.144,0.144,0.144), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,5.184,0,1,0,0,0,1,0,0,0,1) } },
			{ "Attachment", "FX_Head", 9, { CFrame=C(0,4.896,0.288,1,0,0,0,1,0,0,0,1) } },
			{ "Attachment", "FX_Gem", 9, { CFrame=C(0,2.988,-1.8,1,0,0,0,1,0,0,0,1) } },
			{ "ParticleEmitter", "GemSparkle", 11, { Color=CS{0,"96f0ff",1,"96f0ff"}, Size=NS{0,0.252,0,1,0,0}, Lifetime=NR(0.6,1), Rate=5, Speed=NR(0.36,0.72), SpreadAngle=V2(60,60), LightEmission=1 } },
			{ "Part", "arm_R", 1, { Size=V(0.144,0.144,0.144), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(1.8,4.752,0,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "leg_L", 1, { Size=V(0.144,0.144,0.144), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-0.864,1.008,-0.144,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "leg_R", 1, { Size=V(0.144,0.144,0.144), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.864,1.008,-0.144,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "body", 1, { Size=V(0.144,0.144,0.144), Transparency=1, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,1.008,0,1,0,0,0,1,0,0,0,1) } },
			{ "Attachment", "FX_Aura", 16, { CFrame=C(0,2.232,0,1,0,0,0,1,0,0,0,1) } },
			{ "Attachment", "FX_Feet", 16, { CFrame=C(0,-0.936,-0.36,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "arm_L", 16, { Part0=R(16), Part1=R(6), C0=C(-1.8,3.744,0,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "tail1", 16, { Part0=R(16), Part1=R(7), C0=C(0,0.288,1.584,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "head", 16, { Part0=R(16), Part1=R(9), C0=C(0,4.176,0,1,0,0,0,1,0,0,0,1) } },
			{ "Motor6D", "arm_R", 16, { Part0=R(16), Part1=R(13), C0=C(1.8,3.744,0,1,0,0,0,1,0,0,0,1) } },
			{ "Part", "body_blk", 1, { Size=V(3.6,4.32,3.168), Color=H"222638", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,3.024,0.072,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 23, { Part0=R(16), Part1=R(23) } },
			{ "Part", "body_blk", 1, { Size=V(4.032,2.304,2.88), Color=H"343a52", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,2.448,0.072,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 25, { Part0=R(16), Part1=R(25) } },
			{ "Part", "body_blk", 1, { Size=V(2.736,3.456,0.432), Color=H"f4f7fc", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,2.952,-1.548,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 27, { Part0=R(16), Part1=R(27) } },
			{ "Part", "body_blk", 1, { Size=V(3.168,1.44,0.72), Color=H"e1e8f5", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,1.872,-1.512,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 29, { Part0=R(16), Part1=R(29) } },
			{ "Part", "body_blk", 1, { Size=V(3.888,0.72,3.456), Color=H"de3a48", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,5.256,0,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 31, { Part0=R(16), Part1=R(31) } },
			{ "Part", "body_blk", 1, { Size=V(0.72,1.728,0.288), Color=H"de3a48", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.936,4.392,-1.908,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 33, { Part0=R(16), Part1=R(33) } },
			{ "Part", "body_blk", 1, { Size=V(0.756,0.216,0.0864), Color=H"f4f7fc", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.936,4.608,-2.088,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 35, { Part0=R(16), Part1=R(35) } },
			{ "Part", "body_blk", 1, { Size=V(0.756,0.216,0.0864), Color=H"f4f7fc", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.936,3.96,-2.088,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 37, { Part0=R(16), Part1=R(37) } },
			{ "Part", "body_blk", 1, { Size=V(0.8856,0.216,0.36), Color=H"b42838", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.9468,3.492,-1.908,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 39, { Part0=R(16), Part1=R(39) } },
			{ "Part", "head_blk", 1, { Size=V(3.312,2.592,3.024), Color=H"222638", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,6.48,0,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 41, { Part0=R(9), Part1=R(41) } },
			{ "Part", "head_blk", 1, { Size=V(2.592,1.944,0.288), Color=H"f4f7fc", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,6.3,-1.548,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 43, { Part0=R(9), Part1=R(43) } },
			{ "Part", "head_blk", 1, { Size=V(0.684,0.756,0.072), Color=H"121420", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.612,6.516,-1.7424,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 45, { Part0=R(9), Part1=R(45) } },
			{ "Part", "head_blk", 1, { Size=V(0.54,0.612,0.072), Color=H"f4f7fc", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.612,6.516,-1.7856,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 47, { Part0=R(9), Part1=R(47) } },
			{ "Part", "head_blk", 1, { Size=V(0.324,0.396,0.0576), Color=H"46aaff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.5616,6.444,-1.8288,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 49, { Part0=R(9), Part1=R(49) } },
			{ "Part", "head_blk", 1, { Size=V(0.18,0.216,0.0432), Color=H"121420", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.5472,6.408,-1.872,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 51, { Part0=R(9), Part1=R(51) } },
			{ "Part", "head_blk", 1, { Size=V(0.1008,0.1008,0.0288), Color=H"f4f7fc", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.684,6.66,-1.8864,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 53, { Part0=R(9), Part1=R(53) } },
			{ "Part", "head_blk", 1, { Size=V(0.396,0.216,0.0432), Color=H"ff96aa", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(1.08,5.904,-1.728,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 55, { Part0=R(9), Part1=R(55) } },
			{ "Part", "head_blk", 1, { Size=V(0.684,0.756,0.072), Color=H"121420", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-0.612,6.516,-1.7424,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 57, { Part0=R(9), Part1=R(57) } },
			{ "Part", "head_blk", 1, { Size=V(0.54,0.612,0.072), Color=H"f4f7fc", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-0.612,6.516,-1.7856,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 59, { Part0=R(9), Part1=R(59) } },
			{ "Part", "head_blk", 1, { Size=V(0.324,0.396,0.0576), Color=H"46aaff", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-0.5616,6.444,-1.8288,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 61, { Part0=R(9), Part1=R(61) } },
			{ "Part", "head_blk", 1, { Size=V(0.18,0.216,0.0432), Color=H"121420", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-0.5472,6.408,-1.872,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 63, { Part0=R(9), Part1=R(63) } },
			{ "Part", "head_blk", 1, { Size=V(0.1008,0.1008,0.0288), Color=H"f4f7fc", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-0.684,6.66,-1.8864,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 65, { Part0=R(9), Part1=R(65) } },
			{ "Part", "head_blk", 1, { Size=V(0.396,0.216,0.0432), Color=H"ff96aa", Material=E("Material","SmoothPlastic"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-1.08,5.904,-1.728,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 67, { Part0=R(9), Part1=R(67) } },
			{ "Part", "head_blk", 1, { Size=V(1.008,0.504,0.864), Color=H"ffa028", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,5.94,-2.124,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 69, { Part0=R(9), Part1=R(69) } },
			{ "Part", "head_blk", 1, { Size=V(0.792,0.288,0.648), Color=H"e1781e", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,5.58,-1.98,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 71, { Part0=R(9), Part1=R(71) } },
			{ "Part", "head_blk", 1, { Size=V(3.3552,1.008,3.168), Color=H"de3a48", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,8.136,0,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 73, { Part0=R(9), Part1=R(73) } },
			{ "Part", "head_blk", 1, { Size=V(3.528,0.432,3.312), Color=H"f4f7fc", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,7.704,0,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 75, { Part0=R(9), Part1=R(75) } },
			{ "Part", "head_blk", 1, { Size=V(2.16,0.432,2.16), Color=H"b42838", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,8.784,0.216,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 77, { Part0=R(9), Part1=R(77) } },
			{ "Part", "head_blk", 1, { Size=V(0.864,0.864,0.864), Color=H"f4f7fc", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,9.288,0.288,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 79, { Part0=R(9), Part1=R(79) } },
			{ "Part", "head_blk", 1, { Size=V(0.432,0.432,0.144), Color=H"5ae6ff", Material=E("Material","Neon"), TopSurface=E("SurfaceType","Smooth"), BottomSurface=E("SurfaceType","Smooth"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,8.172,-1.6776,0.70711,-0.70711,0,0.70711,0.70711,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 81, { Part0=R(9), Part1=R(81) } },
			{ "Part", "arm_R_blk", 1, { Size=V(0.576,2.736,1.584), Color=H"222638", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(2.124,3.528,0.144,0.9703,-0.24192,0,0.24192,0.9703,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 83, { Part0=R(13), Part1=R(83) } },
			{ "Part", "arm_R_blk", 1, { Size=V(0.432,0.72,1.152), Color=H"343a52", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(2.34,2.304,0.144,0.95106,-0.30902,0,0.30902,0.95106,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 85, { Part0=R(13), Part1=R(85) } },
			{ "Part", "arm_L_blk", 1, { Size=V(0.576,2.736,1.584), Color=H"222638", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-2.124,3.528,0.144,0.9703,0.24192,0,-0.24192,0.9703,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 87, { Part0=R(6), Part1=R(87) } },
			{ "Part", "arm_L_blk", 1, { Size=V(0.432,0.72,1.152), Color=H"343a52", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-2.34,2.304,0.144,0.95106,0.30902,0,-0.30902,0.95106,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 89, { Part0=R(6), Part1=R(89) } },
			{ "Part", "leg_R_blk", 1, { Size=V(0.864,0.648,0.864), Color=H"e1781e", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.864,0.72,-0.144,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 91, { Part0=R(15), Part1=R(91) } },
			{ "Part", "leg_R_blk", 1, { Size=V(1.44,0.432,2.016), Color=H"ffa028", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0.9,0.216,-0.648,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 93, { Part0=R(15), Part1=R(93) } },
			{ "Part", "leg_L_blk", 1, { Size=V(0.864,0.648,0.864), Color=H"e1781e", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-0.864,0.72,-0.144,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 95, { Part0=R(14), Part1=R(95) } },
			{ "Part", "leg_L_blk", 1, { Size=V(1.44,0.432,2.016), Color=H"ffa028", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(-0.9,0.216,-0.648,1,0,0,0,1,0,0,0,1) } },
			{ "WeldConstraint", "WeldConstraint", 97, { Part0=R(14), Part1=R(97) } },
			{ "Part", "tail1_blk", 1, { Size=V(1.584,0.576,1.008), Color=H"343a52", BottomSurface=E("SurfaceType","Studs"), LeftSurface=E("SurfaceType","Studs"), RightSurface=E("SurfaceType","Studs"), FrontSurface=E("SurfaceType","Studs"), BackSurface=E("SurfaceType","Studs"), CastShadow=false, CanCollide=false, CanTouch=false, CanQuery=false, Massless=true, CFrame=C(0,1.224,1.872,1,0,0,0,0.90631,-0.42262,0,0.42262,0.90631) } },
			{ "WeldConstraint", "WeldConstraint", 99, { Part0=R(7), Part1=R(99) } },
			{ "AnimationController", "AnimationController", 1, {  } },
			{ "Animator", "Animator", 101, {  } },
		},
	},
}

local function visibleHeight(model)
	local root = model.PrimaryPart
	local minY, maxY = math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local cf = root.CFrame:ToObjectSpace(part.CFrame)
			local h = part.Size / 2
			local extentY = math.abs(cf.XVector.Y) * h.X + math.abs(cf.YVector.Y) * h.Y + math.abs(cf.ZVector.Y) * h.Z
			minY = math.min(minY, cf.Y - extentY)
			maxY = math.max(maxY, cf.Y + extentY)
		end
	end
	return maxY - math.max(minY, 0)
end

local function build(name, spec)
	local list = {}
	for i, row in spec.Rows do
		list[i] = Instance.new(row[1])
		list[i].Name = row[2]
	end
	for i, row in spec.Rows do
		for key, value in row[4] do
			if key == "Attr" then
				for attr, attrValue in value do
					list[i]:SetAttribute(attr, attrValue)
				end
			elseif not (type(value) == "table" and value.Ref) then
				list[i][key] = value
			end
		end
	end
	for i, row in spec.Rows do
		if row[3] > 0 then
			list[i].Parent = list[row[3]]
		end
	end
	-- References last, so every WeldConstraint captures the final relative CFrames.
	for i, row in spec.Rows do
		for key, value in row[4] do
			if type(value) == "table" and value.Ref then
				list[i][key] = list[value.Ref]
			end
		end
	end
	local model = list[1]
	assert(model.Name == name, `row 1 must be the model {name}`)
	model.PrimaryPart = model:FindFirstChild("Root")
	model:SetAttribute("AnimScale", spec.SourceScale)
	model:SetAttribute("VisibleHeight", math.round(visibleHeight(model) * 1000) / 1000)
	return model
end

local assets = ReplicatedStorage:FindFirstChild("Assets")
if not assets then
	assets = Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = ReplicatedStorage
end
local old = assets:FindFirstChild("Pets")
local folder = Instance.new("Folder")
folder.Name = "Pets"

local report = {}
-- Mesh pets (Hyper3D, made outside this script, e.g. JingleReindeer) are not in PETS: keep them as they are.
if old then
	for _, child in old:GetChildren() do
		if PETS[child.Name] == nil or child:GetAttribute("Source") == "Hyper3D" then
			child.Parent = folder
			table.insert(report, `{child.Name}: kept (not built here)`)
		end
	end
	old:Destroy()
end
for name, spec in PETS do
	if folder:FindFirstChild(name) then
		continue -- a Hyper3D mesh model replaced this brick pet (kept above)
	end
	local model = build(name, spec)
	model.Parent = folder
	local count = #model:GetDescendants() + 1
	local _, size = model:GetBoundingBox()
	local delta = (size - spec.Size).Magnitude
	assert(count == spec.Count, `{name}: {count} instances, expected {spec.Count}`)
	assert(delta < 0.05, `{name}: bounding box {size} differs from {spec.Size}`)
	table.insert(
		report,
		`{name}: {count} instances, bbox {math.round(size.X * 10) / 10}x{math.round(size.Y * 10) / 10}x{math.round(
			size.Z * 10
		) / 10} (delta {math.round(delta * 1000) / 1000}), visible height {model:GetAttribute("VisibleHeight")}`
	)
end
folder.Parent = assets
table.sort(report)
return "built Assets.Pets: " .. table.concat(report, "; ")
