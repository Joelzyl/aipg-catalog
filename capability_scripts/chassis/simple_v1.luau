-- AIPG chassis: simple_v1
-- Installed under the vehicle Model by `make_drivable` (preset = "simple").
-- Reads tunables from the model root via :GetAttribute() and drives any
-- HingeConstraint tagged AIPG:Component:WheelMotor:Drive with AngularVelocity,
-- and any HingeConstraint tagged AIPG:Component:WheelMotor:Steer with
-- ServoMode angular target. The VehicleSeat must be tagged
-- AIPG:Component:VehicleSeat.
--
-- Tunables (model root attributes; hot-reload via :GetAttributeChangedSignal):
--   AIPG_MaxSpeed     : number -- studs/sec at full throttle (default 40)
--   AIPG_Torque       : number -- HingeConstraint motor torque (default 12000)
--   AIPG_SteerAngle   : number -- max steer degrees (default 30)
--   AIPG_SteerSpeed   : number -- degrees/sec sweep (default 180)
--
-- The chassis runs server-side via RunContext = Server. On VehicleSeat
-- Occupant change, calls SetNetworkOwner(player.Character.HumanoidRootPart)
-- so the player owns physics for their own car.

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
		if CollectionService:HasTag(descendant, tag) then
			return descendant
		end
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

local function applyMotors(throttle, steer)
	local maxSpeed = tonumber(readAttr("AIPG_MaxSpeed", 40)) or 40
	local torque = tonumber(readAttr("AIPG_Torque", 12000)) or 12000
	local maxAngle = tonumber(readAttr("AIPG_SteerAngle", 30)) or 30
	local steerSpeed = tonumber(readAttr("AIPG_SteerSpeed", 180)) or 180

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
			motor.ServoMaxTorque = torque * 5
			motor.AngularSpeed = math.rad(steerSpeed)
			motor.TargetAngle = steer * maxAngle
		end
	end
end

-- Push tunables into VehicleSeat for HUD display + physics tuning.
local function syncSeat()
	seat.MaxSpeed = tonumber(readAttr("AIPG_MaxSpeed", 40)) or 40
	seat.Torque = tonumber(readAttr("AIPG_Torque", 12000)) or 12000
end
syncSeat()

local seatChangedConn = seat:GetPropertyChangedSignal("Throttle"):Connect(function()
	applyMotors(seat.Throttle, seat.Steer)
end)
local steerChangedConn = seat:GetPropertyChangedSignal("Steer"):Connect(function()
	applyMotors(seat.Throttle, seat.Steer)
end)

-- Tunable hot-reload.
local hotReloadConns = {}
for _, attr in ipairs({ "AIPG_MaxSpeed", "AIPG_Torque", "AIPG_SteerAngle", "AIPG_SteerSpeed" }) do
	table.insert(hotReloadConns, model:GetAttributeChangedSignal(attr):Connect(function()
		syncSeat()
		applyMotors(seat.Throttle, seat.Steer)
	end))
end

-- Network ownership: player owns physics while seated; nil ownership when empty.
local occupantConn = seat:GetPropertyChangedSignal("Occupant"):Connect(function()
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
end)

-- Cleanup on Destroying.
model.Destroying:Connect(function()
	pcall(function() seatChangedConn:Disconnect() end)
	pcall(function() steerChangedConn:Disconnect() end)
	pcall(function() occupantConn:Disconnect() end)
	for _, conn in ipairs(hotReloadConns) do pcall(function() conn:Disconnect() end) end
end)
