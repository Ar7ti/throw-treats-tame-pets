--!strict
-- One top-centre banner at a time (HudLayout slot Banner, ): NEW EQUIPMENT (Screens/Training/
-- NewEquipment) and NEW FOOD! (Screens/Shop/NewFood) share the slot. A banner that wants to show calls
-- BannerLock.use(name, wants) and draws only while it returns true; the other waits until the slot is free.
local React = require(game:GetService("ReplicatedStorage").Packages.React)

local BannerLock = {}

local owner: string? = nil
local changed = Instance.new("BindableEvent")

function BannerLock.use(name: string, wants: boolean): boolean
	local tick, setTick = React.useState(0)
	React.useEffect(function()
		local connection = changed.Event:Connect(function()
			setTick(function(n: number)
				return n + 1
			end)
		end)
		return function()
			connection:Disconnect()
			if owner == name then
				owner = nil
				changed:Fire()
			end
		end
	end, {})
	React.useEffect(function()
		if wants and owner == nil then
			owner = name
			changed:Fire()
		elseif not wants and owner == name then
			owner = nil
			changed:Fire()
		end
	end, { wants, tick } :: { any })
	return wants and owner == name
end

return BannerLock
