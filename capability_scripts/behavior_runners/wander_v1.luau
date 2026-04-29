-- AIPG behavior_runner: wander_v1
-- Installed under the NPC root by `update_humanoid_behavior(preset = "wander")`.
-- Picks a random destination within radius, walks there via PathfindingService,
-- pauses, repeats. Stops if path can't be found.
--
-- Tunables (root attributes; all hot-reload via :GetAttributeChangedSignal):
--   AIPG_WanderRadius   : number -- studs from spawn point (default 32)
--   AIPG_WanderPause    : number -- seconds between legs (default 3)
--   AIPG_WanderWalkSpeed: number -- per-leg WalkSpeed override (default Humanoid.WalkSpeed)
--
-- Lifecycle: stops on Humanoid.Died and npc.Destroying. SetNetworkOwner(nil)
-- so the server owns physics simulation.

local PathfindingService = game:GetService("PathfindingService")

local script_self = script
local npc = script_self.Parent
if not npc or not npc:IsA("Model") then return end

local humanoid = npc:FindFirstChildOfClass("Humanoid")
if not humanoid then return end

local rootPart = npc:FindFirstChild("HumanoidRootPart") or humanoid.RootPart
if not rootPart or not rootPart:IsA("BasePart") then return end

pcall(function() rootPart:SetNetworkOwner(nil) end)
local spawnPos = rootPart.Position

local function readAttr(name, default)
	local v = npc:GetAttribute(name)
	if v == nil then return default end
	return v
end

local active = true
humanoid.Died:Connect(function() active = false end)
npc.Destroying:Connect(function() active = false end)

local function pickDestination()
	local radius = tonumber(readAttr("AIPG_WanderRadius", 32)) or 32
	local theta = math.random() * 2 * math.pi
	local r = math.random() * radius
	return spawnPos + Vector3.new(math.cos(theta) * r, 0, math.sin(theta) * r)
end

local function walkTo(destination)
	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
	})
	local computeOk = pcall(function() path:ComputeAsync(rootPart.Position, destination) end)
	if not computeOk or path.Status ~= Enum.PathStatus.Success then
		return false
	end
	local waypoints = path:GetWaypoints()
	for i = 2, #waypoints do
		if not active or humanoid.Health <= 0 then return false end
		local wp = waypoints[i]
		if wp.Action == Enum.PathWaypointAction.Jump then
			humanoid.Jump = true
		end
		humanoid:MoveTo(wp.Position)
		local reached = humanoid.MoveToFinished:Wait()
		if not reached then return false end
	end
	return true
end

while active and humanoid.Health > 0 do
	local speed = tonumber(readAttr("AIPG_WanderWalkSpeed", humanoid.WalkSpeed)) or humanoid.WalkSpeed
	if speed > 0 then humanoid.WalkSpeed = speed end
	walkTo(pickDestination())
	if not active then break end
	local pause = tonumber(readAttr("AIPG_WanderPause", 3)) or 3
	task.wait(math.max(0.5, pause))
end
