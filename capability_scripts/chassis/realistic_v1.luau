-- AIPG chassis: realistic_v1
-- Slower acceleration ramp, narrower steering, lower top speed but higher
-- torque for hill climbing. Best for sims and "feel the weight" vibes.
--
-- Tunables (root attributes; hot-reload via :GetAttributeChangedSignal):
--   AIPG_MaxSpeed       : number -- studs/sec at full throttle (default 35)
--   AIPG_Torque         : number -- HingeConstraint motor torque (default 28000)
--   AIPG_SteerAngle     : number -- max steer degrees (default 22)
--   AIPG_SteerSpeed     : number -- degrees/sec sweep (default 130)
--   AIPG_AccelerationRamp : number -- 0..1 per-frame approach toward target speed (default 0.18)

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local script_self = script
local model = script_self.Parent
if not model or not model:IsA("Model") then return end

local function readAttr(name, default)
	local v = model:GetAttribute(name)
	if v == nil then return default end
	return v
end

local function findAllByTag(tag)
	local out = {}
	for _, descendant in ipairs(model:GetDescendants()) do
		if CollectionService:HasTag(descendant, tag) then
			table.insert(out, descendant)
		end
	end
	return out
end

local function findFirstByTag(tag)
	for _, descendant in ipairs(model:GetDescendants()) do
		if CollectionService:HasTag(descendant, tag) then return descendant end
	end
	return nil
end

local seat = findFirstByTag("AIPG:Component:VehicleSeat")
if not seat or not seat:IsA("VehicleSeat") then return end

local driveMotors = findAllByTag("AIPG:Component:WheelMotor:Drive")
local steerMotors = findAllByTag("AIPG:Component:WheelMotor:Steer")

local active = true
local currentDriveSpeed = 0
local targetDriveSpeed = 0
local currentSteerAngle = 0
local targetSteerAngle = 0

local function syncSeat()
	seat.MaxSpeed = tonumber(readAttr("AIPG_MaxSpeed", 35)) or 35
	seat.Torque = tonumber(readAttr("AIPG_Torque", 28000)) or 28000
end
syncSeat()

local connections = {}
table.insert(connections, seat:GetPropertyChangedSignal("Throttle"):Connect(function()
	local maxSpeed = tonumber(readAttr("AIPG_MaxSpeed", 35)) or 35
	targetDriveSpeed = seat.Throttle * maxSpeed
end))
table.insert(connections, seat:GetPropertyChangedSignal("Steer"):Connect(function()
	local maxAngle = tonumber(readAttr("AIPG_SteerAngle", 22)) or 22
	targetSteerAngle = seat.Steer * maxAngle
end))

-- Heartbeat-driven acceleration ramp gives realistic_v1 its "feel".
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if not active then return end
	local ramp = math.clamp(tonumber(readAttr("AIPG_AccelerationRamp", 0.18)) or 0.18, 0.01, 1)
	-- Frame-rate-independent lerp.
	local alpha = math.min(1, ramp * dt * 60)
	currentDriveSpeed = currentDriveSpeed + (targetDriveSpeed - currentDriveSpeed) * alpha
	currentSteerAngle = currentSteerAngle + (targetSteerAngle - currentSteerAngle) * alpha
	local torque = tonumber(readAttr("AIPG_Torque", 28000)) or 28000
	local steerSpeed = tonumber(readAttr("AIPG_SteerSpeed", 130)) or 130
	for _, motor in ipairs(driveMotors) do
		if motor:IsA("HingeConstraint") then
			motor.ActuatorType = Enum.ActuatorType.Motor
			motor.MotorMaxTorque = torque
			motor.AngularVelocity = currentDriveSpeed
		end
	end
	for _, motor in ipairs(steerMotors) do
		if motor:IsA("HingeConstraint") then
			motor.ActuatorType = Enum.ActuatorType.Servo
			motor.ServoMaxTorque = torque * 5
			motor.AngularSpeed = math.rad(steerSpeed)
			motor.TargetAngle = currentSteerAngle
		end
	end
end))

table.insert(connections, seat:GetPropertyChangedSignal("Occupant"):Connect(function()
	local occupant = seat.Occupant
	if occupant and occupant.Parent then
		local player = game:GetService("Players"):GetPlayerFromCharacter(occupant.Parent)
		if player then
			for _, part in ipairs(model:GetDescendants()) do
				if part:IsA("BasePart") then
					pcall(function() part:SetNetworkOwner(player) end)
				end
			end
			return
		end
	end
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			pcall(function() part:SetNetworkOwner(nil) end)
		end
	end
end))

for _, attr in ipairs({ "AIPG_MaxSpeed", "AIPG_Torque" }) do
	table.insert(connections, model:GetAttributeChangedSignal(attr):Connect(syncSeat))
end

model.Destroying:Connect(function()
	active = false
	for _, conn in ipairs(connections) do
		pcall(function() conn:Disconnect() end)
	end
end)
