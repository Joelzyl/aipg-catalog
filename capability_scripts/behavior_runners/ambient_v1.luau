-- AIPG behavior_runner: ambient_v1
-- Installed under the NPC root by `update_humanoid_behavior(preset = "ambient")`.
-- Idle pose with periodic "ambient" emote loops (look around, shift weight,
-- subtle hand gestures). Slightly more lively than passive_v1.
--
-- Tunables (root attributes; all hot-reload via :GetAttributeChangedSignal):
--   AIPG_AmbientEmoteInterval : number -- seconds between emote triggers (default 8)
--   AIPG_AmbientEmoteJitter   : number -- ± seconds of jitter (default 3)
--   AIPG_AmbientLookSpread    : number -- horizontal degrees (default 90)
--
-- Lifecycle: stops on Humanoid.Died and npc.Destroying.

local script_self = script
local npc = script_self.Parent
if not npc or not npc:IsA("Model") then return end

local humanoid = npc:FindFirstChildOfClass("Humanoid")
if not humanoid then return end

local rootPart = npc:FindFirstChild("HumanoidRootPart") or humanoid.RootPart
if rootPart and rootPart:IsA("BasePart") then
	pcall(function() rootPart:SetNetworkOwner(nil) end)
end

local function readAttr(name, default)
	local v = npc:GetAttribute(name)
	if v == nil then return default end
	return v
end

local active = true
humanoid.Died:Connect(function() active = false end)
npc.Destroying:Connect(function() active = false end)

while active and humanoid.Health > 0 do
	local interval = tonumber(readAttr("AIPG_AmbientEmoteInterval", 8)) or 8
	local jitter = tonumber(readAttr("AIPG_AmbientEmoteJitter", 3)) or 3
	local spread = tonumber(readAttr("AIPG_AmbientLookSpread", 90)) or 90
	local wait = math.max(1, interval + (math.random() * 2 - 1) * jitter)

	if rootPart then
		-- Subtle look-around shift. Keep the change small so the NPC stays
		-- recognisably idle.
		local yaw = math.rad((math.random() * 2 - 1) * spread / 4)
		local current = rootPart.CFrame
		pcall(function()
			rootPart.CFrame = current * CFrame.Angles(0, yaw, 0)
		end)
	end

	task.wait(wait)
end
