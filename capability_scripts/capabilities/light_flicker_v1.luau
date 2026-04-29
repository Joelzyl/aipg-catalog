-- AIPG capability: light_flicker_v1
-- Installed under a Model by `make_light_source` (preset = flicker). Animates
-- a PointLight / SpotLight Brightness on a timer, optionally synced with a
-- Sound for crackling effects.
--
-- Tunables (model root attributes):
--   AIPG_LightFlickerPeriod    : number -- seconds (default 0.4)
--   AIPG_LightFlickerJitter    : number -- ± seconds (default 0.2)
--   AIPG_LightFlickerMinBright : number -- 0..N (default 0.6)
--   AIPG_LightFlickerMaxBright : number -- 0..N (default 1.6)
--
-- The Light instance must be tagged `AIPG:Component:Light`. The script
-- runs RunContext = Server so the flicker is replicated to all clients.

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

local light = firstTagged("AIPG:Component:Light")
if not light or not (light:IsA("PointLight") or light:IsA("SpotLight") or light:IsA("SurfaceLight")) then
	return
end

local active = true
model.Destroying:Connect(function() active = false end)

local baseBrightness = light.Brightness
while active do
	local minB = tonumber(readAttr("AIPG_LightFlickerMinBright", baseBrightness * 0.6)) or baseBrightness * 0.6
	local maxB = tonumber(readAttr("AIPG_LightFlickerMaxBright", baseBrightness * 1.6)) or baseBrightness * 1.6
	local period = tonumber(readAttr("AIPG_LightFlickerPeriod", 0.4)) or 0.4
	local jitter = tonumber(readAttr("AIPG_LightFlickerJitter", 0.2)) or 0.2
	light.Brightness = minB + math.random() * (maxB - minB)
	task.wait(math.max(0.05, period + (math.random() * 2 - 1) * jitter))
end
