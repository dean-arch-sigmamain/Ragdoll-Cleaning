-- Every Robux item in one place. Ids are 0 until the owner creates the pass/product in the
-- Creator Dashboard (Monetization > Passes / Developer Products) and pastes the real id here.
-- Icon = image made by tools/blender_icons2d.py (PNG in assets/icons, also use it as the pass/product icon on the dashboard).
-- Id 0 = not configured: the shop shows it as "Coming soon" and the server refuses to prompt it.
-- Nothing here may affect cleaning, the timer or map unlocks (no pay-to-win, no progression skips).
local M = {}

M.GamePasses = {
	VIP = { Id = 0, Icon = "rbxassetid://86503217222376", Name = "VIP Janitor", Perk = "VIP name tag + gold chat colour" },
	CosmeticSlots = { Id = 0, Icon = "rbxassetid://130424796300438", Name = "Extra Cosmetic Slots", Perk = "+3 saved outfit slots" },
	ExclusivePack = { Id = 0, Icon = "rbxassetid://127129345418554", Name = "Exclusive Janitor Pack", Perk = "Unlocks the Exclusive Pack outfits" },
	ExtraEmotes = { Id = 0, Icon = "rbxassetid://140036571011475", Name = "Extra Emotes", Perk = "Unlocks the Extra Emotes" },
}

M.Products = {
	CashSmall = { Id = 0, Icon = "rbxassetid://140034198980953", Name = "Pile of Cash", Type = "Cash", Amount = 500 },
	CashLarge = { Id = 0, Icon = "rbxassetid://135317061483297", Name = "Bag of Cash", Type = "Cash", Amount = 1500 },
	XPBoost = { Id = 0, Icon = "rbxassetid://104767989335283", Name = "XP Boost 30 min", Type = "XPBoost", Minutes = 30 }, -- x2 XP only; unlocks still need 90%
	StyleBundle = { Id = 0, Icon = "rbxassetid://116611867108361", Name = "Style Bundle", Type = "Bundle", Items = { "BubbleTrail", "NeonBucket", "GoldenMop" } },
	ExtraTime = { Id = 0, Icon = "rbxassetid://99733304655703", Name = "Extra Time", Type = "ExtraTime", Seconds = 60 }, -- adds time to the whole shift (everyone)
	ClearCrate = { Id = 0, Icon = "rbxassetid://83077391358589", Name = "Clear Crate", Type = "Crate", DuplicateCash = 150,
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

function M.ProductById(id)
	for key, p in pairs(M.Products) do
		if p.Id ~= 0 and p.Id == id then return key, p end
	end
end

return M
