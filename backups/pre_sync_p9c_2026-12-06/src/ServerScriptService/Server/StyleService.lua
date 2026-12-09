-- Style points: flashy cleaning earns a small cash bonus at the end of a shift.
-- Only the server awards them, from outcomes it saw itself: a stain wiped by a belly slide, trash that
-- landed in the dumpster from far away, quick cleaning combos. Clients only get a popup to show.
-- Style never touches cleanliness, objectives or unlocks (Rules stays the only judge of success).
local StyleService = {}

StyleService.CAP = 150 -- most style cash one janitor can earn in one shift
local COMBO_GAP = 4 -- seconds between cleans that keep a combo going
local remote
local combo = {} -- [player] = { n, t }

function StyleService.Init(r)
	remote = r
end

function StyleService.Award(shift, player, label, points)
	if not shift or shift.ended or not player or not shift.players[player] then return end
	shift.style = shift.style or {}
	local have = shift.style[player] or 0
	local add = math.min(points, StyleService.CAP - have)
	if add <= 0 then return end
	shift.style[player] = have + add
	if remote then remote:FireClient(player, label, add) end
end

-- Every stain or bag of trash cleaned: three or more within COMBO_GAP of each other make a combo.
function StyleService.Cleaned(shift, player, now)
	if not player then return end
	now = now or os.clock()
	local c = combo[player]
	if c and now - c.t <= COMBO_GAP then c.n += 1 else c = { n = 1 } combo[player] = c end
	c.t = now
	if c.n >= 3 then StyleService.Award(shift, player, "COMBO x" .. c.n, 5 * math.min(c.n - 2, 4)) end
end

-- Trash that went in from far away. Distance is measured flat, from where it left the hand.
function StyleService.Shot(shift, player, distance)
	if distance >= 30 then
		StyleService.Award(shift, player, "LONG SHOT!", 30)
	elseif distance >= 16 then
		StyleService.Award(shift, player, "TRICK SHOT!", 15)
	end
end

function StyleService.Points(shift, player)
	return shift.style and shift.style[player] or 0
end

game:GetService("Players").PlayerRemoving:Connect(function(p)
	combo[p] = nil
end)

-- Self-check from the command bar: require(...StyleService).SelfTest()
function StyleService.SelfTest()
	local p = {}
	local s = { players = { [p] = true } }
	StyleService.Cleaned(s, p, 0)
	StyleService.Cleaned(s, p, 1)
	assert(StyleService.Points(s, p) == 0, "two cleans are not a combo")
	StyleService.Cleaned(s, p, 2)
	assert(StyleService.Points(s, p) == 5, "third clean starts the combo")
	StyleService.Cleaned(s, p, 10)
	assert(StyleService.Points(s, p) == 5, "a gap ends the combo")
	StyleService.Shot(s, p, 10)
	assert(StyleService.Points(s, p) == 5, "short throws give nothing")
	for _ = 1, 10 do StyleService.Shot(s, p, 40) end
	assert(StyleService.Points(s, p) == StyleService.CAP, "capped per shift")
	s.ended = true
	local before = StyleService.Points(s, p)
	StyleService.Shot({ players = {}, style = {} }, p, 40)
	assert(StyleService.Points(s, p) == before)
	combo[p] = nil
	return "Style OK"
end

return StyleService
