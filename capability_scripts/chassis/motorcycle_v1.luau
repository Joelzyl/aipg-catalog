-- AIPG chassis: motorcycle_v1
-- Two-wheel chassis. Wider steer angle, higher max speed, narrower torque
-- band. Best for bikes / scooters / mopeds. Uses BodyGyro for upright
-- stabilization since two wheels can't passively balance.
--
-- Tunables (root attributes; hot-reload via :GetAttributeChangedSignal):
--   AIPG_MaxSpeed     : number -- studs/sec at full throttle (default 70)
--   AIPG_Torque       : number -- HingeConstraint motor torque (default 9000)
--   AIPG_SteerAngle   : number -- max steer degrees (default 40)
--   AIPG_SteerSpeed   : number -- degrees/sec sweep (default 240)
--   AIPG_LeanFactor   : number -- 0..1 lean amplitude per steer (default 0.4)

local CollectionService = game:GetService("CollectionService")

local script_self = script
local model = script_self.Parent
if not model or not model:IsA("Model") then return end

local function readAttr(name, default)
	local v = model:GetAttribute(name)
	if v == nil then return default end
	return v
end

local function findFirstByTag(tag)
	for _, descendant in ipairs(model:GetDescendants()) do
		if CollectionService:HasTag(descendant, tag) then return descendant end
	end
	return nil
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

local seat = findFirstByTag("AIPG:Component:VehicleSeat")
if not seat or not seat:IsA("VehicleSeat") then return end

local driveMotors = findAllByTag("AIPG:Component:WheelMotor:Drive")
local steerMotors = findAllByTag("AIPG:Component:WheelMotor:Steer")
local frame = findFirstByTag("AIPG:Component:Frame") or seat

-- Self-balancing BodyGyro for upright posture when no rider input.
local gyro = nil
if frame and frame:IsA("BasePart") then
	gyro = Instance.new("BodyGyro")
	gyro.Name = "AIPG_MotorcycleGyro"
	gyro.MaxTorque = Vector3.new(40000, 0, 40000)
	gyro.D = 800
	gyro.P = 6000
	gyro.CFrame = frame.CFrame
	gyro.Parent = frame
end

local function applyMotors(throttle, steer)
	local maxSpeed = tonumber(readAttr("AIPG_MaxSpeed", 70)) or 70
	local torque = tonumber(readAttr("AIPG_Torque", 9000)) or 9000
	local maxAngle = tonumber(readAttr("AIPG_SteerAngle", 40)) or 40
	local steerSpeed = tonumber(readAttr("AIPG_SteerSpeed", 240)) or 240
	local leanFactor = tonumber(readAttr("AIPG_LeanFactor", 0.4)) or 0.4

	for _, motor in ipairs(driveMotors) do
		if motor:IsA("HingeConstraint") then
			motor.ActuatorType = Enum.ActuatorType.Motor
			motor.MotorMaxTorque = torque
			motor.AngularVelocity = throttle * maxSpeed
		end
	end
	for _, motor in ipairs(steerMotors) do
		if motor:IsA("HingeConstraint") then
			motor.ActuatorType = Enum.ActuatorType.Servo
			motor.ServoMaxTorque = torque * 4
			motor.AngularSpeed = math.rad(steerSpeed)
			motor.TargetAngle = steer * maxAngle
		end
	end
	-- Lean into the steer angle for visual flair.
	if gyro and frame then
		local leanAngle = -steer * maxAngle * leanFactor
		local base = frame.CFrame
		gyro.CFrame = base * CFrame.Angles(0, 0, math.rad(leanAngle))
	end
end

local function syncSeat()
	seat.MaxSpeed = tonumber(readAttr("AIPG_MaxSpeed", 70)) or 70
	seat.Torque = tonumber(readAttr("AIPG_Torque", 9000)) or 9000
end
syncSeat()

local connections = {}
table.insert(connections, seat:GetPropertyChangedSignal("Throttle"):Connect(function()
	applyMotors(seat.Throttle, seat.Steer)
end))
table.insert(connections, seat:GetPropertyChangedSignal("Steer"):Connect(function()
	applyMotors(seat.Throttle, seat.Steer)
end))
for _, attr in ipairs({ "AIPG_MaxSpeed", "AIPG_Torque", "AIPG_SteerAngle", "AIPG_SteerSpeed", "AIPG_LeanFactor" }) do
	table.insert(connections, model:GetAttributeChangedSignal(attr):Connect(function()
		syncSeat()
		applyMotors(seat.Throttle, seat.Steer)
	end))
end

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

model.Destroying:Connect(function()
	for _, conn in ipairs(connections) do
		pcall(function() conn:Disconnect() end)
	end
	if gyro then pcall(function() gyro:Destroy() end) end
end)
