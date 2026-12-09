-- Map order, timers and objectives. Order is the unlock order; index 1 is unlocked by default.
local MapConfig = {}

MapConfig.RequiredCleanliness = 0.9

MapConfig.Order = { "MessyBedroom", "TrashedDiner", "HauntedMansion", "MuddyGarage", "ChaoticWaterpark" }

-- Spawned = how much mess the server scatters; Objectives = mandatory amounts.
-- Furniture counts come from the map model itself.
MapConfig.Maps = {
	MessyBedroom = {
		Name = "Messy Bedroom", Difficulty = "Easy", Time = 300,
		Spawned = { Trash = 22, Stains = 11 },
		Objectives = { Trash = 20, Stains = 10, Furniture = 3 },
	},
	TrashedDiner = {
		Name = "Trashed Diner", Difficulty = "Medium", Time = 420,
		Spawned = { Trash = 32, Stains = 18 },
		TrashSet = "FoodTrash", -- ServerStorage.Props.FoodTrash (burgers, fries, cups...) mixed with the normal trash
		StainColors = { -- grease, ketchup, mustard, spilled cola
			Color3.fromRGB(176, 140, 52), Color3.fromRGB(190, 32, 32), Color3.fromRGB(222, 182, 24), Color3.fromRGB(72, 40, 22),
		},
		Objectives = { Trash = 30, Stains = 16, Furniture = 5 },
	},
	HauntedMansion = {
		Name = "Haunted Mansion", Difficulty = "Medium-Hard", Time = 540,
		Spawned = { Trash = 40, Stains = 24 },
		TrashSet = "SpookyTrash", -- pumpkins, candles, old books, bones
		StainColors = { -- ectoplasm, purple goo, candle wax, dust
			Color3.fromRGB(96, 226, 120), Color3.fromRGB(140, 70, 190), Color3.fromRGB(236, 226, 190), Color3.fromRGB(120, 112, 104),
		},
		Objectives = { Trash = 36, Stains = 22, Furniture = 6 },
	},
	MuddyGarage = {
		Name = "Muddy Garage", Difficulty = "Hard", Time = 600,
		Spawned = { Trash = 44, Stains = 30 },
		TrashSet = "GarageTrash", -- oil cans, wrenches, rags, cans
		StainColors = { -- mud, motor oil, antifreeze, rust
			Color3.fromRGB(110, 78, 48), Color3.fromRGB(34, 34, 40), Color3.fromRGB(90, 220, 80), Color3.fromRGB(170, 90, 40),
		},
		Objectives = { Trash = 40, Stains = 27, Furniture = 6 },
	},
	ChaoticWaterpark = {
		Name = "Chaotic Waterpark", Difficulty = "Very Hard", Time = 720,
		Spawned = { Trash = 55, Stains = 34 },
		Objectives = { Trash = 50, Stains = 30, Furniture = 7 },
	},
}

function MapConfig.IndexOf(mapId)
	return table.find(MapConfig.Order, mapId)
end

return MapConfig
