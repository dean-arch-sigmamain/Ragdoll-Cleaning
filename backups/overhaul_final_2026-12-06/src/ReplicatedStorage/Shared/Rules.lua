-- Pure game rules (no Instances) so they can be checked in isolation.
local Rules = {}

-- result: {cleanliness 0-1, objectivesDone bool, finishedInTime bool, timeLeft, timeTotal, playerCount, mapIndex, rewardMult}
-- rewardMult comes from DifficultyConfig on the server (1, 1.5 or 2); clients never send it.
function Rules.IsSuccess(r)
	return r.cleanliness >= 0.9 and r.objectivesDone and r.finishedInTime
end

function Rules.Rewards(r)
	local mult = 1 + 0.5 * (r.mapIndex - 1)
	local cash, xp
	if Rules.IsSuccess(r) then
		cash = 100
		if r.cleanliness >= 0.999 then cash += 50 end
		if r.objectivesDone then cash += 25 end
		if r.playerCount >= 2 then cash += 25 end
		cash += math.floor(50 * math.clamp(r.timeLeft / r.timeTotal, 0, 1))
		xp = 100
	else
		cash = math.floor(100 * r.cleanliness * 0.5) -- partial reward
		xp = math.floor(40 * r.cleanliness)
	end
	-- one rounding rule for every difficulty: nearest whole number
	local dm = r.rewardMult or 1
	return math.floor(cash * mult * dm + 0.5), math.floor(xp * mult * dm + 0.5)
end

function Rules.Rank(cleanliness, success)
	if not success then return "F" end
	if cleanliness >= 0.999 then return "S" end
	if cleanliness >= 0.95 then return "A" end
	return "B"
end

function Rules.XPForLevel(level)
	return 100 * level
end

-- Applies xp to {XP, Level}; returns levels gained.
function Rules.AddXP(data, xp)
	data.XP += xp
	local gained = 0
	while data.XP >= Rules.XPForLevel(data.Level) do
		data.XP -= Rules.XPForLevel(data.Level)
		data.Level += 1
		gained += 1
	end
	return gained
end

-- Highest map index every player in the party can play (lowest common unlock).
function Rules.CommonHighest(highests)
	local m = math.huge
	for _, h in ipairs(highests) do m = math.min(m, h) end
	return m == math.huge and 1 or m
end

-- New highest unlock after a shift on mapIndex. Only a success on the player's frontier map unlocks the next.
function Rules.NextHighest(highest, mapIndex, success, mapCount)
	if success and mapIndex == highest then
		return math.min(highest + 1, mapCount)
	end
	return highest
end

-- Self-check; run Rules.SelfTest() from the command bar.
function Rules.SelfTest()
	local base = { cleanliness = 0.95, objectivesDone = true, finishedInTime = true, timeLeft = 0, timeTotal = 300, playerCount = 1, mapIndex = 1 }
	assert(Rules.IsSuccess(base))
	assert(not Rules.IsSuccess(setmetatable({ cleanliness = 0.89 }, { __index = base })))
	assert(not Rules.IsSuccess(setmetatable({ objectivesDone = false }, { __index = base })))
	assert(not Rules.IsSuccess(setmetatable({ finishedInTime = false }, { __index = base })))
	assert(Rules.NextHighest(1, 1, true, 5) == 2)
	assert(Rules.NextHighest(2, 1, true, 5) == 2, "replay must not change progression")
	assert(Rules.NextHighest(1, 1, false, 5) == 1, "fail must not unlock")
	assert(Rules.NextHighest(5, 5, true, 5) == 5)
	assert(Rules.CommonHighest({ 3, 1 }) == 1)
	local c = Rules.Rewards(setmetatable({ cleanliness = 1, playerCount = 2, timeLeft = 300 }, { __index = base }))
	assert(c == 250, "full success reward " .. c)
	local cm, xm = Rules.Rewards(setmetatable({ cleanliness = 1, playerCount = 2, timeLeft = 300, rewardMult = 1.5 }, { __index = base }))
	assert(cm == 375 and xm == 150, "medium x1.5 " .. cm .. "/" .. xm)
	local ch, xh = Rules.Rewards(setmetatable({ cleanliness = 1, playerCount = 2, timeLeft = 300, rewardMult = 2 }, { __index = base }))
	assert(ch == 500 and xh == 200, "hard x2")
	assert(not Rules.IsSuccess(setmetatable({ cleanliness = 0.89, rewardMult = 2 }, { __index = base })), "90% rule on every difficulty")
	local d = { XP = 0, Level = 1 }
	assert(Rules.AddXP(d, 250) == 1 and d.Level == 2 and d.XP == 150)
	return "Rules OK"
end

return Rules
