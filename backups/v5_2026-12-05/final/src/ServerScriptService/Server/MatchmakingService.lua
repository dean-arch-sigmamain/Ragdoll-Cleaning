-- Parties in the lobby. A host creates a party (map, difficulty, privacy), others join, everyone
-- but the host marks Ready, the host starts the shift. All rules are enforced here; clients only ask.
-- Shifts start on this same server (ShiftService runs several rooms side by side): no teleport,
-- so no save-data race between servers and the whole flow works in Studio tests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local DifficultyConfig = require(ReplicatedStorage.Shared.DifficultyConfig)
local Rules = require(ReplicatedStorage.Shared.Rules)
local MAX = require(ReplicatedStorage.Shared.GameplayConfig).Party.MaxPlayers
local DataService = require(script.Parent.DataService)
local ShiftService = require(script.Parent.ShiftService)

local Matchmaking = {}

local parties = {} -- [id] = party
local memberOf = {} -- [player] = party
local nextId = 0
local lastAction = {}
local stateRemote, notify

local function commonHighest(party)
	local hs = {}
	for _, p in ipairs(party.members) do
		local d = DataService.Get(p)
		table.insert(hs, d and d.Highest or 1)
	end
	return Rules.CommonHighest(hs)
end

local function summary(party)
	local list = {}
	for _, p in ipairs(party.members) do
		local d = DataService.Get(p)
		table.insert(list, {
			userId = p.UserId, name = p.DisplayName, level = d and d.Level or 1,
			host = p == party.host, ready = p == party.host or party.ready[p] == true,
		})
	end
	return {
		id = party.id, mapId = party.mapId, difficulty = party.difficulty, privacy = party.privacy,
		hostId = party.host.UserId, hostName = party.host.DisplayName,
		members = list, max = MAX, commonHighest = commonHighest(party),
	}
end

-- Everyone in the lobby gets the public list and their own party in full.
local function broadcast()
	local list = {}
	for _, party in pairs(parties) do table.insert(list, summary(party)) end
	table.sort(list, function(a, b) return a.id < b.id end)
	for _, p in ipairs(Players:GetPlayers()) do
		if not ShiftService.Of(p) then
			local mine = memberOf[p]
			stateRemote:FireClient(p, { parties = list, mine = mine and mine.id or nil, max = MAX })
		end
	end
end
Matchmaking.Broadcast = function() if stateRemote then broadcast() end end

local function leave(player)
	local party = memberOf[player]
	if not party then return end
	memberOf[player] = nil
	local i = table.find(party.members, player)
	if i then table.remove(party.members, i) end
	party.ready[player] = nil
	if #party.members == 0 then
		parties[party.id] = nil
	elseif party.host == player then
		-- the longest-waiting member becomes host; ready states reset so nobody starts by surprise
		party.host = party.members[1]
		table.clear(party.ready)
		notify(party.host, "You are now the party host.")
	end
end

local function canPlay(party, mapId)
	local index = MapConfig.IndexOf(mapId)
	return index and index <= commonHighest(party) and ServerStorage.Maps:FindFirstChild(mapId) ~= nil
end

local function isFriendAllowed(party, player)
	if party.privacy ~= "Friends" or player == party.host then return true end
	party.friendCache[player.UserId] = party.friendCache[player.UserId]
		or (select(2, pcall(party.host.IsFriendsWith, party.host, player.UserId)) == true and "yes" or "no")
	return party.friendCache[player.UserId] == "yes"
end

local actions = {}

function actions.create(player, mapId, difficulty, privacy)
	if memberOf[player] then return "Leave your current party first." end
	if type(mapId) ~= "string" or not MapConfig.Maps[mapId] then return "Invalid map." end
	if not DifficultyConfig.Valid(difficulty) then return "Invalid difficulty." end
	if privacy ~= "Public" and privacy ~= "Friends" then return "Invalid privacy." end
	nextId += 1
	local party = { id = nextId, host = player, members = { player }, ready = {}, mapId = mapId,
		difficulty = difficulty, privacy = privacy, friendCache = {}, starting = false }
	if not canPlay(party, mapId) then return "That location is locked for you." end
	parties[party.id] = party
	memberOf[player] = party
end

function actions.join(player, id)
	local party = type(id) == "number" and parties[id]
	if not party then return "That party no longer exists." end
	if memberOf[player] then return memberOf[player] == party and nil or "Leave your current party first." end
	if party.starting then return "That shift is already starting." end
	if #party.members >= MAX then return "That party is full." end
	if not isFriendAllowed(party, player) then return "This party is for the host's friends only." end
	table.insert(party.members, player)
	memberOf[player] = party
	if not canPlay(party, party.mapId) then
		notify(party.host, player.DisplayName .. " hasn't unlocked this map yet: pick an earlier map to play together.")
	end
end

-- the lobby list is not sent to players in a shift; they ask for it when they come back
function actions.refresh() end

function actions.leave(player)
	leave(player)
end

function actions.ready(player, on)
	local party = memberOf[player]
	if not party or party.host == player or type(on) ~= "boolean" then return end
	party.ready[player] = on or nil
end

function actions.set(player, key, value)
	local party = memberOf[player]
	if not party then return end
	if party.host ~= player then return "Only the host can change the shift." end
	if party.starting then return end
	if key == "difficulty" and DifficultyConfig.Valid(value) then
		party.difficulty = value
	elseif key == "privacy" and (value == "Public" or value == "Friends") then
		party.privacy = value
		table.clear(party.friendCache)
	elseif key == "map" and type(value) == "string" and MapConfig.Maps[value] then
		if not canPlay(party, value) then return "That location is locked for someone in your party." end
		party.mapId = value
	else
		return
	end
	table.clear(party.ready) -- settings changed: everybody confirms again
end

function actions.kick(player, userId)
	local party = memberOf[player]
	if not party or party.host ~= player or type(userId) ~= "number" or userId == player.UserId then return end
	local target = Players:GetPlayerByUserId(userId)
	if target and memberOf[target] == party then
		leave(target)
		notify(target, "The host removed you from the party.")
	end
end

function actions.start(player)
	local party = memberOf[player]
	if not party then return end
	if party.host ~= player then return "Only the host can start the shift." end
	if party.starting then return end -- double click / lag: one start only
	for _, p in ipairs(party.members) do
		if not p.Parent then return "A party member left." end
		if p ~= party.host and not party.ready[p] then return p.DisplayName .. " is not ready yet." end
	end
	if #party.members > MAX then return "Too many players." end
	if not canPlay(party, party.mapId) then return "That location is locked for someone in your party." end
	party.starting = true
	local group = table.clone(party.members)
	local ok, err = ShiftService.Start(group, party.mapId, party.difficulty)
	if not ok then
		party.starting = false
		return err
	end
	parties[party.id] = nil
	for _, p in ipairs(group) do memberOf[p] = nil end
end

function Matchmaking.Init(actionRemote, stateRem, notifyFn)
	stateRemote, notify = stateRem, notifyFn
	actionRemote.OnServerEvent:Connect(function(player, action, ...)
		local fn = type(action) == "string" and actions[action]
		if not fn or ShiftService.Of(player) then return end
		local now = os.clock()
		if now - (lastAction[player] or 0) < 0.15 then return end -- spam guard
		lastAction[player] = now
		local err = fn(player, ...)
		if err then notify(player, err) end
		broadcast()
	end)
end

Players.PlayerRemoving:Connect(function(p)
	leave(p)
	lastAction[p] = nil
	task.defer(Matchmaking.Broadcast)
end)


return Matchmaking
