-- AIPG behavior_runner: shopkeeper_v1
-- Installed under the NPC root by `update_humanoid_behavior(preset = "shopkeeper")`.
-- Stays at the spawn point. Adds a ProximityPrompt that fires
-- ReplicatedStorage.AIPGRuntime:WaitForChild("AIPG_ShopRequested") with the
-- player and the npc model as args. The actual shop UI is the consumer's
-- responsibility (e.g. make_dialogue capability hooks the same RemoteEvent).
--
-- Tunables (root attributes):
--   AIPG_ShopkeeperPromptText  : string -- ProximityPrompt.ActionText (default "Talk")
--   AIPG_ShopkeeperPromptDistance : number -- studs (default 8)
--
-- Lifecycle: stops on Humanoid.Died and npc.Destroying. Creates the
-- AIPG_ShopRequested RemoteEvent in ReplicatedStorage.AIPGRuntime if missing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local script_self = script
local npc = script_self.Parent
if not npc or not npc:IsA("Model") then return end

local humanoid = npc:FindFirstChildOfClass("Humanoid")
if not humanoid then return end

local rootPart = npc:FindFirstChild("HumanoidRootPart") or humanoid.RootPart
if not rootPart or not rootPart:IsA("BasePart") then return end
pcall(function() rootPart:SetNetworkOwner(nil) end)

local function readAttr(name, default)
	local v = npc:GetAttribute(name)
	if v == nil then return default end
	return v
end

-- Ensure place infrastructure: ReplicatedStorage.AIPGRuntime + AIPG_ShopRequested.
local function ensureRemote()
	local folder = ReplicatedStorage:FindFirstChild("AIPGRuntime")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "AIPGRuntime"
		folder.Parent = ReplicatedStorage
	end
	local remote = folder:FindFirstChild("AIPG_ShopRequested")
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = "AIPG_ShopRequested"
		remote.Parent = folder
	end
	return remote
end
local shopRequested = ensureRemote()

-- ProximityPrompt installs as a child of the HumanoidRootPart so its host part
-- always has a hit volume.
local prompt = Instance.new("ProximityPrompt")
prompt.Name = "AIPG_ShopkeeperPrompt"
prompt.ActionText = tostring(readAttr("AIPG_ShopkeeperPromptText", "Talk"))
prompt.MaxActivationDistance = tonumber(readAttr("AIPG_ShopkeeperPromptDistance", 8)) or 8
prompt.RequiresLineOfSight = false
prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
prompt.Parent = rootPart

local active = true
local triggerConn = prompt.Triggered:Connect(function(player)
	if active and humanoid.Health > 0 then
		shopRequested:FireClient(player, npc)
	end
end)

local attrConn = npc:GetAttributeChangedSignal("AIPG_ShopkeeperPromptText"):Connect(function()
	prompt.ActionText = tostring(readAttr("AIPG_ShopkeeperPromptText", "Talk"))
end)
local rangeConn = npc:GetAttributeChangedSignal("AIPG_ShopkeeperPromptDistance"):Connect(function()
	prompt.MaxActivationDistance = tonumber(readAttr("AIPG_ShopkeeperPromptDistance", 8)) or 8
end)

humanoid.Died:Connect(function()
	active = false
	pcall(function() prompt:Destroy() end)
	pcall(function() triggerConn:Disconnect() end)
	pcall(function() attrConn:Disconnect() end)
	pcall(function() rangeConn:Disconnect() end)
end)
npc.Destroying:Connect(function()
	active = false
	pcall(function() prompt:Destroy() end)
	pcall(function() triggerConn:Disconnect() end)
	pcall(function() attrConn:Disconnect() end)
	pcall(function() rangeConn:Disconnect() end)
end)
