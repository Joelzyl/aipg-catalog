-- AIPG capability: wieldable_tool_v1
-- Installed inside a Tool by `make_wieldable`. Activates damage on
-- Tool.Activated; the host model is wrapped in a Tool by the capability
-- registration's build_ops (the model becomes the Handle of the Tool).
--
-- Multiplayer-safe damage: server validates magnitude (must be in front of
-- attacker, within reach) before applying TakeDamage.
--
-- Tunables (Tool attributes):
--   AIPG_WieldableDamage     : number -- per-hit damage (default 15)
--   AIPG_WieldableReach      : number -- studs (default 6)
--   AIPG_WieldableSwingTime  : number -- attack cooldown (default 0.6)
--   AIPG_WieldableHitSoundId : string -- impact sfx id (optional)

local Players = game:GetService("Players")

local script_self = script
local tool = script_self.Parent
if not tool or not tool:IsA("Tool") then return end

local function readAttr(name, default)
	local v = tool:GetAttribute(name)
	if v == nil then return default end
	return v
end

local active = true
tool.Destroying:Connect(function() active = false end)

local lastSwing = 0

tool.Activated:Connect(function()
	if not active then return end
	local cooldown = tonumber(readAttr("AIPG_WieldableSwingTime", 0.6)) or 0.6
	local now = os.clock()
	if now - lastSwing < cooldown then return end
	lastSwing = now

	local owner = tool.Parent
	if not owner or not owner:IsA("Model") then return end
	local ownerHumanoid = owner:FindFirstChildOfClass("Humanoid")
	local ownerRoot = owner:FindFirstChild("HumanoidRootPart")
	if not ownerHumanoid or not ownerRoot then return end

	local reach = tonumber(readAttr("AIPG_WieldableReach", 6)) or 6
	local damage = tonumber(readAttr("AIPG_WieldableDamage", 15)) or 15

	-- Find the closest hostile humanoid in front within reach.
	local bestVictim, bestDist
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and char ~= owner then
			local hum = char:FindFirstChildOfClass("Humanoid")
			local root = char:FindFirstChild("HumanoidRootPart")
			if hum and root and hum.Health > 0 then
				local toTarget = root.Position - ownerRoot.Position
				local d = toTarget.Magnitude
				if d <= reach then
					-- Check that the target is roughly in front of the attacker.
					local forward = ownerRoot.CFrame.LookVector
					if toTarget:Dot(forward) > 0 and (not bestDist or d < bestDist) then
						bestVictim, bestDist = hum, d
					end
				end
			end
		end
	end
	-- Also hit non-player NPCs.
	for _, model in ipairs(workspace:GetDescendants()) do
		if model:IsA("Humanoid") and model ~= ownerHumanoid then
			local m = model.Parent
			local root = m and m:FindFirstChild("HumanoidRootPart")
			if root then
				local toTarget = root.Position - ownerRoot.Position
				local d = toTarget.Magnitude
				if d <= reach and toTarget:Dot(ownerRoot.CFrame.LookVector) > 0 then
					if not bestDist or d < bestDist then
						bestVictim, bestDist = model, d
					end
				end
			end
		end
	end

	if bestVictim and bestVictim.Health > 0 then
		pcall(function() bestVictim:TakeDamage(damage) end)
		local soundId = tostring(readAttr("AIPG_WieldableHitSoundId", ""))
		if soundId ~= "" then
			local sound = Instance.new("Sound")
			sound.SoundId = soundId
			sound.Volume = 0.6
			sound.Parent = ownerRoot
			sound:Play()
			task.delay(2, function() pcall(function() sound:Destroy() end) end)
		end
	end
end)
