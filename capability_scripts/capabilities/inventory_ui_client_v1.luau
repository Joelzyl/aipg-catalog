-- AIPG capability: inventory_ui_client_v1
-- LocalScript installed under StarterPlayer.StarterPlayerScripts.AIPGClient
-- when `make_inventory_ui` is applied. Toggleable inventory grid UI bound
-- to TAB. Reads from a player-attribute "AIPG_Inventory" (consumer
-- populates from gameplay scripts).

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

local function ensureGui()
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local aipgUI = playerGui:FindFirstChild("AIPGUI")
	if not aipgUI then
		aipgUI = Instance.new("Folder")
		aipgUI.Name = "AIPGUI"
		aipgUI.Parent = playerGui
	end
	local existing = aipgUI:FindFirstChild("InventoryGui")
	if existing then return existing end
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "InventoryGui"
	screenGui.ResetOnSpawn = false
	screenGui.Enabled = false
	screenGui.Parent = aipgUI
	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.new(0, 480, 0, 320)
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Position = UDim2.new(0.5, 0, 0.5, 0)
	container.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
	container.BorderSizePixel = 0
	container.Parent = screenGui
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 32)
	title.BackgroundTransparency = 1
	title.TextColor3 = Color3.fromRGB(230, 230, 230)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 16
	title.Text = "Inventory"
	title.Parent = container
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.Size = UDim2.new(1, -20, 1, -42)
	grid.Position = UDim2.new(0, 10, 0, 36)
	grid.BackgroundTransparency = 1
	grid.Parent = container
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0, 60, 0, 60)
	layout.CellPadding = UDim2.new(0, 6, 0, 6)
	layout.Parent = grid
	return screenGui
end

local function render()
	local gui = ensureGui()
	local container = gui:FindFirstChild("Container")
	if not container then return end
	local grid = container:FindFirstChild("Grid")
	if not grid then return end
	for _, child in ipairs(grid:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") then child:Destroy() end
	end

	local invJson = LocalPlayer:GetAttribute("AIPG_Inventory") or "[]"
	local ok, parsed = pcall(function() return HttpService:JSONDecode(invJson) end)
	if not ok then parsed = {} end
	if type(parsed) ~= "table" then parsed = {} end
	for _, entry in ipairs(parsed) do
		local cell = Instance.new("Frame")
		cell.BackgroundColor3 = Color3.fromRGB(56, 56, 70)
		cell.BorderSizePixel = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.fromRGB(230, 230, 230)
		label.Font = Enum.Font.Gotham
		label.TextSize = 12
		label.TextWrapped = true
		label.Text = string.format("%s\nx%d",
			tostring((type(entry) == "table" and entry.item) or "?"),
			tonumber(type(entry) == "table" and entry.count or 1) or 1)
		label.Parent = cell
		cell.Parent = grid
	end
end

LocalPlayer:GetAttributeChangedSignal("AIPG_Inventory"):Connect(render)
render()

UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if input.KeyCode == Enum.KeyCode.Tab then
		local gui = ensureGui()
		gui.Enabled = not gui.Enabled
		if gui.Enabled then render() end
	end
end)
