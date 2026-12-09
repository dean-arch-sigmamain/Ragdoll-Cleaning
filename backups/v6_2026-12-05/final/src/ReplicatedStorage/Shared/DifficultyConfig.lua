-- Difficulty only changes the shift time and the reward multiplier.
-- The 90% cleanliness rule and the mandatory objectives stay the same on every difficulty.
local MapConfig = require(script.Parent.MapConfig)

local D = {}

D.Order = { "Easy", "Medium", "Hard" }
D.Default = "Easy"
D.Levels = {
	Easy = { Name = "EASY", Mult = 1.0, Color = "3DBE6A", Blurb = "More time to clean. Great for beginners." },
	Medium = { Name = "MEDIUM", Mult = 1.5, Color = "FFC72C", Blurb = "Less time, more challenge." },
	Hard = { Name = "HARD", Mult = 2.0, Color = "E5484D", Blurb = "Very little time. For janitors who know the map." },
}

-- Seconds per map and difficulty. Only Messy Bedroom is tuned for now.
D.MapTimes = {
	MessyBedroom = { Easy = 300, Medium = 210, Hard = 150 },
}

function D.Valid(diff)
	return type(diff) == "string" and D.Levels[diff] ~= nil
end

function D.Time(mapId, diff)
	local t = D.MapTimes[mapId]
	if t then return t[diff] end
	-- maps not tuned yet: scale their base time like the bedroom (Easy = base)
	return math.floor(MapConfig.Maps[mapId].Time * ({ Easy = 1, Medium = 0.7, Hard = 0.5 })[diff])
end

return D
