-- AIPG behavior_runner: guard_v1
-- Installed under the NPC root by `update_humanoid_behavior(preset = "guard")`.
-- Holds a defensive post; if a player enters the alert radius, faces them
-- and barks; if they breach the engage radius, walks toward them. Returns
-- to the post when they leave.
--
-- Tunables (root attributes):
--   AIPG_GuardAlertRadius  : number -- studs, faces players within (default 18)
--   AIPG_GuardEngageRadius : number -- studs, walks toward players within (default 8)
--   AIPG_GuardReturnDelay  : number -- seconds before returning to post (default 4)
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

local postPosition = rootPart.Position
local postCFrame = rootPart.CFrame

local function readAttr(name, default)
	local v = npc:GetAttribute(name)
	if v == nil then return default end
	return v
end

local active = true
humanoid.Died:Connect(function() active = false end)
npc.Destroying:Connect(function() active = false end)

local function nearestPlayer(radius)
	local closest, dist
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			local d = (hrp.Position - rootPart.Position).Magnitude
			if d <= radius and (not dist or d < dist) then
				closest, dist = hrp, d
			end
		end
	end
	return closest, dist
end

local function walkTo(destination)
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
	local ok = pcall(function() path:ComputeAsync(rootPart.Position, destination) end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		humanoid:MoveTo(destination)
		humanoid.MoveToFinished:Wait()
		return
	end
	for i, wp in ipairs(path:GetWaypoints()) do
		if i > 1 then
			if not active then return end
			if wp.Action == Enum.PathWaypointAction.Jump then humanoid.Jump = true end
			humanoid:MoveTo(wp.Position)
			humanoid.MoveToFinished:Wait()
		end
	end
end

while active and humanoid.Health > 0 do
	local alertR = tonumber(readAttr("AIPG_GuardAlertRadius", 18)) or 18
	local engageR = tonumber(readAttr("AIPG_GuardEngageRadius", 8)) or 8
	local target, dist = nearestPlayer(alertR)

	if target then
		-- Face the threat.
		local lookAt = Vector3.new(target.Position.X, rootPart.Position.Y, target.Position.Z)
		pcall(function()
			rootPart.CFrame = CFrame.lookAt(rootPart.Position, lookAt)
		end)
		if dist and dist <= engageR then
			walkTo(target.Position)
		end
		task.wait(0.25)
	else
		-- Return to post if we drifted.
		if (rootPart.Position - postPosition).Magnitude > 1 then
			walkTo(postPosition)
			pcall(function() rootPart.CFrame = postCFrame end)
		end
		task.wait(math.max(0.5, tonumber(readAttr("AIPG_GuardReturnDelay", 4)) or 4))
	end
end
