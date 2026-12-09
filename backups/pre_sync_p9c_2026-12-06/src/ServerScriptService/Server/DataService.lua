-- Player save data. If loading fails the player gets temporary data that is never saved,
-- so a DataStore outage can't overwrite real progress.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)

local DataService = {}
local profiles = {} -- [player] = { data, canSave }

local store
pcall(function()
	store = DataStoreService:GetDataStore("JanitorData_v1")
end)

local function default()
	return {
		Cash = 0, XP = 0, Level = 1,
		Highest = 1, -- highest unlocked map index
		Completed = {}, -- [mapId] = true
		Best = {}, -- [mapId] = best cleanliness 0-100
		Stats = { Shifts = 0, Wins = 0, Stains = 0, Trash = 0, Ragdolls = 0 },
		Owned = {}, -- [cosmeticId] = true (cash buys and Robux grants)
		Receipts = {}, -- [purchaseId] = os.time(), so a developer product is never granted twice
		XPBoostUntil = 0,
		Settings = SettingsConfig.Sanitize(nil), -- camera, audio, day/night... (phase 3)
		Equipped = {}, -- [slot] = cosmeticId (phase 4; validated against ownership on every equip)
		Outfits = {}, -- [1..4] = { [slot] = cosmeticId } saved looks (phase 5; older saves start empty)
		Daily = { Streak = 0, LastDay = -1 }, -- last claimed server day number
		Timed = { Day = -1, Seconds = 0, Claimed = 0 }, -- play time today + milestones claimed
		Refunded = false, -- retired emotes refunded once
		Upgrades = { Mop = 0, Bag = 0, Grab = 0 }, -- tool upgrade tiers (phase 7; older saves start at 0)
	}
end

local function reconcile(d)
	local base = default()
	if type(d) ~= "table" then return base end
	for k, v in pairs(base) do
		if type(d[k]) ~= type(v) then d[k] = v end
	end
	for k, v in pairs(base.Stats) do
		if type(d.Stats[k]) ~= "number" then d.Stats[k] = v end
	end
	-- phase 4 tables: older saves get them filled in key by key
	for _, k in ipairs({ "Daily", "Timed", "Upgrades" }) do
		for kk, vv in pairs(base[k]) do
			if type(d[k][kk]) ~= type(vv) then d[k][kk] = vv end
		end
	end
	-- older saves have no or partial settings: fill in every missing key
	d.Settings = SettingsConfig.Sanitize(d.Settings)
	d.Highest = math.clamp(math.floor(d.Highest), 1, #MapConfig.Order)
	d.Cash = math.max(0, math.floor(d.Cash))
	return d
end

local function retry(fn)
	for attempt = 1, 3 do
		local ok, res = pcall(fn)
		if ok then return true, res end
		warn(("[DataService] attempt %d failed: %s"):format(attempt, tostring(res)))
		task.wait(attempt * 2)
	end
	return false
end

local function key(player)
	return "u_" .. player.UserId
end

function DataService.Load(player)
	local data, canSave = nil, false
	if store then
		local ok, res = retry(function()
			return store:GetAsync(key(player))
		end)
		if ok then
			data, canSave = res, true
		end
	end
	if not canSave then
		warn("[DataService] Using temporary data for " .. player.Name .. " (DataStore unavailable). Progress will not save.")
	end
	profiles[player] = { data = reconcile(data), canSave = canSave }
	return profiles[player].data
end

function DataService.Get(player)
	local p = profiles[player]
	return p and p.data
end

function DataService.CanSave(player)
	local p = profiles[player]
	return p ~= nil and p.canSave and store ~= nil
end

-- Returns true when the data reached the DataStore.
function DataService.Save(player)
	local p = profiles[player]
	if not (p and p.canSave and store) then return false end
	return (retry(function()
		store:UpdateAsync(key(player), function()
			return p.data
		end)
	end))
end

function DataService.Release(player)
	DataService.Save(player)
	profiles[player] = nil
end

function DataService.SaveAll()
	for player in pairs(profiles) do
		task.spawn(DataService.Save, player)
	end
end

return DataService
