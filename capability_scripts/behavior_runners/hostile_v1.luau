-- AIPG behavior_runner: hostile_v1
-- Installed under the NPC root by `update_humanoid_behavior(preset = "hostile")`.
-- Patrols the spawn area; when a player enters detection radius, chases them
-- via PathfindingService; when in range, deals damage on a cooldown until the
-- player escapes or dies. Loses interest if target leaves AIPG_HostileMaxRange.
--
-- Tunables (root attributes):
--   AIPG_HostileDetectRadius : number -- studs to spot a player (default 30)
--   AIPG_HostileChaseSpeed   : number -- WalkSpeed during chase (default 16)
--   AIPG_HostileAttackRange  : number -- studs at which to deal damage (default 4)
--   AIPG_HostileAttackDamage : number -- per-hit damage (default 12)
--   AIPG_HostileAttackCooldown : number -- seconds (default 1.5)
--   AIPG_HostileMaxRange     : number -- give-up distance (default 80)
--   AIPG_HostilePatrolRadius : number -- idle wander radius (default 12)
--
-- Lifecycle: stops on Humanoid.Died and npc.Destroying. SetNetworkOwner(nil)
-- so all server-side. Damage is server-applied via Humanoid:TakeDamage.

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
local spawnPos = rootPart.Position

local function readAttr(name, default)
	local v = npc:GetAttribute(name)
	if v == nil then return default end
	return v
end

local active = true
humanoid.Died:Connect(function() active = false end)
npc.Destroying:Connect(function() active = false end)

local lastAttackAt = 0

local function nearestPlayer(radius)
	local closest, dist
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hum.Health > 0 then
			local d = (hrp.Position - rootPart.Position).Magnitude
			if d <= radius and (not dist or d < dist) then
				closest, dist = { humanoid = hum, root = hrp }, d
			end
		end
	end
	return closest, dist
end

local function chase(target)
	local maxRange = tonumber(readAttr("AIPG_HostileMaxRange", 80)) or 80
	local attackRange = tonumber(readAttr("AIPG_HostileAttackRange", 4)) or 4
	local cooldown = tonumber(readAttr("AIPG_HostileAttackCooldown", 1.5)) or 1.5
	local damage = tonumber(readAttr("AIPG_HostileAttackDamage", 12)) or 12
	local chaseSpeed = tonumber(readAttr("AIPG_HostileChaseSpeed", 16)) or 16

	local prev = humanoid.WalkSpeed
	humanoid.WalkSpeed = chaseSpeed

	while active and humanoid.Health > 0 do
		local hrp = target.root
		if not hrp or not hrp.Parent then break end
		local d = (hrp.Position - rootPart.Position).Magnitude
		if d > maxRange then break end
		if target.humanoid.Health <= 0 then break end

		if d <= attackRange then
			local now = os.clock()
			if now - lastAttackAt >= cooldown then
				lastAttackAt = now
				pcall(function() target.humanoid:TakeDamage(damage) end)
			end
			task.wait(0.2)
		else
			local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
			local pathOk = pcall(function() path:ComputeAsync(rootPart.Position, hrp.Position) end)
			if pathOk and path.Status == Enum.PathStatus.Success then
				local waypoints = path:GetWaypoints()
				for i = 2, math.min(#waypoints, 4) do
					if not active or humanoid.Health <= 0 then break end
					local wp = waypoints[i]
					if wp.Action == Enum.PathWaypointAction.Jump then humanoid.Jump = true end
					humanoid:MoveTo(wp.Position)
					humanoid.MoveToFinished:Wait()
				end
			else
				humanoid:MoveTo(hrp.Position)
				humanoid.MoveToFinished:Wait()
			end
		end
	end

	humanoid.WalkSpeed = prev
end

local function patrol()
	local radius = tonumber(readAttr("AIPG_HostilePatrolRadius", 12)) or 12
	local theta = math.random() * math.pi * 2
	local r = math.random() * radius
	local goal = spawnPos + Vector3.new(math.cos(theta) * r, 0, math.sin(theta) * r)
	humanoid:MoveTo(goal)
	humanoid.MoveToFinished:Wait()
end

while active and humanoid.Health > 0 do
	local detectRadius = tonumber(readAttr("AIPG_HostileDetectRadius", 30)) or 30
	local target = nearestPlayer(detectRadius)
	if target then
		chase(target)
		task.wait(0.5)
	else
		patrol()
		task.wait(math.random(2, 5))
	end
end
