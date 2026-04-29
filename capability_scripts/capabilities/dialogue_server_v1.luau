-- AIPG capability: dialogue_server_v1
-- Server-side handler for `make_dialogue`. Sits under the NPC; adds a
-- ProximityPrompt that fires `AIPGRuntime.AIPG_DialogueRequested` to the
-- triggering player. The client (dialogue_client_v1 LocalScript installed
-- under StarterPlayerScripts.AIPGClient) opens the DialogueGui.
--
-- Tunables (NPC root attributes):
--   AIPG_DialoguePromptText   : string -- "Talk" by default
--   AIPG_DialoguePromptDistance : number -- studs
--   AIPG_DialogueTreeJson     : string -- consumer-defined dialogue tree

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

local runtime = ReplicatedStorage:FindFirstChild("AIPGRuntime")
if not runtime then
	runtime = Instance.new("Folder")
	runtime.Name = "AIPGRuntime"
	runtime.Parent = ReplicatedStorage
end

local remote = runtime:FindFirstChild("AIPG_DialogueRequested")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "AIPG_DialogueRequested"
	remote.Parent = runtime
end

local promptHost = nil
for _, d in ipairs(model:GetDescendants()) do
	if CollectionService:HasTag(d, "AIPG:Component:DialoguePromptHost") then
		promptHost = d
		break
	end
end
if not promptHost then
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.RootPart then promptHost = hum.RootPart end
end
if not promptHost then
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then promptHost = d; break end
	end
end
if not promptHost then return end

local prompt = Instance.new("ProximityPrompt")
prompt.Name = "AIPG_DialoguePrompt"
prompt.ActionText = tostring(readAttr("AIPG_DialoguePromptText", "Talk"))
prompt.MaxActivationDistance = tonumber(readAttr("AIPG_DialoguePromptDistance", 8)) or 8
prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
prompt.Parent = promptHost

local triggerConn = prompt.Triggered:Connect(function(player)
	pcall(function()
		remote:FireClient(player, model, readAttr("AIPG_DialogueTreeJson", ""))
	end)
end)

local connections = { triggerConn }
table.insert(connections, model:GetAttributeChangedSignal("AIPG_DialoguePromptText"):Connect(function()
	prompt.ActionText = tostring(readAttr("AIPG_DialoguePromptText", "Talk"))
end))
table.insert(connections, model:GetAttributeChangedSignal("AIPG_DialoguePromptDistance"):Connect(function()
	prompt.MaxActivationDistance = tonumber(readAttr("AIPG_DialoguePromptDistance", 8)) or 8
end))

model.Destroying:Connect(function()
	for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
	pcall(function() prompt:Destroy() end)
end)
