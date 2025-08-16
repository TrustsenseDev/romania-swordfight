local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local LocalPlayer = Players.LocalPlayer

local Net = require(script.Parent.Network.TagsClient)

local TagClient = {}

local AvailableTags = {}
local PlayerTags: { [number]: string? } = {}
local MyTags = { EquippedTag = nil, UnlockedTags = {} }

-- UI: simple overhead Billboard GUI creation
local function createOverhead(player: Player, tagId: string?)
	-- Find or create
	local character = player.Character or player.CharacterAdded:Wait()
	local head = character:FindFirstChild("Head")
	if not head then return end
	local existing = head:FindFirstChild("TagBillboard")
	if existing then existing:Destroy() end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TagBillboard"
	billboard.Size = UDim2.new(0, 200, 0, 50)
	billboard.StudsOffset = Vector3.new(0, 2.5, 0)
	billboard.MaxDistance = 100
	billboard.AlwaysOnTop = true
	billboard.Parent = head

	local text = Instance.new("TextLabel")
	text.Size = UDim2.new(1, 0, 1, 0)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.Font = Enum.Font.GothamBold
	text.Parent = billboard

	local tagName = nil
	local color = Color3.new(1,1,1)
	if tagId then
		for _, t in ipairs(AvailableTags) do
			if t.Id == tagId then
				tagName = t.Name
				color = t.Color
				break
			end
		end
	end

	if tagName then
		text.Text = string.format("[%s] %s", tagName, player.DisplayName)
		text.TextColor3 = color
	else
		text.Text = player.DisplayName
		text.TextColor3 = Color3.new(1,1,1)
	end
end

local function updateOverhead(player: Player)
	createOverhead(player, PlayerTags[player.UserId])
end

local function updateAllOverheads()
	for _, player in ipairs(Players:GetPlayers()) do
		updateOverhead(player)
	end
end

function TagClient.Init()
	-- Network listeners
	Net.SyncAvailableTags.On(function(tags)
		AvailableTags = tags
		updateAllOverheads()
	end)

	Net.SyncPlayerTags.On(function(my)
		MyTags = my
	end)

	Net.UpdatePlayerTag.On(function(playerId: number, tagId: string?)
		PlayerTags[playerId] = tagId
		local player = Players:GetPlayerByUserId(playerId)
		if player then
			updateOverhead(player)
		end
	end)

	Net.TagUnlocked.On(function(tagId: string)
		-- optionally show a notification
		print("Tag unlocked:", tagId)
	end)

	Net.ReceiveChatMessage.On(function(playerId: number, playerName: string, tagId: string?, message: string)
		-- Display in default chat UI using TextChatService
		local prefix = ""
		if tagId then
			local tagName = nil
			for _, t in ipairs(AvailableTags) do
				if t.Id == tagId then
					tagName = t.Name
					break
				end
			end
			if tagName then
				prefix = string.format("[%s] ", tagName)
			end
		end

		local text = string.format("%s%s: %s", prefix, playerName, message)
		-- Route to chat system (uses default channels)
		if TextChatService and TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
			if TextChatService.TextChannels:FindFirstChild("RBXGeneral") then
				TextChatService.TextChannels.RBXGeneral:SendAsync(text)
			end
		else
			-- Fallback: simple print
			print(text)
		end
	end)

	-- Hook local chat sending to go through server for broadcast including tag
	if TextChatService and TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local general = TextChatService.TextChannels:WaitForChild("RBXGeneral", 10)
		if general then
			general.SendingMessage:Connect(function(messageProps)
				local content = messageProps.Text
				Net.SendChatMessage.Fire(content)
				-- Prevent default send duplication by returning true (cancel) if necessary
				-- Note: TextChatService doesn't allow cancel from here, so we let server rebroadcast and accept duplication risk in Studio
			end)
		end
	end

	-- Initialize overheads for current players
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			updateOverhead(player)
		end)
		updateOverhead(player)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		updateOverhead(p)
		p.CharacterAdded:Connect(function()
			updateOverhead(p)
		end)
	end
end

-- Simple API to equip tag from client UI (you can extend with actual UI)
function TagClient.Equip(tagId: string?)
	Net.RequestEquipTag.Fire(tagId)
end

return TagClient