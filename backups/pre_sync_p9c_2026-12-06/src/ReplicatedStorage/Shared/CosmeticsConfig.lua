-- Every cosmetic in one table. Add a cosmetic by adding an entry: no other code changes needed.
-- Slot: where it goes (one item per slot). Rarity: see Rarities. How it is unlocked (one of):
--   Free (+ optional Level), Cash (in-game $), Pass (game pass key), Product (Robux bundle/crate key),
--   Daily (daily reward day), Timed (timed reward), Event (special event, not obtainable yet).
-- Look: what gets built on the janitor. Parts are welded to a body part and never collide, so they
-- cannot change ragdoll physics or block the tools.
--   Parts = { { On = "Head"|"Torso", Shape = "Block"|"Ball"|"Cylinder", Size, At (CFrame from the
--             body part centre), Color, Material?, Transparency? } }
--   Colors = { Torso, Arms, Legs, Belt } (outfits recolour the body)
--   Particles = { Color, Rate, Texture? } (effects)
--   Mop = Color (mop head + stick tint, applied to the Mop tool)
local C = {}

C.Slots = { "Outfit", "Hat", "Head", "Face", "Back", "Effect", "Mop" }
C.SlotNames = { Outfit = "Outfits", Hat = "Hats", Head = "Head", Face = "Face", Back = "Back", Effect = "Effects", Mop = "Mop skins" }

-- Emoji per slot for menus (Roblox renders these in Fredoka/Gotham text).
C.Icons = { Outfit = "👕", Hat = "🎩", Head = "🎧", Face = "👓", Back = "🎒", Effect = "✨", Mop = "🧹" }

C.Rarities = {
	Common = { Order = 1, Color = Color3.fromHex("A5AEBF") },
	Uncommon = { Order = 2, Color = Color3.fromHex("3DBE6A") },
	Rare = { Order = 3, Color = Color3.fromHex("3E9BE5") },
	Epic = { Order = 4, Color = Color3.fromHex("9B5DE5") },
	Legendary = { Order = 5, Color = Color3.fromHex("FFC72C") },
	Mythic = { Order = 6, Color = Color3.fromHex("FF5C8A") },
}

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local hex = Color3.fromHex
local HEAD_TOP = 0.6 -- the janitor head is a 1.2 stud cube

C.Items = {
	-- Outfits ---------------------------------------------------------------
	ClassicNoob = { Name = "Classic Janitor", Slot = "Outfit", Rarity = "Common", Free = true,
		Look = {} },
	HazmatSuit = { Name = "Hazmat Suit", Slot = "Outfit", Rarity = "Rare", Cash = 1200,
		Look = { Colors = { Torso = hex("E8D33A"), Arms = hex("E8D33A"), Legs = hex("E8D33A"), Belt = hex("2B2B2B") },
			Parts = { { On = "Head", Shape = "Block", Size = V(1.05, 0.55, 0.1), At = CF(0, 0.05, -0.62), Color = hex("8FD3FF"), Material = "Glass", Transparency = 0.3 } } } },
	TuxedoJanitor = { Name = "Tuxedo Janitor", Slot = "Outfit", Rarity = "Epic", Pass = "ExclusivePack",
		Look = { Colors = { Torso = hex("1B1B22"), Arms = hex("1B1B22"), Legs = hex("1B1B22"), Belt = hex("FFFFFF") },
			Parts = { { On = "Torso", Shape = "Block", Size = V(0.5, 0.25, 0.1), At = CF(0, 0.78, -0.58), Color = hex("E5484D") } } } },
	GoldenUniform = { Name = "Golden Uniform", Slot = "Outfit", Rarity = "Legendary", Cash = 6000,
		Look = { Colors = { Torso = hex("F2B705"), Arms = hex("FFC72C"), Legs = hex("C98F00"), Belt = hex("FFFFFF") } } },

	-- Hats -------------------------------------------------------------------
	CleanCap = { Name = "Clean Cap", Slot = "Hat", Rarity = "Common", Cash = 250,
		Look = { Parts = {
			{ On = "Head", Shape = "Block", Size = V(1.26, 0.35, 1.26), At = CF(0, HEAD_TOP + 0.12, 0), Color = hex("3E7CB1") },
			{ On = "Head", Shape = "Block", Size = V(1.1, 0.08, 0.6), At = CF(0, HEAD_TOP - 0.02, -0.85), Color = hex("2C5A85") } } } },
	RubberDuckHat = { Name = "Rubber Duck Hat", Slot = "Hat", Rarity = "Uncommon", Free = true, Level = 5,
		Look = { Parts = {
			{ On = "Head", Shape = "Ball", Size = V(0.95, 0.75, 1.05), At = CF(0, HEAD_TOP + 0.35, 0.05), Color = hex("FFD23F") },
			{ On = "Head", Shape = "Ball", Size = V(0.55, 0.55, 0.55), At = CF(0, HEAD_TOP + 0.85, -0.25), Color = hex("FFD23F") },
			{ On = "Head", Shape = "Block", Size = V(0.3, 0.1, 0.3), At = CF(0, HEAD_TOP + 0.8, -0.6), Color = hex("FF7A1A") } } } },
	NeonBucket = { Name = "Neon Bucket", Slot = "Hat", Rarity = "Epic", Cash = 950,
		Look = { Parts = {
			{ On = "Head", Shape = "Cylinder", Size = V(0.9, 1.35, 1.35), At = CF(0, HEAD_TOP + 0.3, 0) * A(0, 0, math.rad(90)), Color = hex("3DFFB0"), Material = "Neon" },
			{ On = "Head", Shape = "Block", Size = V(1.5, 0.08, 0.08), At = CF(0, HEAD_TOP + 0.85, 0), Color = hex("D9DEE7") } } } },
	TopHat = { Name = "Top Hat", Slot = "Hat", Rarity = "Epic", Pass = "ExclusivePack",
		Look = { Parts = {
			{ On = "Head", Shape = "Cylinder", Size = V(0.1, 1.5, 1.5), At = CF(0, HEAD_TOP + 0.05, 0) * A(0, 0, math.rad(90)), Color = hex("1B1B22") },
			{ On = "Head", Shape = "Cylinder", Size = V(0.85, 1.0, 1.0), At = CF(0, HEAD_TOP + 0.48, 0) * A(0, 0, math.rad(90)), Color = hex("1B1B22") },
			{ On = "Head", Shape = "Cylinder", Size = V(0.16, 1.02, 1.02), At = CF(0, HEAD_TOP + 0.16, 0) * A(0, 0, math.rad(90)), Color = hex("E5484D") } } } },
	CrownOfSuds = { Name = "Crown of Suds", Slot = "Hat", Rarity = "Legendary", Daily = 7,
		Look = { Parts = {
			{ On = "Head", Shape = "Cylinder", Size = V(0.35, 1.3, 1.3), At = CF(0, HEAD_TOP + 0.15, 0) * A(0, 0, math.rad(90)), Color = hex("FFC72C"), Material = "Metal" },
			{ On = "Head", Shape = "Ball", Size = V(0.4, 0.4, 0.4), At = CF(0, HEAD_TOP + 0.45, -0.5), Color = hex("BDEBFF"), Transparency = 0.2 },
			{ On = "Head", Shape = "Ball", Size = V(0.35, 0.35, 0.35), At = CF(0.45, HEAD_TOP + 0.45, 0.2), Color = hex("BDEBFF"), Transparency = 0.2 },
			{ On = "Head", Shape = "Ball", Size = V(0.35, 0.35, 0.35), At = CF(-0.45, HEAD_TOP + 0.45, 0.2), Color = hex("BDEBFF"), Transparency = 0.2 } } } },

	-- Head ---------------------------------------------------------------------
	Sweatband = { Name = "Sweatband", Slot = "Head", Rarity = "Common", Daily = 3,
		Look = { Parts = { { On = "Head", Shape = "Block", Size = V(1.28, 0.22, 1.28), At = CF(0, 0.32, 0), Color = hex("E5484D") } } } },
	HeadLamp = { Name = "Head Lamp", Slot = "Head", Rarity = "Rare", Timed = true,
		Look = { Parts = {
			{ On = "Head", Shape = "Block", Size = V(1.28, 0.16, 1.28), At = CF(0, 0.3, 0), Color = hex("2B2B2B") },
			{ On = "Head", Shape = "Cylinder", Size = V(0.18, 0.4, 0.4), At = CF(0, 0.3, -0.7) * A(0, math.rad(90), 0), Color = hex("FFF4B0"), Material = "Neon" } } } },

	-- Face ---------------------------------------------------------------------
	Mustache = { Name = "Mop Mustache", Slot = "Face", Rarity = "Common", Cash = 150,
		Look = { Parts = { { On = "Head", Shape = "Block", Size = V(0.7, 0.14, 0.08), At = CF(0, -0.2, -0.62), Color = hex("5A3A1E") } } } },
	SafetyGoggles = { Name = "Safety Goggles", Slot = "Face", Rarity = "Uncommon", Cash = 400,
		Look = { Parts = {
			{ On = "Head", Shape = "Block", Size = V(1.24, 0.12, 1.24), At = CF(0, 0.12, 0), Color = hex("2B2B2B") },
			{ On = "Head", Shape = "Block", Size = V(0.9, 0.32, 0.08), At = CF(0, 0.12, -0.63), Color = hex("8FD3FF"), Material = "Glass", Transparency = 0.25 } } } },

	-- Back ---------------------------------------------------------------------
	SqueegeePack = { Name = "Squeegee Pack", Slot = "Back", Rarity = "Rare", Cash = 800,
		Look = { Parts = {
			{ On = "Torso", Shape = "Block", Size = V(0.15, 2.2, 0.15), At = CF(0.3, 0.4, 0.65) * A(0, 0, math.rad(20)), Color = hex("8A93A6") },
			{ On = "Torso", Shape = "Block", Size = V(1.2, 0.2, 0.2), At = CF(0.7, 1.45, 0.65) * A(0, 0, math.rad(20)), Color = hex("2B2B2B") } } } },
	SprayTank = { Name = "Spray Tank", Slot = "Back", Rarity = "Uncommon", Timed = true,
		Look = { Parts = {
			{ On = "Torso", Shape = "Cylinder", Size = V(1.6, 0.8, 0.8), At = CF(0, 0, 0.95) * A(0, 0, math.rad(90)), Color = hex("3DBE6A") },
			{ On = "Torso", Shape = "Block", Size = V(0.3, 0.3, 0.3), At = CF(0, 0.9, 0.95), Color = hex("D9DEE7") } } } },
	GoldenPlungerPack = { Name = "Golden Plunger Pack", Slot = "Back", Rarity = "Legendary", Cash = 5000,
		Look = { Parts = {
			{ On = "Torso", Shape = "Block", Size = V(0.18, 2.4, 0.18), At = CF(-0.35, 0.5, 0.65) * A(0, 0, math.rad(-18)), Color = hex("FFC72C"), Material = "Metal" },
			{ On = "Torso", Shape = "Ball", Size = V(0.8, 0.5, 0.8), At = CF(-0.75, 1.65, 0.65), Color = hex("FFC72C"), Material = "Metal" },
			{ On = "Torso", Shape = "Block", Size = V(0.18, 2.4, 0.18), At = CF(0.35, 0.5, 0.65) * A(0, 0, math.rad(18)), Color = hex("FFC72C"), Material = "Metal" },
			{ On = "Torso", Shape = "Ball", Size = V(0.8, 0.5, 0.8), At = CF(0.75, 1.65, 0.65), Color = hex("FFC72C"), Material = "Metal" } } } },

	-- Effects ------------------------------------------------------------------
	BubbleTrail = { Name = "Bubble Trail", Slot = "Effect", Rarity = "Epic", Product = "StyleBundle",
		Look = { Particles = { Color = hex("BDEBFF"), Rate = 8 } } },
	SparkleAura = { Name = "Sparkle Aura", Slot = "Effect", Rarity = "Rare", Daily = 6,
		Look = { Sparkles = hex("FFF4B0") } },

	-- Mop skins ------------------------------------------------------------------
	GoldenMop = { Name = "Golden Mop", Slot = "Mop", Rarity = "Rare", Cash = 500, Look = { Mop = hex("FFC72C") } },
	RoyalMop = { Name = "Royal Mop", Slot = "Mop", Rarity = "Epic", Pass = "ExclusivePack", Look = { Mop = hex("8E44EC") } },
	DiamondMop = { Name = "Diamond Mop", Slot = "Mop", Rarity = "Mythic", Event = "Launch event", Look = { Mop = hex("9EEBFF") } },
}

-- Emotes were sold in phase 2 but never had animations: retired, and refunded once (CosmeticsService).
C.Retired = { MopDance = 600, MopFloss = 0 }

-- Defaults worn by a brand-new janitor.
C.Default = { Outfit = "ClassicNoob" }

-- Shop tab the item shows under.
function C.Category(item)
	if item.Slot == "Outfit" then return "Outfits" end
	if item.Slot == "Effect" or item.Slot == "Mop" then return "Janitor Cosmetics" end
	return "Accessories"
end
for _, item in pairs(C.Items) do item.Category = C.Category(item) end

-- Short "how to get it" text.
function C.Unlock(item)
	if item.Free then return item.Level and ("Free at level " .. item.Level) or "Free" end
	if item.Cash then return ("$%d in the shop"):format(item.Cash) end
	if item.Pass then return "Game pass" end
	if item.Product then return "Robux bundle / crate" end
	if item.Daily then return ("Daily reward, day %d"):format(item.Daily) end
	if item.Timed then return "Timed reward" end
	if item.Event then return "Event: " .. item.Event end
	return "?"
end

local MATERIAL = { Glass = Enum.Material.Glass, Neon = Enum.Material.Neon, Metal = Enum.Material.Metal }
local SHAPE = { Block = Enum.PartType.Block, Ball = Enum.PartType.Ball, Cylinder = Enum.PartType.Cylinder }

-- Builds the parts of one cosmetic onto a janitor (character or preview model). Returns a Folder.
-- Recolours (outfits) remember the original colour in an attribute so unequipping restores it.
function C.Apply(character, id)
	local item = C.Items[id]
	if not item then return end
	local look = item.Look or {}
	local folder = Instance.new("Folder")
	folder.Name = "Cosmetic_" .. id
	-- Modelled version (Blender, tools/blender_cosmetics.py): MeshParts stored around an identity origin =
	-- the centre of the body part named in their "On" attribute. Falls back to the primitive Look.Parts.
	local store = game:GetService("ReplicatedStorage"):FindFirstChild("CosmeticModels")
	local model = store and store:FindFirstChild(id)
	if model then
		for _, src in ipairs(model:GetChildren()) do
			local body = src:IsA("BasePart") and character:FindFirstChild(src:GetAttribute("On") or "Head")
			if body then
				local part = src:Clone()
				part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
				part.CastShadow = false
				part.Anchored = body.Anchored
				part.CFrame = body.CFrame * src.CFrame
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = body, part
				w.Parent = part
				part.Parent = folder
			end
		end
	end
	for i, p in ipairs(model and {} or look.Parts or {}) do
		local body = character:FindFirstChild(p.On)
		if body then
			local part = Instance.new("Part")
			part.Name = id .. i
			part.Shape = SHAPE[p.Shape] or Enum.PartType.Block
			part.Size = p.Size
			part.Color = p.Color
			part.Material = MATERIAL[p.Material] or Enum.Material.SmoothPlastic
			part.Transparency = p.Transparency or 0
			part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
			part.CastShadow = false
			part.Anchored = body.Anchored
			part.CFrame = body.CFrame * p.At
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = body, part
			w.Parent = part
			part.Parent = folder
		end
	end
	if look.Colors then
		local map = { Torso = { "Torso" }, Arms = { "Left Arm", "Right Arm" }, Legs = { "Left Leg", "Right Leg" }, Belt = { "Belt" } }
		for key, names in pairs(map) do
			for _, n in ipairs(names) do
				local part = character:FindFirstChild(n)
				if part and look.Colors[key] then
					if part:GetAttribute("BaseColor") == nil then part:SetAttribute("BaseColor", part.Color) end
					part.Color = look.Colors[key]
				end
			end
		end
	end
	local torso = character:FindFirstChild("Torso")
	if look.Particles and torso then
		local e = Instance.new("ParticleEmitter")
		e.Name = "Cosmetic_" .. id
		e.Color = ColorSequence.new(look.Particles.Color)
		e.Rate = look.Particles.Rate or 6
		e.Lifetime = NumberRange.new(1, 1.8)
		e.Speed = NumberRange.new(1, 2)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.5) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.LightEmission = 0.3
		e.Parent = torso
		e:SetAttribute("CosmeticOf", id)
	end
	if look.Sparkles and torso then
		local s = Instance.new("Sparkles")
		s.SparkleColor = look.Sparkles
		s.Parent = torso
		s:SetAttribute("CosmeticOf", id)
	end
	folder.Parent = character
	return folder
end

-- Removes everything C.Apply added for one id (restores outfit colours).
function C.Remove(character, id)
	local f = character:FindFirstChild("Cosmetic_" .. id)
	if f then f:Destroy() end
	for _, d in ipairs(character:GetDescendants()) do
		if (d:IsA("ParticleEmitter") or d:IsA("Sparkles")) and d:GetAttribute("CosmeticOf") == id then d:Destroy() end
	end
	local item = C.Items[id]
	if item and item.Look and item.Look.Colors then
		for _, d in ipairs(character:GetChildren()) do
			if d:IsA("BasePart") and d:GetAttribute("BaseColor") then d.Color = d:GetAttribute("BaseColor") end
		end
	end
end

-- Tints a mop tool (handle and head) for the equipped mop skin; nil restores it.
function C.TintMop(tool, id)
	local item = id and C.Items[id]
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") then
			if d:GetAttribute("BaseColor") == nil then
				d:SetAttribute("BaseColor", d.Color)
				d:SetAttribute("BaseMaterial", d.Material.Name)
			end
			d.Color = item and item.Look.Mop or d:GetAttribute("BaseColor")
			d.Material = item and Enum.Material.Metal or Enum.Material[d:GetAttribute("BaseMaterial")]
		end
	end
end

-- Self-check: every item has a valid slot, rarity and exactly one unlock method.
function C.SelfTest()
	local slots = {}
	for _, s in ipairs(C.Slots) do slots[s] = true end
	for id, item in pairs(C.Items) do
		assert(slots[item.Slot], id .. ": bad slot")
		assert(C.Rarities[item.Rarity], id .. ": bad rarity")
		local n = 0
		for _, k in ipairs({ "Free", "Cash", "Pass", "Product", "Daily", "Timed", "Event" }) do
			if item[k] then n += 1 end
		end
		assert(n == 1, id .. ": needs exactly one unlock method")
	end
	return "Cosmetics OK"
end

return C
