-- Functional tool upgrades, bought with cash in the shop (UPGRADES tab). Every tier also needs a
-- player level, so cash bought with Robux can never jump the curve (no pay-to-win).
-- The server reads the level from the player attribute "Up<Tool>" (set by Main from saved data).
local U = {}

U.Order = { "Mop", "Bag", "Grab" }
U.Tools = {
	Mop = { Name = "Turbo Mop", Icon = "🧹", Stat = "Cleaning speed", Unit = "%", Values = { 100, 120, 140, 165 } },
	Bag = { Name = "Big Bag", Icon = "🗑️", Stat = "Bag capacity", Unit = "", Values = { 6, 8, 10, 12 } },
	Grab = { Name = "Power Glove", Icon = "✋", Stat = "Throw power & reach", Unit = "%", Values = { 100, 110, 120, 130 } },
}
U.Max = 3
U.Cost = { 350, 1000, 2500 } -- cash for tier 1, 2, 3
U.NeedLevel = { 2, 4, 7 } -- player level for tier 1, 2, 3

function U.Get(player, id)
	return math.clamp(player:GetAttribute("Up" .. id) or 0, 0, U.Max)
end

-- current stat value (Mop/Grab in %, Bag in items)
function U.Value(player, id)
	return U.Tools[id].Values[U.Get(player, id) + 1]
end

-- why a purchase of the next tier is refused, or nil when it is allowed
function U.Refusal(id, tier, level, cash)
	if not U.Tools[id] then return "Unknown upgrade." end
	if tier > U.Max then return "Already maxed out." end
	if level < U.NeedLevel[tier] then return ("Reach level %d first."):format(U.NeedLevel[tier]) end
	if cash < U.Cost[tier] then return "Not enough cash." end
	return nil
end

function U.SelfTest()
	assert(U.Refusal("Mop", 1, 2, 350) == nil)
	assert(U.Refusal("Mop", 1, 1, 9999) ~= nil, "level gate")
	assert(U.Refusal("Mop", 2, 9, 999) ~= nil, "cash gate")
	assert(U.Refusal("Mop", 4, 99, 1e9) ~= nil, "max")
	assert(U.Refusal("Nope", 1, 99, 1e9) ~= nil)
	for _, id in ipairs(U.Order) do assert(#U.Tools[id].Values == U.Max + 1) end
	return "Upgrades OK"
end

return U
