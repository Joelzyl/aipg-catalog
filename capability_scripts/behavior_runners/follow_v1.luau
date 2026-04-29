-- AIPG behavior_runner: follow_v1
-- Installed under the NPC root by `update_humanoid_behavior(preset = "follow")`.
-- Picks a target player (nearest by default; or by AIPG_FollowTargetUserId)
-- and follows at a configurable distance. Pauses when close enough.
--
-- Tunables (root attributes):
--   AIPG_FollowTargetUserId : number -- pin to a specific UserId; 0 = nearest player
--   AIPG_FollowDistance     : number -- desired studs (default 6)
--   AIPG_FollowMaxRange     : number -- studs beyond which to give up (default 80)
--   AIPG_FollowUpdateRate   : number -- pathfinding refresh seconds (default 0.4)
--
-- Lifecycle: stops on Humanoid.Died and npc.Destroying.

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")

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

local active = true
humanoid.Died:Connect(function() active = false end)
npc.Destroying:Connect(function() active = false end)

local function pickTarget()
	local pinId = tonumber(readAttr("AIPG_FollowTargetUserId", 0)) or 0
	if pinId > 0 then
		local plr = Players:GetPlayerByUserId(pinId)
		if plr and plr.Character then
			local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
			if hrp then return hrp end
		end
		return nil
	end
	local closest, dist
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			local d = (hrp.Position - rootPart.Position).Magnitude
			if not dist or d < dist then closest, dist = hrp, d end
		end
	end
	return closest
end

while active and humanoid.Health > 0 do
	local target = pickTarget()
	if not target then
		task.wait(1)
	else
		local distance = (target.Position - rootPart.Position).Magnitude
		local desired = tonumber(readAttr("AIPG_FollowDistance", 6)) or 6
		local maxRange = tonumber(readAttr("AIPG_FollowMaxRange", 80)) or 80
		if distance > maxRange then
			task.wait(1)
		elseif distance > desired then
			-- Move to a point `desired` studs short of the target.
			local dir = (target.Position - rootPart.Position).Unit
			local goal = target.Position - dir * desired
			local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
			local ok = pcall(function() path:ComputeAsync(rootPart.Position, goal) end)
			if ok and path.Status == Enum.PathStatus.Success then
				for i, wp in ipairs(path:GetWaypoints()) do
					if i > 1 and active then
						if wp.Action == Enum.PathWaypointAction.Jump then humanoid.Jump = true end
						humanoid:MoveTo(wp.Position)
						humanoid.MoveToFinished:Wait()
					end
				end
			else
				humanoid:MoveTo(goal)
				humanoid.MoveToFinished:Wait()
			end
		end
		task.wait(math.max(0.1, tonumber(readAttr("AIPG_FollowUpdateRate", 0.4)) or 0.4))
	end
end
