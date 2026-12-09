-- Daily login rewards and timed (play-time) rewards. All amounts are decided by the server from this
-- table; the client only shows them. Balanced against a Medium shift (~$375 / 150 XP).
-- Reward kinds: { Cash = n } · { XP = n } · { Cosmetic = id, Fallback = cash if already owned }
--               · { Crate = poolName } (one free roll, Fallback cash on a duplicate) · several keys combine.
local R = {}

R.DaySeconds = 86400 -- a "day" is a UTC calendar day on the server clock (os.time)

R.Daily = {
	GraceDays = 1, -- days you may skip and keep your streak; miss more and it restarts at day 1
	Cycle = {
		{ Cash = 150 },
		{ XP = 150 },
		{ Cosmetic = "Sweatband", Fallback = 200 },
		{ Cash = 300 },
		{ Crate = "Daily", Fallback = 250 },
		{ Cosmetic = "SparkleAura", Fallback = 400 },
		{ Cosmetic = "CrownOfSuds", Cash = 750, Fallback = 1500 }, -- the big one
	},
}

R.Timed = {
	ResetDaily = true, -- milestones start over every new day; progress survives rejoining the same day
	AfkSeconds = 120, -- standing completely still this long pauses the play clock
	Milestones = {
		{ Minutes = 5, Reward = { Cash = 50 } },
		{ Minutes = 10, Reward = { XP = 75 } },
		{ Minutes = 20, Reward = { Cash = 150 } },
		{ Minutes = 30, Reward = { Crate = "Timed", Fallback = 200 } },
	},
}

-- Free reward crates (shown with odds in the rewards menu).
R.Crates = {
	Daily = { { Item = "CleanCap", Weight = 50 }, { Item = "Mustache", Weight = 30 }, { Item = "SafetyGoggles", Weight = 20 } },
	Timed = { { Item = "SprayTank", Weight = 60 }, { Item = "HeadLamp", Weight = 40 } },
}

-- Day number for a timestamp.
function R.Day(t)
	return math.floor(t / R.DaySeconds)
end

-- What claiming today would do to the streak: returns newStreak, cycleIndex (1..7), or nil if already claimed.
function R.NextClaim(daily, today)
	if daily.LastDay >= today then return nil end
	local gap = today - daily.LastDay
	local streak = (daily.LastDay >= 0 and gap <= 1 + R.Daily.GraceDays) and daily.Streak + 1 or 1
	return streak, (streak - 1) % #R.Daily.Cycle + 1
end

function R.SelfTest()
	local d = { Streak = 0, LastDay = -1 }
	local s, i = R.NextClaim(d, 100)
	assert(s == 1 and i == 1, "first claim is day 1")
	d.Streak, d.LastDay = 1, 100
	assert(R.NextClaim(d, 100) == nil, "no double claim on the same day")
	s, i = R.NextClaim(d, 101)
	assert(s == 2 and i == 2, "next day continues")
	s = R.NextClaim(d, 102)
	assert(s == 2, "one skipped day keeps the streak (grace)")
	s = R.NextClaim(d, 103)
	assert(s == 1, "two skipped days restart")
	d.Streak, d.LastDay = 7, 200
	s, i = R.NextClaim(d, 201)
	assert(s == 8 and i == 1, "after day 7 the cycle starts over")
	d.LastDay = 300
	assert(R.NextClaim(d, 250) == nil, "a clock set back never allows a claim")
	return "Rewards OK"
end

return R
