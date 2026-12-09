-- Daily login rewards and timed play-time rewards. Server clock only (os.time): a player changing their
-- device clock changes nothing. Play time is counted here, not reported by the client, and pauses when
-- the janitor stands perfectly still for a while (AFK). Every claim is saved straight away so leaving and
-- rejoining can't claim the same reward twice.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.RewardConfig)
local Cosmetics = require(ReplicatedStorage.Shared.CosmeticsConfig)
local Rules = require(ReplicatedStorage.Shared.Rules)
local DataService = require(script.Parent.DataService)

local RewardService = {}
local pushProfile, notify, onNewCosmetic = function() end, function() end, function() end
local last = {}
local afk = {} -- [player] = { pos, still = seconds standing still }

local function today()
	return Config.Day(os.time())
end

-- Daily/timed state for the client (also used by pushProfile).
function RewardService.State(player)
	local d = DataService.Get(player)
	if not d then return nil end
	local now = os.time()
	local streak, index = Config.NextClaim(d.Daily, today())
	return {
		Streak = d.Daily.Streak,
		CanClaim = streak ~= nil,
		NextIndex = index or ((d.Daily.Streak) % #Config.Daily.Cycle + 1),
		NextIn = (today() + 1) * Config.DaySeconds - now, -- seconds until the next server day
		TimedSeconds = d.Timed.Seconds,
		TimedClaimed = d.Timed.Claimed,
		Counting = not (afk[player] and afk[player].still >= Config.Timed.AfkSeconds),
	}
end

local function roll(pool)
	local total = 0
	for _, e in ipairs(pool) do total += e.Weight end
	local r = Random.new():NextNumber(0, total)
	for _, e in ipairs(pool) do
		r -= e.Weight
		if r <= 0 then return e.Item end
	end
	return pool[#pool].Item
end

-- Applies one reward table; returns a short text for the toast.
local function grant(player, d, reward)
	local parts = {}
	local item = reward.Cosmetic or (reward.Crate and roll(Config.Crates[reward.Crate]))
	if item then
		if d.Owned[item] then
			d.Cash += reward.Fallback or 0
			table.insert(parts, ("%s (owned: +$%d)"):format(Cosmetics.Items[item].Name, reward.Fallback or 0))
		else
			d.Owned[item] = true
			table.insert(parts, Cosmetics.Items[item].Name .. "!")
			onNewCosmetic(player, item)
		end
	end
	if reward.Cash then
		d.Cash += reward.Cash
		table.insert(parts, "+$" .. reward.Cash)
	end
	if reward.XP then
		Rules.AddXP(d, reward.XP)
		table.insert(parts, ("+%d XP"):format(reward.XP))
	end
	return table.concat(parts, " · ")
end

local function claimDaily(player, d)
	local streak, index = Config.NextClaim(d.Daily, today())
	if not streak then return notify(player, "Today's reward is already claimed. Come back tomorrow!") end
	d.Daily.Streak, d.Daily.LastDay = streak, today()
	local text = grant(player, d, Config.Daily.Cycle[index])
	notify(player, ("Day %d reward: %s"):format(index, text))
	return true
end

local function claimTimed(player, d)
	local nextIdx = d.Timed.Claimed + 1
	local m = Config.Timed.Milestones[nextIdx]
	if not m then return notify(player, "All play-time rewards claimed today!") end
	if d.Timed.Seconds < m.Minutes * 60 then return notify(player, "Not ready yet: keep playing!") end
	d.Timed.Claimed = nextIdx
	notify(player, ("%d-minute reward: %s"):format(m.Minutes, grant(player, d, m.Reward)))
	return true
end

function RewardService.Init(remote, push, note, newCosmetic)
	pushProfile, notify, onNewCosmetic = push, note, newCosmetic
	remote.OnServerEvent:Connect(function(player, action)
		local d = DataService.Get(player)
		local now = os.clock()
		if not d or now - (last[player] or 0) < 1 then return end
		last[player] = now
		if not DataService.CanSave(player) then
			return notify(player, "Rewards are paused: your data couldn't be loaded. Rejoin to try again.")
		end
		local ok
		if action == "daily" then ok = claimDaily(player, d)
		elseif action == "timed" then ok = claimTimed(player, d) end
		if ok then
			pushProfile(player)
			task.spawn(DataService.Save, player) -- claimed state reaches the DataStore right away
		end
	end)
	-- play clock: every 5 s, for everyone who isn't standing perfectly still
	task.spawn(function()
		while true do
			task.wait(5)
			local day = today()
			for _, player in ipairs(Players:GetPlayers()) do
				local d = DataService.Get(player)
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if d and root then
					if Config.Timed.ResetDaily and d.Timed.Day ~= day then
						d.Timed.Day, d.Timed.Seconds, d.Timed.Claimed = day, 0, 0
					end
					local a = afk[player] or { pos = root.Position, still = 0 }
					afk[player] = a
					if (root.Position - a.pos).Magnitude < 0.5 then a.still += 5 else a.still = 0 end
					a.pos = root.Position
					if a.still < Config.Timed.AfkSeconds then d.Timed.Seconds += 5 end
				end
			end
		end
	end)
end

Players.PlayerRemoving:Connect(function(p)
	last[p], afk[p] = nil, nil
end)

return RewardService
