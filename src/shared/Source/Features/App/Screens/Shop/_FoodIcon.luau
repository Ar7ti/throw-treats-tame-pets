--!strict
-- A 3D picture of a treat's food model for the Food Shop cards (helper, not a screen): a ViewportFrame with the
-- model from Shared/Food/FoodModels (by name; a neutral placeholder while a treat has no model) turning slowly in
-- front of a still camera (Config/Treats.Shop.SpinSeconds per turn). One bounded loop per mounted icon, gone with it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local React = require(ReplicatedStorage.Packages.React)
local Treats = require(ReplicatedStorage.Shared.Config.Treats)
local FoodModels = require(ReplicatedStorage.Shared.Food.FoodModels)

local FOV = 30
local FILL = 0.82 -- of the frame the model's longest side may take
local PITCH = math.rad(16)
local LIGHT = Color3.fromRGB(255, 255, 255)
local AMBIENT = Color3.fromRGB(190, 196, 210)

type Props = { TreatId: string, Size: UDim2?, Position: UDim2?, AnchorPoint: Vector2?, Phase: number? }

local function FoodIcon(props: Props)
	local ref = React.useRef(nil :: ViewportFrame?)
	React.useEffect(function()
		local viewport = ref.current
		if not viewport then
			return
		end
		local cancelled = false
		local camera = Instance.new("Camera")
		camera.FieldOfView = FOV
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		local model: Model? = nil
		local spinning: RBXScriptConnection? = nil
		task.spawn(function()
			FoodModels.Ready() -- may wait once for the asset folder
			if cancelled then
				return
			end
			local created = FoodModels.Create(props.TreatId)
			model = created
			created:PivotTo(CFrame.new())
			created.Parent = viewport
			local bounds, size = created:GetBoundingBox()
			-- far enough for the model's widest silhouette at any angle of the turn
			local radius = math.max(size.Y, math.sqrt(size.X * size.X + size.Z * size.Z)) / 2
			local distance = radius / (math.tan(math.rad(FOV / 2)) * FILL)
			local centre = bounds.Position
			-- the camera stays (so the light stays on the side we look at) and the model turns
			local away = Vector3.new(0, math.sin(PITCH), math.cos(PITCH))
			camera.CFrame = CFrame.lookAt(centre + away * distance, centre)
			local started = os.clock() - (props.Phase or 0) * Treats.Shop.SpinSeconds
			-- 32 foods (task 04): a card scrolled out of its row does not turn (invariant 4)
			local row = viewport:FindFirstAncestorWhichIsA("ScrollingFrame")
			local function shown(): boolean
				if not row then
					return true
				end
				local left, right = row.AbsolutePosition.X, row.AbsolutePosition.X + row.AbsoluteSize.X
				local x = viewport.AbsolutePosition.X
				return x + viewport.AbsoluteSize.X >= left and x <= right
			end
			local function turn()
				if not shown() then
					return
				end
				local angle = (os.clock() - started) / Treats.Shop.SpinSeconds * math.pi * 2
				created:PivotTo(CFrame.Angles(0, angle, 0))
			end
			created:PivotTo(CFrame.Angles(0, (os.clock() - started) / Treats.Shop.SpinSeconds * math.pi * 2, 0))
			spinning = RunService.RenderStepped:Connect(turn)
		end)
		return function()
			cancelled = true
			if spinning then
				spinning:Disconnect()
			end
			if model then
				model:Destroy()
			end
			camera:Destroy()
		end
	end, { props.TreatId })

	return React.createElement("ViewportFrame", {
		ref = ref,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		LightColor = LIGHT,
		Ambient = AMBIENT,
		LightDirection = Vector3.new(-0.5, -1, -0.6),
	})
end

return FoodIcon
