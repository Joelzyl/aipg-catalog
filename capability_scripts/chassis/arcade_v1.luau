-- AIPG chassis: arcade_v1
-- Snappier than simple_v1 — higher torque, faster steer response, looser
-- top-speed feel. Best for fast-paced runs / jumps / power-sliding.
--
-- Tunables (root attributes; hot-reload via :GetAttributeChangedSignal):
--   AIPG_MaxSpeed     : number -- studs/sec at full throttle (default 60)
--   AIPG_Torque       : number -- HingeConstraint motor torque (default 22000)
--   AIPG_SteerAngle   : number -- max steer degrees (default 35)
--   AIPG_SteerSpeed   : number -- degrees/sec sweep (default 280)

local CollectionService = game:GetService("CollectionService")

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

local function applyMotors(throttle, steer)
	local maxSpeed = tonumber(readAttr("AIPG_MaxSpeed", 60)) or 60
	local torque = tonumber(readAttr("AIPG_Torque", 22000)) or 22000
	local maxAngle = tonumber(readAttr("AIPG_SteerAngle", 35)) or 35
	local steerSpeed = tonumber(readAttr("AIPG_SteerSpeed", 280)) or 280

	for _, motor in ipairs(driveMotors) do
		if motor:IsA("HingeConstraint") then
			motor.ActuatorType = Enum.ActuatorType.Motor
			motor.MotorMaxTorque = torque
			-- Arcade: instant response (no acceleration ramp).
			motor.AngularVelocity = throttle * maxSpeed
		end
	end
	for _, motor in ipairs(steerMotors) do
		if motor:IsA("HingeConstraint") then
			motor.ActuatorType = Enum.ActuatorType.Servo
			motor.ServoMaxTorque = torque * 6
			motor.AngularSpeed = math.rad(steerSpeed)
			motor.TargetAngle = steer * maxAngle
		end
	end
end

local function syncSeat()
	seat.MaxSpeed = tonumber(readAttr("AIPG_MaxSpeed", 60)) or 60
	seat.Torque = tonumber(readAttr("AIPG_Torque", 22000)) or 22000
end
syncSeat()

local connections = {}
table.insert(connections, seat:GetPropertyChangedSignal("Throttle"):Connect(function()
	applyMotors(seat.Throttle, seat.Steer)
end))
table.insert(connections, seat:GetPropertyChangedSignal("Steer"):Connect(function()
	applyMotors(seat.Throttle, seat.Steer)
end))
for _, attr in ipairs({ "AIPG_MaxSpeed", "AIPG_Torque", "AIPG_SteerAngle", "AIPG_SteerSpeed" }) do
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
end)
