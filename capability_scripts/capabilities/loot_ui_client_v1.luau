-- AIPG capability: loot_ui_client_v1
-- LocalScript installed under StarterPlayer.StarterPlayerScripts.AIPGClient
-- when `make_loot_ui` is applied. Listens for AIPG_ContainerLooted /
-- AIPG_ContainerAlreadyClaimed RemoteEvents and shows a loot popup.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

local runtime = ReplicatedStorage:WaitForChild("AIPGRuntime", 10)
if not runtime then return end
local lootedRemote = runtime:FindFirstChild("AIPG_ContainerLooted")
local claimedRemote = runtime:FindFirstChild("AIPG_ContainerAlreadyClaimed")

local function ensurePopupGui()
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local aipgUI = playerGui:FindFirstChild("AIPGUI")
	if not aipgUI then
		aipgUI = Instance.new("Folder")
		aipgUI.Name = "AIPGUI"
		aipgUI.Parent = playerGui
	end
	local existing = aipgUI:FindFirstChild("LootPopupGui")
	if existing then return existing end
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "LootPopupGui"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = aipgUI
	return screenGui
end

local function showPopup(text, color)
	local gui = ensurePopupGui()
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 280, 0, 60)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.new(0.5, 0, 0.6, 0)
	frame.BackgroundColor3 = color or Color3.fromRGB(45, 45, 60)
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(245, 245, 245)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 14
	label.Text = text
	label.TextWrapped = true
	label.Parent = frame
	-- Slide in / out.
	frame.Position = UDim2.new(0.5, 0, 0.7, 0)
	TweenService:Create(frame, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0.6, 0),
	}):Play()
	task.delay(2.5, function()
		TweenService:Create(frame, TweenInfo.new(0.4), {
			BackgroundTransparency = 1,
		}):Play()
		TweenService:Create(label, TweenInfo.new(0.4), {
			TextTransparency = 1,
		}):Play()
		task.wait(0.5)
		pcall(function() frame:Destroy() end)
	end)
end

if lootedRemote then
	lootedRemote.OnClientEvent:Connect(function(container, lootJson)
		local lootText = ""
		local ok, parsed = pcall(function() return HttpService:JSONDecode(lootJson or "") end)
		if ok and type(parsed) == "table" then
			local names = {}
			for _, entry in ipairs(parsed) do
				if type(entry) == "table" and type(entry.item) == "string" then
					table.insert(names, entry.item)
				end
			end
			if #names > 0 then lootText = "Got: " .. table.concat(names, ", ") end
		end
		if lootText == "" then
			lootText = string.format("Looted %s", tostring(container and container.Name or "container"))
		end
		showPopup(lootText, Color3.fromRGB(40, 90, 60))
	end)
end
if claimedRemote then
	claimedRemote.OnClientEvent:Connect(function(container)
		showPopup(string.format("Already looted: %s", tostring(container and container.Name or "container")),
			Color3.fromRGB(90, 60, 60))
	end)
end
