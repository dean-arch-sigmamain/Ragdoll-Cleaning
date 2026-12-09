-- Matchmaking screen (Figma "SC/Matchmaking Panel"), laid out like the lobby-creation template:
-- maps on the left, preview + difficulty + access on the right, config line and CREATE at the bottom.
-- Inside a party it shows the player slots, ready states and the host's START SHIFT.
-- Everything here is a request: the server checks every rule (MatchmakingService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local Difficulty = require(ReplicatedStorage.Shared.DifficultyConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)

local MM = {}
local player = Players.LocalPlayer
local UI, C, remote
local panel, body, tabCreate, tabJoin, title
local profile
local state = { parties = {}, mine = nil, max = 4 }
local tab = "Create"
local sel = { map = "MessyBedroom", difficulty = "Easy", privacy = "Public" }
local thumbs = {}

local function fmt(s) return ("%d:%02d"):format(s // 60, s % 60) end
local function hex(h) return Color3.fromHex(h) end

local function frame(parent, size, order, props)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = size
	f.LayoutOrder = order or 0
	for k, v in pairs(props or {}) do f[k] = v end
	f.Parent = parent
	return f
end

local function card(parent, size, order, color)
	local f = frame(parent, size, order, { BackgroundTransparency = 0, BackgroundColor3 = color or C.navyLight })
	UI.corner(f, 14)
	UI.sheen(f, 0.6)
	return f
end

local function myParty()
	for _, p in ipairs(state.parties) do
		if p.id == state.mine then return p end
	end
end

local function send(...)
	remote:FireServer(...)
end

local function mapLocked(i)
	return not profile or i > profile.Highest
end

-- LEFT: map list. Only maps that exist in ServerStorage.Maps are listed (no "coming soon" teasers).
local function drawMaps(parent, current, editable)
	local col = frame(parent, UDim2.fromOffset(300, 590), 1)
	UI.list(col, nil, 10).VerticalAlignment = Enum.VerticalAlignment.Top
	UI.Text(col, "SELECT MAP", 16, C.title, { LayoutOrder = 0 })
	for i, id in ipairs(MapConfig.Order) do
		local cfg = MapConfig.Maps[id]
		local built = profile and profile.Built[id]
		if not built then continue end
		local locked = mapLocked(i)
		local tag = (not built and "COMING SOON") or (locked and "LOCKED") or (profile.Completed[id] and "COMPLETED") or "AVAILABLE"
		local b = Instance.new("TextButton")
		b.Name = id
		b.Text = ""
		b.AutoButtonColor = false
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(300, 78)
		b.BackgroundColor3 = id == current and C.navyLight or C.panel2
		UI.corner(b, 12)
		local s = UI.stroke(b, id == current and C.yellowDark or C.border, id == current and 3 or 2)
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		b.Parent = col
		local art = card(b, UDim2.fromOffset(66, 56), 0, (locked or not built) and C.gray or C.warm)
		art.Position = UDim2.fromOffset(10, 11)
		UI.Text(art, (locked or not built) and "🔒" or "🛏", 28, C.ink, {
			Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Center })
		UI.Text(b, string.upper(cfg.Name), 19, (locked or not built) and C.muted or C.ink, { Position = UDim2.fromOffset(88, 14) })
		UI.Text(b, tag, 12, tag == "AVAILABLE" and C.green or tag == "COMPLETED" and C.title or C.muted, { Position = UDim2.fromOffset(88, 44), Font = Enum.Font.GothamBold })
		if built and not locked and editable then
			b.MouseEnter:Connect(UI.HoverClick)
			b.Activated:Connect(function()
				UI.PressClick()
				if state.mine then send("set", "map", id) else sel.map = id MM.Draw() end
			end)
		end
	end
end

local function difficultyCards(parent, order, current, editable, mapId)
	UI.Text(parent, "DIFFICULTY", 15, C.title, { LayoutOrder = order })
	local row = frame(parent, UDim2.fromOffset(680, 118), order + 1)
	UI.list(row, Enum.FillDirection.Horizontal, 10)
	for i, key in ipairs(Difficulty.Order) do
		local lv = Difficulty.Levels[key]
		local on = key == current
		local b = Instance.new("TextButton")
		b.Name = key
		b.Text = ""
		b.AutoButtonColor = false
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(220, 118)
		b.BackgroundColor3 = on and hex(lv.Color) or C.panel2
		UI.corner(b, 14)
		UI.stroke(b, hex(lv.Color), on and 4 or 2)
		UI.sheen(b, 0.7)
		b.Parent = row
		local fg = on and C.navyDeep or C.ink
		UI.Text(b, lv.Name, 24, on and C.navyDeep or hex(lv.Color):Lerp(C.navyDeep, 0.35), { Position = UDim2.fromOffset(14, 8) })
		UI.Text(b, "⏱ " .. fmt(Difficulty.Time(mapId, key)), 18, fg, { Position = UDim2.fromOffset(14, 40) })
		UI.Text(b, ("x%s REWARDS"):format(tostring(lv.Mult)), 14, fg, { Position = UDim2.fromOffset(110, 44), Font = Enum.Font.GothamBold })
		UI.Text(b, lv.Blurb, 12, fg, { Position = UDim2.fromOffset(14, 70), Size = UDim2.fromOffset(196, 40),
			AutomaticSize = Enum.AutomaticSize.None, TextWrapped = true, Font = Enum.Font.GothamMedium, TextYAlignment = Enum.TextYAlignment.Top })
		if editable then
			local sc = Instance.new("UIScale")
			sc.Parent = b
			b.MouseEnter:Connect(function() sc.Scale = 1.03 UI.HoverClick() end)
			b.MouseLeave:Connect(function() sc.Scale = 1 end)
			b.Activated:Connect(function()
				UI.PressClick()
				if state.mine then send("set", "difficulty", key) else sel.difficulty = key MM.Draw() end
			end)
		end
	end
end

local function privacyRow(parent, order, current, editable)
	UI.Text(parent, "ACCESS", 15, C.title, { LayoutOrder = order })
	local row = frame(parent, UDim2.fromOffset(680, 52), order + 1)
	UI.list(row, Enum.FillDirection.Horizontal, 10)
	for i, opt in ipairs({ { "Public", "🌍 PUBLIC" }, { "Friends", "👥 FRIENDS ONLY" } }) do
		local on = opt[1] == current
		local b = UI.Button(row, opt[2], 18, on and C.yellow or C.navyLight, C.ink, { LayoutOrder = i, Active = editable })
		if editable then
			b.Activated:Connect(function()
				if state.mine then send("set", "privacy", opt[1]) else sel.privacy = opt[1] MM.Draw() end
			end)
		end
	end
end

local function preview(parent, mapId, diff)
	local cfg = MapConfig.Maps[mapId]
	local lv = Difficulty.Levels[diff]
	local banner = card(parent, UDim2.fromOffset(680, 96), 0, C.warm)
	UI.gloss(banner, 14, 0.25, 0.35)
	UI.Text(banner, string.upper(cfg.Name), 40, C.ink, { Position = UDim2.fromOffset(20, 8) })
	UI.Text(banner, ("%s · %s · x%s rewards · 90%% clean + all objectives"):format(lv.Name, fmt(Difficulty.Time(mapId, diff)), tostring(lv.Mult)),
		16, C.grayLight, { Position = UDim2.fromOffset(22, 60), Font = Enum.Font.GothamBold })
end

local function slotFor(parent, i, m, party, amHost)
	local s = card(parent, UDim2.fromOffset(160, 130), i, m and C.navyLight or C.panel2)
	if not m then
		UI.Text(s, "OPEN SLOT", 15, C.grayLight, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		return
	end
	local img = Instance.new("ImageLabel")
	img.BackgroundColor3 = C.warm
	img.Size = UDim2.fromOffset(56, 56)
	img.Position = UDim2.new(0.5, -28, 0, 8)
	UI.corner(img, 28)
	img.Parent = s
	if thumbs[m.userId] then
		img.Image = thumbs[m.userId]
	else
		task.spawn(function()
			local ok, url = pcall(Players.GetUserThumbnailAsync, Players, m.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			if ok then thumbs[m.userId] = url img.Image = url end
		end)
	end
	UI.Text(s, (m.host and "👑 " or "") .. m.name, 15, C.ink, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 68) })
	-- Figma "SC/Ready Indicator"
	local ready = UI.Text(s, m.host and "HOST" or m.ready and "✓ READY" or "NOT READY", 12, C.navyDeep, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 94), BackgroundTransparency = 0,
		BackgroundColor3 = m.host and C.yellow or m.ready and C.green or C.gray })
	UI.corner(ready, 8)
	UI.pad(ready, 8, 3)
	UI.Text(s, "LVL " .. m.level, 11, C.grayLight, { Position = UDim2.fromOffset(8, 6), Font = Enum.Font.GothamBold })
	if amHost and not m.host then
		local kick = UI.Button(s, "X", 12, C.red, C.white, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 2) })
		kick.Activated:Connect(function() send("kick", m.userId) end)
	end
end

local function drawCreate(right)
	preview(right, sel.map, sel.difficulty)
	difficultyCards(right, 1, sel.difficulty, true, sel.map)
	privacyRow(right, 3, sel.privacy, true)
	local bottom = frame(right, UDim2.fromOffset(680, 70), 10)
	UI.Text(bottom, "CONFIG", 13, C.grayLight, { Position = UDim2.fromOffset(0, 8) })
	UI.Text(bottom, ("%s / %s / %s / MAX %d"):format(string.upper(MapConfig.Maps[sel.map].Name), Difficulty.Levels[sel.difficulty].Name,
		string.upper(sel.privacy), state.max), 16, C.ink, { Position = UDim2.fromOffset(0, 30) })
	local create = UI.Button(bottom, "CREATE  →", 30, C.yellow, C.navyDeep, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
	create.Activated:Connect(function() send("create", sel.map, sel.difficulty, sel.privacy) end)
end

local function drawParty(right, party)
	local amHost = party.hostId == player.UserId
	preview(right, party.mapId, party.difficulty)
	UI.Text(right, ("PLAYERS %d/%d"):format(#party.members, party.max), 15, C.title, { LayoutOrder = 1 })
	local slots = frame(right, UDim2.fromOffset(680, 130), 2)
	UI.list(slots, Enum.FillDirection.Horizontal, 10)
	for i = 1, party.max do slotFor(slots, i, party.members[i], party, amHost) end
	difficultyCards(right, 3, party.difficulty, amHost, party.mapId)
	privacyRow(right, 5, party.privacy, amHost)
	local bottom = frame(right, UDim2.fromOffset(680, 64), 10)
	local leave = UI.Button(bottom, "LEAVE", 20, C.red, C.white, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0) })
	leave.Activated:Connect(function() send("leave") end)
	if amHost then
		local allReady = true
		for _, m in ipairs(party.members) do if not m.ready then allReady = false end end
		local start = UI.Button(bottom, allReady and "START SHIFT  →" or "WAITING FOR READY…", 26, allReady and C.yellow or C.gray, C.navyDeep,
			{ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Active = allReady })
		start.Activated:Connect(function() if allReady then send("start") end end)
	else
		local me
		for _, m in ipairs(party.members) do if m.userId == player.UserId then me = m end end
		local ready = UI.Button(bottom, me and me.ready and "✓ READY" or "READY UP", 26, me and me.ready and C.yellowDark or C.yellow, C.navyDeep,
			{ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
		ready.Activated:Connect(function() send("ready", not (me and me.ready)) end)
	end
end

local function drawJoin()
	local list = frame(body, UDim2.fromOffset(1000, 590), 1)
	UI.list(list, nil, 10).VerticalAlignment = Enum.VerticalAlignment.Top
	UI.Text(list, "OPEN SHIFTS", 16, C.title, { LayoutOrder = 0 })
	local any = false
	for i, p in ipairs(state.parties) do
		any = true
		local row = card(list, UDim2.fromOffset(1000, 70), i, C.navyLight)
		local lv = Difficulty.Levels[p.difficulty]
		UI.Text(row, "👑 " .. p.hostName, 19, C.ink, { Position = UDim2.fromOffset(18, 10) })
		UI.Text(row, ("%s · %s · %s"):format(MapConfig.Maps[p.mapId].Name, lv.Name, p.privacy == "Friends" and "👥 FRIENDS ONLY" or "🌍 PUBLIC"),
			14, C.grayLight, { Position = UDim2.fromOffset(18, 40), Font = Enum.Font.GothamBold })
		UI.Text(row, ("%d/%d"):format(#p.members, p.max), 24, #p.members >= p.max and C.red or C.yellow,
			{ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -150, 0.5, 0) })
		local full = #p.members >= p.max
		local mine = p.id == state.mine
		local b = UI.Button(row, mine and "YOURS" or full and "FULL" or "JOIN", 20, (full or mine) and C.gray or C.yellow, C.navyDeep,
			{ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Active = not full and not mine })
		if not full and not mine then
			b.Activated:Connect(function()
				send("join", p.id)
				tab = "Create"
			end)
		end
	end
	if not any then
		UI.Text(list, "No open shifts right now. Create one!", 18, C.grayLight, { LayoutOrder = 1 })
	end
end

function MM.Draw()
	if not panel or not panel.Visible then return end
	for _, c in ipairs(body:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local party = myParty()
	tabJoin.Text = ("JOIN (%d)"):format(#state.parties)
	tabCreate.Text = party and "MY PARTY" or "CREATE"
	tabCreate.BackgroundColor3 = tab == "Create" and C.yellow or C.navyLight
	tabCreate.TextColor3 = tab == "Create" and C.navyDeep or C.ink
	tabJoin.BackgroundColor3 = tab == "Join" and C.yellow or C.navyLight
	tabJoin.TextColor3 = tab == "Join" and C.navyDeep or C.ink
	title.Text = party and "SHIFT // PARTY" or tab == "Join" and "SHIFT // JOIN" or "SHIFT // NEW"
	if tab == "Join" then return drawJoin() end
	drawMaps(body, party and party.mapId or sel.map, not party or party.hostId == player.UserId)
	local right = frame(body, UDim2.fromOffset(690, 590), 2)
	UI.list(right, nil, 8).VerticalAlignment = Enum.VerticalAlignment.Top
	if party then drawParty(right, party) else drawCreate(right) end
end

function MM.SetProfile(p)
	profile = p
	-- never preselect a map this player can't play
	local i = MapConfig.IndexOf(sel.map)
	if not i or i > p.Highest or not p.Built[sel.map] then sel.map = MapConfig.Order[1] end
	MM.Draw()
end

function MM.SetState(s)
	state = s
	MM.Draw()
end

function MM.Open()
	panel.Visible = true
	tab = "Create"
	Sfx.Play("MenuOpen")
	MM.Draw()
end

function MM.Close()
	if panel.Visible then Sfx.Play("MenuClose") end
	panel.Visible = false
end

function MM.IsOpen()
	return panel.Visible
end

function MM.Build(gui, ui, partyRemote)
	UI, C, remote = ui, ui.Colors, partyRemote
	panel = UI.Panel(gui, "Matchmaking", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 8,
	})
	panel:FindFirstChildOfClass("UIPadding"):Destroy()
	UI.pad(panel, 24, 18)
	UI.list(panel, nil, 12)
	local head = frame(panel, UDim2.fromOffset(1000, 52), 0)
	title = UI.Text(head, "SHIFT // NEW", 32, C.title, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
	UI.Bubbles(head, { { 830, 2, 22 }, { 866, 26, 13 }, { 800, 28, 10 } }, 1, C.yellow)
	local tabs = frame(head, UDim2.fromOffset(400, 52), 0, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.58, 0) })
	UI.list(tabs, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center)
	tabCreate = UI.Button(tabs, "CREATE", 18, C.yellow, C.navyDeep, { LayoutOrder = 1 })
	tabJoin = UI.Button(tabs, "JOIN (0)", 18, C.navyLight, C.ink, { LayoutOrder = 2 })
	tabCreate.Activated:Connect(function() tab = "Create" MM.Draw() end)
	tabJoin.Activated:Connect(function() tab = "Join" MM.Draw() end)
	local close = UI.Button(head, "X", 20, C.red, C.white, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
	close.Activated:Connect(MM.Close)
	body = frame(panel, UDim2.fromOffset(1000, 590), 1)
	UI.list(body, Enum.FillDirection.Horizontal, 10)
	body:FindFirstChildOfClass("UIListLayout").VerticalAlignment = Enum.VerticalAlignment.Top
	return panel
end

return MM
