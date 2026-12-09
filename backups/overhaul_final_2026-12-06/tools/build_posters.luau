-- Phase 21: humorous cleaning posters on the empty navy wall frames of the lobby (run in Studio Edit).
-- The frames come from tools/blender_lobby_decor.py panels(); Studio x = -Blender x, z = Blender y,
-- y = Blender z. Only frames you can actually see (nothing in front of them) get a poster.
-- Re-running replaces the old posters (folder Lobby.Posters).
local lobby = workspace:WaitForChild("Lobby")
local old = lobby:FindFirstChild("Posters")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "Posters"

local POSTERS = {
	{ "EMPLOYEE OF THE MONTH", "NOBODY", "(again)", "FFC72C", "1B2B4B", "🏆" },
	{ "SLIPPERY WHEN WET", "so is everything else", nil, "FFD43B", "1B2B4B", "⚠️" },
	{ "KEEP YOUR MOP CLOSE", "and your bucket closer", nil, "3E9BE5", "FFFFFF", "🧹" },
	{ "CLEANLINESS IS NEXT TO", "JANITOR-NESS", nil, "3DBE6A", "FFFFFF", "🧼" },
	{ "DAYS WITHOUT A SLIP", "0", nil, "EF5157", "FFFFFF", "🍌" },
	{ "IF IT'S STICKY", "DON'T ASK", nil, "9B5DE5", "FFFFFF", "🤢" },
	{ "MOP 'TIL YOU DROP", "then mop that too", nil, "FF7A1A", "FFFFFF", "🪣" },
	{ "FLOORS DON'T CLEAN THEMSELVES", "we checked", nil, "1C6FD1", "FFFFFF", "🧽" },
}

-- frame centres (Studio coords) and the direction the frame faces (into the room)
local frames = {}
local function panels(wall, lo, hi, holes)
	local a = lo + 3.5
	while a < hi - 3 do
		local z = 4.5 -- eye-level row only
		local blocked = false
		for _, h in ipairs(holes) do
			if h[1] - 3 < a and a < h[2] + 3 and h[3] - 2.6 < z and z < h[4] + 2.6 then blocked = true end
		end
		if not blocked then
			if wall == "back" then table.insert(frames, { Vector3.new(-a, z, 23.96), Vector3.new(0, 0, -1) })
			elseif wall == "left" then table.insert(frames, { Vector3.new(31.96, z, a), Vector3.new(-1, 0, 0) })
			elseif wall == "right" then table.insert(frames, { Vector3.new(-31.96, z, a), Vector3.new(1, 0, 0) })
			else table.insert(frames, { Vector3.new(-a, z, -23.96), Vector3.new(0, 0, 1) }) end
		end
		a += 6.4
	end
end
panels("back", -32, 32, { { -5, 5, 0, 13.3 }, { -28.5, -11.5, 2.5, 11.5 }, { 14.5, 29.5, 0, 9 } })
panels("left", -24, 24, { { -12.2, -3.8, 0, 7 } })
panels("right", -24, 24, {})
panels("front", -32, 32, { { -5, 5, 0, 12 }, { -47.5, 3.5, 5, 11 } })

-- visible = a ray from 4 studs in front of the frame reaches the wall area without hitting anything else
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { folder }
local visible = {}
for _, f in ipairs(frames) do
	local ok = true
	for _, off in ipairs({ Vector3.new(0, 1.6, 0), Vector3.new(0, -1.6, 0), Vector3.zero }) do
		local from = f[1] + f[2] * 4 + off
		local hit = workspace:Raycast(from, -f[2] * 4.6, params)
		if not hit or (hit.Position - (f[1] + off)).Magnitude > 0.6 then ok = false end
	end
	if ok then table.insert(visible, f) end
end

-- spread the posters over the visible frames
local n = math.min(#POSTERS, #visible)
for i = 1, n do
	local f = visible[math.floor((i - 1) * #visible / n) + 1]
	local p = POSTERS[i]
	local part = Instance.new("Part")
	part.Name = "Poster" .. i
	part.Size = Vector3.new(4.6, 4.4, 0.06)
	part.CFrame = CFrame.lookAt(f[1] + f[2] * 0.08, f[1] + f[2] * 2) * CFrame.Angles(0, 0, math.rad(((i % 3) - 1) * 2)) -- slightly crooked, like real posters
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.Cardboard
	part.Color = Color3.fromHex(p[4])
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.CanvasSize = Vector2.new(460, 440)
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.LightInfluence = 0.6
	g.Parent = part
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromHex(p[4])
	bg.Parent = g
	local inner = Instance.new("Frame") -- white inner border
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.new(1, -28, 1, -28)
	inner.BackgroundTransparency = 1
	local st = Instance.new("UIStroke")
	st.Color = Color3.new(1, 1, 1)
	st.Thickness = 6
	st.Parent = inner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 18)
	c.Parent = inner
	inner.Parent = bg
	local fg = Color3.fromHex(p[5])
	local function label(text, y, h, font, color)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0, 36, 0, y)
		t.Size = UDim2.new(1, -72, 0, h)
		t.Font = font
		t.Text = text
		t.TextScaled = true
		t.TextColor3 = color or fg
		t.TextWrapped = true
		t.Parent = bg
		local s = Instance.new("UIStroke")
		s.Color = Color3.fromHex("1B2B4B")
		s.Thickness = fg == Color3.new(1, 1, 1) and 3 or 0
		s.Enabled = fg == Color3.new(1, 1, 1)
		s.Parent = t
		return t
	end
	label(p[6], 34, 110, Enum.Font.FredokaOne, Color3.new(1, 1, 1))
	label(p[1], 150, 96, Enum.Font.GothamBlack)
	label(p[2], 252, p[2]:len() <= 8 and 110 or 70, Enum.Font.FredokaOne)
	if p[3] then label(p[3], 366, 40, Enum.Font.GothamBold) end
	part.Parent = folder
end
folder.Parent = lobby
return ("%d frames, %d visible, %d posters"):format(#frames, #visible, n)
