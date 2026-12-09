-- Master quality overhaul: puts the Blender imports in place (Studio Edit). Run after insert_asset of
--   CosmeticsV2 -> ServerStorage.CosmeticsImport, LobbyHeroes -> ServerStorage.HeroesImport,
--   LobbyDecorV2 -> ServerStorage.DecorImport.
-- Backs up everything it replaces into ServerStorage.Backups.PreOverhaul first (never overwrites a backup).
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local lobby = workspace.Lobby
local decor = lobby.Decor
local out = {}

local backups = SS:FindFirstChild("Backups") or Instance.new("Folder")
backups.Name = "Backups"
backups.Parent = SS
local bak = backups:FindFirstChild("PreOverhaul")
if not bak then
	bak = Instance.new("Folder")
	bak.Name = "PreOverhaul"
	decor:Clone().Parent = bak
	for _, n in ipairs({ "ShopCounter", "ShopCounter_Top" }) do lobby[n]:Clone().Parent = bak end
	if RS:FindFirstChild("CosmeticModels") then RS.CosmeticModels:Clone().Parent = bak end
	bak.Parent = backups
	table.insert(out, "backup made")
end

local function style(p, hexc, mat, transp)
	p.Color = Color3.fromHex(hexc)
	p.Material = Enum.Material[mat] or Enum.Material.SmoothPlastic
	p.Transparency = transp or 0
	p.Anchored = true
end
local function meshes(model)
	local list = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(list, d) end
	end
	return list
end

-- 1) COSMETICS -------------------------------------------------------------------------------------
local cimp = SS:FindFirstChild("CosmeticsImport")
if cimp then
	local store = RS:FindFirstChild("CosmeticModels") or Instance.new("Folder")
	store.Name = "CosmeticModels"
	store:ClearAllChildren()
	local origins, parts = {}, {}
	for _, p in ipairs(meshes(cimp)) do
		local id = p.Name:match("^K_(%w+)_Origin$")
		if id then origins[id] = p.Position else table.insert(parts, p) end
	end
	local TORSO = { TuxedoJanitor = true, SqueegeePack = true, SprayTank = true, GoldenPlungerPack = true }
	local n = 0
	for _, p in ipairs(parts) do
		local id, nm, hexc, mat, t = p.Name:match("^K_(%w-)_(%w+)_c(%x+)_m(%a+)_?t?(%d*)$")
		if id and origins[id] then
			local f = store:FindFirstChild(id) or Instance.new("Folder")
			f.Name = id
			f.Parent = store
			p.Name = nm
			style(p, hexc, mat, t ~= "" and tonumber(t) / 100 or 0)
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p:SetAttribute("On", TORSO[id] and "Torso" or "Head")
			p.CFrame = CFrame.new(-origins[id]) * p.CFrame
			p.Parent = f
			n += 1
		end
	end
	store.Parent = RS
	cimp:Destroy()
	table.insert(out, ("cosmetics: %d parts in %d items"):format(n, #store:GetChildren()))
end

-- 2) LOBBY DECOR (terminal + kiosk taken out; lamps and the screen/pad/sign parts stay) ---------------
local dimp = SS:FindFirstChild("DecorImport")
if dimp then
	local list = meshes(dimp)
	local lampNew
	for _, p in ipairs(list) do if p.Name:match("^Lamp_") then lampNew = p end end
	local offset = decor.Lamp_Decor0.Position - lampNew.Position
	for _, old in ipairs(decor:GetChildren()) do
		if old.Name:match("^Static_Decor") or old.Name:match("^Shop_Decor") then old:Destroy() end
	end
	local n = 0
	for _, p in ipairs(list) do
		local hexc = p.Name:match("_c(%x+)$")
		if p.Name:match("^Static_") and hexc then
			style(p, hexc, "SmoothPlastic")
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.Position += offset
			p.Parent = decor
			n += 1
		end
	end
	dimp:Destroy()
	table.insert(out, "decor static parts: " .. n)
end

-- 3) HERO STRUCTURES --------------------------------------------------------------------------------
local himp = SS:FindFirstChild("HeroesImport")
if himp then
	if lobby:FindFirstChild("Heroes") then lobby.Heroes:Destroy() end
	local heroes = Instance.new("Folder")
	heroes.Name = "Heroes"
	local list = meshes(himp)
	local origin
	for _, p in ipairs(list) do if p.Name == "Hero_Origin" then origin = p end end
	local offset = Vector3.new(0, 0.4, 0) - origin.Position
	local n = 0
	for _, p in ipairs(list) do
		local group, hexc, mat = p.Name:match("^(%w+)_%d+_c(%x+)_m(%a+)$")
		if group then
			style(p, hexc, mat)
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.Position += offset
			if group ~= "Hero" then
				p:SetAttribute("FX", group) -- LobbyFX.client.lua: Blink, Arrow1..3, Bulb
				p.CastShadow = false
			end
			if group == "Blink" and not p:FindFirstChildOfClass("PointLight") then
				local l = Instance.new("PointLight")
				l.Color, l.Range, l.Brightness = Color3.fromHex("FF8A1F"), 12, 2
				l.Parent = p
			elseif group == "Bulb" then
				local l = Instance.new("PointLight")
				l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromHex("FFD9A0"), 18, 1.2, false
				l.Parent = p
			end
			p.Parent = heroes
			n += 1
		end
	end
	heroes.Parent = lobby
	himp:Destroy()
	table.insert(out, "hero parts: " .. n)

	-- the old counter stays as the (invisible) collider of the new one
	lobby.ShopCounter.Transparency = 1
	lobby.ShopCounter_Top.Transparency = 1
	-- screen sits in the new recessed bezel, tilted back 12 degrees with the monitor
	local screen = decor.MMScreen
	screen.Size = Vector3.new(6.4, 3.65, 0.1)
	screen.CFrame = CFrame.new(0, 7.372, 17.364) * CFrame.Angles(math.rad(12), 0, 0)
	screen.Material = Enum.Material.SmoothPlastic
	-- colliders: cabinet + desk, monitor, kiosk posts and the side stock
	local tc = decor.TerminalCollider
	tc.Size = Vector3.new(4.2, 9.2, 2.8)
	tc.Position = Vector3.new(0, 5, 17.55)
	local function collider(name, size, pos)
		local c = decor:FindFirstChild(name) or Instance.new("Part")
		c.Name = name
		c.Size, c.Position = size, pos
		c.Anchored, c.Transparency, c.CanCollide, c.CanQuery, c.CanTouch = true, 1, true, false, false
		c.Parent = decor
	end
	collider("MonitorCollider", Vector3.new(8.4, 5.2, 1.4), Vector3.new(0, 7.3, 17.6))
	for i, xz in ipairs({ { 24.5, 3.6 }, { 24.5, 14.4 }, { 31.4, 3.6 }, { 31.4, 14.4 } }) do
		collider("KioskPost" .. i, Vector3.new(0.7, 10, 0.7), Vector3.new(xz[1], 5.4, xz[2]))
	end
	collider("KioskStockL", Vector3.new(4.2, 2.2, 2.4), Vector3.new(27.4, 1.5, 2.6))
	collider("KioskStockR", Vector3.new(4, 4, 1.2), Vector3.new(28, 4.4, 14.85))
end

return table.concat(out, "\n")
