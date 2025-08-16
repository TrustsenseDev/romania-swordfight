local Players = game:GetService("Players")
local ProfileService = require(game.ServerStorage.ServerPackages.ProfileService)

local DataManager = {}

local ProfileTemplate = {
	TimePlayed = 0,
	LastJoinTime = 0,
	Kills = 0,
	Killstreak = 0,
	-- Tag system data
	EquippedTag = nil, -- string or nil - currently equipped tag ID
	UnlockedTags = {}, -- array of tag IDs that player has unlocked
}

local ProfileStore = ProfileService.GetProfileStore("PlayerData", ProfileTemplate)
local Profiles = {}
local PlayerJoinTimes = {}

function DataManager.LoadProfile(player)
	local profile = ProfileStore:LoadProfileAsync("Player_" .. player.UserId, "ForceLoad")
	
	if profile ~= nil then
		profile:AddUserId(player.UserId)
		profile:Reconcile()
		
		profile:ListenToRelease(function()
			Profiles[player] = nil
			PlayerJoinTimes[player] = nil
			if player.Parent then
				player:Kick("Profile session ended - rejoin to continue playing")
			end
		end)
		
		if player.Parent then
			Profiles[player] = profile
			PlayerJoinTimes[player] = tick()
			profile.Data.LastJoinTime = os.time()
			return profile
		else
			profile:Release()
		end
	else
		player:Kick("Unable to load your data - please rejoin")
	end
	
	return nil
end

function DataManager.GetProfile(player)
	return Profiles[player]
end

function DataManager.GetPlayerJoinTime(player)
	return PlayerJoinTimes[player]
end

function DataManager.UpdateSessionTime(player)
	local profile = Profiles[player]
	if profile and PlayerJoinTimes[player] then
		local sessionTime = tick() - PlayerJoinTimes[player]
		profile.Data.TimePlayed = profile.Data.TimePlayed + sessionTime
		PlayerJoinTimes[player] = tick()
	end
end

function DataManager.ReleaseProfile(player)
	local profile = Profiles[player]
	if profile ~= nil then
		if PlayerJoinTimes[player] then
			local sessionTime = tick() - PlayerJoinTimes[player]
			profile.Data.TimePlayed = profile.Data.TimePlayed + sessionTime
		end
		profile:Release()
	end
end

function DataManager.GetAllProfiles()
	return Profiles
end

function DataManager.GetAllJoinTimes()
	return PlayerJoinTimes
end

function DataManager.SaveAllProfiles()
	for player, profile in pairs(Profiles) do
		if PlayerJoinTimes[player] then
			local sessionTime = tick() - PlayerJoinTimes[player]
			profile.Data.TimePlayed = profile.Data.TimePlayed + sessionTime
		end
		profile:Release()
	end
end

return DataManager