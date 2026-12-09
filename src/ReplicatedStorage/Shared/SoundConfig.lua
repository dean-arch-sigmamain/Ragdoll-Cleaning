-- Every sound in one place. All ids are Creator Store audio from Roblox's licensed libraries
-- (Roblox, Pro Sound Effects, APM Music) or sounds that ship with the Roblox client, so they are
-- free to use in any experience. Group: SFX | UI | Music (SoundService.Master.<Group>).
-- Gap = minimum seconds between two plays on the same object, so sounds never pile up.
-- MaxDist = how far away a 3D sound can still be heard (studs).
return {
	-- ragdoll / slipping
	Oof = { Id = "rbxassetid://79348298352567", Volume = 0.55, Group = "SFX", Gap = 1, MaxDist = 70 }, -- Roblox "Official OOF Sound Effect"
	Slip = { Id = "rbxassetid://9119197913", Volume = 0.35, Group = "SFX", Gap = 1, MaxDist = 70 }, -- PSE Slide Whistle 2
	Dive = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.5, Group = "SFX", Gap = 0.5, MaxDist = 60, Speed = 0.8 }, -- Roblox built-in, lower pitch
	FurnitureBump = { Id = "rbxassetid://9113524447", Volume = 0.35, Group = "SFX", Gap = 0.6, MaxDist = 50 }, -- PSE Body Impact 3

	-- cleaning rewards
	StainDing = { Id = "rbxassetid://9125485591", Volume = 0.6, Group = "SFX", Gap = 0.15, MaxDist = 90, Speed = 1 }, -- PSE Desk Bell single ding
	FurniturePlaced = { Id = "rbxassetid://9125485659", Volume = 0.55, Group = "SFX", Gap = 0.15, MaxDist = 90, Speed = 1.26 }, -- same bell family, higher
	Combo = { Id = "rbxassetid://9125485659", Volume = 0.3, Group = "UI", Gap = 0.08 }, -- same bell family, pitch rises with the combo
	ObjectiveDone = { Id = "rbxassetid://9125485591", Volume = 0.5, Group = "UI", Speed = 1.5 }, -- desk bell, higher
	BagEmptied = { Id = "rbxassetid://9113721413", Volume = 0.45, Group = "SFX", Gap = 0.3, MaxDist = 50 }, -- PSE Cardboard Carton

	-- trash
	Pickup = { Id = "rbxassetid://9113578867", Volume = 0.45, Group = "SFX", Gap = 0.2, MaxDist = 45, Length = 0.5 }, -- PSE Box Slide quick grab
	Throw = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.6, Group = "SFX", Gap = 0.2, MaxDist = 60 }, -- Roblox built-in
	Impact = { Id = "rbxassetid://9117433646", Volume = 0.45, Group = "SFX", Gap = 0.25, MaxDist = 60, Length = 0.8 }, -- PSE Plastic Bottle Drop 9

	-- shift
	ShiftSuccess = { Id = "rbxassetid://1839917603", Volume = 0.5, Group = "Music" }, -- APM "Half a Fruitcake" sting
	ShiftFail = { Id = "rbxassetid://9045129322", Volume = 0.5, Group = "Music" }, -- APM "It's All A Big Joke" tag
	LobbyMusic = { Id = "rbxassetid://9045803411", Volume = 0.25, Group = "Music", Looped = true }, -- APM "High Five Happy (c)", 112 s

	-- UI
	HoverClick = { Id = "rbxassetid://9119717523", Volume = 0.12, Group = "UI", Gap = 0.04 }, -- PSE Switch Click Toggle Button 2
	PressClick = { Id = "rbxassetid://9119717523", Volume = 0.3, Group = "UI", Gap = 0.04, Speed = 0.72 }, -- same switch, deeper
	MenuOpen = { Id = "rbxassetid://9125409840", Volume = 0.22, Group = "UI", Length = 0.45, Speed = 1.15 }, -- PSE Bubbles Small (sink drain), short soapy burst
	Pop = { Id = "rbxassetid://9117848646", Volume = 0.18, Group = "UI", Gap = 0.1, Length = 0.18 }, -- PSE Pops Mouth Popping 5, first pop only
	Purchase = { Id = "rbxassetid://9113728049", Volume = 0.35, Group = "UI", Gap = 0.5 }, -- PSE Cash Register 2
	Reward = { Id = "rbxassetid://9125485659", Volume = 0.45, Group = "UI", Speed = 1.12 }, -- desk bell family (rank medal, claimed rewards)
	MenuClose = { Id = "rbxassetid://9119717523", Volume = 0.3, Group = "UI", Speed = 0.9 },
}
