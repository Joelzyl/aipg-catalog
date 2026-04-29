-- AIPG capability: container_handler_v1
-- Installed under any Model by `make_container`. Adds a ProximityPrompt that
-- fires `AIPGRuntime.AIPG_ContainerLooted` (RemoteEvent) with the player and
-- the container model. The actual loot UI / DataStore semantics are owned
-- by the consumer (e.g. `make_loot_ui`, `make_container_persistent`).
--
-- Tunables (model root attributes):
--   AIPG_ContainerPromptText  : string -- default "Loot"
--   AIPG_ContainerPromptDistance : number -- default 8
--   AIPG_ContainerLootTable   : string -- JSON-encoded loot definition (consumer-defined)
--
-- Multi-player safety: Exclusivity = OnePerButton + RequiresLineOfSight = false.
-- Server-authoritative: only fires the RemoteEvent FROM the server.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local script_self = script
local model = script_self.Parent
if not model or not model:IsA("Model") then return end

local function readAttr(name, default)
	local v = model:GetAttribute(name)
	if v == nil then return default end
	return v
end

local function firstTagged(tag)
	for _, d in ipairs(model:GetDescendants()) do
		if CollectionService:HasTag(d, tag) then return d end
	end
	return nil
end

local function ensureRemote()
	local folder = ReplicatedStorage:FindFirstChild("AIPGRuntime")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "AIPGRuntime"
		folder.Parent = ReplicatedStorage
	end
	local r = folder:FindFirstChild("AIPG_ContainerLooted")
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = "AIPG_ContainerLooted"
		r.Parent = folder
	end
	return r
end

-- Find a host BasePart for the prompt: prefer one tagged `AIPG:Component:Volume`,
-- else PrimaryPart, else first BasePart descendant.
local promptHost = firstTagged("AIPG:Component:Volume")
if not promptHost then promptHost = model.PrimaryPart end
if not promptHost then
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then promptHost = d; break end
	end
end
if not promptHost then return end

local remote = ensureRemote()

local prompt = Instance.new("ProximityPrompt")
prompt.Name = "AIPG_ContainerPrompt"
prompt.ActionText = tostring(readAttr("AIPG_ContainerPromptText", "Loot"))
prompt.MaxActivationDistance = tonumber(readAttr("AIPG_ContainerPromptDistance", 8)) or 8
prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
prompt.RequiresLineOfSight = false
prompt.Parent = promptHost

local triggerConn = prompt.Triggered:Connect(function(player)
	pcall(function()
		remote:FireClient(player, model, readAttr("AIPG_ContainerLootTable", ""))
	end)
end)

local textConn = model:GetAttributeChangedSignal("AIPG_ContainerPromptText"):Connect(function()
	prompt.ActionText = tostring(readAttr("AIPG_ContainerPromptText", "Loot"))
end)
local distConn = model:GetAttributeChangedSignal("AIPG_ContainerPromptDistance"):Connect(function()
	prompt.MaxActivationDistance = tonumber(readAttr("AIPG_ContainerPromptDistance", 8)) or 8
end)

model.Destroying:Connect(function()
	pcall(function() triggerConn:Disconnect() end)
	pcall(function() textConn:Disconnect() end)
	pcall(function() distConn:Disconnect() end)
	pcall(function() prompt:Destroy() end)
end)
