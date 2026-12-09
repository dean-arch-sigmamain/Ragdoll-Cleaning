-- Master quality overhaul, phase 9: builds maps 3 and 4 in Studio Edit, in the existing unlock order
-- (MapConfig.Order: ... TrashedDiner -> HauntedMansion -> MuddyGarage). Same structure ShiftService and
-- InteractionService expect from the Diner:
--   Floor (BasePart, mess spawns on it), Spawns (Parts), Dumpster (Model, PrimaryPart),
--   Furniture (Models with PrimaryPart, Objective = true, Category), everything else static.
-- Also builds ServerStorage.Props.SpookyTrash and .GarageTrash. Re-running replaces the old builds.
local ServerStorage = game:GetService("ServerStorage")
local maps = ServerStorage:WaitForChild("Maps")
local props = ServerStorage:WaitForChild("Props")
local hex = Color3.fromHex
local M = Enum.Material
local FY = 0.4 -- floor top
local rng = Random.new(34)

local function part(parent, name, size, cf, color, mat, p)
	local x = Instance.new("Part")
	x.Name = name
	x.Size = size
	x.CFrame = cf
	x.Color = typeof(color) == "string" and hex(color) or color
	x.Material = mat or M.SmoothPlastic
	x.Anchored = true
	x.TopSurface, x.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(p or {}) do x[k] = v end
	x.Parent = parent
	return x
end
local function cyl(parent, name, d, h, pos, color, mat, p)
	local t = p or {}
	t.Shape = Enum.PartType.Cylinder
	return part(parent, name, Vector3.new(h, d, d), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, mat, t)
end
local function ball(parent, name, d, pos, color, mat, p)
	local t = p or {}
	t.Shape = Enum.PartType.Ball
	return part(parent, name, Vector3.new(d, d, d), CFrame.new(pos), color, mat, t)
end
local function deco(p) -- static decoration: no collisions or raycasts (mess spawns ignore it)
	local t = p or {}
	t.CanCollide, t.CanQuery, t.CanTouch = false, false, false
	if t.CastShadow == nil then t.CastShadow = false end
	return t
end
local function light(p, range, bright, color, night)
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows = range, bright, hex(color), false
	l.Parent = p
	return l
end
local function sign(p, face, lines)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0
	g.Parent = p
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = g
	for _, l in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -20, l[2], 0)
		t.Font = l[4] or Enum.Font.FredokaOne
		t.Text = l[1]
		t.TextScaled = true
		t.TextColor3 = hex(l[3])
		t.Parent = g
		local s = Instance.new("UIStroke")
		s.Color = hex("1B2B4B")
		s.Thickness = 4
		s.Parent = t
	end
end
local function room(map, W, D, H, wallColor, wallMat, floorColor, floorMat)
	local floor = part(map, "Floor", Vector3.new(W, 0.4, D), CFrame.new(0, 0.2, 0), floorColor, floorMat)
	for _, w in ipairs({
		{ "WallBack", Vector3.new(W + 2, H, 1), Vector3.new(0, H / 2 + FY, D / 2 + 0.5) },
		{ "WallFront", Vector3.new(W + 2, H, 1), Vector3.new(0, H / 2 + FY, -D / 2 - 0.5) },
		{ "WallLeft", Vector3.new(1, H, D), Vector3.new(W / 2 + 0.5, H / 2 + FY, 0) },
		{ "WallRight", Vector3.new(1, H, D), Vector3.new(-W / 2 - 0.5, H / 2 + FY, 0) },
	}) do
		part(map, w[1], w[2], CFrame.new(w[3]), wallColor, wallMat)
	end
	part(map, "Ceiling", Vector3.new(W + 2, 0.4, D + 2), CFrame.new(0, H + FY + 0.2, 0), wallColor, wallMat)
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = map
	return floor, decor
end
-- wall bands on the inner faces (lower panel + trim line)
local function bands(decor, W, D, h, color, mat, trimColor)
	for _, b in ipairs({
		{ Vector3.new(W, 0, 0.1), Vector3.new(0, 0, D / 2 - 0.05), Vector3.new(0, 0, -1) },
		{ Vector3.new(W, 0, 0.1), Vector3.new(0, 0, -D / 2 + 0.05), Vector3.new(0, 0, 1) },
		{ Vector3.new(0.1, 0, D), Vector3.new(W / 2 - 0.05, 0, 0), Vector3.new(-1, 0, 0) },
		{ Vector3.new(0.1, 0, D), Vector3.new(-W / 2 + 0.05, 0, 0), Vector3.new(1, 0, 0) },
	}) do
		part(decor, "Band", b[1] + Vector3.new(0, h, 0), CFrame.new(b[2] + Vector3.new(0, FY + h / 2, 0)), color, mat, deco())
		part(decor, "Trim", b[1] + Vector3.new(0, 0.35, 0) + b[3]:Abs() * 0.1, CFrame.new(b[2] + b[3] * 0.05 + Vector3.new(0, FY + h + 0.15, 0)), trimColor, M.Metal, deco())
	end
end
local function piece(folder, name, category, cf, build)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Objective", true)
	m:SetAttribute("Category", category)
	local root = build(m) -- built around CFrame.new()
	if root:IsA("Part") and root.Shape == Enum.PartType.Cylinder then
		-- A cylinder root is turned 90 degrees (Roblox cylinders run along X), so pivoting on it laid the whole
		-- piece on its side. Give the piece an upright, invisible, clickable shell as its root instead.
		local lo, hi = Vector3.one * 1e9, -Vector3.one * 1e9
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				for _, c in ipairs({ Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1),
					Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) }) do
					local w = p.CFrame:PointToWorldSpace(p.Size / 2 * c)
					lo, hi = lo:Min(w), hi:Max(w)
				end
			end
		end
		local base = Instance.new("Part")
		base.Name = m.Name .. "_Base"
		base.Size = hi - lo
		base.CFrame = CFrame.new((lo + hi) / 2)
		base.Transparency, base.CanCollide, base.CanTouch, base.Anchored = 1, false, false, true
		base.Parent = m
		root = base
	end
	m.PrimaryPart = root
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") and p ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = root, p
			w.Parent = p
		end
	end
	m:PivotTo(cf)
	m.Parent = folder
end
local function spawnsAt(map, list)
	local f = Instance.new("Folder")
	f.Name = "Spawns"
	for i, pos in ipairs(list) do
		part(f, "Spawn" .. i, Vector3.new(2, 1, 2), CFrame.new(pos), "FFFFFF", M.Plastic,
			{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	end
	f.Parent = map
end
local function trashSet(name, list)
	if props:FindFirstChild(name) then props[name]:Destroy() end
	local f = Instance.new("Folder")
	f.Name = name
	for tname, build in pairs(list) do
		local m = Instance.new("Model")
		m.Name = tname
		local root = build(m)
		m.PrimaryPart = root
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then
				p.Anchored = false
				p.CanTouch = true
				if p ~= root then
					p.Massless = true
					local w = Instance.new("WeldConstraint")
					w.Part0, w.Part1 = root, p
					w.Parent = p
				end
			end
		end
		m.Parent = f
	end
	f.Parent = props
	return #f:GetChildren()
end

-- =====================================================================================================
-- MAP 3: HAUNTED MANSION, the old library hall. Moody purple and gold, but lit enough to see every stain.
-- =====================================================================================================
local function buildMansion()
	if maps:FindFirstChild("HauntedMansion") then maps.HauntedMansion:Destroy() end
	local map = Instance.new("Model")
	map.Name = "HauntedMansion"
	local W, D, H = 56, 40, 16
	local floor, decor = room(map, W, D, H, "4A3B63", M.Plaster, "6B4A33", M.WoodPlanks)
	bands(decor, W, D, 4.5, "2E2236", M.Wood, "C9A24A")
	-- rug with a gold border in the middle of the hall
	part(decor, "RugBorder", Vector3.new(24.6, 0.03, 14.6), CFrame.new(0, FY + 0.015, -2), "C9A24A", M.Fabric, deco())
	part(decor, "Rug", Vector3.new(24, 0.04, 14), CFrame.new(0, FY + 0.02, -2), "7A1F3D", M.Fabric, deco())

	-- tall bookshelves along the back wall and the left wall, filled with books
	local bookColors = { "7A1F3D", "2F5D50", "C9A24A", "3E4C7A", "8B5A2B", "5B3A6B", "A23B2A" }
	local function shelf(cf, width)
		local s = part(map, "Bookshelf", Vector3.new(width, 12, 1.8), cf, "3A2618", M.Wood)
		for row = 0, 3 do
			local y = -4.6 + row * 2.9
			part(decor, "ShelfBoard", Vector3.new(width - 0.6, 0.2, 1.6), cf * CFrame.new(0, y, -0.15), "4E3322", M.Wood, deco())
			local x = -width / 2 + 0.6
			while x < width / 2 - 0.8 do
				local bw = rng:NextNumber(0.28, 0.5)
				local bh = rng:NextNumber(1.6, 2.4)
				local tilt = rng:NextNumber() < 0.12 and math.rad(rng:NextNumber(8, 18)) or 0
				part(decor, "Book", Vector3.new(bw, bh, 1.2), cf * CFrame.new(x + bw / 2, y + 0.1 + bh / 2, -0.3) * CFrame.Angles(0, 0, tilt),
					bookColors[rng:NextInteger(1, #bookColors)], M.SmoothPlastic, deco())
				x += bw + (tilt ~= 0 and 0.35 or 0.04)
			end
		end
		return s
	end
	for _, x in ipairs({ -20, -10, 10, 20 }) do
		shelf(CFrame.new(x, FY + 6, D / 2 - 0.9), 8.6)
	end
	for _, z in ipairs({ -10, 4 }) do
		shelf(CFrame.new(W / 2 - 0.9, FY + 6, z) * CFrame.Angles(0, math.rad(90), 0), 10)
	end
	-- banner between the back shelves
	local banner = part(decor, "Banner", Vector3.new(10, 3, 0.2), CFrame.new(0, FY + 11, D / 2 - 0.2), "2E2236", M.Fabric, deco())
	sign(banner, Enum.NormalId.Front, { { "SILENCE PLEASE", 0.6, "C9A24A" }, { "the ghosts are reading", 0.4, "B9F5D8", Enum.Font.GothamBold } })

	-- fireplace with a portrait on the right wall (-x)
	local FX = -W / 2 + 1.4
	part(map, "Fireplace", Vector3.new(2.8, 8, 10), CFrame.new(FX, FY + 4, 2), "6B6B78", M.Slate)
	part(decor, "Firebox", Vector3.new(0.3, 3.6, 5), CFrame.new(FX + 1.3, FY + 2, 2), "141018", M.SmoothPlastic, deco())
	local fire = part(decor, "Fire", Vector3.new(0.3, 1.6, 3.4), CFrame.new(FX + 1.6, FY + 1, 2), "FF7A1F", M.Neon, deco())
	light(fire, 20, 1.6, "FF9A4A")
	part(decor, "Mantel", Vector3.new(3.8, 0.5, 11), CFrame.new(FX + 0.4, FY + 8.2, 2), "3A2618", M.Wood, deco())
	part(decor, "PortraitFrame", Vector3.new(0.3, 5.4, 4.4), CFrame.new(-W / 2 + 0.2, FY + 11.6, 2), "C9A24A", M.Metal, deco())
	local portrait = part(decor, "Portrait", Vector3.new(0.2, 4.6, 3.6), CFrame.new(-W / 2 + 0.3, FY + 11.6, 2), "2F3B4F", M.SmoothPlastic, deco())
	sign(portrait, Enum.NormalId.Left, { { "👻", 0.7, "FFFFFF" }, { "Great-Aunt Mildew", 0.3, "C9A24A", Enum.Font.GothamBold } })
	for _, z in ipairs({ -1.5, 5.5 }) do -- candles on the mantel
		cyl(decor, "Candle", 0.35, 1, Vector3.new(FX + 0.4, FY + 8.95, z), "F3EEDC", M.SmoothPlastic, deco())
		ball(decor, "Flame", 0.3, Vector3.new(FX + 0.4, FY + 9.6, z), "7DFFB0", M.Neon, deco())
	end

	-- moonlit windows on the front wall
	for _, x in ipairs({ -18, 18 }) do
		local glow = part(decor, "MoonGlass", Vector3.new(6, 8, 0.2), CFrame.new(x, FY + 8, -D / 2 + 0.1), "9EC4FF", M.Neon, deco({ Transparency = 0.35 }))
		light(glow, 16, 0.6, "AFC8FF")
		part(decor, "Mullion", Vector3.new(0.4, 8.4, 0.3), CFrame.new(x, FY + 8, -D / 2 + 0.25), "2E2236", M.Wood, deco())
		part(decor, "Transom", Vector3.new(6.4, 0.4, 0.3), CFrame.new(x, FY + 9, -D / 2 + 0.25), "2E2236", M.Wood, deco())
		part(decor, "WindowFrame", Vector3.new(6.8, 8.8, 0.25), CFrame.new(x, FY + 8, -D / 2 + 0.05), "C9A24A", M.Metal, deco())
	end
	part(map, "Door", Vector3.new(6, 10, 0.4), CFrame.new(0, FY + 5, -D / 2 + 0.2), "3A2618", M.Wood)
	part(decor, "DoorArch", Vector3.new(7, 11, 0.3), CFrame.new(0, FY + 5.4, -D / 2 + 0.05), "C9A24A", M.Metal, deco())

	-- chandelier and wall sconces (warm, readable light; the green candle flames are the spooky part)
	local ring = part(decor, "Chandelier", Vector3.new(0.4, 7, 7), CFrame.new(0, FY + H - 3.5, -2) * CFrame.Angles(0, 0, math.rad(90)), "C9A24A", M.Metal,
		deco({ Shape = Enum.PartType.Cylinder }))
	light(ring, 34, 1.3, "FFE2B0")
	part(decor, "ChandelierChain", Vector3.new(0.2, 3.2, 0.2), CFrame.new(0, FY + H - 1.6, -2), "6E5A2A", M.Metal, deco())
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local p = Vector3.new(math.cos(a) * 3.2, FY + H - 3.05, -2 + math.sin(a) * 3.2)
		cyl(decor, "ChCandle", 0.3, 0.8, p, "F3EEDC", M.SmoothPlastic, deco())
		ball(decor, "ChFlame", 0.28, p + Vector3.new(0, 0.6, 0), "7DFFB0", M.Neon, deco())
	end
	for _, s in ipairs({ { -14, -1 }, { 14, -1 } }) do
		for _, z in ipairs({ -12, 10 }) do
			local x = s[1] < 0 and -W / 2 + 0.4 or W / 2 - 0.4
			local sc = part(decor, "Sconce", Vector3.new(0.5, 1.2, 0.8), CFrame.new(x, FY + 8.5, z), "C9A24A", M.Metal, deco())
			light(sc, 20, 0.9, "FFD9A0")
			ball(decor, "SconceFlame", 0.4, Vector3.new(x + (x < 0 and 0.4 or -0.4), FY + 9.3, z), "FFC870", M.Neon, deco())
		end
	end
	-- friendly ghosts floating near the ceiling and a few cobwebs in the corners
	for i, p in ipairs({ Vector3.new(-12, FY + 12.5, -8), Vector3.new(14, FY + 11.5, 6), Vector3.new(4, FY + 13, 12) }) do
		ball(decor, "Ghost" .. i, 2.4, p, "F4FBFF", M.ForceField, deco({ Transparency = 0.15 }))
		part(decor, "GhostTail" .. i, Vector3.new(2.2, 1.6, 2.2), CFrame.new(p - Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, i, 0), "F4FBFF", M.ForceField, deco({ Transparency = 0.25 }))
		for _, ex in ipairs({ -0.45, 0.45 }) do
			ball(decor, "GhostEye", 0.35, p + Vector3.new(ex, 0.25, -1.08), "1B1B2A", M.SmoothPlastic, deco())
		end
	end
	for _, c in ipairs({ Vector3.new(-W / 2 + 1, FY + H - 1, -D / 2 + 1), Vector3.new(W / 2 - 1, FY + H - 1, -D / 2 + 1) }) do
		for k = 0, 3 do
			part(decor, "Web", Vector3.new(0.05, 0.05, 3.2 - k * 0.5), CFrame.new(c) * CFrame.Angles(0, math.rad(45 * (c.X < 0 and 1 or -1)), math.rad(k * 22)),
				"E8E8F0", M.SmoothPlastic, deco({ Transparency = 0.35 }))
		end
	end
	-- static reading desks and a grandfather clock (collide, so mess never spawns inside them)
	part(map, "LibrarianDesk", Vector3.new(8, 3.2, 3), CFrame.new(-14, FY + 1.6, 12.5), "3A2618", M.Wood)
	part(decor, "DeskTop", Vector3.new(8.4, 0.3, 3.4), CFrame.new(-14, FY + 3.35, 12.5), "5B3A6B", M.Fabric, deco())
	local lamp = part(decor, "DeskLamp", Vector3.new(1, 0.8, 1), CFrame.new(-16.5, FY + 4, 12.5), "2F5D50", M.Glass, deco())
	light(lamp, 12, 0.8, "B9F5D8")
	part(map, "Clock", Vector3.new(2.4, 9, 1.8), CFrame.new(16, FY + 4.5, D / 2 - 3), "3A2618", M.Wood)
	local face = cyl(decor, "ClockFace", 1.8, 0.1, Vector3.new(16, FY + 7.6, D / 2 - 3.95), "F3EEDC", M.SmoothPlastic, deco())
	face.CFrame = CFrame.new(16, FY + 7.6, D / 2 - 3.95) * CFrame.Angles(0, math.rad(90), 0)

	-- DUMPSTER: a bubbling cauldron by the door
	local dump = Instance.new("Model")
	dump.Name = "Dumpster"
	local dr = cyl(dump, "Dumpster_Root", 4.6, 3.2, Vector3.new(9, FY + 1.6, -D / 2 + 3), "1E1A24", M.Metal)
	cyl(dump, "Dumpster_Rim", 4.9, 0.4, Vector3.new(9, FY + 3.2, -D / 2 + 3), "2E2A36", M.Metal)
	local goo = cyl(dump, "Dumpster_Goo", 4.1, 0.1, Vector3.new(9, FY + 3.05, -D / 2 + 3), "6DFF7A", M.Neon, { CanCollide = false, CanQuery = false })
	light(goo, 12, 1, "6DFF7A")
	dump.PrimaryPart = dr
	dump.Parent = map
	spawnsAt(map, { Vector3.new(-3, FY + 0.5, -D / 2 + 4.5), Vector3.new(3, FY + 0.5, -D / 2 + 4.5) })

	-- FURNITURE OBJECTIVES (6, all different shapes; the Coffin is Heavy: easiest with a friend)
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = map
	piece(furniture, "Armchair", "Medium", CFrame.new(-6, FY + 1, -4), function(m)
		local root = part(m, "Armchair_Root", Vector3.new(3, 1.2, 2.8), CFrame.new(), "5B3A6B", M.Fabric)
		part(m, "Armchair_Back", Vector3.new(3, 3, 0.6), CFrame.new(0, 2, 1.1), "5B3A6B", M.Fabric)
		for _, x in ipairs({ -1.35, 1.35 }) do
			part(m, "Armchair_Arm", Vector3.new(0.5, 1.2, 2.6), CFrame.new(x, 1.1, 0), "4A2E58", M.Fabric)
		end
		part(m, "Armchair_Cushion", Vector3.new(2.2, 0.35, 2), CFrame.new(0, 0.75, -0.2), "C9A24A", M.Fabric)
		return root
	end)
	piece(furniture, "ReadingTable", "Medium", CFrame.new(5, FY + 0.15, -4), function(m)
		local root = cyl(m, "ReadingTable_Root", 2, 0.3, Vector3.zero, "3A2618", M.Wood)
		cyl(m, "ReadingTable_Pole", 0.5, 2.3, Vector3.new(0, 1.3, 0), "3A2618", M.Wood)
		cyl(m, "ReadingTable_Top", 3.2, 0.3, Vector3.new(0, 2.55, 0), "5B3A2A", M.Wood)
		part(m, "ReadingTable_Book", Vector3.new(1.2, 0.25, 0.9), CFrame.new(0.3, 2.83, 0) * CFrame.Angles(0, 0.4, 0), "A23B2A", M.SmoothPlastic)
		return root
	end)
	piece(furniture, "BookCart", "Medium", CFrame.new(-12, FY + 0.95, 3), function(m)
		local root = part(m, "BookCart_Root", Vector3.new(3.6, 0.25, 1.8), CFrame.new(), "6B4A33", M.Wood)
		part(m, "BookCart_Shelf", Vector3.new(3.6, 0.25, 1.8), CFrame.new(0, 1.5, 0), "6B4A33", M.Wood)
		for i, o in ipairs({ Vector3.new(-1.7, 0, -0.8), Vector3.new(1.7, 0, -0.8), Vector3.new(-1.7, 0, 0.8), Vector3.new(1.7, 0, 0.8) }) do
			part(m, "BookCart_Post" .. i, Vector3.new(0.18, 1.8, 0.18), CFrame.new(o + Vector3.new(0, 0.75, 0)), "C9A24A", M.Metal)
			part(m, "BookCart_Wheel" .. i, Vector3.new(0.3, 0.6, 0.6), CFrame.new(o + Vector3.new(0, -0.6, 0)), "1A1A1A", M.Rubber, { Shape = Enum.PartType.Cylinder })
		end
		for i = 0, 5 do
			part(m, "BookCart_Book" .. i, Vector3.new(0.4, 1.1, 1.2), CFrame.new(-1.3 + i * 0.5, 2.15, 0), bookColors[i + 1], M.SmoothPlastic)
		end
		return root
	end)
	piece(furniture, "Candelabra", "Light", CFrame.new(12, FY + 0.15, 2), function(m)
		local root = cyl(m, "Candelabra_Root", 1.6, 0.3, Vector3.zero, "C9A24A", M.Metal)
		cyl(m, "Candelabra_Pole", 0.3, 3.6, Vector3.new(0, 1.9, 0), "C9A24A", M.Metal)
		part(m, "Candelabra_Arm", Vector3.new(2.2, 0.2, 0.2), CFrame.new(0, 3.6, 0), "C9A24A", M.Metal)
		for _, x in ipairs({ -1, 0, 1 }) do
			cyl(m, "Candelabra_Candle", 0.3, 0.8, Vector3.new(x, 4.1, 0), "F3EEDC", M.SmoothPlastic)
			ball(m, "Candelabra_Flame", 0.28, Vector3.new(x, 4.65, 0), "7DFFB0", M.Neon, { CanCollide = false })
		end
		return root
	end)
	piece(furniture, "Footstool", "Light", CFrame.new(-2, FY + 0.7, 8), function(m)
		local root = part(m, "Footstool_Root", Vector3.new(2, 0.8, 1.6), CFrame.new(), "7A1F3D", M.Fabric)
		for i, o in ipairs({ Vector3.new(-0.8, 0, -0.6), Vector3.new(0.8, 0, -0.6), Vector3.new(-0.8, 0, 0.6), Vector3.new(0.8, 0, 0.6) }) do
			part(m, "Footstool_Leg" .. i, Vector3.new(0.22, 0.6, 0.22), CFrame.new(o + Vector3.new(0, -0.55, 0)), "3A2618", M.Wood)
		end
		return root
	end)
	piece(furniture, "Coffin", "Heavy", CFrame.new(8, FY + 0.8, 10), function(m)
		local root = part(m, "Coffin_Root", Vector3.new(2.4, 1.6, 6), CFrame.new(), "3A2618", M.Wood)
		part(m, "Coffin_Lid", Vector3.new(2.6, 0.3, 6.2), CFrame.new(0, 0.9, 0), "4E3322", M.Wood)
		part(m, "Coffin_CrossV", Vector3.new(0.3, 0.06, 2), CFrame.new(0, 1.08, -1.2), "C9A24A", M.Metal)
		part(m, "Coffin_CrossH", Vector3.new(1.2, 0.06, 0.3), CFrame.new(0, 1.08, -1.6), "C9A24A", M.Metal)
		return root
	end)
	map.WorldPivot = floor.CFrame
	map.Parent = maps

	return trashSet("SpookyTrash", {
		Pumpkin = function(m)
			local root = ball(m, "Pumpkin", 1.3, Vector3.zero, "FF7A1F", M.SmoothPlastic)
			part(m, "Stem", Vector3.new(0.2, 0.4, 0.2), CFrame.new(0, 0.75, 0), "3DBE6A", M.SmoothPlastic)
			return root
		end,
		Candle = function(m)
			local root = cyl(m, "Wax", 0.5, 1.1, Vector3.zero, "F3EEDC", M.SmoothPlastic)
			ball(m, "Flame", 0.25, Vector3.new(0, 0.7, 0), "7DFFB0", M.Neon)
			return root
		end,
		OldBook = function(m)
			local root = part(m, "Cover", Vector3.new(1.1, 0.35, 0.8), CFrame.new(), "7A1F3D", M.SmoothPlastic)
			part(m, "Pages", Vector3.new(1.0, 0.25, 0.75), CFrame.new(0.06, 0, 0), "F3EEDC", M.SmoothPlastic)
			return root
		end,
		Bone = function(m)
			local root = cyl(m, "Shaft", 0.22, 1.2, Vector3.zero, "F3EEDC", M.SmoothPlastic)
			root.CFrame = CFrame.new()
			for _, x in ipairs({ -0.65, 0.65 }) do
				ball(m, "Knob", 0.34, Vector3.new(x, 0.1, 0), "F3EEDC", M.SmoothPlastic)
				ball(m, "Knob", 0.34, Vector3.new(x, -0.1, 0), "F3EEDC", M.SmoothPlastic)
			end
			return root
		end,
	})
end

-- =====================================================================================================
-- MAP 4: MUDDY GARAGE. Big concrete workshop: car on a lift, tyre stacks, a workbench wall, oil and mud.
-- =====================================================================================================
local function buildGarage()
	if maps:FindFirstChild("MuddyGarage") then maps.MuddyGarage:Destroy() end
	local map = Instance.new("Model")
	map.Name = "MuddyGarage"
	local W, D, H = 60, 44, 18
	local floor, decor = room(map, W, D, H, "C8CCD2", M.Concrete, "9A9DA3", M.Concrete)
	bands(decor, W, D, 3.5, "2F6DB5", M.SmoothPlastic, "FFC72C")
	-- parking lines and a hazard stripe at the roller door
	for _, x in ipairs({ -22, -8, 8, 22 }) do
		part(decor, "ParkLine", Vector3.new(0.4, 0.03, 14), CFrame.new(x, FY + 0.015, 12), "FFC72C", M.SmoothPlastic, deco())
	end
	for i = 0, 13 do
		part(decor, "Hazard", Vector3.new(1, 0.03, 1.6), CFrame.new(-13 + i * 2, FY + 0.015, -D / 2 + 1) * CFrame.Angles(0, math.rad(35), 0),
			i % 2 == 0 and "FFC72C" or "1B2A4E", M.SmoothPlastic, deco())
	end
	-- roller door (front) with ribs and a sign
	part(map, "RollerDoor", Vector3.new(28, 13, 0.4), CFrame.new(0, FY + 6.5, -D / 2 + 0.2), "7C8698", M.CorrodedMetal)
	for i = 0, 11 do
		part(decor, "Rib", Vector3.new(27.6, 0.25, 0.2), CFrame.new(0, FY + 0.8 + i * 1.05, -D / 2 + 0.45), "5E6878", M.Metal, deco())
	end
	local gsign = part(decor, "GarageSign", Vector3.new(16, 3, 0.3), CFrame.new(0, FY + 15, -D / 2 + 0.4), "1B2A4E", M.SmoothPlastic, deco())
	sign(gsign, Enum.NormalId.Back, { { "MUDDY GARAGE", 0.62, "FFC72C" }, { "wipe your feet. please. anyone.", 0.38, "FFFFFF", Enum.Font.GothamBold } })
	-- fluorescent tubes
	for _, x in ipairs({ -18, 0, 18 }) do
		for _, z in ipairs({ -10, 8 }) do
			local tubeL = part(decor, "Tube", Vector3.new(7, 0.3, 0.5), CFrame.new(x, FY + H - 0.4, z), "F4FBFF", M.Neon, deco())
			light(tubeL, 26, 1.1, "EAF2FF")
			part(decor, "TubeHousing", Vector3.new(7.4, 0.25, 1), CFrame.new(x, FY + H - 0.15, z), "5E6878", M.Metal, deco())
		end
	end
	-- the car on a two-post lift (static, collides)
	for _, x in ipairs({ -27.6, -10.4 }) do
		part(map, "LiftPost", Vector3.new(1.2, 12, 1.2), CFrame.new(x, FY + 6, 10), "E5484D", M.Metal)
	end
	part(map, "LiftArms", Vector3.new(18, 0.5, 1), CFrame.new(-19, FY + 6, 10), "5E6878", M.Metal)
	part(map, "CarBody", Vector3.new(13, 2.6, 6), CFrame.new(-19, FY + 7.6, 10), "3E7CB1", M.SmoothPlastic)
	part(map, "CarCabin", Vector3.new(7, 2.2, 5.6), CFrame.new(-19.5, FY + 10, 10), "3E7CB1", M.SmoothPlastic)
	part(decor, "CarWindows", Vector3.new(7.1, 1.6, 5.7), CFrame.new(-19.5, FY + 10.2, 10), "2C3E5C", M.Glass, deco({ Transparency = 0.2 }))
	part(decor, "CarStripe", Vector3.new(13.05, 0.5, 6.05), CFrame.new(-19, FY + 7.8, 10), "FFFFFF", M.SmoothPlastic, deco())
	for _, x in ipairs({ -23.5, -14.5 }) do
		for _, z in ipairs({ 6.8, 13.2 }) do
			part(decor, "CarWheel", Vector3.new(0.9, 2.6, 2.6), CFrame.new(x, FY + 6.5, z) * CFrame.Angles(0, math.rad(90), 0), "1A1A1A", M.Rubber, deco({ Shape = Enum.PartType.Cylinder }))
		end
	end
	for _, z in ipairs({ 8, 12 }) do
		part(decor, "Headlight", Vector3.new(0.2, 0.7, 1.2), CFrame.new(-25.55, FY + 7.8, z), "FFF4D6", M.Neon, deco())
	end
	-- workbench wall (left, +x): bench, pegboard with tools, shelves of paint cans
	part(map, "Workbench", Vector3.new(3, 3.4, 14), CFrame.new(W / 2 - 1.8, FY + 1.7, 2), "8B5A2B", M.Wood)
	part(decor, "BenchTop", Vector3.new(3.4, 0.3, 14.4), CFrame.new(W / 2 - 1.8, FY + 3.55, 2), "5E6878", M.DiamondPlate, deco())
	part(decor, "Pegboard", Vector3.new(0.2, 6, 14), CFrame.new(W / 2 - 0.15, FY + 7.5, 2), "D9B48A", M.Wood, deco())
	for i = 0, 9 do
		local z = -4 + i * 1.35
		local c = ({ "E5484D", "2F6DB5", "FFC72C", "3DBE6A", "5E6878" })[i % 5 + 1]
		part(decor, "Tool", Vector3.new(0.15, rng:NextNumber(1.4, 2.6), 0.35), CFrame.new(W / 2 - 0.35, FY + 7.5 + rng:NextNumber(-1.5, 1.5), z) * CFrame.Angles(math.rad(rng:NextNumber(-20, 20)), 0, 0), c, M.Metal, deco())
	end
	local vise = part(decor, "Vise", Vector3.new(1, 0.9, 1.4), CFrame.new(W / 2 - 2.6, FY + 4.15, -3), "2F6DB5", M.Metal, deco())
	vise.CastShadow = true
	for _, z in ipairs({ -14, 16 }) do
		part(map, "MetalShelf", Vector3.new(2.4, 9, 8), CFrame.new(W / 2 - 1.4, FY + 4.5, z), "5E6878", M.Metal)
		for row = 0, 2 do
			for k = 0, 3 do
				cyl(decor, "PaintCan", 1, 1.2, Vector3.new(W / 2 - 2.8, FY + 1.4 + row * 3, z - 2.7 + k * 1.8),
					({ "E5484D", "2F6DB5", "FFC72C", "3DBE6A" })[(row + k) % 4 + 1], M.Metal, deco())
			end
		end
	end
	-- tyre stacks and oil drums (static) along the back wall
	for _, x in ipairs({ 6, 9.5 }) do
		for k = 0, 3 do
			cyl(map, "Tyre", 3, 1, Vector3.new(x, FY + 0.5 + k * 1, D / 2 - 2.5), "1A1A1A", M.Rubber)
		end
	end
	for _, x in ipairs({ 16, 18.4, 20.8 }) do
		cyl(map, "Drum", 2.2, 3.4, Vector3.new(x, FY + 1.7, D / 2 - 2), x == 18.4 and "3DBE6A" or "E5484D", M.Metal)
		cyl(decor, "DrumRing", 2.3, 0.15, Vector3.new(x, FY + 2.4, D / 2 - 2), "1B2A4E", M.Metal, deco())
	end
	-- mud tracked in from the door (decal-free: flat dark patches, purely visual)
	for i = 1, 10 do
		part(decor, "MudPrint", Vector3.new(0.9, 0.02, 1.4), CFrame.new(rng:NextNumber(-8, 8), FY + 0.012, -D / 2 + 2 + i * 1.6) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), "6E4E30", M.Mud, deco())
	end

	-- DUMPSTER: a big green skip by the roller door
	local dump = Instance.new("Model")
	dump.Name = "Dumpster"
	local dr = part(dump, "Dumpster_Root", Vector3.new(6, 3.6, 3.6), CFrame.new(20, FY + 1.8, -D / 2 + 3), "2F7D4A", M.Metal)
	part(dump, "Dumpster_Lip", Vector3.new(6.3, 0.3, 3.9), CFrame.new(20, FY + 3.65, -D / 2 + 3), "26663C", M.Metal)
	dump.PrimaryPart = dr
	dump.Parent = map
	spawnsAt(map, { Vector3.new(-3, FY + 0.5, -D / 2 + 5), Vector3.new(3, FY + 0.5, -D / 2 + 5) })

	-- FURNITURE OBJECTIVES (6; the ToolChest is Heavy)
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = map
	piece(furniture, "ToolChest", "Heavy", CFrame.new(8, FY + 2.1, -2), function(m)
		local root = part(m, "ToolChest_Root", Vector3.new(4.4, 3.4, 2.2), CFrame.new(), "E5484D", M.Metal)
		for i = 0, 3 do
			part(m, "ToolChest_Drawer" .. i, Vector3.new(4, 0.08, 0.1), CFrame.new(0, -1.2 + i * 0.8, -1.12), "C9CED6", M.Metal)
		end
		for _, x in ipairs({ -1.9, 1.9 }) do
			for _, z in ipairs({ -0.8, 0.8 }) do
				part(m, "ToolChest_Wheel", Vector3.new(0.3, 0.8, 0.8), CFrame.new(x, -2.0, z), "1A1A1A", M.Rubber, { Shape = Enum.PartType.Cylinder })
			end
		end
		return root
	end)
	piece(furniture, "Workstool", "Light", CFrame.new(-4, FY + 0.15, -6), function(m)
		local root = cyl(m, "Workstool_Root", 1.8, 0.3, Vector3.zero, "5E6878", M.Metal)
		cyl(m, "Workstool_Pole", 0.35, 2, Vector3.new(0, 1.15, 0), "5E6878", M.Metal)
		cyl(m, "Workstool_Seat", 1.7, 0.45, Vector3.new(0, 2.3, 0), "2F6DB5", M.SmoothPlastic)
		return root
	end)
	piece(furniture, "TireStack", "Medium", CFrame.new(-2, FY + 0.5, 6), function(m)
		local root = cyl(m, "TireStack_Root", 3, 1, Vector3.zero, "1A1A1A", M.Rubber)
		cyl(m, "TireStack_Top", 3, 1, Vector3.new(0, 1, 0), "1A1A1A", M.Rubber)
		cyl(m, "TireStack_Rim", 1.6, 2.04, Vector3.new(0, 0.5, 0), "C9CED6", M.Metal)
		return root
	end)
	piece(furniture, "OilDrum", "Medium", CFrame.new(14, FY + 1.7, 4), function(m)
		local root = cyl(m, "OilDrum_Root", 2.2, 3.4, Vector3.zero, "2F6DB5", M.Metal)
		cyl(m, "OilDrum_Ring", 2.3, 0.15, Vector3.new(0, 0.6, 0), "1B2A4E", M.Metal)
		cyl(m, "OilDrum_Ring2", 2.3, 0.15, Vector3.new(0, -0.6, 0), "1B2A4E", M.Metal)
		return root
	end)
	piece(furniture, "Creeper", "Light", CFrame.new(-8, FY + 0.55, 2), function(m)
		local root = part(m, "Creeper_Root", Vector3.new(1.8, 0.25, 4), CFrame.new(), "FFC72C", M.SmoothPlastic)
		part(m, "Creeper_Pad", Vector3.new(1.4, 0.2, 1.2), CFrame.new(0, 0.2, 1.3), "1B2A4E", M.Fabric)
		for _, x in ipairs({ -0.7, 0.7 }) do
			for _, z in ipairs({ -1.6, 1.6 }) do
				ball(m, "Creeper_Caster", 0.4, Vector3.new(x, -0.3, z), "1A1A1A", M.Rubber)
			end
		end
		return root
	end)
	piece(furniture, "SawHorse", "Medium", CFrame.new(2, FY + 2.4, -10), function(m)
		local root = part(m, "SawHorse_Root", Vector3.new(5, 0.4, 0.6), CFrame.new(), "C98A4B", M.Wood)
		for _, x in ipairs({ -2, 2 }) do
			for _, s in ipairs({ -1, 1 }) do
				part(m, "SawHorse_Leg", Vector3.new(0.3, 2.4, 0.3), CFrame.new(x, -1.15, s * 0.45) * CFrame.Angles(math.rad(s * 14), 0, 0), "9C6434", M.Wood)
			end
		end
		return root
	end)
	map.WorldPivot = floor.CFrame
	map.Parent = maps

	return trashSet("GarageTrash", {
		OilCan = function(m)
			local root = part(m, "Can", Vector3.new(0.8, 1.1, 0.5), CFrame.new(), "E5484D", M.Metal)
			cyl(m, "Spout", 0.2, 0.5, Vector3.new(0.25, 0.75, 0), "C9CED6", M.Metal)
			return root
		end,
		Wrench = function(m)
			local root = part(m, "Handle", Vector3.new(1.6, 0.15, 0.3), CFrame.new(), "C9CED6", M.Metal)
			part(m, "Jaw", Vector3.new(0.4, 0.15, 0.6), CFrame.new(0.9, 0, 0), "C9CED6", M.Metal)
			return root
		end,
		Rag = function(m)
			return part(m, "Rag", Vector3.new(1.1, 0.2, 0.9), CFrame.new(), "6E4E30", M.Fabric)
		end,
		SodaCan = function(m)
			return cyl(m, "Can", 0.5, 0.9, Vector3.zero, "2F6DB5", M.Metal)
		end,
		SparkBox = function(m)
			local root = part(m, "Box", Vector3.new(0.9, 0.6, 0.6), CFrame.new(), "FFC72C", M.SmoothPlastic)
			part(m, "Label", Vector3.new(0.6, 0.3, 0.02), CFrame.new(0, 0, -0.31), "1B2A4E", M.SmoothPlastic)
			return root
		end,
	})
end

local a = buildMansion()
task.wait()
local b = buildGarage()
local function count(m) local n = 0 for _ in ipairs(m:GetDescendants()) do n += 1 end return n end
return ("HauntedMansion %d instances (%d furniture), SpookyTrash %d; MuddyGarage %d instances (%d furniture), GarageTrash %d"):format(
	count(maps.HauntedMansion), #maps.HauntedMansion.Furniture:GetChildren(), a,
	count(maps.MuddyGarage), #maps.MuddyGarage.Furniture:GetChildren(), b)
