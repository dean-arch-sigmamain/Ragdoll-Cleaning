-- Emberwing terrain builder. Run in Studio Edit via execute_luau.
-- Set ROWS to a range of chunk rows (1..10) to build in parts; row 1 also clears terrain.
-- Layout: village plateau at (0,0), castle hill at (260,-200), river near x=-200, mountain ring at the edge.
local ROWS = ROWS or {1, 10}
local T = workspace.Terrain
local VOX, HALF, CH = 4, 640, 128
local YMIN, YMAX, WATER = -24, 232, -4
local NY = (YMAX - YMIN) / VOX

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function riverX(z) return -200 + 50 * math.sin(z / 140) end

local function height(x, z)
	local n = math.noise(x / 180, z / 180, 0.3) * 10 + math.noise(x / 60, z / 60, 7.1) * 3
	local h = 4 + n
	local dv = math.sqrt(x * x + z * z)
	h = h + (2 - h) * (1 - smooth(110, 180, dv)) -- flat village plateau
	local hill = 1 - smooth(60, 160, math.sqrt((x - 260) ^ 2 + (z + 200) ^ 2))
	h = h * (1 - hill) + 36 * hill -- flat-topped castle hill
	local m = smooth(380, 600, math.max(math.abs(x), math.abs(z)))
	h = h + m * (140 + math.noise(x / 90, z / 90, 3.3) * 60) -- mountain ring
	local dr = math.abs(x - riverX(z))
	h = h - (1 - smooth(14, 34, dr)) * (h - (WATER - 6)) * (1 - m) -- river bed
	return h, dr, dv
end

local M = Enum.Material
local function material(x, z, h, dr, dv)
	local slope = math.max(math.abs(height(x + VOX, z) - h), math.abs(height(x, z + VOX) - h)) / VOX
	if h < WATER + 1 then return M.Sand end
	if h > 150 then return M.Snow end
	if slope > 0.9 or h > 70 then return M.Rock end
	if dr < 30 then return M.Ground end
	if dv < 110 then return M.LeafyGrass end
	return M.Grass
end

if ROWS[1] == 1 then T:Clear() end
T.WaterWaveSize, T.WaterWaveSpeed, T.WaterTransparency = 0.08, 6, 0.6
T.WaterColor = Color3.fromRGB(46, 110, 120)

local n = HALF * 2 / CH
for cz = ROWS[1], ROWS[2] do
	for cx = 1, n do
		local x0, z0 = -HALF + (cx - 1) * CH, -HALF + (cz - 1) * CH
		local mats, occ = {}, {}
		local NX = CH / VOX
		for ix = 1, NX do
			mats[ix], occ[ix] = {}, {}
			for iy = 1, NY do mats[ix][iy], occ[ix][iy] = {}, {} end
			for iz = 1, NX do
				local x, z = x0 + (ix - 0.5) * VOX, z0 + (iz - 0.5) * VOX
				local h, dr, dv = height(x, z)
				local mat = material(x, z, h, dr, dv)
				for iy = 1, NY do
					local yc = YMIN + (iy - 0.5) * VOX
					local o = math.clamp((h - (yc - VOX / 2)) / VOX, 0, 1)
					if o > 0 then
						mats[ix][iy][iz], occ[ix][iy][iz] = mat, o
					elseif yc < WATER then
						mats[ix][iy][iz], occ[ix][iy][iz] = M.Water, 1
					else
						mats[ix][iy][iz], occ[ix][iy][iz] = M.Air, 0
					end
				end
			end
		end
		local region = Region3.new(Vector3.new(x0, YMIN, z0), Vector3.new(x0 + CH, YMAX, z0 + CH)):ExpandToGrid(VOX)
		T:WriteVoxels(region, VOX, mats, occ)
		task.wait()
	end
end
return "terrain rows " .. ROWS[1] .. "-" .. ROWS[2] .. " done"
