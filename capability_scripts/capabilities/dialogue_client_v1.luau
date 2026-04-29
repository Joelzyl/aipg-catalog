-- AIPG capability: dialogue_client_v1
-- LocalScript installed once per place under
-- StarterPlayerScripts.AIPGClient. Listens for AIPG_DialogueRequested and
-- opens StarterGui.AIPGUI.DialogueGui (created by make_dialogue).
--
-- The DialogueGui is a simple ScreenGui with a TextLabel (npc speaking line)
-- + Frame containing TextButtons (player choices). The dialogue tree is
-- supplied by the server as a JSON string in AIPG_DialogueTreeJson.
--
-- Format:
--   { "nodes": { "start": { "text": "Hi.", "choices": [{"label": "...", "next": "..."}] } } }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

local runtime = ReplicatedStorage:WaitForChild("AIPGRuntime", 10)
if not runtime then return end
local remote = runtime:WaitForChild("AIPG_DialogueRequested", 10)
if not remote then return end

local function findDialogueGuiTemplate()
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	local aipgUI = playerGui:FindFirstChild("AIPGUI")
	if aipgUI then
		local existing = aipgUI:FindFirstChild("DialogueGui")
		if existing then return existing end
	end
	-- Synthesize a minimal one if not deployed via StarterGui yet.
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DialogueGui"
	screenGui.ResetOnSpawn = false
	screenGui.Enabled = false
	local frame = Instance.new("Frame")
	frame.Name = "Container"
	frame.Size = UDim2.new(0, 480, 0, 220)
	frame.Position = UDim2.new(0.5, -240, 1, -240)
	frame.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
	frame.BorderSizePixel = 0
	frame.Parent = screenGui
	local title = Instance.new("TextLabel")
	title.Name = "NpcLine"
	title.Size = UDim2.new(1, -20, 0, 80)
	title.Position = UDim2.new(0, 10, 0, 10)
	title.BackgroundTransparency = 1
	title.TextColor3 = Color3.fromRGB(230, 230, 230)
	title.Font = Enum.Font.GothamMedium
	title.TextSize = 16
	title.TextWrapped = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextYAlignment = Enum.TextYAlignment.Top
	title.Text = ""
	title.Parent = frame
	local choices = Instance.new("Frame")
	choices.Name = "Choices"
	choices.Size = UDim2.new(1, -20, 0, 110)
	choices.Position = UDim2.new(0, 10, 0, 100)
	choices.BackgroundTransparency = 1
	choices.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = choices
	screenGui.Parent = aipgUI or playerGui
	return screenGui
end

local function renderNode(gui, npc, tree, nodeKey)
	local node = tree.nodes and tree.nodes[nodeKey]
	if not node then
		gui.Enabled = false
		return
	end
	local container = gui:FindFirstChild("Container")
	if not container then return end
	local npcLine = container:FindFirstChild("NpcLine")
	if npcLine and npcLine:IsA("TextLabel") then
		npcLine.Text = string.format("%s: %s", tostring(npc.Name), tostring(node.text or ""))
	end
	local choicesFrame = container:FindFirstChild("Choices")
	if choicesFrame then
		for _, child in ipairs(choicesFrame:GetChildren()) do
			if child:IsA("TextButton") then child:Destroy() end
		end
		if type(node.choices) == "table" then
			for i, choice in ipairs(node.choices) do
				local btn = Instance.new("TextButton")
				btn.Name = "Choice_" .. tostring(i)
				btn.Size = UDim2.new(1, 0, 0, 28)
				btn.BackgroundColor3 = Color3.fromRGB(56, 56, 70)
				btn.TextColor3 = Color3.fromRGB(220, 220, 230)
				btn.Font = Enum.Font.Gotham
				btn.TextSize = 14
				btn.Text = "> " .. tostring(choice.label or "...")
				btn.AutoButtonColor = true
				btn.Parent = choicesFrame
				btn.MouseButton1Click:Connect(function()
					if choice.next == "end" or choice.next == nil then
						gui.Enabled = false
					else
						renderNode(gui, npc, tree, choice.next)
					end
				end)
			end
		end
	end
	gui.Enabled = true
end

remote.OnClientEvent:Connect(function(npc, treeJson)
	if not npc then return end
	local treeOk, tree = pcall(function() return HttpService:JSONDecode(treeJson or "") end)
	if not treeOk or type(tree) ~= "table" then
		tree = { nodes = { start = { text = "...", choices = { { label = "OK", next = "end" } } } } }
	end
	local gui = findDialogueGuiTemplate()
	renderNode(gui, npc, tree, "start")
end)
_ = StarterGui
