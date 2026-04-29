-- AIPG behavior_runner: patrol_v1
-- Installed under the NPC root by `update_humanoid_behavior(preset = "patrol")`.
-- Walks a closed loop between waypoints (Attachments named PatrolPoint_1...N
-- under the NPC, OR a default circular pattern around spawn). Pauses at each.
--
-- Tunables (root attributes):
--   AIPG_PatrolRadius   : number -- fallback circle radius if no waypoints (default 16)
--   AIPG_PatrolCount    : number -- fallback waypoint count (default 4)
--   AIPG_PatrolPause    : number -- seconds at each waypoint (default 1.5)
--   AIPG_PatrolReverse  : boolean -- reverse loop direction
--
-- Authored waypoints: place Attachments named "PatrolPoint_1", "PatrolPoint_2", ...
-- as direct children of the NPC root or its HumanoidRootPart.
--
-- Lifecycle: stops on Humanoid.Died and npc.Destroying.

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

local function collectAuthoredWaypoints()
	local pts = {}
	-- Look on the NPC root and on the HumanoidRootPart.
	local function harvest(parent)
		for _, child in ipairs(parent:GetChildren()) do
			if child:IsA("Attachment") then
				local idx = tonumber(string.match(child.Name, "^PatrolPoint_(%d+)$"))
				if idx then
					pts[idx] = child.WorldPosition
				end
			end
		end
	end
	harvest(npc)
	if rootPart then harvest(rootPart) end
	-- Compact the indexed table into an array.
	local keys = {}
	for k in pairs(pts) do table.insert(keys, k) end
	table.sort(keys)
	local out = {}
	for _, k in ipairs(keys) do table.insert(out, pts[k]) end
	return out
end

local function defaultCirclePoints()
	local count = math.max(2, math.floor(tonumber(readAttr("AIPG_PatrolCount", 4)) or 4))
	local radius = tonumber(readAttr("AIPG_PatrolRadius", 16)) or 16
	local out = {}
	for i = 1, count do
		local theta = (i - 1) / count * math.pi * 2
		table.insert(out, spawnPos + Vector3.new(math.cos(theta) * radius, 0, math.sin(theta) * radius))
	end
	return out
end

local function getRoute()
	local authored = collectAuthoredWaypoints()
	if #authored >= 2 then return authored end
	return defaultCirclePoints()
end

local function walkTo(destination)
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
	local ok = pcall(function() path:ComputeAsync(rootPart.Position, destination) end)
	if not ok or path.Status ~= Enum.PathStatus.Success then return false end
	for i, wp in ipairs(path:GetWaypoints()) do
		if i > 1 then
			if not active or humanoid.Health <= 0 then return false end
			if wp.Action == Enum.PathWaypointAction.Jump then humanoid.Jump = true end
			humanoid:MoveTo(wp.Position)
			humanoid.MoveToFinished:Wait()
		end
	end
	return true
end

while active and humanoid.Health > 0 do
	local route = getRoute()
	local order = {}
	for i = 1, #route do order[i] = i end
	if readAttr("AIPG_PatrolReverse", false) then
		local rev = {}
		for i = #order, 1, -1 do table.insert(rev, order[i]) end
		order = rev
	end
	for _, idx in ipairs(order) do
		if not active then break end
		walkTo(route[idx])
		if not active then break end
		task.wait(math.max(0.5, tonumber(readAttr("AIPG_PatrolPause", 1.5)) or 1.5))
	end
end
