-- Every Robux item in one place. Ids are 0 until the owner creates the pass/product in the
-- Creator Dashboard (Monetization > Passes / Developer Products) and pastes the real id here.
-- Icon = image made by tools/icons_svg/make_icons.js (PNG in assets/icons/v4, also use it as the pass/product icon on the dashboard).
-- Id 0 = not configured: the shop shows it as "Coming soon" and the server refuses to prompt it.
-- Nothing here may affect cleaning, the timer or map unlocks (no pay-to-win, no progression skips).
local M = {}

-- Perk = one line on the pass card; Benefits = the full list (shop details). Every benefit is cosmetic
-- or convenience and is granted by the server (MonetizationService / CosmeticsService).
M.GamePasses = {
	VIP = { Id = 0, Icon = "rbxassetid://114454118347366", Name = "VIP Janitor", Perk = "Gold VIP tag over your head + gold [VIP] chat tag",
		Benefits = { "Gold VIP tag above your janitor", "Gold [VIP] tag in front of your chat messages" } },
	CosmeticSlots = { Id = 0, Icon = "rbxassetid://77093756343866", Name = "Extra Cosmetic Slots", Perk = "Save 4 outfits instead of 1 and swap in one tap",
		Benefits = { "4 saved outfit slots in the Style Room (free: 1)", "Wear a whole saved look with one tap" } },
	ExclusivePack = { Id = 0, Icon = "rbxassetid://84369779055836", Name = "Exclusive Janitor Pack", Perk = "Tuxedo Janitor outfit + Top Hat + Royal Mop skin",
		Benefits = { "Tuxedo Janitor outfit (Epic)", "Top Hat (Epic)", "Royal Mop skin (Epic)" } },
	ExtraEmotes = { Id = 0, Icon = "rbxassetid://105123262020973", Name = "Extra Emotes", Perk = "3 extra emotes: Mop Twirl, Noodle Dance, Victory Flex",
		Benefits = { "Mop Twirl, Noodle Dance and Victory Flex emotes", "Everyone keeps the free Wave emote" } },
}

-- Saved outfit slots in the Style Room (CosmeticSlots pass raises the limit).
M.OutfitSlots = { Free = 1, Pass = 4 }

-- Emotes (EMOTES button in the lobby). Played by Wobble.client.lua on every client, so all players
-- see them; the server checks ownership. Order = button order.
M.Emotes = {
	{ Key = "Wave", Name = "Wave", Icon = "👋", Seconds = 2.2 },
	{ Key = "MopTwirl", Name = "Mop Twirl", Icon = "🌀", Seconds = 2.4, Pass = "ExtraEmotes" },
	{ Key = "NoodleDance", Name = "Noodle Dance", Icon = "🍜", Seconds = 3, Pass = "ExtraEmotes" },
	{ Key = "VictoryFlex", Name = "Victory Flex", Icon = "💪", Seconds = 2.4, Pass = "ExtraEmotes" },
}
function M.Emote(key)
	for _, e in ipairs(M.Emotes) do
		if e.Key == key then return e end
	end
end

M.Products = {
	CashSmall = { Id = 0, Icon = "rbxassetid://96484436741905", Name = "Pile of Cash", Type = "Cash", Amount = 500 },
	CashLarge = { Id = 0, Icon = "rbxassetid://93239130630806", Name = "Bag of Cash", Type = "Cash", Amount = 1500 },
	XPBoost = { Id = 0, Icon = "rbxassetid://131010178757976", Name = "XP Boost 30 min", Type = "XPBoost", Minutes = 30 }, -- x2 XP only; unlocks still need 90%
	StyleBundle = { Id = 0, Icon = "rbxassetid://130649832640952", Name = "Style Bundle", Type = "Bundle", Items = { "BubbleTrail", "NeonBucket", "GoldenMop" } },
	ExtraTime = { Id = 0, Icon = "rbxassetid://82213958229689", Name = "Extra Time", Type = "ExtraTime", Seconds = 60 }, -- adds time to the whole shift (everyone)
	ClearCrate = { Id = 0, Icon = "rbxassetid://125421798949014", Name = "Clear Crate", Type = "Crate", DuplicateCash = 150,
		-- shown to players before buying
		Pool = { { Item = "RubberDuckHat", Weight = 40 }, { Item = "SqueegeePack", Weight = 35 }, { Item = "BubbleTrail", Weight = 20 }, { Item = "GoldenMop", Weight = 5 } } },
}

M.XPBoostMultiplier = 2

-- Extra shift time bought with in-game cash. Extends the shared timer for the whole party.
-- MaxPerShift counts cash and Robux purchases together.
M.ExtraTime = { Seconds = 60, Cash = 150, MaxPerShift = 3 }

-- Cosmetics live in CosmeticsConfig (slots, rarity, looks, how to unlock). Shop tabs:
M.Categories = { "Janitor Cosmetics", "Outfits", "Accessories", "Gamepasses", "Currency" }
M.Cosmetics = require(script.Parent.CosmeticsConfig).Items

-- Only things a player can really get are shown anywhere (no "coming soon" teasers).
function M.OnSale(kind, key)
	local e = (kind == "Pass" and M.GamePasses or M.Products)[key]
	return e ~= nil and e.Id ~= 0
end
function M.Obtainable(item)
	if item.Pass then return M.OnSale("Pass", item.Pass) end
	if item.Product then return M.OnSale("Product", item.Product) end
	return true
end

function M.ProductById(id)
	for key, p in pairs(M.Products) do
		if p.Id ~= 0 and p.Id == id then return key, p end
	end
end

return M
