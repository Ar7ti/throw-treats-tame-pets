-- Ported from Ar7ti/Tower-Defence-Game @ 62031d0 (kept the Notify toast wiring; the TD HUD is replaced by
-- auto-rendered Screens/)
-- Root of the React UI (mounted into PlayerGui.React by StartUp/MountUI). Renders the toast list and every
-- component module in App/Screens/ (any depth), keyed by module name: adding a screen = adding a file there.
-- A screen module returns a React function component; it gets no props and reads state through hooks
-- (useDataValue, usePlayerAttribute, useUiScale). Modules whose name starts with "_" are helpers, not screens.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Notify = require(ReplicatedStorage.Shared.Features.Services.Notify.Notify)
local soundController = require(ReplicatedStorage.Shared.Features.Services.SoundController.soundController)
local Juice = require(ReplicatedStorage.Shared.Features.Services.Juice.Juice)
local JuiceConfig = require(ReplicatedStorage.Shared.Config.Juice)
local Notifications = require(script.Parent.Notifications.Notifications)
local ThrowStore = require(script.Parent.Screens.Throw._ThrowStore)

local e = React.createElement

-- Required once at startup; a screen that fails to require is logged and left out.
local screens: { { Name: string, Component: any } } = {}
for _, instance in script.Parent.Screens:GetDescendants() do
	if instance:IsA("ModuleScript") and string.sub(instance.Name, 1, 1) ~= "_" then
		local ok, component = pcall(require, instance)
		if ok and (type(component) == "function" or type(component) == "table") then
			table.insert(screens, { Name = instance.Name, Component = component })
		else
			warn(`[RootUI] screen {instance:GetFullName()} failed: {component}`)
		end
	end
end
table.sort(screens, function(a, b)
	return a.Name < b.Name
end)

local function RootUI()
	local notifications, setNotifications = React.useState({} :: { Notify.Notification })
	-- Throw cutscene: the whole HUD hides, only the throw screen is drawn.
	local cutscene, setCutscene = React.useState(ThrowStore.Get().Cutscene == true)
	React.useEffect(function()
		return ThrowStore.Subscribe(function(state)
			setCutscene(state.Cutscene == true)
		end)
	end, {})
	local notificationId = React.useRef(0)

	React.useEffect(function()
		local unsubscribe = Notify:Subscribe(function(kind, text, duration)
			if kind == "error" then
				local sound = if string.find(text, "Not enough", 1, true) then "NotEnoughMoney" else "ErrorSound"
				soundController:PlaySFX(sound)
			else
				-- #80: success / info toasts were silent; one sound per kind at most every ToastSounds.Gap seconds.
				local sounds = JuiceConfig.ToastSounds
				Juice.Sound(if kind == "success" then sounds.Success else sounds.Info, sounds.Gap)
			end
			notificationId.current += 1
			local notification: Notify.Notification = {
				id = notificationId.current,
				kind = kind,
				text = text,
				duration = duration,
			}
			setNotifications(function(current)
				local updated = table.clone(current)
				table.insert(updated, notification)
				if #updated > Notify.MaxVisible then
					table.remove(updated, 1)
				end
				return updated
			end)
		end)
		return unsubscribe
	end, {})

	local removeNotification = React.useCallback(function(id: number)
		setNotifications(function(current)
			local updated = {}
			for _, notification in ipairs(current) do
				if notification.id ~= id then
					table.insert(updated, notification)
				end
			end
			return updated
		end)
	end, {})

	local children = {}
	for _, screen in screens do
		if not cutscene or screen.Name == "ThrowHud" then
			children[screen.Name] = e(screen.Component)
		end
	end
	children.Notifications = if cutscene
		then nil
		else e(Notifications, {
			Items = notifications,
			OnFinished = removeNotification,
		})
	return e(React.Fragment, nil, children)
end

return RootUI
