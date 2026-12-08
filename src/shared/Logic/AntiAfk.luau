--!strict
-- Pure rules of the anti-AFK rejoin (Config/AntiAfk, Services/AntiAfk/AntiAfk, Controllers/AntiAfk).
-- AntiAfk.ShouldAsk(idleSeconds, asked) -> client: ask the server now? (once per idle stretch)
-- AntiAfk.Eligible(training, onOwnPlot) -> server: is this player moved?
-- AntiAfk.OnPlot(position, boxCFrame, boxSize) -> inside the plot's bounding box (+ PlotMargin, any height)
-- AntiAfk.Plan(otherPlayers, jobId) -> the ServerInstanceIds to try in order ("" = any server)
-- AntiAfk.Payload(training) / AntiAfk.Read(join, placeId) -> the TeleportData sent / what the arriving server resumes
local Config = require("../Config/AntiAfk")

local AntiAfk = {}

function AntiAfk.ShouldAsk(idleSeconds: any, asked: boolean): boolean
	return Config.Enabled
		and not asked
		and type(idleSeconds) == "number"
		and idleSeconds >= Config.RejoinAfterIdleSeconds
end

function AntiAfk.Eligible(training: boolean, onOwnPlot: boolean): boolean
	if not Config.Enabled then
		return false
	end
	return (Config.WhenTraining and training) or (Config.WhenOnOwnPlot and onOwnPlot)
end

function AntiAfk.OnPlot(position: Vector3, boxCFrame: CFrame, boxSize: Vector3): boolean
	local p = boxCFrame:PointToObjectSpace(position)
	local m = Config.PlotMargin
	return math.abs(p.X) <= boxSize.X / 2 + m and math.abs(p.Z) <= boxSize.Z / 2 + m
end

function AntiAfk.Plan(otherPlayers: number, jobId: string): { string }
	local plan = {}
	if Config.SameServerWithPlayers and otherPlayers > 0 and jobId ~= "" then
		table.insert(plan, jobId)
	end
	while #plan < math.max(1, Config.Retries) do
		table.insert(plan, "")
	end
	return plan
end

function AntiAfk.Payload(training: boolean): { [string]: any }
	return { [Config.DataKey] = { Training = training == true } }
end

-- join = Player:GetJoinData(); only a teleport from this same place counts. -> resume info or nil
function AntiAfk.Read(join: any, placeId: number): { Training: boolean }?
	if type(join) ~= "table" or join.SourcePlaceId ~= placeId then
		return nil
	end
	local data = join.TeleportData
	local resume = if type(data) == "table" then data[Config.DataKey] else nil
	if type(resume) ~= "table" then
		return nil
	end
	return { Training = resume.Training == true }
end

return AntiAfk
