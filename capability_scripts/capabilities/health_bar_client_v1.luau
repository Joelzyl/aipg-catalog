-- AIPG capability: health_bar_client_v1
-- LocalScript installed once per place under StarterPlayerScripts.AIPGClient
-- when `make_health_bar` is applied. Shows a Health % bar at the top of
-- the player's PlayerGui, updated reactively from Humanoid.HealthChanged.

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

local function ensureGui(playerGui)
	local aipgUI = playerGui:FindFirstChild("AIPGUI")
	if not aipgUI then
		aipgUI = Instance.new("Folder")
		aipgUI.Name = "AIPGUI"
		aipgUI.Parent = playerGui
	end
	local existing = aipgUI:FindFirstChild("HealthBarGui")
	if existing then return existing end
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "HealthBarGui"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = aipgUI

	local frame = Instance.new("Frame")
	frame.Name = "Container"
	frame.Size = UDim2.new(0, 220, 0, 18)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 12)
	frame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	frame.BorderSizePixel = 0
	frame.Parent = screenGui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 2); pad.PaddingRight = UDim.new(0, 2)
	pad.PaddingTop = UDim.new(0, 2); pad.PaddingBottom = UDim.new(0, 2)
	pad.Parent = frame

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(70, 200, 90)
	fill.BorderSizePixel = 0
	fill.Parent = frame

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.Text = "100%"
	label.Parent = frame
	return screenGui
end

local function bind(character)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local gui = ensureGui(playerGui)
	local container = gui:FindFirstChild("Container")
	if not container then return end
	local fill = container:FindFirstChild("Fill")
	local label = container:FindFirstChild("Label")
	local function update(health)
		local pct = math.clamp(health / math.max(hum.MaxHealth, 1), 0, 1)
		if fill then
			fill.Size = UDim2.new(pct, 0, 1, 0)
			fill.BackgroundColor3 = Color3.fromRGB(
				math.floor((1 - pct) * 200 + (pct) * 70),
				math.floor((pct) * 200 + (1 - pct) * 30),
				90
			)
		end
		if label then
			label.Text = string.format("%d%%", math.floor(pct * 100 + 0.5))
		end
	end
	update(hum.Health)
	hum.HealthChanged:Connect(update)
end

if LocalPlayer.Character then
	bind(LocalPlayer.Character)
end
LocalPlayer.CharacterAdded:Connect(bind)
