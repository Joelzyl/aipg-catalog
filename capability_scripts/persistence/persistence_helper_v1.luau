-- AIPG persistence helper v1 (ModuleScript).
-- Installed once per place under ReplicatedStorage.AIPGRuntime.PersistenceHelper.
-- Capabilities that need DataStore-backed persistence (e.g.
-- `make_container_persistent`) require this module and call
-- getPlayerData / setPlayerData / incrementCounter.
--
-- Uses UpdateAsync for concurrent-write safety + BindToClose for shutdown
-- flush. Keys are prefixed with the capability namespace so two capabilities
-- can't collide on the same key even when they share a target_path.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local PersistenceHelper = {}

local PRIMARY_STORE_NAME = "AIPG_Persistence_v1"
local pendingWrites = {} -- queue of { store, key, transformer } entries flushed on shutdown
local stores = {} -- { [storeName] = DataStore }

local function getStore(name)
	if stores[name] then return stores[name] end
	local store = DataStoreService:GetDataStore(name)
	stores[name] = store
	return store
end

local function makePlayerKey(player, capabilityKey)
	if typeof(player) == "Instance" and player:IsA("Player") then
		return string.format("u:%d:%s", player.UserId, capabilityKey)
	end
	return "g:" .. capabilityKey
end

-- Per-player one-shot record. Returns the stored value (or nil if not set).
function PersistenceHelper.getPlayerData(player, capabilityKey, store)
	local s = getStore(store or PRIMARY_STORE_NAME)
	local key = makePlayerKey(player, capabilityKey)
	local ok, value = pcall(function()
		return s:GetAsync(key)
	end)
	if not ok then return nil end
	return value
end

function PersistenceHelper.setPlayerData(player, capabilityKey, value, store)
	local s = getStore(store or PRIMARY_STORE_NAME)
	local key = makePlayerKey(player, capabilityKey)
	local ok, err = pcall(function()
		s:UpdateAsync(key, function() return value end)
	end)
	if not ok then
		warn(string.format("[PersistenceHelper.setPlayerData] %s: %s", key, tostring(err)))
		table.insert(pendingWrites, { store = s, key = key, value = value })
	end
	return ok
end

function PersistenceHelper.incrementCounter(capabilityKey, by, store)
	local s = getStore(store or PRIMARY_STORE_NAME)
	local key = "counter:" .. capabilityKey
	local final
	local ok, err = pcall(function()
		s:UpdateAsync(key, function(prev)
			local current = tonumber(prev) or 0
			final = current + (tonumber(by) or 1)
			return final
		end)
	end)
	if not ok then
		warn(string.format("[PersistenceHelper.incrementCounter] %s: %s", key, tostring(err)))
	end
	return final
end

-- Per-player check-once-then-permanent guard. Returns true the FIRST time
-- a (player, capabilityKey) pair triggers, false on every subsequent call.
-- Used by make_container_persistent so a player can loot a chest exactly once.
function PersistenceHelper.claimOneShot(player, capabilityKey, store)
	local s = getStore(store or PRIMARY_STORE_NAME)
	local key = makePlayerKey(player, capabilityKey) .. ":oneshot"
	local claimed = false
	local ok, err = pcall(function()
		s:UpdateAsync(key, function(prev)
			if prev == nil then
				claimed = true
				return os.time()
			end
			return prev
		end)
	end)
	if not ok then
		warn(string.format("[PersistenceHelper.claimOneShot] %s: %s", key, tostring(err)))
		return false
	end
	return claimed
end

-- BindToClose: flush pending writes before the server shuts down. Roblox
-- gives ~30s to BindToClose handlers; we yield until either the queue is
-- empty or 25s elapses (leaving 5s margin for the Roblox shutdown).
game:BindToClose(function()
	if #pendingWrites == 0 then return end
	local deadline = os.clock() + 25
	while #pendingWrites > 0 and os.clock() < deadline do
		local entry = table.remove(pendingWrites, 1)
		pcall(function()
			entry.store:UpdateAsync(entry.key, function() return entry.value end)
		end)
	end
end)

-- Player.AncestryChanged convention: when a player leaves, no-op (the data
-- is durable in the DataStore). The hook exists for future per-player
-- lifecycle hooks.
Players.PlayerRemoving:Connect(function(_player)
	-- Currently a no-op; reserved for future flush-on-leave logic.
end)

return PersistenceHelper
