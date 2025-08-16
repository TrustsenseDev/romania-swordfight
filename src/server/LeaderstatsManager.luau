local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TagManager = require(script.Parent.TagManager)

local LeaderstatsManager = {}
local UpdateConnections = {}

function LeaderstatsManager.CreateLeaderstats(player, profile)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player
	
	local timePlayedValue = Instance.new("StringValue")
	timePlayedValue.Name = "Timp Jucat"
	timePlayedValue.Parent = leaderstats
	
	local killsValue = Instance.new("IntValue")
	killsValue.Name = "Killuri"
	killsValue.Value = tonumber(profile.Data.Kills) or 0
	killsValue.Parent = leaderstats
	
	local killstreakValue = Instance.new("IntValue")
	killstreakValue.Name = "Killstreak"
	killstreakValue.Value = tonumber(profile.Data.Killstreak) or 0
	killstreakValue.Parent = leaderstats
	
	LeaderstatsManager.UpdateTimeDisplay(player, profile)
	
	local connection = RunService.Heartbeat:Connect(function()
		LeaderstatsManager.UpdateTimeDisplay(player, profile)
	end)
	
	UpdateConnections[player] = connection
end

function LeaderstatsManager.UpdateTimeDisplay(player, profile)
	if not player.Parent or not profile then
		return
	end
	
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	
	local timePlayedValue = leaderstats:FindFirstChild("Timp Jucat")
	if not timePlayedValue then
		return
	end
	
	local totalTime = profile.Data.TimePlayed
	if typeof(totalTime) ~= "number" then
		totalTime = 0
	end
	local hours = math.floor(totalTime / 3600)
	local minutes = math.floor((totalTime % 3600) / 60)
	-- local seconds = math.floor(totalTime % 60)

	timePlayedValue.Value = string.format("%dh %dm", hours, minutes)
end

function LeaderstatsManager.CleanupPlayer(player)
	if UpdateConnections[player] then
		UpdateConnections[player]:Disconnect()
		UpdateConnections[player] = nil
	end
end

function LeaderstatsManager.CleanupAll()
	for _, connection in pairs(UpdateConnections) do
		connection:Disconnect()
	end
	UpdateConnections = {}
end

-- Function to handle kill events for tag unlocking
function LeaderstatsManager.OnKill(player)
	TagManager.OnKill(player)
end

return LeaderstatsManager