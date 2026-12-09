-- Builds the ScreenGui from the Figma "Ragdoll Janitor UI" file (tokens: Janitor Tokens).
-- Sizes use Scale + UIScale so it fits phones, tablets, PC and console.
local UI = {}

-- Phase 5 white / light-blue theme (Figma "Phase 5 - Light UI"). The old key names are kept as
-- roles so every screen follows the theme: navy = panel, navyLight = secondary surface/button,
-- yellow = primary button/fill (light blue), navyDeep/ink = dark navy text, gray = disabled.
local C = {
	navy = Color3.fromHex("FFFFFF"), -- white panels
	panel2 = Color3.fromHex("F1F7FF"), -- very light blue inner panels
	navyLight = Color3.fromHex("DDEEFF"), -- secondary buttons / selected rows
	navyDeep = Color3.fromHex("1B2B4B"), -- dark navy: text on buttons
	ink = Color3.fromHex("1B2B4B"), -- dark navy text
	title = Color3.fromHex("1C6FD1"), -- headings and accent text
	yellow = Color3.fromHex("4DB0FF"), -- primary light blue: every standard button, fills, selected state
	yellowDark = Color3.fromHex("2A8BE0"),
	border = Color3.fromHex("BFD0E6"), -- subtle blue-grey borders
	track = Color3.fromHex("DCE6F2"), -- empty bar / slider track
	white = Color3.new(1, 1, 1),
	gray = Color3.fromHex("C9D1DC"), -- disabled
	muted = Color3.fromHex("8B97AC"), -- disabled / locked text
	grayLight = Color3.fromHex("5E6E8C"), -- secondary text
	green = Color3.fromHex("22A65A"), -- success / cash
	red = Color3.fromHex("EF5157"), -- close / destructive only
	warm = Color3.fromHex("EAF4FF"),
	outline = Color3.fromHex("23417A"), -- bold cartoon outline around windows, panels and titles
	soap = Color3.fromHex("3A9BF0"), -- window header band
	sticker = Color3.fromHex("FFD43B"), -- wet-floor sign yellow
}
UI.Colors = C
local FONT = Enum.Font.FredokaOne
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

local Sfx = require(game:GetService("ReplicatedStorage").Shared.Sfx)
-- quiet click when the pointer moves onto a button, a deeper one when it is pressed (SoundConfig)
local function hoverClick() Sfx.Play("HoverClick") end
local function pressClick() Sfx.Play("PressClick") end
UI.HoverClick, UI.PressClick = hoverClick, pressClick
local LIP = 6 -- px of the darker 3D edge under every button
local UserInputService = game:GetService("UserInputService")
local function touchOnly() return UserInputService.TouchEnabled and not UserInputService.MouseEnabled end

local function shade(c, k) -- k<0 darker, k>0 lighter
	return k < 0 and c:Lerp(Color3.new(0, 0, 0), -k) or c:Lerp(Color3.new(1, 1, 1), k)
end
-- Soft vertical sheen: base colour at the top, a touch cooler at the bottom.
local SHEEN_LOW = Color3.fromRGB(218, 229, 245) -- darker lower edge on every surface
local function sheen(p, top)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1):Lerp(SHEEN_LOW, 1 - (top or 1)), SHEEN_LOW)
	g.Parent = p
	return g
end
-- Glossy reflection (Phase 5 button style): two transparent white diagonal lines on the right side,
-- the left one thicker, the right one thinner. One full-size overlay with a rotated UIGradient, so the
-- lines are clipped to the surface's own rounded corners. No horizontal shine line any more.
-- (Old callers pass inset/height/alpha; they are ignored so every glossy surface looks the same.)
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end
local REFLECTION = NumberSequence.new({
	kp(0, 1), kp(0.64, 1), kp(0.645, 0.6), kp(0.725, 0.6), kp(0.73, 1),
	kp(0.77, 1), kp(0.775, 0.68), kp(0.805, 0.68), kp(0.81, 1), kp(1, 1),
})
local function gloss(p)
	local f = Instance.new("Frame")
	f.Name = "Gloss"
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = p.ZIndex
	local pc = p:FindFirstChildOfClass("UICorner")
	if pc then pc:Clone().Parent = f end
	local g = Instance.new("UIGradient")
	g.Rotation = 24 -- leans like "/"
	g.Transparency = REFLECTION
	g.Parent = f
	f.Parent = p
	return f
end

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 14)
	c.Parent = p
end
local function stroke(p, color, t)
	local s = Instance.new("UIStroke")
	s.Color = color or C.border
	s.Thickness = t or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end
local function pad(p, x, y)
	local u = Instance.new("UIPadding")
	u.PaddingLeft, u.PaddingRight = UDim.new(0, x), UDim.new(0, x)
	u.PaddingTop, u.PaddingBottom = UDim.new(0, y), UDim.new(0, y)
	u.Parent = p
end
local function list(p, dir, gap, align)
	local l = Instance.new("UIListLayout")
	l.FillDirection = dir or Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, gap or 8)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = align or Enum.HorizontalAlignment.Left
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Parent = p
	return l
end

UI.corner, UI.stroke, UI.pad, UI.list, UI.sheen, UI.gloss, UI.shade, UI.FONT, UI.LIP = corner, stroke, pad, list, sheen, gloss, shade, FONT, LIP

function UI.Panel(parent, name, props)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = C.navy
	f.BackgroundTransparency = 0 -- opaque: nothing behind a window may show through
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.Size = UDim2.new()
	corner(f, 18)
	stroke(f, C.outline, 3)
	sheen(f, 0.55) -- subtle glossy top, darker base (Figma "SC/Panel")
	pad(f, 16, 12)
	for k, v in pairs(props or {}) do f[k] = v end
	f.Parent = parent
	return f
end

function UI.Text(parent, text, size, color, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = FONT
	t.Text = text
	t.TextSize = size
	t.TextColor3 = color or C.ink
	t.AutomaticSize = Enum.AutomaticSize.XY
	t.Size = UDim2.new()
	t.TextXAlignment = Enum.TextXAlignment.Left
	for k, v in pairs(props or {}) do t[k] = v end
	if size >= 26 and color == C.title then
		t.TextColor3 = C.white
		local s = Instance.new("UIStroke")
		s.Name = "TitleStroke"
		s.Color = C.outline
		s.Thickness = size >= 32 and 3.5 or 3
		s.Parent = t
	end
	t.Parent = parent
	return t
end

-- Soap bubbles: a few see-through circles with a white rim and a highlight dot, bobbing slowly.
-- specs = { {x, y, size}, ... } in offset pixels inside parent (which must not have a layout).
function UI.Bubbles(parent, specs, z, tint) -- tint: bubble colour on light surfaces (white on the blue bands)
	for i, b in ipairs(specs) do
		local f = Instance.new("Frame")
		f.Name = "Bubble"
		f.BackgroundColor3 = tint or Color3.new(1, 1, 1)
		f.BackgroundTransparency = tint and 0.8 or 0.72
		f.Position = UDim2.fromOffset(b[1], b[2])
		f.Size = UDim2.fromOffset(b[3], b[3])
		f.ZIndex = z or 1
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		local s = Instance.new("UIStroke")
		s.Color = tint or Color3.new(1, 1, 1)
		s.Thickness = math.max(1.5, b[3] / 12)
		s.Transparency = 0.15
		s.Parent = f
		local hi = Instance.new("Frame")
		hi.BackgroundColor3 = Color3.new(1, 1, 1)
		hi.BorderSizePixel = 0
		hi.Position = UDim2.fromScale(0.22, 0.2)
		hi.Size = UDim2.fromScale(0.24, 0.24)
		hi.ZIndex = f.ZIndex
		c:Clone().Parent = hi
		hi.Parent = f
		f.Parent = parent
		TweenService:Create(f, TweenInfo.new(1.6 + i * 0.37, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Position = UDim2.fromOffset(b[1], b[2] - 4) }):Play()
	end
end

-- Yellow "WET FLOOR" sticker, slightly tilted.
function UI.Sticker(parent, text, props)
	local t = UI.Text(parent, text, 13, C.navyDeep, { BackgroundTransparency = 0, BackgroundColor3 = C.sticker, Rotation = -5,
		Font = Enum.Font.GothamBlack })
	corner(t, 6)
	pad(t, 8, 3)
	stroke(t, C.outline, 2)
	for k, v in pairs(props or {}) do t[k] = v end
	return t
end

-- Glossy 3D button (Figma "SC/Button"): an invisible TextButton keeps the API callers use
-- (.Text, .BackgroundColor3, .TextColor3, .Visible, .Activated) and mirrors them onto a darker Lip
-- and a gradient Face that sinks into the lip when pressed and brightens on hover.
function UI.Button(parent, text, size, bg, fg, props)
	local b = Instance.new("TextButton")
	b.Name = text
	b.Font = FONT
	b.Text = text
	b.TextSize = size or 22
	b.TextTransparency = 1
	b.TextColor3 = fg or C.navyDeep
	b.BackgroundColor3 = bg or C.yellow
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	-- sized from the text, not AutomaticSize: scale-sized Lip/Face children would feed back into it
	local px, py = 24, 12
	local full = UDim2.new(1, 0, 1, -LIP)
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.Position = UDim2.fromOffset(0, LIP)
	lip.Size = full
	lip.ZIndex = 1
	corner(lip, 16)
	lip.Parent = b
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BorderSizePixel = 0
	face.Size = full
	face.ZIndex = 2
	corner(face, 16)
	local fs = stroke(face, nil, 3)
	local grad = sheen(face, 1)
	gloss(face)
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 3
	local ls = Instance.new("UIStroke") -- outline on light text only (white on red/green/blue)
	ls.Thickness = 2
	ls.Parent = label
	label.Parent = face
	face.Parent = b
	local function sync()
		face.BackgroundColor3 = b.BackgroundColor3
		lip.BackgroundColor3 = shade(b.BackgroundColor3, -0.28)
		fs.Color = shade(b.BackgroundColor3, -0.45)
		label.Text, label.TextSize, label.TextColor3 = b.Text, b.TextSize, b.TextColor3
		local tc = b.TextColor3
		ls.Enabled = (tc.R + tc.G + tc.B) / 3 > 0.7
		ls.Color = shade(b.BackgroundColor3, -0.55)
		local t = TextService:GetTextSize(b.Text, b.TextSize, FONT, Vector2.new(4000, 4000))
		b.Size = UDim2.fromOffset(t.X + 2 * px, t.Y + 2 * py + LIP)
	end
	for _, p in ipairs({ "BackgroundColor3", "Text", "TextSize", "TextColor3" }) do
		b:GetPropertyChangedSignal(p):Connect(sync)
	end
	sync()
	-- hover / press feedback
	local info = TweenInfo.new(0.08, Enum.EasingStyle.Quad)
	local sc = Instance.new("UIScale")
	sc.Parent = b
	local hovering, down = false, false
	local function state()
		if not b.Active then hovering, down = false, false end
		TweenService:Create(face, info, { Position = UDim2.fromOffset(0, down and LIP - 2 or hovering and -2 or 0) }):Play()
		grad.Color = ColorSequence.new(Color3.new(1, 1, 1), hovering and Color3.new(1, 1, 1) or SHEEN_LOW)
		-- hover: grow 5% and tilt 1.5 degrees; press: squash, then spring back
		TweenService:Create(sc, down and TweenInfo.new(0.06, Enum.EasingStyle.Quad) or TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = down and 0.93 or hovering and 1.05 or 1 }):Play()
		TweenService:Create(b, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { Rotation = hovering and not down and 1.5 or 0 }):Play()
	end
	b.MouseEnter:Connect(function()
		if touchOnly() then return end -- touch screens get press feedback only, no hover
		hovering = true
		state()
		if b.Active then hoverClick() end
	end)
	b.MouseLeave:Connect(function() hovering, down = false, false state() end)
	b.MouseButton1Down:Connect(function()
		down = true
		state()
		if b.Active then pressClick() end
	end)
	b.MouseButton1Up:Connect(function() down = false state() end)
	-- controller / keyboard selection looks like hover
	b.SelectionGained:Connect(function() hovering = true state() end)
	b.SelectionLost:Connect(function() hovering, down = false, false state() end)
	for k, v in pairs(props or {}) do b[k] = v end
	b.Parent = parent
	return b
end

-- Navigation tile: chunky cartoon button in its own colour (accent) with a darker bottom lip, a 3 px navy
-- outline, a white outlined label and a soap-bubble shine. round = small circular utility button (no label).
-- Returns the button and its "something to claim" dot.
function UI.NavTile(parent, order, icon, label, accent, round)
	local size = round and 58 or 86
	local lipH = round and 4 or 6
	local b = Instance.new("TextButton")
	b.Name = label
	b.Text = ""
	b.AutoButtonColor = false
	b.LayoutOrder = order
	b.Size = UDim2.fromOffset(size, size + lipH)
	b.BackgroundTransparency = 1
	local r = round and size / 2 or 20
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BackgroundColor3 = shade(accent, -0.35)
	lip.Size = UDim2.fromOffset(size, size)
	lip.Position = UDim2.fromOffset(0, lipH)
	corner(lip, r)
	stroke(lip, C.outline, 3)
	lip.Parent = b
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundColor3 = accent
	face.Size = UDim2.fromOffset(size, size)
	corner(face, r)
	local st = stroke(face, C.outline, 3)
	local g = Instance.new("UIGradient") -- glossy top, slightly deeper bottom
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(215, 215, 225))
	g.Parent = face
	face.Parent = b
	UI.Bubbles(face, round and { { size - 20, 6, 10 } } or { { size - 26, 7, 14 }, { size - 34, 22, 7 } }, 1)
	local ic = UI.Text(face, icon, round and 28 or 34, C.white, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, round and 0.5 or 0.4, 0), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })
	if not round then
		local t = UI.Text(face, label, 15, C.white, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })
		local ts = t:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
		ts.Color, ts.Thickness, ts.Parent = C.outline, 2.5, t
	end
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.BackgroundColor3 = C.red
	dot.Size = UDim2.fromOffset(20, 20)
	dot.Position = UDim2.new(1, -12, 0, -6)
	dot.Visible = false
	dot.ZIndex = 3
	corner(dot, 10)
	stroke(dot, C.white, 2)
	dot.Parent = b
	local sc = Instance.new("UIScale")
	sc.Parent = b
	local info = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local back = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local function press(down) -- the face sinks onto its lip, like a real button
		TweenService:Create(face, down and info or back, { Position = UDim2.fromOffset(0, down and lipH or 0) }):Play()
	end
	b.MouseEnter:Connect(function()
		if touchOnly() then return end
		TweenService:Create(sc, info, { Scale = 1.06 }):Play()
		TweenService:Create(b, info, { Rotation = -3 }):Play()
		st.Color = C.white
		hoverClick()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(sc, back, { Scale = 1 }):Play()
		TweenService:Create(b, back, { Rotation = 0 }):Play()
		st.Color = C.outline
		press(false)
	end)
	b.MouseButton1Down:Connect(function() press(true) pressClick() end)
	b.MouseButton1Up:Connect(function() press(false) end)
	b.SelectionGained:Connect(function() st.Color = C.white end)
	b.SelectionLost:Connect(function() st.Color = C.outline end)
	b.Parent = parent
	return b, dot
end

-- Standard lobby window (Figma "SC/Window"): fixed size, opaque, title + close button on top.
-- Returns the frame, the body (below the header) and the close button.
function UI.Window(gui, name, title, w, h, z)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.52)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = C.navy
	f.Visible = false
	f.ZIndex = z or 7
	corner(f, 22)
	stroke(f, C.outline, 4)
	sheen(f, 0.55)
	local band = Instance.new("Frame") -- soapy blue title band; square bottom via a filler strip
	band.Name = "Header"
	band.BackgroundColor3 = C.soap
	band.BorderSizePixel = 0
	band.Size = UDim2.new(1, 0, 0, 60)
	band.ZIndex = 0
	corner(band, 20)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = C.soap
	fill.BorderSizePixel = 0
	fill.Position = UDim2.new(0, 0, 1, -20)
	fill.Size = UDim2.new(1, 0, 0, 20)
	fill.ZIndex = 0
	fill.Parent = band
	local stripes = Instance.new("Frame") -- faint diagonal stripes
	stripes.BackgroundColor3 = Color3.new(1, 1, 1)
	stripes.BorderSizePixel = 0
	stripes.Size = UDim2.fromScale(1, 1)
	stripes.ZIndex = 0
	corner(stripes, 20)
	local sg = Instance.new("UIGradient")
	sg.Rotation = -60
	local k = {}
	for i = 0, 3 do -- 4 stripes: NumberSequence allows at most 20 keypoints
		local a = i / 4
		table.insert(k, NumberSequenceKeypoint.new(a, 1))
		table.insert(k, NumberSequenceKeypoint.new(a + 0.1, 1))
		table.insert(k, NumberSequenceKeypoint.new(a + 0.101, 0.9))
		table.insert(k, NumberSequenceKeypoint.new(a + 0.18, 0.9))
	end
	table.insert(k, NumberSequenceKeypoint.new(1, 1))
	sg.Transparency = NumberSequence.new(k)
	sg.Parent = stripes
	stripes.Parent = band
	local line = Instance.new("Frame") -- bold edge under the band
	line.BackgroundColor3 = C.outline
	line.BorderSizePixel = 0
	line.Position = UDim2.new(0, 0, 1, 0)
	line.Size = UDim2.new(1, 0, 0, 3)
	line.ZIndex = 0
	line.Parent = band
	band.Parent = f
	UI.Bubbles(band, { { w - 200, 8, 22 }, { w - 168, 30, 13 }, { w - 236, 28, 10 }, { w - 120, 14, 16 } }, 0)
	local titleLabel = UI.Text(f, title, 32, C.title, { Position = UDim2.fromOffset(24, 11), ZIndex = 2 })
	local tw = TextService:GetTextSize(title, 32, FONT, Vector2.new(2000, 100)).X
	UI.Sticker(f, "WET FLOOR", { Position = UDim2.fromOffset(24 + tw + 18, 20), ZIndex = 2 })
	titleLabel.Name = "Title"
	local well = Instance.new("Frame") -- light inset behind the content
	well.Name = "Well"
	well.BackgroundColor3 = C.panel2
	well.Position = UDim2.fromOffset(12, 70)
	well.Size = UDim2.new(1, -24, 1, -80)
	well.ZIndex = 0
	corner(well, 16)
	stroke(well, C.border, 2)
	well.Parent = f
	local close = UI.Button(f, "X", 18, C.red, C.white, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 9), ZIndex = 2 })
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(20, 70)
	body.Size = UDim2.new(1, -40, 1, -88)
	body.Parent = f
	f.Parent = gui
	return f, body, close
end

function UI.Bar(parent, width, color)
	local bg = Instance.new("Frame")
	bg.Name = "Bar"
	bg.BackgroundColor3 = C.track
	bg.Size = UDim2.fromOffset(width, 16)
	corner(bg, 8)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = color
	fill.Size = UDim2.fromScale(0, 1)
	corner(fill, 8)
	sheen(fill, 0.4)
	fill.Parent = bg
	local inner = Instance.new("UIStroke")
	inner.Color = C.border
	inner.Thickness = 1.5
	inner.Parent = bg
	bg.Parent = parent
	return fill
end

function UI.Build(playerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "JanitorUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- stay clear of notches and the Roblox top bar
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local refs = { gui = gui, scale = scale }

	-- LOBBY ----------------------------------------------------------------
	local lobby = Instance.new("Frame")
	lobby.Name = "Lobby"
	lobby.BackgroundTransparency = 1
	lobby.Size = UDim2.fromScale(1, 1)
	lobby.Parent = gui
	refs.lobby = lobby

	local top = UI.Panel(lobby, "TopBar", { Position = UDim2.fromOffset(16, 16) })
	list(top, Enum.FillDirection.Horizontal, 20)
	local lvl = Instance.new("Frame")
	lvl.BackgroundTransparency = 1
	lvl.AutomaticSize = Enum.AutomaticSize.XY
	lvl.Parent = top
	list(lvl, nil, 4)
	refs.level = UI.Text(lvl, "LEVEL 1", 18, C.title, { LayoutOrder = 1 })
	refs.xpFill = UI.Bar(lvl, 180, C.yellow)
	refs.xpFill.Parent.LayoutOrder = 2
	refs.xp = UI.Text(lvl, "0 / 100 XP", 13, C.grayLight, { LayoutOrder = 3, Font = Enum.Font.GothamMedium })
	refs.cash = UI.Text(top, "$ 0", 24, C.green)

	-- Navigation rail (Figma "SC/Nav Tile"): every lobby window opens from here, one at a time
	local rail = Instance.new("Frame")
	rail.Name = "NavRail"
	rail.BackgroundTransparency = 1
	rail.Position = UDim2.fromOffset(16, 124)
	rail.AutomaticSize = Enum.AutomaticSize.XY
	rail.Parent = lobby
	list(rail, nil, 8)
	-- four big coloured tiles on the left; Settings and Emotes are round utility buttons top-right
	refs.mapsButton = UI.NavTile(rail, 1, "🗺", "MAPS", Color3.fromHex("3E8FE8"))
	refs.shopButton = UI.NavTile(rail, 2, "🛒", "SHOP", Color3.fromHex("34B865"))
	refs.cosmeticsButton = UI.NavTile(rail, 3, "👕", "STYLE", Color3.fromHex("9B5DE5"))
	refs.rewardsButton, refs.rewardsDot = UI.NavTile(rail, 4, "🎁", "REWARDS", Color3.fromHex("F5B523"))
	local util = Instance.new("Frame")
	util.Name = "Utility"
	util.BackgroundTransparency = 1
	util.AnchorPoint = Vector2.new(1, 0)
	util.Position = UDim2.new(1, -240, 0, 14)
	util.AutomaticSize = Enum.AutomaticSize.XY
	util.Parent = lobby
	list(util, Enum.FillDirection.Horizontal, 10)
	refs.emotesButton = UI.NavTile(util, 1, "💃", "EMOTES", Color3.fromHex("FF7AB6"), true)
	refs.settingsButton = UI.NavTile(util, 2, "⚙", "SETTINGS", Color3.fromHex("5E6E8C"), true)
	-- play-time gift: always shows the countdown to the next timed reward
	local pill = Instance.new("TextButton")
	pill.Name = "TimedPill"
	pill.Text = ""
	pill.AutoButtonColor = false
	pill.AnchorPoint = Vector2.new(1, 0)
	pill.Position = UDim2.new(1, -16, 0, 16)
	pill.Size = UDim2.fromOffset(210, 58)
	pill.BackgroundColor3 = C.navy
	corner(pill, 16)
	stroke(pill, nil, 3)
	pill.Parent = lobby
	UI.Text(pill, "🎁", 28, C.ink, { Position = UDim2.fromOffset(12, 10) })
	refs.timedText = UI.Text(pill, "Next gift 5:00", 16, C.ink, { Position = UDim2.fromOffset(52, 8) })
	local tb = UI.Bar(pill, 140, C.yellow)
	tb.Parent.Position = UDim2.fromOffset(54, 34)
	tb.Parent.Size = UDim2.fromOffset(140, 12)
	refs.timedFill = tb
	refs.timedPill = pill

	refs.play = UI.Button(lobby, "PLAY SHIFT", 38, C.yellow, C.navyDeep, {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28),
	})
	-- PLAY SHIFT stands out: bigger, gently pulsing, with a shine sweeping across its face
	do
		local face = refs.play:FindFirstChild("Face")
		local pulse = Instance.new("UIScale")
		pulse.Parent = refs.play
		-- one smoothed value drives idle breathing, hover and press, so states blend instead of snapping
		local hover, press, cur = false, false, 1
		refs.play.MouseEnter:Connect(function() hover = true end)
		refs.play.MouseLeave:Connect(function() hover, press = false, false end)
		refs.play.MouseButton1Down:Connect(function() press = true end)
		refs.play.MouseButton1Up:Connect(function() press = false end)
		local GuiService = game:GetService("GuiService")
		game:GetService("RunService").RenderStepped:Connect(function(dt)
			if not refs.play.Visible or not lobby.Visible then return end
			local sel = hover or GuiService.SelectedObject == refs.play
			local target = press and 0.95 or sel and 1.07 or 1 + 0.025 * math.sin(os.clock() * 2.2)
			cur += (target - cur) * (1 - math.exp(-dt * (press and 30 or 12)))
			pulse.Scale = cur
		end)
		local shine = Instance.new("Frame")
		shine.Name = "Shine"
		shine.BackgroundColor3 = Color3.new(1, 1, 1)
		shine.BorderSizePixel = 0
		shine.Size = UDim2.fromScale(1, 1)
		shine.ZIndex = 3
		corner(shine, 16)
		local g = Instance.new("UIGradient")
		g.Rotation = 20
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
		})
		g.Offset = Vector2.new(-1, 0)
		g.Parent = shine
		shine.Parent = face
		task.spawn(function()
			while shine.Parent do
				g.Offset = Vector2.new(-1, 0)
				TweenService:Create(g, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Offset = Vector2.new(1, 0) }):Play()
				task.wait(2.6)
			end
		end)
	end
	local next = UI.Panel(lobby, "NextShift", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -24) })
	refs.nextCard = next
	list(next, nil, 2)
	UI.Text(next, "NEXT SHIFT", 13, C.title, { LayoutOrder = 1 })
	refs.nextName = UI.Text(next, "Messy Bedroom", 22, C.ink, { LayoutOrder = 2 })
	refs.nextInfo = UI.Text(next, "Easy · 5:00", 14, C.grayLight, { LayoutOrder = 3, Font = Enum.Font.GothamMedium })

	-- MAP PROGRESSION --------------------------------------------------------
	local maps = UI.Panel(gui, "MapProgression", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 5,
	})
	maps:FindFirstChildOfClass("UIPadding"):Destroy()
	pad(maps, 32, 28)
	list(maps, nil, 18)
	refs.maps = maps
	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.AutomaticSize = Enum.AutomaticSize.XY
	head.LayoutOrder = 1
	head.Parent = maps
	list(head, Enum.FillDirection.Horizontal, 24)
	UI.Text(head, "CLEANING CAREER", 30, C.title)
	refs.mapsClose = UI.Button(head, "X", 18, C.red, C.white)
	local row = Instance.new("Frame")
	row.Name = "Cards"
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.LayoutOrder = 2
	row.Parent = maps
	list(row, Enum.FillDirection.Horizontal, 16)
	refs.mapCards = row
	refs.mapsPlay = UI.Button(maps, "PLAY", 22, C.yellow, C.navyDeep, { LayoutOrder = 3 })

	-- HUD ----------------------------------------------------------------------
	local hud = Instance.new("Frame")
	hud.Name = "HUD"
	hud.BackgroundTransparency = 1
	hud.Size = UDim2.fromScale(1, 1)
	hud.Visible = false
	hud.Parent = gui
	refs.hud = hud
	local clean = UI.Panel(hud, "Cleanliness", { Position = UDim2.fromOffset(16, 16) })
	list(clean, nil, 6)
	UI.Text(clean, "CLEANLINESS", 13, C.title, { LayoutOrder = 1 })
	refs.clean = UI.Text(clean, "0%", 36, C.ink, { LayoutOrder = 2 })
	refs.cleanFill = UI.Bar(clean, 220, C.green)
	refs.cleanFill.Parent.LayoutOrder = 3
	-- 90% goal marker
	local mark = Instance.new("Frame")
	mark.BackgroundColor3 = C.yellow
	mark.BorderSizePixel = 0
	mark.Size = UDim2.new(0, 3, 1, 6)
	mark.Position = UDim2.new(0.9, -1, 0, -3)
	mark.Parent = refs.cleanFill.Parent
	UI.Text(clean, "Goal 90%", 12, C.grayLight, { LayoutOrder = 4, Font = Enum.Font.GothamMedium })

	local timer = UI.Panel(hud, "Timer", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16) })
	list(timer, nil, 0, Enum.HorizontalAlignment.Center)
	UI.Text(timer, "SHIFT TIME", 12, C.title, { LayoutOrder = 1 })
	refs.timer = UI.Text(timer, "5:00", 40, C.ink, { LayoutOrder = 2 })

	local obj = UI.Panel(hud, "Objectives", { Position = UDim2.fromOffset(16, 180) })
	list(obj, nil, 6)
	UI.Text(obj, "OBJECTIVES", 13, C.title, { LayoutOrder = 0 })
	refs.objLines = {}
	for i = 1, 3 do
		refs.objLines[i] = UI.Text(obj, "", 17, C.ink, { LayoutOrder = i })
	end

	-- bag load lives on the BAG toolbar slot now; this label stays for code that sets it but is hidden
	refs.bag = UI.Text(UI.Panel(hud, "Bag", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Visible = false }), "Bag 0/6", 22, C.ink)
	-- compact key chips just above the toolbar for the tool in hand ([LMB] Mop, [E] Grab...), Client.client.lua
	refs.toolHint = Instance.new("Frame")
	refs.toolHint.Name = "Hint"
	refs.toolHint.BackgroundTransparency = 1
	refs.toolHint.AnchorPoint = Vector2.new(0.5, 1)
	refs.toolHint.Position = UDim2.new(0.5, 0, 1, -110)
	refs.toolHint.AutomaticSize = Enum.AutomaticSize.XY
	refs.toolHint.Size = UDim2.new()
	list(refs.toolHint, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center)
	refs.toolHint.Parent = hud
	refs.rotate = UI.Button(hud, "ROTATE", 22, C.yellow, C.navyDeep, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -340), Visible = false })
	-- crosshair + throw charge (Trash controller)
	local cross = Instance.new("Frame")
	cross.Name = "Crosshair"
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)
	cross.Size = UDim2.fromOffset(8, 8)
	cross.BackgroundColor3 = C.white
	cross.Visible = false
	corner(cross, 4)
	stroke(cross, C.border, 1.5)
	cross.Parent = hud
	refs.crosshair = cross
	refs.aimHint = UI.Text(hud, "", 15, C.white, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 18), Visible = false,
		TextStrokeTransparency = 0.4, Font = Enum.Font.GothamBold })
	local chargeBg = Instance.new("Frame")
	chargeBg.Name = "Charge"
	chargeBg.AnchorPoint = Vector2.new(0.5, 0)
	chargeBg.Position = UDim2.new(0.5, 0, 0.5, 44)
	chargeBg.Size = UDim2.fromOffset(120, 10)
	chargeBg.BackgroundColor3 = C.track
	chargeBg.Visible = false
	corner(chargeBg, 5)
	chargeBg.Parent = hud
	refs.charge = Instance.new("Frame")
	refs.charge.BackgroundColor3 = C.yellow
	refs.charge.Size = UDim2.fromScale(0, 1)
	corner(refs.charge, 5)
	refs.charge.Parent = chargeBg
	refs.colors = C
	-- big thumb buttons on phones
	refs.grabTouch = UI.Button(hud, "GRAB", 24, C.yellow, C.navyDeep, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -270), Visible = false })
	refs.throwTouch = UI.Button(hud, "THROW", 24, C.yellow, C.navyDeep, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -150, 1, -270), Visible = false })
	refs.dive = UI.Button(hud, "DIVE", 20, C.yellow, C.navyDeep, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -200, 1, -135), Visible = false })
	refs.clockOut = UI.Button(hud, "CLOCK OUT [C]", 22, C.yellow, C.navyDeep, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -200), Visible = false,
	})

	-- always visible: ragdoll (tap target for mobile, also shows the PC/console key)
	refs.ragdoll = UI.Button(gui, "RAGDOLL [Q]", 18, C.yellow, C.navyDeep, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -135),
	})

	-- RESULTS ------------------------------------------------------------------
	local res = UI.Panel(gui, "Results", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 10,
	})
	res:FindFirstChildOfClass("UIPadding"):Destroy()
	pad(res, 40, 28)
	list(res, nil, 10, Enum.HorizontalAlignment.Center)
	refs.results = res
	refs.resTitle = UI.Text(res, "SHIFT COMPLETE!", 36, C.title, { LayoutOrder = 1 })
	refs.resMap = UI.Text(res, "", 20, C.ink, { LayoutOrder = 2 })
	-- rank medal: soft halo ring + round badge with a big letter (gold for S/A, blue for B, red for F)
	local medal = Instance.new("Frame")
	medal.Name = "Medal"
	medal.BackgroundTransparency = 1
	medal.Size = UDim2.fromOffset(150, 150)
	medal.LayoutOrder = 3
	medal.Parent = res
	refs.resHalo = Instance.new("Frame")
	refs.resHalo.Name = "Halo"
	refs.resHalo.AnchorPoint = Vector2.new(0.5, 0.5)
	refs.resHalo.Position = UDim2.fromScale(0.5, 0.5)
	refs.resHalo.Size = UDim2.fromOffset(150, 150)
	refs.resHalo.BackgroundTransparency = 0.7
	corner(refs.resHalo, 75)
	refs.resHalo.Parent = medal
	refs.resBadge = Instance.new("Frame")
	refs.resBadge.Name = "Badge"
	refs.resBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	refs.resBadge.Position = UDim2.fromScale(0.5, 0.5)
	refs.resBadge.Size = UDim2.fromOffset(118, 118)
	corner(refs.resBadge, 59)
	stroke(refs.resBadge, C.navyDeep, 4)
	gloss(refs.resBadge)
	refs.resBadge.Parent = medal
	Instance.new("UIScale").Parent = refs.resBadge
	UI.Text(refs.resBadge, "RANK", 15, C.white, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), ZIndex = 3 })
	refs.resRank = UI.Text(refs.resBadge, "A", 60, C.white, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.58, 0), ZIndex = 3 })
	local rs = Instance.new("UIStroke")
	rs.Color = C.navyDeep
	rs.Thickness = 3
	rs.Parent = refs.resRank
	refs.resRows = {}
	for i, label in ipairs({ "Cleanliness", "Objectives", "Time remaining", "Cash earned", "XP earned" }) do
		local r = Instance.new("Frame")
		r.BackgroundTransparency = 1
		r.Size = UDim2.fromOffset(420, 26)
		r.LayoutOrder = 3 + i
		r.Parent = res
		UI.Text(r, label, 18, C.grayLight, { Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None })
		refs.resRows[label] = UI.Text(r, "", 18, C.ink, { Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Right })
	end
	refs.resBanner = UI.Text(res, "", 18, C.navyDeep, { LayoutOrder = 10, BackgroundTransparency = 0, BackgroundColor3 = C.green })
	corner(refs.resBanner, 10)
	pad(refs.resBanner, 16, 8)
	local btns = Instance.new("Frame")
	btns.BackgroundTransparency = 1
	btns.AutomaticSize = Enum.AutomaticSize.XY
	btns.LayoutOrder = 11
	btns.Parent = res
	list(btns, Enum.FillDirection.Horizontal, 16)
	refs.resAgain = UI.Button(btns, "PLAY AGAIN", 22, C.green, C.white, { LayoutOrder = 1 })
	refs.resLobby = UI.Button(btns, "LOBBY", 20, C.yellow, C.navyDeep, { LayoutOrder = 2 })
	refs.resBtns = btns
	refs.resSkip = UI.Text(res, "Click to skip", 13, C.muted, { LayoutOrder = 12 })
	Instance.new("UIScale").Parent = res

	-- TOAST ----------------------------------------------------------------------
	refs.toast = UI.Text(UI.Panel(gui, "Toast", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Visible = false, ZIndex = 20 }), "", 18, C.ink)

	gui.Parent = playerGui
	return refs
end

-- One map card, matching Figma "MapCard/<STATE>".
function UI.MapCard(parent, order, name, difficulty, state, sub, selected)
	local card = Instance.new("TextButton")
	card.Name = "Map" .. order
	card.Text = ""
	card.LayoutOrder = order
	card.AutoButtonColor = state ~= "LOCKED"
	card.BackgroundColor3 = state == "LOCKED" and C.track or C.panel2
	card.Size = UDim2.fromOffset(204, 250)
	corner(card)
	local s = stroke(card, state == "CURRENT" and C.yellow or state == "COMPLETED" and C.green or C.border, state == "CURRENT" and 5 or 3)
	if selected then s.Color, s.Thickness = C.yellowDark, 5 end
	pad(card, 12, 12)
	list(card, nil, 8)
	local art = Instance.new("Frame")
	art.BackgroundColor3 = state == "LOCKED" and C.gray or C.warm
	art.BackgroundTransparency = state == "LOCKED" and 0.6 or 0
	art.Size = UDim2.fromOffset(180, 100)
	art.LayoutOrder = 1
	corner(art, 10)
	art.Parent = card
	UI.Text(art, state == "LOCKED" and "🔒" or state == "COMPLETED" and "✓" or "★", 44,
		state == "LOCKED" and C.grayLight or state == "COMPLETED" and C.green or C.yellowDark,
		{ Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Center })
	UI.Text(card, name, 18, state == "LOCKED" and C.muted or C.ink, { LayoutOrder = 2 })
	UI.Text(card, string.upper(difficulty), 12, C.title, { LayoutOrder = 3 })
	local tag = UI.Text(card, state, 12, C.navyDeep, { LayoutOrder = 4, BackgroundTransparency = 0,
		BackgroundColor3 = state == "COMPLETED" and C.green or state == "CURRENT" and C.yellow or C.gray })
	corner(tag, 6)
	pad(tag, 8, 3)
	UI.Text(card, sub, 12, C.grayLight, { LayoutOrder = 5, Font = Enum.Font.GothamMedium, TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(180, 0) })
	sheen(card, 0.6)
	if state ~= "LOCKED" then
		local sc = Instance.new("UIScale")
		sc.Parent = card
		card.MouseEnter:Connect(function()
			TweenService:Create(sc, TweenInfo.new(0.1), { Scale = 1.04 }):Play()
			hoverClick()
		end)
		card.MouseLeave:Connect(function() TweenService:Create(sc, TweenInfo.new(0.1), { Scale = 1 }):Play() end)
	end
	card.Parent = parent
	return card
end


return UI
