--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Plot = require(ReplicatedStorage.Shared.Config.Plot)

local PlotPlacement = {}

function PlotPlacement.Contains(base: BasePart, point: Vector3): boolean
	local localPoint = base.CFrame:PointToObjectSpace(point)
	local half = base.Size / 2
	return math.abs(localPoint.X) <= half.X - Plot.EdgeInsetStuds
		and math.abs(localPoint.Z) <= half.Z - Plot.EdgeInsetStuds
		and math.abs(localPoint.Y - half.Y) <= Plot.PlacementHeightTolerance
end

return PlotPlacement
