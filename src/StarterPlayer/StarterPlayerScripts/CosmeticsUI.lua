-- Cosmetics menu (Figma "SC/Cosmetics Window"): filter by slot, see every item with rarity and status,
-- preview it on a janitor, then equip / unequip / buy. The server decides everything; this only asks.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Cosmetics = require(ReplicatedStorage.Shared.CosmeticsConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)

local M = {}
local UI, C, remotes, openShop
local win, grid, tabs, view, model, info = nil, nil, nil, nil, nil, {}
local profile
local filter = "All"
local selected
local spin = math.pi -- start facing the camera
local dragging, lastDrag = false, 0
local fx = {} -- effect stand-ins in the big preview (particles don't render in a ViewportFrame)
local thumbs = {} -- [id] = ViewportFrame thumbnail, built once and reused between redraws
local outfitBar, outfitPick = nil, 1
local stamp -- big in-window confirmation ("OUTFIT 1 SAVED!"), so feedback never hides behind the window
local Shop = require(ReplicatedStorage.Shared.MonetizationConfig)

local TAB_LABEL = { Outfit = "OUTFIT", Hat = "HAT", Head = "HEAD", Face = "FACE", Back = "BACK", Effect = "FX", Mop = "MOP" }

local function status(id)
	local item = Cosmetics.Items[id]
	if profile.Equipped and profile.Equipped[item.Slot] == id then return "Equipped" end
	if profile.Owned and profile.Owned[id] then return "Owned" end
	if item.Cash then return "Buy" end
	return "Locked"
end

-- The real janitor (StarterCharacter) dressed with the same Cosmetics.Apply the server uses on
-- players, anchored and script-free, so it is display only. Mop skins put the real mop in its hand;
-- effects get a few floating stand-in parts because particles don't render inside a ViewportFrame.
local function holdMop(model, mopId)
	local src = ReplicatedStorage:FindFirstChild("PreviewMop")
	local arm = model:FindFirstChild("Right Arm")
	if not (src and src.PrimaryPart and arm) then return end
	local mop = src:Clone()
	local grip = src:GetAttribute("Grip") or CFrame.new()
	-- same pose as a held tool: RightGrip C0 on the arm, the tool's Grip as C1
	local target = arm.CFrame * CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0) * grip:Inverse()
	local delta = target * mop.PrimaryPart.CFrame:Inverse()
	for _, d in ipairs(mop:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true d.CFrame = delta * d.CFrame end
	end
	if mopId then Cosmetics.TintMop(mop, mopId) end
	mop.Parent = model
end

local function effectParts(model, id, list)
	local look = Cosmetics.Items[id].Look or {}
	local color = look.Particles and look.Particles.Color or look.Sparkles
	if not color then return end
	for i = 1, 10 do
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		b.Size = Vector3.one * (look.Particles and 0.35 or 0.2)
		b.Material = look.Particles and Enum.Material.Glass or Enum.Material.Neon
		b.Transparency = look.Particles and 0.35 or 0
		b.Color = color
		b.Anchored, b.CanCollide, b.CastShadow = true, false, false
		b.Parent = model
		if list then table.insert(list, { part = b, i = i, bubble = look.Particles ~= nil }) end
	end
end

local function buildJanitor(wear, withMop)
	local base = StarterPlayer:FindFirstChild("StarterCharacter")
	if not base then return end
	local m = base:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true end
		if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
	end
	m:PivotTo(CFrame.new())
	for slot, wid in pairs(wear) do
		if slot ~= "Mop" and slot ~= "Effect" then Cosmetics.Apply(m, wid) end
	end
	if withMop then holdMop(m, wear.Mop) end
	return m
end

-- Big preview: the equipped set with `id` swapped into its slot. Old model is destroyed each time.
local function dressPreview(id)
	if model then model:Destroy() end
	table.clear(fx)
	local wear = table.clone(profile.Equipped or {})
	if id then wear[Cosmetics.Items[id].Slot] = id end
	model = buildJanitor(wear, true)
	if not model then return end
	if wear.Effect then effectParts(model, wear.Effect, fx) end
	model.Parent = view
end

-- Card thumbnail: the plain janitor wearing just this item, framed on the part that matters.
local FRAMING = {
	Outfit = { CFrame.new(0, 0.4, -10.5), Vector3.new(0, 0.1, 0), 30 },
	Effect = { CFrame.new(0, 0.4, -10.5), Vector3.new(0, 0.1, 0), 30 },
	Hat = { CFrame.new(0, 3.2, -6.2), Vector3.new(0, 2.1, 0), 34 },
	Head = { CFrame.new(1.2, 2.1, -4.4), Vector3.new(0, 1.6, 0), 32 },
	Face = { CFrame.new(0.8, 1.8, -3.8), Vector3.new(0, 1.55, 0), 32 },
	Back = { CFrame.new(2.6, 1.6, 5.6), Vector3.new(0, 0.6, 0), 34 },
	Mop = { CFrame.new(-3.2, 0.4, -9), Vector3.new(0.6, -0.3, 0), 34 },
}
local function thumbnail(id)
	if thumbs[id] then return thumbs[id] end
	local item = Cosmetics.Items[id]
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Thumb"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(175, 175, 185)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -1.5, 1)
	local m = buildJanitor({ [item.Slot] = id }, item.Slot == "Mop")
	if m then
		if item.Slot == "Effect" then effectParts(m, id) end
		-- effect stand-ins sit in a still ring for the thumbnail
		local n = 0
		for _, d in ipairs(m:GetChildren()) do
			if d:IsA("Part") and d.Shape == Enum.PartType.Ball and not d:FindFirstAncestorWhichIsA("Folder") and d.Name == "Part" then
				n += 1
				local a = n / 10 * math.pi * 2
				d.CFrame = CFrame.new(math.cos(a) * 1.9, -1.5 + n * 0.38, math.sin(a) * 1.9)
			end
		end
		m.Parent = vp
	end
	local f = FRAMING[item.Slot] or FRAMING.Outfit
	local cam = Instance.new("Camera")
	cam.FieldOfView = f[3]
	cam.CFrame = CFrame.lookAt(f[1].Position, f[2])
	cam.Parent = vp
	vp.CurrentCamera = cam
	thumbs[id] = vp
	return vp
end

-- Same thumbnail for the Janitor Shop cards: a copy of the Style Room one (same janitor, framing, light).
function M.Thumbnail(id)
	local vp = thumbnail(id):Clone()
	vp.CurrentCamera = vp:FindFirstChildOfClass("Camera")
	return vp
end

local function rarityPill(parent, rarity, props)
	local t = UI.Text(parent, string.upper(rarity), 12, C.navyDeep, props)
	t.BackgroundTransparency = 0
	t.BackgroundColor3 = Cosmetics.Rarities[rarity].Color
	UI.corner(t, 6)
	UI.pad(t, 8, 3)
	return t
end

local function drawInfo()
	local id = selected
	local item = id and Cosmetics.Items[id]
	info.name.Text = item and item.Name or "Pick a cosmetic"
	info.rarity.Visible = item ~= nil
	if item then
		info.rarity.Text = string.upper(item.Rarity)
		info.rarity.BackgroundColor3 = Cosmetics.Rarities[item.Rarity].Color
	end
	info.slot.Text = item and Cosmetics.SlotNames[item.Slot] or ""
	info.unlock.Text = item and ("How to get it: " .. Cosmetics.Unlock(item)) or ""
	local st = id and status(id)
	local b = info.action
	b.Visible = id ~= nil
	if st == "Equipped" then
		b.Text, b.BackgroundColor3, b.TextColor3 = "UNEQUIP", C.navyLight, C.ink
	elseif st == "Owned" then
		b.Text, b.BackgroundColor3, b.TextColor3 = "EQUIP", C.yellow, C.navyDeep
	elseif st == "Buy" then
		b.Text, b.BackgroundColor3, b.TextColor3 = ("BUY  $%d"):format(item.Cash), C.yellow, C.navyDeep
	elseif item and (item.Pass or item.Product) then
		b.Text, b.BackgroundColor3, b.TextColor3 = "SEE IN SHOP", C.yellow, C.navyDeep
	else
		b.Text, b.BackgroundColor3, b.TextColor3 = "🔒 LOCKED", C.gray, C.ink
	end
	info.state.Text = st == "Equipped" and "✓ Wearing this now" or st == "Owned" and "Owned" or "Not owned yet"
	info.state.TextColor3 = st == "Equipped" and C.green or C.grayLight
	dressPreview(id)
end

local function card(id, order)
	local item = Cosmetics.Items[id]
	local st = status(id)
	local rc = Cosmetics.Rarities[item.Rarity].Color
	local b = Instance.new("TextButton")
	b.Name = id
	b.Text = ""
	b.AutoButtonColor = false
	b.LayoutOrder = order
	b.BackgroundColor3 = st == "Locked" and C.track or C.panel2
	UI.corner(b, 14)
	local s = UI.stroke(b, id == selected and C.title or rc, id == selected and 4 or 2.5)
	local tile = Instance.new("Frame")
	tile.BackgroundColor3 = rc
	tile.BackgroundTransparency = st == "Locked" and 0.7 or 0.35
	tile.Position = UDim2.fromOffset(8, 8)
	tile.Size = UDim2.new(1, -16, 0, 70)
	UI.corner(tile, 10)
	tile.Parent = b
	tile.ClipsDescendants = true
	local thumb = thumbnail(id)
	thumb.ImageTransparency = st == "Locked" and 0.35 or 0
	thumb.Parent = tile
	UI.Text(b, item.Name, 14, st == "Locked" and C.muted or C.ink, { Position = UDim2.fromOffset(10, 84), Size = UDim2.new(1, -20, 0, 32),
		AutomaticSize = Enum.AutomaticSize.None, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	local pillText = st == "Equipped" and "✓ ON" or st == "Owned" and "OWNED" or st == "Buy" and ("$" .. item.Cash) or "🔒"
	local pillColor = st == "Equipped" and C.green or st == "Owned" and C.navyLight or st == "Buy" and C.yellow or C.gray
	local pill = UI.Text(b, pillText, 12, C.navyDeep, { Position = UDim2.new(0, 10, 1, -28) })
	pill.BackgroundTransparency = 0
	pill.BackgroundColor3 = pillColor
	UI.corner(pill, 6)
	UI.pad(pill, 7, 2)
	b.MouseEnter:Connect(function() s.Thickness = 4 UI.HoverClick() end)
	b.MouseLeave:Connect(function() s.Thickness = id == selected and 4 or 2.5 end)
	b.Activated:Connect(function()
		UI.PressClick()
		selected = id
		M.Draw()
	end)
	b.Parent = grid
end

function M.Draw()
	if not (win and profile) then return end
	for _, t in ipairs(tabs:GetChildren()) do
		if t:IsA("GuiButton") then
			local on = t.Name == filter
			t.BackgroundColor3 = on and C.yellow or C.navyLight
			t.TextColor3 = on and C.navyDeep or C.ink
		end
	end
	for _, vp in pairs(thumbs) do vp.Parent = nil end -- keep the cached thumbnails out of the cleanup
	for _, c in ipairs(grid:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local ids = {}
	for id, item in pairs(Cosmetics.Items) do
		-- items tied to a pass/product that isn't on sale are left out until it is (unless owned)
		local visible = (profile.Owned and profile.Owned[id]) or Shop.Obtainable(item)
		if visible and (filter == "All" or item.Slot == filter) then table.insert(ids, id) end
	end
	local order = { Equipped = 0, Owned = 1, Buy = 2, Locked = 3 }
	table.sort(ids, function(a, b)
		local sa, sb = order[status(a)], order[status(b)]
		if sa ~= sb then return sa < sb end
		local ra, rb = Cosmetics.Rarities[Cosmetics.Items[a].Rarity].Order, Cosmetics.Rarities[Cosmetics.Items[b].Rarity].Order
		if ra ~= rb then return ra > rb end
		return Cosmetics.Items[a].Name < Cosmetics.Items[b].Name
	end)
	for i, id in ipairs(ids) do card(id, i) end
	M.DrawOutfits()
	local equipped = 0
	for _ in pairs(profile.Equipped or {}) do equipped += 1 end
	info.count.Text = ("%d equipped"):format(equipped)
	drawInfo()
end

-- Saved outfits (1 free, 4 with the Extra Cosmetic Slots pass): pick a slot, then WEAR or SAVE.
function M.DrawOutfits()
	local slots = profile.OutfitSlots or Shop.OutfitSlots.Free
	for i = 1, Shop.OutfitSlots.Pass do
		local b = outfitBar:FindFirstChild("Slot" .. i)
		local locked = i > slots
		b.Visible = not locked or Shop.OnSale("Pass", "CosmeticSlots") -- no lock teasers for a pass that isn't on sale
		local saved = profile.Outfits and profile.Outfits[tostring(i)]
		b.Text = locked and "🔒" or tostring(i) .. (saved and "" or " ·")
		b.BackgroundColor3 = locked and C.gray or i == outfitPick and C.yellow or C.navyLight
		b.TextColor3 = locked and C.muted or C.navyDeep
	end
end

local TweenService = game:GetService("TweenService")
local function flash(text, good)
	stamp.Text = text:upper()
	stamp.TextColor3 = good and C.green or C.red
	stamp.Visible = true
	stamp.Rotation = -6
	local sc = stamp:FindFirstChildOfClass("UIScale")
	sc.Scale = 0.4
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(stamp, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Rotation = -3 }):Play()
	local token = {}
	stamp:SetAttribute("Token", tostring(token))
	task.delay(1.8, function()
		if stamp:GetAttribute("Token") == tostring(token) then stamp.Visible = false end
	end)
end

function M.Build(gui, ui, r, shopOpener)
	UI, C, remotes, openShop = ui, ui.Colors, r, shopOpener
	local body, close
	win, body, close = UI.Window(gui, "Cosmetics", "STYLE ROOM", 960, 560, 7)
	close.Activated:Connect(function() M.Close() end)
	info.count = UI.Text(win, "", 15, C.grayLight, { Position = UDim2.fromOffset(250, 28), Font = Enum.Font.GothamMedium })
	-- filters
	tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.new(0, 600, 0, 44)
	tabs.Parent = body
	UI.list(tabs, Enum.FillDirection.Horizontal, 6)
	local names = { "All" }
	for _, s in ipairs(Cosmetics.Slots) do table.insert(names, s) end
	for i, n in ipairs(names) do
		local t = Instance.new("TextButton")
		t.Name = n
		t.Text = n == "All" and "ALL" or TAB_LABEL[n]
		t.Font = UI.FONT
		t.TextSize = 14
		t.Size = UDim2.fromOffset(n == "All" and 52 or 72, 38)
		t.LayoutOrder = i
		t.AutoButtonColor = false
		UI.corner(t, 10)
		t.Activated:Connect(function() UI.PressClick() filter = n M.Draw() end)
		t.MouseEnter:Connect(UI.HoverClick)
		t.Parent = tabs
	end
	-- grid
	grid = Instance.new("ScrollingFrame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(0, 52)
	grid.Size = UDim2.new(0, 600, 1, -110)
	grid.ScrollBarThickness = 6
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.Parent = body
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(136, 160)
	gl.CellPadding = UDim2.fromOffset(10, 10)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	UI.pad(grid, 4, 4)
	-- saved outfits bar under the grid
	outfitBar = Instance.new("Frame")
	outfitBar.Name = "Outfits"
	outfitBar.BackgroundColor3 = C.panel2
	outfitBar.AnchorPoint = Vector2.new(0, 1)
	outfitBar.Position = UDim2.fromScale(0, 1)
	outfitBar.Size = UDim2.fromOffset(600, 52)
	UI.corner(outfitBar, 14)
	UI.stroke(outfitBar, C.border, 2)
	UI.pad(outfitBar, 12, 0)
	UI.list(outfitBar, Enum.FillDirection.Horizontal, 8)
	outfitBar.Parent = body
	UI.Text(outfitBar, "OUTFITS", 16, C.title, { LayoutOrder = 0 })
	for i = 1, Shop.OutfitSlots.Pass do
		local b = Instance.new("TextButton")
		b.Name = "Slot" .. i
		b.Font = UI.FONT
		b.TextSize = 18
		b.Size = UDim2.fromOffset(52, 36)
		b.LayoutOrder = i
		b.AutoButtonColor = false
		UI.corner(b, 10)
		b.MouseEnter:Connect(UI.HoverClick)
		b.Activated:Connect(function()
			UI.PressClick()
			if i > (profile.OutfitSlots or Shop.OutfitSlots.Free) then M.Close() openShop() return end
			outfitPick = i
			M.DrawOutfits()
		end)
		b.Parent = outfitBar
	end
	-- confirmation stamp over the item grid
	stamp = UI.Text(body, "", 34, C.green, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(300, 240),
		Visible = false, ZIndex = 30 })
	local sst = Instance.new("UIStroke")
	sst.Color = C.navyDeep
	sst.Thickness = 4
	sst.Parent = stamp
	Instance.new("UIScale").Parent = stamp
	remotes.Notify.OnClientEvent:Connect(function(text)
		if win.Visible and type(text) == "string" and text:find("^Outfit") then
			local good = text:find("saved") or text:find("updated") or text:find("loaded")
			flash(text, good ~= nil)
			if good then Sfx.Play("ObjectiveDone") end
		end
	end)
	local wear = UI.Button(outfitBar, "LOAD", 15, C.yellow, C.navyDeep, { LayoutOrder = 10 })
	wear.Activated:Connect(function() remotes.Cosmetics:FireServer("wearOutfit", outfitPick) end)
	local save = UI.Button(outfitBar, "SAVE", 15, C.navyLight, C.ink, { LayoutOrder = 11 })
	save.Activated:Connect(function() remotes.Cosmetics:FireServer("saveOutfit", outfitPick) end)
	-- preview side
	local side = Instance.new("Frame")
	side.BackgroundColor3 = C.panel2
	side.Position = UDim2.new(0, 616, 0, 0)
	side.Size = UDim2.new(1, -616, 1, 0)
	UI.corner(side, 16)
	side.Parent = body
	view = Instance.new("ViewportFrame")
	view.BackgroundColor3 = C.navyLight
	view.Position = UDim2.fromOffset(12, 12)
	view.Size = UDim2.new(1, -24, 0, 230)
	view.Ambient = Color3.fromRGB(170, 170, 180)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-1, -1, -1)
	UI.corner(view, 12)
	view.Parent = side
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.9, -11.5), Vector3.new(0, 0.5, 0))
	cam.Parent = view
	view.CurrentCamera = cam
	info.name = UI.Text(side, "", 22, C.ink, { Position = UDim2.fromOffset(16, 252) })
	info.rarity = rarityPill(side, "Common", { Position = UDim2.fromOffset(16, 284) })
	info.slot = UI.Text(side, "", 14, C.grayLight, { Position = UDim2.fromOffset(110, 286), Font = Enum.Font.GothamMedium })
	info.unlock = UI.Text(side, "", 14, C.grayLight, { Position = UDim2.fromOffset(16, 314), Size = UDim2.new(1, -32, 0, 36),
		AutomaticSize = Enum.AutomaticSize.None, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.GothamMedium })
	info.state = UI.Text(side, "", 15, C.grayLight, { Position = UDim2.fromOffset(16, 352) })
	info.action = UI.Button(side, "EQUIP", 20, C.yellow, C.navyDeep, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14) })
	info.action.Activated:Connect(function()
		local id = selected
		if not id then return end
		local item = Cosmetics.Items[id]
		local st = status(id)
		if st == "Equipped" then remotes.Cosmetics:FireServer("unequip", item.Slot)
		elseif st == "Owned" then remotes.Cosmetics:FireServer("equip", id)
		elseif st == "Buy" then remotes.BuyCosmetic:FireServer(id)
		elseif item.Pass or item.Product then M.Close() openShop() end
	end)
	-- drag (mouse / touch) to turn the janitor; right stick on a controller; slow turntable otherwise
	view.Active = true
	view.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			spin += input.Delta.X * 0.015
			lastDrag = os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		if not (win.Visible and model and model.Parent) then return end
		local t = os.clock()
		for _, pad in ipairs(UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)) do
			if pad.KeyCode == Enum.KeyCode.Thumbstick2 and math.abs(pad.Position.X) > 0.2 then
				spin += pad.Position.X * dt * 3
				lastDrag = t
			end
		end
		if not dragging and t - lastDrag > 2 then spin += dt * 0.6 end
		-- idle: a gentle bob and sway
		local idle = CFrame.new(0, math.sin(t * 2) * 0.06, 0) * CFrame.Angles(0, spin, math.sin(t * 1.3) * 0.03)
		model:PivotTo(idle)
		for _, f in ipairs(fx) do
			local a = f.i / #fx * math.pi * 2 + t * (f.bubble and 0.8 or 1.6)
			local y = f.bubble and ((t * 0.6 + f.i / #fx) % 1) * 5 - 2.5 or math.sin(t * 3 + f.i) * 1.8
			f.part.CFrame = CFrame.new(math.cos(a) * 1.8, y, math.sin(a) * 1.8)
			if not f.bubble then f.part.Transparency = 0.2 + 0.6 * (0.5 + 0.5 * math.sin(t * 6 + f.i * 2)) end
		end
	end)
end

function M.SetProfile(p)
	profile = p
	if win and win.Visible then M.Draw() end
end

function M.Open()
	if not profile then return end
	win.Visible = true
	Sfx.Play("MenuOpen")
	if not selected then
		for _, id in pairs(profile.Equipped or {}) do selected = id break end
	end
	M.Draw()
end

function M.Close()
	if win and win.Visible then
		win.Visible = false
		Sfx.Play("MenuClose")
	end
end

function M.IsOpen()
	return win ~= nil and win.Visible
end

return M
