local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local DataManager = require(script.Parent.DataManager)
local LeaderstatsManager = require(script.Parent.LeaderstatsManager)

-- Blink server networking
local Net = require(script.Parent.Network.TagsServer)

export type Tag = {
	Id: string,
	Name: string,
	Color: Color3,
	RequiredKills: number?,
	RequiredTime: number?,
}

local TagManager = {}

-- Define available tags here. Extend as needed.
local AvailableTags: { Tag } = {
	{ Id = "rookie", Name = "Rookie", Color = Color3.fromRGB(180, 180, 180), RequiredKills = 0 },
	{ Id = "hunter", Name = "Hunter", Color = Color3.fromRGB(255, 170, 0), RequiredKills = 50 },
	{ Id = "slayer", Name = "Slayer", Color = Color3.fromRGB(255, 85, 85), RequiredKills = 200 },
	{ Id = "veteran", Name = "Veteran", Color = Color3.fromRGB(85, 170, 255), RequiredTime = 3600 * 10 },
}

local EquippedTagByPlayer: { [Player]: string? } = {}

local function getProfile(player: Player)
	return DataManager.GetProfile(player)
end

local function ensureUnlockedTags(player: Player)
	local profile = getProfile(player)
	if not profile then return end
	profile.Data.UnlockedTags = profile.Data.UnlockedTags or {}
end

local function isTagUnlocked(player: Player, tagId: string): boolean
	local profile = getProfile(player)
	if not profile then return false end
	ensureUnlockedTags(player)
	for _, id in ipairs(profile.Data.UnlockedTags) do
		if id == tagId then return true end
	end
	return false
end

local function tryUnlockByCriteria(player: Player)
	local profile = getProfile(player)
	if not profile then return end
	ensureUnlockedTags(player)

	local unlocked = false
	for _, tag in ipairs(AvailableTags) do
		local has = isTagUnlocked(player, tag.Id)
		if not has then
			local ok = true
			if tag.RequiredKills ~= nil then
				ok = ok and (tonumber(profile.Data.Kills) or 0) >= tag.RequiredKills
			end
			if tag.RequiredTime ~= nil then
				ok = ok and (tonumber(profile.Data.TimePlayed) or 0) >= tag.RequiredTime
			end
			if ok then
				table.insert(profile.Data.UnlockedTags, tag.Id)
				unlocked = true
				Net.TagUnlocked.Fire(player, tag.Id)
			end
		end
	end
	if unlocked then
		Net.SyncPlayerTags.Fire(player, {
			EquippedTag = profile.Data.EquippedTag,
			UnlockedTags = profile.Data.UnlockedTags,
		})
	end
end

local function syncAvailableTags(player: Player)
	local tagsPayload = {}
	for _, tag in ipairs(AvailableTags) do
		table.insert(tagsPayload, {
			Id = tag.Id,
			Name = tag.Name,
			Color = tag.Color,
			RequiredKills = tag.RequiredKills,
			RequiredTime = tag.RequiredTime,
		})
	end
	Net.SyncAvailableTags.Fire(player, tagsPayload)
end

local function syncPlayerTagToAll(player: Player)
	local profile = getProfile(player)
	if not profile then return end
	local tagId = profile.Data.EquippedTag
	for _, other in ipairs(Players:GetPlayers()) do
		Net.UpdatePlayerTag.Fire(other, player.UserId, tagId)
	end
end

function TagManager.Init()
	-- Listen to equip requests
	Net.RequestEquipTag.On(function(player: Player, tagId: string?)
		local profile = getProfile(player)
		if not profile then return end
		ensureUnlockedTags(player)

		if tagId == nil then
			profile.Data.EquippedTag = nil
			Net.ConfirmTagEquip.Fire(player, nil)
			syncPlayerTagToAll(player)
			return
		end

		-- Validate tag exists
		local exists = false
		for _, tag in ipairs(AvailableTags) do
			if tag.Id == tagId then exists = true break end
		end
		if not exists then return end

		-- Check unlocked
		if not isTagUnlocked(player, tagId) then
			return
		end

		profile.Data.EquippedTag = tagId
		Net.ConfirmTagEquip.Fire(player, tagId)
		syncPlayerTagToAll(player)
	end)

	-- Listen for chat send, then broadcast with tag
	Net.SendChatMessage.On(function(player: Player, message: string)
		message = string.sub(message, 1, 200)
		local tagId = getProfile(player) and getProfile(player).Data.EquippedTag or nil
		for _, other in ipairs(Players:GetPlayers()) do
			Net.ReceiveChatMessage.Fire(other, player.UserId, player.DisplayName, tagId, message)
		end
	end)

	-- Player lifecycle
	Players.PlayerAdded:Connect(function(player)
		local profile = getProfile(player)
		if not profile then return end
		ensureUnlockedTags(player)

		-- Initial unlock check and sync
		tryUnlockByCriteria(player)
		syncAvailableTags(player)
		Net.SyncPlayerTags.Fire(player, {
			EquippedTag = profile.Data.EquippedTag,
			UnlockedTags = profile.Data.UnlockedTags,
		})

		-- Inform others about this player's tag
		syncPlayerTagToAll(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		EquippedTagByPlayer[player] = nil
	end)

	-- Periodic checks for unlocking (e.g., every 10s)
	task.spawn(function()
		while true do
			task.wait(10)
			for _, player in ipairs(Players:GetPlayers()) do
				tryUnlockByCriteria(player)
			end
		end
	end)
end

-- External API to update criteria-dependent stats (e.g., kills)
function TagManager.OnKill(player: Player)
	local profile = getProfile(player)
	if not profile then return end
	profile.Data.Kills = (tonumber(profile.Data.Kills) or 0) + 1
	tryUnlockByCriteria(player)
end

return TagManager