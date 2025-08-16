local Players = game:GetService("Players")
local DataManager = require(script.Parent.DataManager)
local LeaderstatsManager = require(script.Parent.LeaderstatsManager)
local TagManager = require(script.Parent.TagManager)

TagManager.Init()

Players.PlayerAdded:Connect(function(player)
	local profile = DataManager.LoadProfile(player)
	if profile then
		LeaderstatsManager.CreateLeaderstats(player, profile)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	DataManager.ReleaseProfile(player)
	LeaderstatsManager.CleanupPlayer(player)
end)

game:BindToClose(function()
	DataManager.SaveAllProfiles()
	LeaderstatsManager.CleanupAll()
	task.wait(2)
end)