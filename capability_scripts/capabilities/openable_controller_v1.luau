-- AIPG capability: openable_controller_v1
-- Installed under any Model by `make_openable`. Hooks a ProximityPrompt on
-- the lid (tagged AIPG:Component:Lid) and animates the lid Hinge between
-- closed and open angles when triggered.
--
-- Tunables (model root attributes):
--   AIPG_OpenableOpenAngle  : number -- degrees (default 90)
--   AIPG_OpenablePromptText : string -- ProximityPrompt.ActionText (default "Open")
--   AIPG_OpenableHoldTime   : number -- seconds for HoldDuration (default 0)
--   AIPG_OpenableSoundId    : string -- creak SFX (rbxassetid://...)
--   AIPG_OpenableState      : "open" | "closed" -- runtime state, server writes
--
-- The lid Hinge must be tagged `AIPG:Component:Lid:Hinge`. The prompt host
-- is the lid BasePart tagged `AIPG:Component:Lid`. Multiple players can
-- toggle (Exclusivity = OnePerButton).

local CollectionService = game:GetService("CollectionService")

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

local lid = firstTagged("AIPG:Component:Lid")
if not lid or not lid:IsA("BasePart") then return end

local hinge = firstTagged("AIPG:Component:Lid:Hinge")
local closedAngle = 0
if hinge and hinge:IsA("HingeConstraint") then
	closedAngle = hinge.TargetAngle
end

-- ProximityPrompt host on the lid.
local prompt = Instance.new("ProximityPrompt")
prompt.Name = "AIPG_OpenablePrompt"
prompt.ActionText = tostring(readAttr("AIPG_OpenablePromptText", "Open"))
prompt.HoldDuration = tonumber(readAttr("AIPG_OpenableHoldTime", 0)) or 0
prompt.MaxActivationDistance = 8
prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
prompt.RequiresLineOfSight = false
prompt.Parent = lid

local soundId = tostring(readAttr("AIPG_OpenableSoundId", ""))
local sound
if soundId ~= "" then
	sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = 0.6
	sound.Parent = lid
end

local state = tostring(readAttr("AIPG_OpenableState", "closed"))
local function applyState()
	if not hinge or not hinge:IsA("HingeConstraint") then return end
	hinge.ActuatorType = Enum.ActuatorType.Servo
	if hinge.AngularSpeed <= 0 then hinge.AngularSpeed = math.rad(180) end
	if hinge.ServoMaxTorque <= 0 then hinge.ServoMaxTorque = 5e4 end
	if state == "open" then
		hinge.TargetAngle = closedAngle + tonumber(readAttr("AIPG_OpenableOpenAngle", 90)) or closedAngle + 90
	else
		hinge.TargetAngle = closedAngle
	end
end
applyState()

local triggerConn = prompt.Triggered:Connect(function()
	state = (state == "open") and "closed" or "open"
	pcall(function() model:SetAttribute("AIPG_OpenableState", state) end)
	applyState()
	if sound then pcall(function() sound:Play() end) end
end)

local stateConn = model:GetAttributeChangedSignal("AIPG_OpenableState"):Connect(function()
	state = tostring(readAttr("AIPG_OpenableState", "closed"))
	applyState()
end)

local angleConn = model:GetAttributeChangedSignal("AIPG_OpenableOpenAngle"):Connect(applyState)
local textConn = model:GetAttributeChangedSignal("AIPG_OpenablePromptText"):Connect(function()
	prompt.ActionText = tostring(readAttr("AIPG_OpenablePromptText", "Open"))
end)

model.Destroying:Connect(function()
	pcall(function() triggerConn:Disconnect() end)
	pcall(function() stateConn:Disconnect() end)
	pcall(function() angleConn:Disconnect() end)
	pcall(function() textConn:Disconnect() end)
	pcall(function() prompt:Destroy() end)
	if sound then pcall(function() sound:Destroy() end) end
end)
