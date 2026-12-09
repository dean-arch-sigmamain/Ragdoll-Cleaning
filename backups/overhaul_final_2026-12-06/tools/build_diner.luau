-- Phase 22: builds ServerStorage.Maps.TrashedDiner (+ ServerStorage.Props.FoodTrash) in Studio Edit.
-- Same structure ShiftService / InteractionService expect from MessyBedroom:
--   Floor (BasePart, mess spawns on it), Spawns (Parts), Dumpster (Model, PrimaryPart),
--   Furniture (Models with PrimaryPart, Objective = true, Category), everything else static.
-- Re-running replaces the old build. Room: 48 x 36 studs, dining room in front, kitchen behind the counter.
local ServerStorage = game:GetService("ServerStorage")
local maps = ServerStorage:WaitForChild("Maps")
if maps:FindFirstChild("TrashedDiner") then maps.TrashedDiner:Destroy() end

local hex = Color3.fromHex
local M = Enum.Material
local map = Instance.new("Model")
map.Name = "TrashedDiner"

local function part(parent, name, size, cf, color, mat, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = typeof(color) == "string" and hex(color) or color
	p.Material = mat or M.SmoothPlastic
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(props or {}) do p[k] = v end
	p.Parent = parent
	return p
end
local function cyl(parent, name, d, h, pos, color, mat, props)
	-- upright cylinder (Roblox cylinders run along X)
	return part(parent, name, Vector3.new(h, d, d), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), color, mat,
		(function() local t = props or {} t.Shape = Enum.PartType.Cylinder return t end)())
end
local function deco(props) -- static decoration: no collisions or raycasts (mess spawns ignore it)
	local t = props or {}
	t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = false, false, false, t.CastShadow or false
	return t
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

local W, D, H = 48, 36, 13 -- inner width (x), depth (z), wall height
local FY = 0.4 -- floor top

-- FLOOR + checkerboard -------------------------------------------------------------------
local floor = part(map, "Floor", Vector3.new(W, 0.4, D), CFrame.new(0, 0.2, 0), "F4F1EA", M.Marble)
local decor = Instance.new("Folder")
decor.Name = "Decor"
decor.Parent = map
for ix = 0, W / 4 - 1 do
	for iz = 0, D / 4 - 1 do
		local z = -D / 2 + 2 + iz * 4
		if (ix + iz) % 2 == 0 and z < 8 then
			part(decor, "Tile", Vector3.new(4, 0.02, 4), CFrame.new(-W / 2 + 2 + ix * 4, FY + 0.01, z), "2B2D3A", M.SmoothPlastic, deco())
		end
	end
end
part(decor, "KitchenFloor", Vector3.new(W, 0.02, 10), CFrame.new(0, FY + 0.01, 13), "C9D1DC", M.Slate, deco())

-- WALLS: cream upper wall, red lower band, chrome trim --------------------------------------
local walls = {
	{ "WallBack", Vector3.new(W + 2, H, 1), Vector3.new(0, H / 2 + 0.4, D / 2 + 0.5) },
	{ "WallFront", Vector3.new(W + 2, H, 1), Vector3.new(0, H / 2 + 0.4, -D / 2 - 0.5) },
	{ "WallLeft", Vector3.new(1, H, D), Vector3.new(W / 2 + 0.5, H / 2 + 0.4, 0) },
	{ "WallRight", Vector3.new(1, H, D), Vector3.new(-W / 2 - 0.5, H / 2 + 0.4, 0) },
}
for _, w in ipairs(walls) do
	part(map, w[1], w[2], CFrame.new(w[3]), "FFF1D0", M.Plaster)
end
-- red lower band + chrome trim on the inner face of every wall
for _, b in ipairs({
	{ "Back", Vector3.new(W, 0, 0.1), Vector3.new(0, 0, D / 2 - 0.05), Vector3.new(0, 0, -1) },
	{ "Front", Vector3.new(W, 0, 0.1), Vector3.new(0, 0, -D / 2 + 0.05), Vector3.new(0, 0, 1) },
	{ "Left", Vector3.new(0.1, 0, D), Vector3.new(W / 2 - 0.05, 0, 0), Vector3.new(-1, 0, 0) },
	{ "Right", Vector3.new(0.1, 0, D), Vector3.new(-W / 2 + 0.05, 0, 0), Vector3.new(1, 0, 0) },
}) do
	part(decor, b[1] .. "Band", b[2] + Vector3.new(0, 4, 0), CFrame.new(b[3] + Vector3.new(0, FY + 2, 0)), "D8333A", M.SmoothPlastic, deco())
	part(decor, b[1] .. "Trim", b[2] + Vector3.new(0, 0.35, 0) + b[4]:Abs() * 0.1, CFrame.new(b[3] + b[4] * 0.05 + Vector3.new(0, FY + 4.15, 0)), "C9CED6", M.Metal, deco())
end
part(map, "Ceiling", Vector3.new(W + 2, 0.4, D + 2), CFrame.new(0, H + 0.6, 0), "FFFFFF", M.Plaster)
for _, x in ipairs({ -14, 0, 14 }) do
	for _, z in ipairs({ -9, 4 }) do
		local lamp = part(decor, "CeilingLamp", Vector3.new(5, 0.2, 2), CFrame.new(x, H + 0.3, z), "FFF4D6", M.Neon, deco())
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color = 22, 0.9, hex("FFF1D6")
		l.Parent = lamp
	end
end

-- FRONT: door, windows, OPEN sign ---------------------------------------------------------------
part(map, "Door", Vector3.new(6, 9, 0.3), CFrame.new(0, FY + 4.5, -D / 2 + 0.1), "9FC9E8", M.Glass, { Transparency = 0.3 })
part(decor, "DoorFrame", Vector3.new(6.6, 9.4, 0.25), CFrame.new(0, FY + 4.6, -D / 2 + 0.05), "C9CED6", M.Metal, deco())
for _, x in ipairs({ -14, 14 }) do
	part(map, "Window", Vector3.new(10, 5, 0.3), CFrame.new(x, FY + 7, -D / 2 + 0.1), "2C3E5C", M.Glass, { Transparency = 0.2 })
	part(decor, "WindowFrame", Vector3.new(10.6, 5.6, 0.2), CFrame.new(x, FY + 7, -D / 2 + 0.04), "C9CED6", M.Metal, deco())
end
local open = part(decor, "OpenSign", Vector3.new(4, 1.6, 0.15), CFrame.new(-14, FY + 8.2, -D / 2 + 0.4), "1B2B4B", M.SmoothPlastic, deco())
sign(open, Enum.NormalId.Back, { { "OPEN", 1, "FF5A7A" } })

-- COUNTER with stools ----------------------------------------------------------------------------
local CZ = 8 -- counter centre line
part(map, "Counter", Vector3.new(30, 3.4, 2.6), CFrame.new(-7, FY + 1.7, CZ), "D8333A", M.SmoothPlastic)
part(map, "CounterTop", Vector3.new(30.6, 0.35, 3.2), CFrame.new(-7, FY + 3.55, CZ), "F4F1EA", M.Marble)
part(decor, "CounterTrim", Vector3.new(30.2, 0.3, 2.7), CFrame.new(-7, FY + 3.2, CZ), "C9CED6", M.Metal, deco())
for i = 0, 5 do
	local x = -19 + i * 4.8
	cyl(map, "StoolPole", 0.4, 2.2, Vector3.new(x, FY + 1.1, CZ - 2.6), "C9CED6", M.Metal)
	cyl(map, "StoolSeat", 1.8, 0.45, Vector3.new(x, FY + 2.4, CZ - 2.6), "D8333A", M.SmoothPlastic)
	cyl(decor, "StoolBase", 1.4, 0.15, Vector3.new(x, FY + 0.08, CZ - 2.6), "C9CED6", M.Metal, deco())
end
-- order-up sign over the counter
local orderUp = part(decor, "OrderUpSign", Vector3.new(12, 2.2, 0.3), CFrame.new(-7, FY + 9.6, CZ + 0.4), "1B2B4B", M.SmoothPlastic, deco())
sign(orderUp, Enum.NormalId.Front, { { "GREASY SPOON DINER", 0.62, "FFC72C" }, { "cleaning crew wanted. again.", 0.38, "FFFFFF", Enum.Font.GothamBold } })
for _, x in ipairs({ -12.5, -1.5 }) do
	part(decor, "SignChain", Vector3.new(0.12, 2.8, 0.12), CFrame.new(x, FY + 12.1, CZ + 0.4), "6E7686", M.Metal, deco())
end

-- KITCHEN (behind the counter, open on the right) -------------------------------------------------
local KZ = D / 2 - 1.8
part(map, "Stove", Vector3.new(6, 3.6, 3), CFrame.new(-17, FY + 1.8, KZ), "4A4F5C", M.DiamondPlate)
for i, o in ipairs({ Vector3.new(-1.4, 0, -0.6), Vector3.new(1.4, 0, -0.6), Vector3.new(-1.4, 0, 0.6), Vector3.new(1.4, 0, 0.6) }) do
	cyl(decor, "Burner" .. i, 1.2, 0.12, Vector3.new(-17, FY + 3.66, KZ) + o, "1A1A1A", M.Metal, deco())
end
part(map, "Hood", Vector3.new(6.6, 2, 3.4), CFrame.new(-17, FY + 9, KZ), "B8BEC8", M.Metal)
part(decor, "HoodPipe", Vector3.new(1.6, H - 10, 1.6), CFrame.new(-17, FY + 10 + (H - 10) / 2, KZ + 0.4), "B8BEC8", M.Metal, deco())
part(map, "Fridge", Vector3.new(4.2, 8.4, 3), CFrame.new(-9, FY + 4.2, KZ), "EDEFF2", M.Metal)
part(decor, "FridgeHandle", Vector3.new(0.25, 3, 0.3), CFrame.new(-7.4, FY + 5, KZ - 1.6), "6E7686", M.Metal, deco())
part(decor, "FridgeSplit", Vector3.new(4.22, 0.1, 3.02), CFrame.new(-9, FY + 5.6, KZ), "6E7686", M.Metal, deco())
part(map, "Sink", Vector3.new(6, 3.4, 3), CFrame.new(-1, FY + 1.7, KZ), "B8BEC8", M.Metal)
part(decor, "SinkBasin", Vector3.new(3.4, 0.1, 1.8), CFrame.new(-1, FY + 3.42, KZ), "6E7686", M.Metal, deco())
part(decor, "Faucet", Vector3.new(0.3, 1.4, 0.3), CFrame.new(-1, FY + 4.1, KZ + 1.1), "C9CED6", M.Metal, deco())
part(map, "Fryer", Vector3.new(4, 3.6, 3), CFrame.new(6, FY + 1.8, KZ), "4A4F5C", M.Metal)
part(decor, "FryerOil", Vector3.new(3.2, 0.1, 2.2), CFrame.new(6, FY + 3.62, KZ), "E2B53A", M.Glass, deco({ Transparency = 0.1 }))
part(map, "PrepTable", Vector3.new(7, 3.4, 2.6), CFrame.new(-12, FY + 1.7, 12.4), "B8BEC8", M.Metal)
for i = 0, 3 do -- stacked plates on the prep table
	cyl(decor, "Plate", 1.3, 0.12, Vector3.new(-14 + i * 1.5, FY + 3.5, 12.4), "FFFFFF", M.SmoothPlastic, deco())
end
part(map, "ShelfBack", Vector3.new(8, 0.3, 1.4), CFrame.new(14, FY + 6.5, D / 2 - 0.7), "8B5A2B", M.Wood)
for i = 0, 4 do
	part(decor, "Can", Vector3.new(0.9, 1.3, 0.9), CFrame.new(10.8 + i * 1.6, FY + 7.3, D / 2 - 0.7), ({ "D8333A", "FFC72C", "3DBE6A", "3E9BE5", "FF7A1A" })[i + 1], M.SmoothPlastic, deco())
end

-- BOOTHS along the left wall (+x) --------------------------------------------------------------------
for b, z in ipairs({ -12, -3 }) do
	local x = W / 2 - 3.4
	for _, s in ipairs({ -1, 1 }) do
		local bz = z + s * 2.9
		part(map, "BoothSeat" .. b, Vector3.new(6.4, 1.8, 1.8), CFrame.new(x, FY + 0.9, bz), "D8333A", M.Fabric)
		part(map, "BoothBack" .. b, Vector3.new(6.4, 4.4, 0.8), CFrame.new(x, FY + 2.2, bz + s * 1.2), "B5262D", M.Fabric)
		part(decor, "BoothPiping" .. b, Vector3.new(6.5, 0.25, 0.9), CFrame.new(x, FY + 4.45, bz + s * 1.2), "C9CED6", M.Metal, deco())
	end
	part(map, "BoothTable" .. b, Vector3.new(5.6, 0.3, 3), CFrame.new(x, FY + 3.1, z), "F4F1EA", M.Marble)
	part(map, "BoothLeg" .. b, Vector3.new(0.5, 2.9, 0.5), CFrame.new(x, FY + 1.45, z), "C9CED6", M.Metal)
	-- napkin holder + ketchup / mustard on every booth table
	part(decor, "Napkins", Vector3.new(0.8, 0.7, 0.5), CFrame.new(x + 1.6, FY + 3.6, z), "C9CED6", M.Metal, deco())
	cyl(decor, "Ketchup", 0.45, 0.9, Vector3.new(x + 0.6, FY + 3.7, z + 0.3), "D8333A", M.SmoothPlastic, deco())
	cyl(decor, "Mustard", 0.45, 0.9, Vector3.new(x + 0.6, FY + 3.7, z - 0.3), "FFC72C", M.SmoothPlastic, deco())
end

-- JUKEBOX in the front-right corner ------------------------------------------------------------------
part(map, "Jukebox", Vector3.new(3.4, 5.4, 2.2), CFrame.new(-W / 2 + 2.2, FY + 2.7, -D / 2 + 2), "8B5A2B", M.Wood)
part(decor, "JukeboxGlow", Vector3.new(2.8, 2.2, 0.2), CFrame.new(-W / 2 + 2.2, FY + 4.2, -D / 2 + 3.05), "FF7AC8", M.Neon, deco())
part(decor, "JukeboxGrill", Vector3.new(2.6, 1.6, 0.2), CFrame.new(-W / 2 + 2.2, FY + 1.6, -D / 2 + 3.05), "C9CED6", M.Metal, deco())

-- DUMPSTER (front-left, inside the door) -------------------------------------------------------------
local dump = Instance.new("Model")
dump.Name = "Dumpster"
local dr = part(dump, "Dumpster_Root", Vector3.new(4, 3.4, 3), CFrame.new(8, FY + 1.7, -D / 2 + 1.9), "2F7D4A", M.Metal)
part(dump, "Dumpster_Lid", Vector3.new(4.2, 0.3, 3.2), CFrame.new(8, FY + 3.55, -D / 2 + 1.9), "26663C", M.Metal)
dump.PrimaryPart = dr
dump.Parent = map

-- SPAWNS (by the door) ------------------------------------------------------------------------------
local spawns = Instance.new("Folder")
spawns.Name = "Spawns"
for i, x in ipairs({ -3, 3 }) do
	part(spawns, "Spawn" .. i, Vector3.new(2, 1, 2), CFrame.new(x, FY + 0.5, -D / 2 + 4), "FFFFFF", M.Plastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
end
spawns.Parent = map

-- FURNITURE OBJECTIVES (each a different shape, so no piece fits another's outline) ------------------
local furniture = Instance.new("Folder")
furniture.Name = "Furniture"
furniture.Parent = map
local function piece(name, category, cf, build)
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
	m.Parent = furniture
end
-- RoundTable: the root is the heavy base disc
-- (overhaul: tables scaled to janitor size, 3.4 wide and waist high, so they no longer block the first-person view)
piece("RoundTable", "Medium", CFrame.new(-6, FY + 0.15, -6), function(m)
	local root = cyl(m, "RoundTable_Root", 2.2, 0.3, Vector3.zero, "C9CED6", M.Metal)
	cyl(m, "RoundTable_Pole", 0.45, 2.4, Vector3.new(0, 1.35, 0), "C9CED6", M.Metal)
	cyl(m, "RoundTable_Top", 3.4, 0.3, Vector3.new(0, 2.65, 0), "D8333A", M.SmoothPlastic)
	cyl(m, "RoundTable_Rim", 3.56, 0.12, Vector3.new(0, 2.5, 0), "C9CED6", M.Metal)
	return root
end)
-- SquareTable on four legs
piece("SquareTable", "Medium", CFrame.new(6, FY + 2.65, -6), function(m)
	local root = part(m, "SquareTable_Root", Vector3.new(3.4, 0.3, 3.4), CFrame.new(), "3E9BE5", M.SmoothPlastic)
	for i, o in ipairs({ Vector3.new(-1.4, 0, -1.4), Vector3.new(1.4, 0, -1.4), Vector3.new(-1.4, 0, 1.4), Vector3.new(1.4, 0, 1.4) }) do
		part(m, "SquareTable_Leg" .. i, Vector3.new(0.3, 2.5, 0.3), CFrame.new(o + Vector3.new(0, -1.4, 0)), "C9CED6", M.Metal)
	end
	return root
end)
-- Chair with a back
piece("DinerChair", "Light", CFrame.new(-6, FY + 2, -10.4), function(m)
	local root = part(m, "DinerChair_Root", Vector3.new(2.2, 0.4, 2.2), CFrame.new(), "D8333A", M.Fabric)
	part(m, "DinerChair_Back", Vector3.new(2.2, 2.4, 0.3), CFrame.new(0, 1.4, -1.0), "D8333A", M.Fabric)
	for i, o in ipairs({ Vector3.new(-0.9, 0, -0.9), Vector3.new(0.9, 0, -0.9), Vector3.new(-0.9, 0, 0.9), Vector3.new(0.9, 0, 0.9) }) do
		part(m, "DinerChair_Leg" .. i, Vector3.new(0.25, 1.8, 0.25), CFrame.new(o + Vector3.new(0, -1.1, 0)), "C9CED6", M.Metal)
	end
	return root
end)
-- Round stool
piece("Stool", "Light", CFrame.new(6, FY + 0.1, -10.2), function(m)
	local root = cyl(m, "Stool_Root", 1.6, 0.2, Vector3.zero, "C9CED6", M.Metal)
	cyl(m, "Stool_Pole", 0.35, 2.2, Vector3.new(0, 1.2, 0), "C9CED6", M.Metal)
	cyl(m, "Stool_Seat", 1.9, 0.45, Vector3.new(0, 2.4, 0), "3DBE6A", M.Fabric)
	return root
end)
-- Two-seat bench
piece("Bench", "Medium", CFrame.new(0, FY + 1.6, 1.5), function(m)
	local root = part(m, "Bench_Root", Vector3.new(6, 0.4, 1.8), CFrame.new(), "FFC72C", M.Wood)
	part(m, "Bench_Back", Vector3.new(6, 1.8, 0.3), CFrame.new(0, 1.1, 0.85), "FFC72C", M.Wood)
	for i, x in ipairs({ -2.6, 2.6 }) do
		part(m, "Bench_Leg" .. i, Vector3.new(0.4, 1.4, 1.6), CFrame.new(x, -0.9, 0), "8B5A2B", M.Wood)
	end
	return root
end)
-- Serving cart on wheels
piece("ServingCart", "Medium", CFrame.new(13, FY + 1.1, 3), function(m)
	local root = part(m, "ServingCart_Root", Vector3.new(3.4, 0.2, 2), CFrame.new(), "B8BEC8", M.Metal)
	part(m, "ServingCart_Top", Vector3.new(3.4, 0.2, 2), CFrame.new(0, 2.2, 0), "B8BEC8", M.Metal)
	for i, o in ipairs({ Vector3.new(-1.6, 0, -0.9), Vector3.new(1.6, 0, -0.9), Vector3.new(-1.6, 0, 0.9), Vector3.new(1.6, 0, 0.9) }) do
		part(m, "ServingCart_Post" .. i, Vector3.new(0.15, 2.4, 0.15), CFrame.new(o + Vector3.new(0, 1.1, 0)), "C9CED6", M.Metal)
		part(m, "ServingCart_Wheel" .. i, Vector3.new(0.35, 0.7, 0.7), CFrame.new(o + Vector3.new(0, -0.75, 0)), "1A1A1A", M.Rubber,
			{ Shape = Enum.PartType.Cylinder })
	end
	cyl(m, "ServingCart_Plate", 1.3, 0.12, Vector3.new(-0.6, 2.36, 0), "FFFFFF", M.SmoothPlastic)
	return root
end)

map.WorldPivot = floor.CFrame
map.Parent = maps

-- FOOD TRASH templates (ShiftService mixes these in for maps with TrashSet = "FoodTrash") -------------
local props = ServerStorage:WaitForChild("Props")
if props:FindFirstChild("FoodTrash") then props.FoodTrash:Destroy() end
local food = Instance.new("Folder")
food.Name = "FoodTrash"
local function trash(name, build)
	local m = Instance.new("Model")
	m.Name = name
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
	m.Parent = food
end
trash("Burger", function(m)
	local root = cyl(m, "Patty", 1.3, 0.3, Vector3.zero, "6B3A1E", M.SmoothPlastic)
	cyl(m, "BunTop", 1.4, 0.4, Vector3.new(0, 0.35, 0), "E0A050", M.SmoothPlastic)
	cyl(m, "Cheese", 1.4, 0.06, Vector3.new(0, 0.17, 0), "FFC72C", M.SmoothPlastic)
	cyl(m, "BunBottom", 1.4, 0.3, Vector3.new(0, -0.3, 0), "E0A050", M.SmoothPlastic)
	return root
end)
trash("Fries", function(m)
	local root = part(m, "Box", Vector3.new(0.9, 1.0, 0.6), CFrame.new(), "D8333A", M.SmoothPlastic)
	for i = 0, 4 do
		part(m, "Fry" .. i, Vector3.new(0.14, 0.8, 0.14), CFrame.new(-0.3 + i * 0.15, 0.65, (i % 2) * 0.12 - 0.06) * CFrame.Angles(0, 0, math.rad((i - 2) * 6)), "FFD43B", M.SmoothPlastic)
	end
	return root
end)
trash("SodaCup", function(m)
	local root = cyl(m, "Cup", 0.8, 1.3, Vector3.zero, "3E9BE5", M.SmoothPlastic)
	cyl(m, "Lid", 0.85, 0.1, Vector3.new(0, 0.7, 0), "FFFFFF", M.SmoothPlastic)
	part(m, "Straw", Vector3.new(0.1, 0.8, 0.1), CFrame.new(0.15, 1.1, 0) * CFrame.Angles(0, 0, math.rad(-12)), "EF5157", M.SmoothPlastic)
	return root
end)
trash("PizzaSlice", function(m)
	local root = Instance.new("WedgePart")
	root.Name = "Slice"
	root.Size = Vector3.new(0.15, 1.6, 1.4)
	root.Color = hex("F2C14E")
	root.Material = M.SmoothPlastic
	root.CFrame = CFrame.Angles(0, 0, math.rad(90))
	root.Parent = m
	part(m, "Crust", Vector3.new(1.65, 0.22, 0.25), CFrame.new(0, 0.02, -0.62), "C4843C", M.SmoothPlastic)
	cyl(m, "Pepperoni", 0.35, 0.05, Vector3.new(0.2, 0.1, -0.1), "B5262D", M.SmoothPlastic)
	return root
end)
trash("Takeout", function(m)
	local root = part(m, "Box", Vector3.new(1.0, 0.9, 0.9), CFrame.new(), "FFFFFF", M.SmoothPlastic)
	part(m, "Handle", Vector3.new(0.08, 0.4, 0.7), CFrame.new(0, 0.6, 0), "C9CED6", M.Metal)
	part(m, "Logo", Vector3.new(0.5, 0.3, 0.02), CFrame.new(0, 0, -0.46), "D8333A", M.SmoothPlastic)
	return root
end)
food.Parent = props

local n = 0
for _ in ipairs(map:GetDescendants()) do n += 1 end
return ("TrashedDiner built: %d instances, %d furniture, %d food trash"):format(n, #furniture:GetChildren(), #food:GetChildren())
