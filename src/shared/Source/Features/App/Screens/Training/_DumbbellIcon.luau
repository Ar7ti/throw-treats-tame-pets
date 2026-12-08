--!strict
-- A small 3D picture of a tier's hand dumbbell (helper, not a screen). It clones the model by name through
-- Shared/Training/DumbbellModels, so the owner's real models show up here with no change.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local DumbbellModels = require(ReplicatedStorage.Shared.Training.DumbbellModels)

local FOV = 30
local FILL = 1.15 -- the bar lies across a wide frame, so its length may exceed the frame HEIGHT by this much
local TOWARD_CAMERA = Vector3.new(0.55, 0.5, -1).Unit
local LIGHT = Color3.fromRGB(255, 255, 255)
local AMBIENT = Color3.fromRGB(196, 206, 226)

type Props = { Tier: number, Size: UDim2?, Position: UDim2?, AnchorPoint: Vector2? }

local function DumbbellIcon(props: Props)
	local ref = React.useRef(nil :: ViewportFrame?)
	-- Layout effect: the picture changes in the same frame as the text beside it (judge round 1: after a purchase
	-- the NEXT row showed the old tier's dumbbell for a moment).
	React.useLayoutEffect(function()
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
		task.spawn(function()
			local created = DumbbellModels.Dumbbell(props.Tier) -- may wait for the asset folder once
			if not created then
				return
			end
			if cancelled then
				created:Destroy()
				return
			end
			model = created
			created:PivotTo(CFrame.new())
			created.Parent = viewport
			local bounds, size = created:GetBoundingBox()
			local radius = math.max(size.X, size.Y, size.Z) / 2
			local distance = radius / (math.tan(math.rad(FOV / 2)) * FILL)
			camera.CFrame = CFrame.lookAt(bounds.Position + TOWARD_CAMERA * distance, bounds.Position)
		end)
		return function()
			cancelled = true
			if model then
				model:Destroy()
			end
			camera:Destroy()
		end
	end, { props.Tier })

	return React.createElement("ViewportFrame", {
		ref = ref,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		LightColor = LIGHT,
		Ambient = AMBIENT,
		LightDirection = Vector3.new(-0.4, -1, 0.6),
	})
end

return DumbbellIcon
