-- Builds the ScreenGui from the Figma "Ragdoll Janitor UI" file (tokens: Janitor Tokens).
-- Sizes use Scale + UIScale so it fits phones, tablets, PC and console.
local UI = {}

local C = {
	navy = Color3.fromHex("14213D"), navyDeep = Color3.fromHex("0B1427"), navyLight = Color3.fromHex("22345E"),
	yellow = Color3.fromHex("FFC72C"), yellowDark = Color3.fromHex("D99A00"), white = Color3.new(1, 1, 1),
	gray = Color3.fromHex("8A93A6"), grayLight = Color3.fromHex("D9DEE7"), green = Color3.fromHex("3DBE6A"),
	red = Color3.fromHex("E5484D"), warm = Color3.fromHex("F4EBDD"),
}
UI.Colors = C
local FONT = Enum.Font.FredokaOne

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 14)
	c.Parent = p
end
local function stroke(p, color, t)
	local s = Instance.new("UIStroke")
	s.Color = color or C.navyDeep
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

function UI.Panel(parent, name, props)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = C.navy
	f.BackgroundTransparency = 0.06
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.Size = UDim2.new()
	corner(f)
	stroke(f)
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
	t.TextColor3 = color or C.white
	t.AutomaticSize = Enum.AutomaticSize.XY
	t.Size = UDim2.new()
	t.TextXAlignment = Enum.TextXAlignment.Left
	for k, v in pairs(props or {}) do t[k] = v end
	t.Parent = parent
	return t
end

function UI.Button(parent, text, size, bg, fg, props)
	local b = Instance.new("TextButton")
	b.Name = text
	b.Font = FONT
	b.Text = text
	b.TextSize = size or 22
	b.TextColor3 = fg or C.navyDeep
	b.BackgroundColor3 = bg or C.yellow
	b.AutoButtonColor = true
	b.AutomaticSize = Enum.AutomaticSize.XY
	b.Size = UDim2.new()
	corner(b)
	stroke(b)
	pad(b, 24, 12)
	for k, v in pairs(props or {}) do b[k] = v end
	b.Parent = parent
	return b
end

function UI.Bar(parent, width, color)
	local bg = Instance.new("Frame")
	bg.Name = "Bar"
	bg.BackgroundColor3 = C.navyDeep
	bg.Size = UDim2.fromOffset(width, 16)
	corner(bg, 8)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = color
	fill.Size = UDim2.fromScale(0, 1)
	corner(fill, 8)
	fill.Parent = bg
	bg.Parent = parent
	return fill
end

function UI.Build(playerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "JanitorUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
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
	refs.level = UI.Text(lvl, "LEVEL 1", 18, C.yellow, { LayoutOrder = 1 })
	refs.xpFill = UI.Bar(lvl, 180, C.yellow)
	refs.xpFill.Parent.LayoutOrder = 2
	refs.xp = UI.Text(lvl, "0 / 100 XP", 13, C.grayLight, { LayoutOrder = 3, Font = Enum.Font.GothamMedium })
	refs.cash = UI.Text(top, "$ 0", 24, C.green)

	refs.mapsButton = UI.Button(lobby, "MAPS", 18, C.navy, C.white, { Position = UDim2.new(0, 16, 0, 130) })

	refs.play = UI.Button(lobby, "PLAY SHIFT", 32, C.yellow, C.navyDeep, {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28),
	})
	local next = UI.Panel(lobby, "NextShift", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -24) })
	list(next, nil, 2)
	UI.Text(next, "NEXT SHIFT", 13, C.yellow, { LayoutOrder = 1 })
	refs.nextName = UI.Text(next, "Messy Bedroom", 22, C.white, { LayoutOrder = 2 })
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
	UI.Text(head, "CLEANING CAREER", 30, C.yellow)
	refs.mapsClose = UI.Button(head, "X", 18, C.navyLight, C.white)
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
	UI.Text(clean, "CLEANLINESS", 13, C.yellow, { LayoutOrder = 1 })
	refs.clean = UI.Text(clean, "0%", 36, C.white, { LayoutOrder = 2 })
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
	UI.Text(timer, "SHIFT TIME", 12, C.yellow, { LayoutOrder = 1 })
	refs.timer = UI.Text(timer, "5:00", 40, C.white, { LayoutOrder = 2 })

	local obj = UI.Panel(hud, "Objectives", { Position = UDim2.fromOffset(16, 180) })
	list(obj, nil, 6)
	UI.Text(obj, "OBJECTIVES", 13, C.yellow, { LayoutOrder = 0 })
	refs.objLines = {}
	for i = 1, 3 do
		refs.objLines[i] = UI.Text(obj, "", 17, C.white, { LayoutOrder = i })
	end

	refs.bag = UI.Text(UI.Panel(hud, "Bag", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16) }), "Bag 0/6", 22, C.white)
	refs.toolHint = UI.Text(UI.Panel(hud, "Hint", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -90), BackgroundColor3 = C.navyDeep, BackgroundTransparency = 0.15 }),
		"Hold click with the Mop on stains · Click near trash with the Bag · Drag furniture onto its green outline", 15, C.white, { Font = Enum.Font.GothamMedium })
	refs.clockOut = UI.Button(hud, "CLOCK OUT", 22, C.green, C.navyDeep, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -200), Visible = false,
	})

	-- always visible: ragdoll (tap target for mobile, also shows the PC/console key)
	refs.ragdoll = UI.Button(gui, "RAGDOLL [R]", 18, C.red, C.white, {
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
	refs.resTitle = UI.Text(res, "SHIFT COMPLETE!", 36, C.yellow, { LayoutOrder = 1 })
	refs.resMap = UI.Text(res, "", 20, C.white, { LayoutOrder = 2 })
	refs.resRank = UI.Button(res, "RANK A", 28, C.yellow, C.navyDeep, { LayoutOrder = 3, Active = false, AutoButtonColor = false })
	refs.resRows = {}
	for i, label in ipairs({ "Cleanliness", "Objectives", "Time remaining", "Cash earned", "XP earned" }) do
		local r = Instance.new("Frame")
		r.BackgroundTransparency = 1
		r.Size = UDim2.fromOffset(420, 26)
		r.LayoutOrder = 3 + i
		r.Parent = res
		UI.Text(r, label, 18, C.grayLight, { Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None })
		refs.resRows[label] = UI.Text(r, "", 18, C.white, { Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Right })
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
	refs.resLobby = UI.Button(btns, "LOBBY", 20, C.yellow, C.navyDeep)

	-- TOAST ----------------------------------------------------------------------
	refs.toast = UI.Text(UI.Panel(gui, "Toast", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Visible = false, ZIndex = 20 }), "", 18, C.white)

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
	card.BackgroundColor3 = state == "LOCKED" and C.navyDeep or C.navyLight
	card.Size = UDim2.fromOffset(204, 250)
	corner(card)
	local s = stroke(card, state == "CURRENT" and C.yellow or state == "COMPLETED" and C.green or C.navyDeep, state == "CURRENT" and 5 or 3)
	if selected then s.Color, s.Thickness = C.white, 5 end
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
	UI.Text(card, name, 18, state == "LOCKED" and C.gray or C.white, { LayoutOrder = 2 })
	UI.Text(card, string.upper(difficulty), 12, C.yellow, { LayoutOrder = 3 })
	local tag = UI.Text(card, state, 12, C.navyDeep, { LayoutOrder = 4, BackgroundTransparency = 0,
		BackgroundColor3 = state == "COMPLETED" and C.green or state == "CURRENT" and C.yellow or C.gray })
	corner(tag, 6)
	pad(tag, 8, 3)
	UI.Text(card, sub, 12, C.grayLight, { LayoutOrder = 5, Font = Enum.Font.GothamMedium, TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromOffset(180, 0) })
	card.Parent = parent
	return card
end

return UI
