-- Every Robux item in one place. Ids are 0 until the owner creates the pass/product in the
-- Creator Dashboard (Monetization > Passes / Developer Products) and pastes the real id here.
-- Id 0 = not configured: the shop shows it as "Coming soon" and the server refuses to prompt it.
-- Nothing here may affect cleaning, the timer or map unlocks (no pay-to-win, no progression skips).
local M = {}

M.GamePasses = {
	VIP = { Id = 0, Name = "VIP Janitor", Perk = "VIP name tag + gold chat colour" },
	CosmeticSlots = { Id = 0, Name = "Extra Cosmetic Slots", Perk = "+3 saved outfit slots" },
	ExclusivePack = { Id = 0, Name = "Exclusive Janitor Pack", Perk = "Unlocks the Exclusive Pack outfits" },
	ExtraEmotes = { Id = 0, Name = "Extra Emotes", Perk = "Unlocks the Extra Emotes" },
}

M.Products = {
	CashSmall = { Id = 0, Name = "Pile of Cash", Type = "Cash", Amount = 500 },
	CashLarge = { Id = 0, Name = "Bag of Cash", Type = "Cash", Amount = 1500 },
	XPBoost = { Id = 0, Name = "XP Boost 30 min", Type = "XPBoost", Minutes = 30 }, -- x2 XP only; unlocks still need 90%
	StyleBundle = { Id = 0, Name = "Style Bundle", Type = "Bundle", Items = { "BubbleTrail", "NeonBucket", "GoldenMop" } },
	ExtraTime = { Id = 0, Name = "Extra Time", Type = "ExtraTime", Seconds = 60 }, -- adds time to the whole shift (everyone)
	ClearCrate = { Id = 0, Name = "Clear Crate", Type = "Crate", DuplicateCash = 150,
		-- shown to players before buying
		Pool = { { Item = "RubberDuckHat", Weight = 40 }, { Item = "SqueegeePack", Weight = 35 }, { Item = "BubbleTrail", Weight = 20 }, { Item = "GoldenMop", Weight = 5 } } },
}

M.XPBoostMultiplier = 2

-- Extra shift time bought with in-game cash. Extends the shared timer for the whole party.
-- MaxPerShift counts cash and Robux purchases together.
M.ExtraTime = { Seconds = 60, Cash = 150, MaxPerShift = 3 }

-- Cosmetics. Price: Free (optionally from a level), Cash (in-game $), Pass (owned via a game pass),
-- or Product (only from a Robux bundle/crate).
M.Categories = { "Janitor Cosmetics", "Outfits", "Accessories", "Emotes", "Gamepasses", "Currency" }
M.Cosmetics = {
	ClassicNoob = { Name = "Classic Noob", Category = "Janitor Cosmetics", Free = true },
	GoldenMop = { Name = "Golden Mop", Category = "Janitor Cosmetics", Cash = 500 },
	BubbleTrail = { Name = "Bubble Trail", Category = "Janitor Cosmetics", Product = "StyleBundle" },
	HazmatSuit = { Name = "Hazmat Suit", Category = "Outfits", Cash = 1200 },
	TuxedoJanitor = { Name = "Tuxedo Janitor", Category = "Outfits", Pass = "ExclusivePack" },
	RubberDuckHat = { Name = "Rubber Duck Hat", Category = "Accessories", Free = true, Level = 5 },
	SqueegeePack = { Name = "Squeegee Pack", Category = "Accessories", Cash = 800 },
	NeonBucket = { Name = "Neon Bucket", Category = "Accessories", Cash = 950 },
	MopDance = { Name = "Mop Dance", Category = "Emotes", Cash = 600 },
	MopFloss = { Name = "Mop Floss", Category = "Emotes", Pass = "ExtraEmotes" },
}

function M.ProductById(id)
	for key, p in pairs(M.Products) do
		if p.Id ~= 0 and p.Id == id then return key, p end
	end
end

return M
