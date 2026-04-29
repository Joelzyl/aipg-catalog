-- AIPG behavior_runner: passive_v1
-- Installed under the NPC root by `update_humanoid_behavior(preset = "passive")`.
-- Stands still. Animates Idle. Reacts to nothing. The simplest preset.
--
-- Tunables (root attributes; all hot-reload via :GetAttributeChangedSignal):
--   AIPG_PassiveFacing : Vector3?   -- direction to face (default: spawn rotation)
--   AIPG_PassiveLookAtPlayer : boolean -- if true, smoothly turns toward nearest player
--                                       within AIPG_PassiveLookAtRadius
--   AIPG_PassiveLookAtRadius : number -- studs (default 25)
--
-- Lifecycle: stops on Humanoid.Died and npc.Destroying. SetNetworkOwner(nil)
-- so the server owns the rig (no client extrapolation).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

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

local function nearestPlayer(radius)
	local closest, closestDist
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and rootPart then
			local d = (hrp.Position - rootPart.Position).Magnitude
			if d <= radius and (not closestDist or d < closestDist) then
				closest, closestDist = hrp, d
			end
		end
	end
	return closest
end

while active and humanoid.Health > 0 do
	if readAttr("AIPG_PassiveLookAtPlayer", false) and rootPart then
		local radius = tonumber(readAttr("AIPG_PassiveLookAtRadius", 25)) or 25
		local target = nearestPlayer(radius)
		if target then
			local lookAt = Vector3.new(target.Position.X, rootPart.Position.Y, target.Position.Z)
			local cf = CFrame.lookAt(rootPart.Position, lookAt)
			pcall(function() rootPart.CFrame = cf end)
		end
	end
	task.wait(0.5)
end
