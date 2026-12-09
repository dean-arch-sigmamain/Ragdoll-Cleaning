-- Janitor Shop window (layout from Dean's references: tab row, a big featured banner, colourful item
-- cards with one clear green buy button, wide game-pass rows, pack cards). Our own navy/yellow look.
-- Nothing here grants anything: cash buys go to BuyCosmetic, Robux to ShopPrompt; the server decides.
-- Robux items with Id 0 (not created yet) are not shown at all, so nothing looks buyable that isn't.
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shop = require(ReplicatedStorage.Shared.MonetizationConfig)
local Cosmetics = require(ReplicatedStorage.Shared.CosmeticsConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)
local Upgrades = require(ReplicatedStorage.Shared.UpgradeConfig)
local CosmeticsUI = require(script.Parent:WaitForChild("CosmeticsUI")) -- shares the Style Room 3D thumbnails

local M = {}
local UI, C, R
local win, body, cashText, tabBar
local profile
local tab = "Featured"
local slotFilter = "All"
local spinners = {} -- preview models turning while the window is open
local robuxPrice = {} -- ["Pass:VIP"] = 199, filled from MarketplaceService for configured ids

local TABS = { { "Featured", "⭐ FEATURED" }, { "Upgrades", "⚡ UPGRADES" }, { "Cosmetics", "👕 COSMETICS" }, { "Passes", "🎟 GAME PASSES" }, { "Packs", "💵 CASH & BOOSTS" } }
local ROW_TINT = { Color3.fromHex("9B5DE5"), Color3.fromHex("3E9BE5"), Color3.fromHex("E5484D"), Color3.fromHex("3DBE6A") }

local function gradient(obj, color, dark)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	obj.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient carries the colour (UIGradient multiplies)
	-- Phase 5 light theme: a soft tint of the card colour, lighter at the top
	g.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.82), color:Lerp(Color3.new(1, 1, 1), 0.62))
	g.Parent = obj
	return g
end

local function frame(parent, name, size, color, r)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.BackgroundColor3 = color or C.navyLight
	f.BackgroundTransparency = color and 0 or 1
	f.BorderSizePixel = 0
	if r then UI.corner(f, r) end
	f.Parent = parent
	return f
end

local function pill(parent, text, bg, fg, props)
	local t = UI.Text(parent, text, 13, fg or C.navyDeep, props)
	t.BackgroundTransparency = 0
	t.BackgroundColor3 = bg
	UI.corner(t, 6)
	UI.pad(t, 8, 3)
	return t
end

-- Pass/product picture (MonetizationConfig Icon, made in tools/blender_icons.py).
local function picture(parent, id, px, pos)
	local im = Instance.new("ImageLabel")
	im.Name = "Picture"
	im.Image = id or ""
	im.Size = UDim2.fromOffset(px, px)
	im.Position = pos
	im.BackgroundTransparency = 1
	im.Parent = parent
	return im
end

-- Big title text: navy with a white halo so it reads on any tinted card.
local function title(parent, text, size, props)
	local t = UI.Text(parent, text, size, C.ink, props)
	local s = Instance.new("UIStroke")
	s.Color = C.white
	s.Thickness = 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = t
	return t
end

-- Robux label for a pass/product: real price once fetched, SOON while the id is 0.
local function robuxLabel(kind, key, entry)
	if entry.Id == 0 then return "COMING SOON", false end -- not on sale yet: never looks buyable
	local k = kind .. ":" .. key
	if robuxPrice[k] == nil then
		robuxPrice[k] = false
		task.spawn(function()
			local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, entry.Id,
				kind == "Pass" and Enum.InfoType.GamePass or Enum.InfoType.Product)
			if ok and info and info.PriceInRobux then
				robuxPrice[k] = info.PriceInRobux
				M.Draw()
			end
		end)
	end
	return robuxPrice[k] and ("R$ " .. robuxPrice[k]) or "R$", true
end

-- One buy button. state: "cash" | "robux" | "owned" | "soon" | "reward"
local function buyButton(parent, label, state, onBuy, size, props)
	local bg = state == "cash" and C.yellow or state == "robux" and C.yellow or (state == "owned" or state == "soon") and C.gray or C.navyLight
	local fg = (state == "cash" or state == "robux") and C.navyDeep or C.ink
	local b = UI.Button(parent, label, size or 20, bg, fg, props)
	if (state == "cash" or state == "robux") and onBuy then
		b.Activated:Connect(function() UI.PressClick() onBuy() end)
	else
		b.Active = false
		b.AutoButtonColor = false
	end
	return b
end

local function cosmeticState(id)
	local item = Cosmetics.Items[id]
	if profile.Owned and profile.Owned[id] then return "owned", "OWNED ✓" end
	if item.Cash then return "cash", "$" .. item.Cash end
	if item.Pass then
		local label, ok = robuxLabel("Pass", item.Pass, Shop.GamePasses[item.Pass])
		return ok and "robux" or "soon", label
	end
	if item.Product then
		local label, ok = robuxLabel("Product", item.Product, Shop.Products[item.Product])
		return ok and "robux" or "soon", label
	end
	if item.Free then return "reward", "LVL " .. (item.Level or 1) end
	if item.Daily then return "reward", "DAY " .. item.Daily end
	if item.Timed then return "reward", "PLAY TIME" end
	return "reward", "EVENT"
end

local function buyCosmetic(id)
	local item = Cosmetics.Items[id]
	return function()
		if item.Cash then R.BuyCosmetic:FireServer(id)
		elseif item.Pass then R.ShopPrompt:FireServer("Pass", item.Pass)
		elseif item.Product then R.ShopPrompt:FireServer("Product", item.Product) end
	end
end

-- Janitor wearing `ids`, turning slowly in a ViewportFrame.
local function preview(parent, ids, size, pos)
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = size
	vp.Position = pos
	vp.Ambient = Color3.fromRGB(170, 170, 185)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = parent
	local base = StarterPlayer:FindFirstChild("StarterCharacter")
	if not base then return vp end
	local model = base:Clone()
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true end
		if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
	end
	Cosmetics.Apply(model, "ClassicNoob")
	for _, id in ipairs(ids) do
		if Cosmetics.Items[id].Slot ~= "Mop" then Cosmetics.Apply(model, id) end
	end
	model:PivotTo(CFrame.new())
	model.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 35
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.6, -12), Vector3.new(0, 0.2, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	table.insert(spinners, model)
	return vp
end

local function sectionHeader(order, text)
	local h = frame(body, "Header", UDim2.new(1, -12, 0, 34))
	h.LayoutOrder = order
	UI.Text(h, "// " .. text, 22, C.title, { Position = UDim2.fromOffset(4, 2) })
	local line = frame(h, "Line", UDim2.new(1, -260, 0, 2), C.navyLight)
	line.Position = UDim2.new(0, 250, 0.5, 0)
	return h
end

-- FEATURED --------------------------------------------------------------------------
local function featured()
	-- hero: the priciest cash cosmetic you don't own yet (else the priciest one)
	local best, bestAny
	for id, item in pairs(Cosmetics.Items) do
		if item.Cash then
			if not bestAny or item.Cash > Cosmetics.Items[bestAny].Cash then bestAny = id end
			if not (profile.Owned and profile.Owned[id]) and (not best or item.Cash > Cosmetics.Items[best].Cash) then best = id end
		end
	end
	local id = best or bestAny
	local item = Cosmetics.Items[id]
	local rc = Cosmetics.Rarities[item.Rarity].Color
	sectionHeader(1, "FEATURED")
	local hero = frame(body, "Hero", UDim2.new(1, -12, 0, 250), C.navyDeep, 16)
	hero.LayoutOrder = 2
	UI.stroke(hero, rc, 4)
	gradient(hero, rc, 0.6)
	pill(hero, string.upper(item.Rarity .. " " .. Cosmetics.SlotNames[item.Slot]), rc, C.navyDeep, { Position = UDim2.fromOffset(14, 10), TextSize = 15 })
	title(hero, string.upper(item.Name), 46, { Position = UDim2.fromOffset(24, 44), Size = UDim2.fromOffset(430, 110),
		AutomaticSize = Enum.AutomaticSize.None, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	pill(hero, string.upper(item.Rarity), rc, C.navyDeep, { Position = UDim2.fromOffset(24, 160) })
	pill(hero, Cosmetics.Icons[item.Slot] .. " " .. string.upper(Cosmetics.SlotNames[item.Slot]), C.navyLight, C.ink, { Position = UDim2.fromOffset(130, 160) })
	UI.Text(hero, "Show it off on every shift. Cosmetic only: it never changes cleaning or the timer.", 14, C.grayLight,
		{ Position = UDim2.fromOffset(24, 196), Font = Enum.Font.GothamMedium })
	preview(hero, { id }, UDim2.fromOffset(260, 240), UDim2.new(0, 440, 0, 4))
	local st, label = cosmeticState(id)
	buyButton(hero, label, st, buyCosmetic(id), 30, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 0.5, 0) })

	-- tool upgrades: the main thing to spend cash on
	local ub = frame(body, "UpgradeBanner", UDim2.new(1, -12, 0, 110), C.navyDeep, 16)
	ub.LayoutOrder = 3
	UI.stroke(ub, C.title, 3)
	gradient(ub, Color3.fromHex("4DB0FF"), 0.5)
	pill(ub, "TOOL UPGRADES", C.title, C.white, { Position = UDim2.fromOffset(14, 10), TextSize = 15 })
	title(ub, "⚡ CLEAN FASTER, CARRY MORE", 30, { Position = UDim2.fromOffset(24, 40) })
	UI.Text(ub, "Turbo Mop, Big Bag and Power Glove. Earned with shift cash and your level.", 14, C.ink, { Position = UDim2.fromOffset(24, 80), Font = Enum.Font.GothamMedium })
	buyButton(ub, "SEE UPGRADES", "cash", function() tab = "Upgrades" body.CanvasPosition = Vector2.zero M.Draw() end, 22,
		{ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 0.5, 0) })

	-- bundle banner (only when the product exists)
	local bundle = Shop.Products.StyleBundle
	if Shop.OnSale("Product", "StyleBundle") then
		local bb = frame(body, "Bundle", UDim2.new(1, -12, 0, 170), C.navyDeep, 16)
		bb.LayoutOrder = 4
		UI.stroke(bb, C.yellow, 3)
		gradient(bb, Color3.fromHex("FFC72C"), 0.4)
		pill(bb, ("BUNDLE · %d ITEMS"):format(#bundle.Items), C.red, C.white, { Position = UDim2.fromOffset(14, 10), TextSize = 15 })
		picture(bb, bundle.Icon, 60, UDim2.fromOffset(18, 34))
		title(bb, string.upper(bundle.Name), 38, { Position = UDim2.fromOffset(84, 44) })
		local chips = frame(bb, "Items", UDim2.fromOffset(560, 30))
		chips.Position = UDim2.fromOffset(24, 96)
		UI.list(chips, Enum.FillDirection.Horizontal, 8)
		local owned = true
		for i, bid in ipairs(bundle.Items) do
			local bi = Cosmetics.Items[bid]
			owned = owned and profile.Owned and profile.Owned[bid]
			pill(chips, Cosmetics.Icons[bi.Slot] .. " " .. bi.Name, Cosmetics.Rarities[bi.Rarity].Color, C.navyDeep, { LayoutOrder = i })
		end
		UI.Text(bb, "Three items in one buy. Items you already own are skipped.", 14, C.grayLight, { Position = UDim2.fromOffset(24, 134), Font = Enum.Font.GothamMedium })
		preview(bb, bundle.Items, UDim2.fromOffset(170, 166), UDim2.new(0, 560, 0, 2))
		local label, ok = robuxLabel("Product", "StyleBundle", bundle)
		buyButton(bb, owned and "OWNED ✓" or label, owned and "owned" or ok and "robux" or "soon",
			function() R.ShopPrompt:FireServer("Product", "StyleBundle") end, 26, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 0.5, 0) })
	end

	-- crate banner, odds first (only when the product exists)
	local crate = Shop.Products.ClearCrate
	if not Shop.OnSale("Product", "ClearCrate") then return end
	local cb = frame(body, "Crate", UDim2.new(1, -12, 0, 130), C.navyDeep, 16)
	cb.LayoutOrder = 5
	UI.stroke(cb, Cosmetics.Rarities.Epic.Color, 3)
	gradient(cb, Color3.fromHex("9B5DE5"), 0.4)
	pill(cb, "MYSTERY CRATE", Cosmetics.Rarities.Epic.Color, C.white, { Position = UDim2.fromOffset(14, 10), TextSize = 15 })
	picture(cb, crate.Icon, 52, UDim2.fromOffset(18, 32))
	title(cb, string.upper(crate.Name), 32, { Position = UDim2.fromOffset(76, 42) })
	local odds = frame(cb, "Odds", UDim2.fromOffset(700, 30))
	odds.Position = UDim2.fromOffset(24, 84)
	UI.list(odds, Enum.FillDirection.Horizontal, 8)
	local total = 0
	for _, e in ipairs(crate.Pool) do total += e.Weight end
	for i, e in ipairs(crate.Pool) do
		local ci = Cosmetics.Items[e.Item]
		pill(odds, ("%s %d%%"):format(ci.Name, math.round(100 * e.Weight / total)), Cosmetics.Rarities[ci.Rarity].Color, C.navyDeep, { LayoutOrder = i })
	end
	local cl, cok = robuxLabel("Product", "ClearCrate", crate)
	buyButton(cb, cl, cok and "robux" or "soon", function() R.ShopPrompt:FireServer("Product", "ClearCrate") end, 24,
		{ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -28, 0.5, 0) })
end

-- COSMETICS -------------------------------------------------------------------------
local function cosmetics()
	local filters = frame(body, "Filters", UDim2.new(1, -12, 0, 40))
	filters.LayoutOrder = 1
	UI.list(filters, Enum.FillDirection.Horizontal, 6)
	local names = { "All" }
	for _, s in ipairs(Cosmetics.Slots) do table.insert(names, s) end
	for i, n in ipairs(names) do
		local on = n == slotFilter
		local t = Instance.new("TextButton")
		t.Name = n
		t.Text = n == "All" and "ALL" or (Cosmetics.Icons[n] .. " " .. string.upper(Cosmetics.SlotNames[n]))
		t.Font = UI.FONT
		t.TextSize = 14
		t.TextColor3 = on and C.navyDeep or C.ink
		t.BackgroundColor3 = on and C.yellow or C.navyLight
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromOffset(0, 34)
		t.LayoutOrder = i
		t.AutoButtonColor = false
		UI.corner(t, 10)
		UI.pad(t, 12, 0)
		t.Activated:Connect(function() UI.PressClick() slotFilter = n M.Draw() end)
		t.Parent = filters
	end
	local grid = frame(body, "Grid", UDim2.new(1, -12, 0, 0))
	grid.LayoutOrder = 2
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(0.5, -6, 0, 150)
	gl.CellPadding = UDim2.fromOffset(12, 12)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	local ids = {}
	for id, item in pairs(Cosmetics.Items) do
		local visible = (profile.Owned and profile.Owned[id]) or Shop.Obtainable(item)
		if visible and (slotFilter == "All" or item.Slot == slotFilter) then table.insert(ids, id) end
	end
	local rank = { cash = 1, robux = 2, reward = 3, soon = 4, owned = 5 }
	table.sort(ids, function(a, b)
		local sa, sb = rank[(cosmeticState(a))], rank[(cosmeticState(b))]
		if sa ~= sb then return sa < sb end
		local ia, ib = Cosmetics.Items[a], Cosmetics.Items[b]
		local ra, rb = Cosmetics.Rarities[ia.Rarity].Order, Cosmetics.Rarities[ib.Rarity].Order
		if ra ~= rb then return ra > rb end
		return ia.Name < ib.Name
	end)
	grid.Size = UDim2.new(1, -12, 0, math.ceil(#ids / 2) * 162)
	for i, id in ipairs(ids) do
		local item = Cosmetics.Items[id]
		local rc = Cosmetics.Rarities[item.Rarity].Color
		local st, label = cosmeticState(id)
		local card = frame(grid, id, UDim2.new(), rc, 16)
		card.LayoutOrder = i
		UI.stroke(card, UI.shade(rc, -0.35), 3)
		gradient(card, rc, 0.5)
		title(card, item.Name, 24, { Position = UDim2.fromOffset(16, 10) })
		pill(card, string.upper(item.Rarity), rc, C.navyDeep, { Position = UDim2.fromOffset(16, 46) })
		UI.Text(card, Cosmetics.Unlock(item), 13, C.ink, { Position = UDim2.fromOffset(16, 76), Font = Enum.Font.GothamBold })
		-- 3D preview (the janitor wearing the item, Style Room framing) is the main picture of the card
		local stage = Instance.new("Frame")
		stage.Name = "Stage"
		stage.AnchorPoint = Vector2.new(1, 0.5)
		stage.Position = UDim2.new(1, -10, 0.5, 0)
		stage.Size = UDim2.fromOffset(134, 134)
		stage.BackgroundColor3 = C.white
		stage.BackgroundTransparency = 0.35
		UI.corner(stage, 67)
		UI.stroke(stage, C.white, 2).Transparency = 0.3
		local vp = CosmeticsUI.Thumbnail(id)
		vp.Parent = stage
		stage.Parent = card
		buyButton(card, label, st, buyCosmetic(id), 18, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -10) })
		if st == "owned" then card.BackgroundTransparency = 0.25 end
	end
end

-- GAME PASSES -----------------------------------------------------------------------
local function passes()
	sectionHeader(1, "GAME PASSES")
	local keys = {}
	for k in pairs(Shop.GamePasses) do
		if Shop.OnSale("Pass", k) or (profile.Passes and profile.Passes[k]) then table.insert(keys, k) end
	end
	table.sort(keys)
	for i, key in ipairs(keys) do
		local pass = Shop.GamePasses[key]
		local tint = ROW_TINT[(i - 1) % #ROW_TINT + 1]
		local row = frame(body, key, UDim2.new(1, -12, 0, 120), tint, 16)
		row.LayoutOrder = i + 1
		UI.stroke(row, C.title, 3)
		gradient(row, tint, 0.65)
		picture(row, pass.Icon, 116, UDim2.fromOffset(4, 2))
		title(row, string.upper(pass.Name), 30, { Position = UDim2.fromOffset(126, 22) })
		UI.Text(row, pass.Perk, 16, C.ink, { Position = UDim2.fromOffset(128, 68), Font = Enum.Font.GothamBold })
		local owned = profile.Passes and profile.Passes[key]
		local label, ok = robuxLabel("Pass", key, pass)
		buyButton(row, owned and "OWNED ✓" or label, owned and "owned" or ok and "robux" or "soon",
			function() R.ShopPrompt:FireServer("Pass", key) end, 24, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0) })
	end
end

-- CASH & BOOSTS ---------------------------------------------------------------------
local function packs()
	sectionHeader(1, "CASH & BOOSTS")
	local grid = frame(body, "Grid", UDim2.new(1, -12, 0, 0))
	grid.LayoutOrder = 2
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(0.5, -6, 0, 170)
	gl.CellPadding = UDim2.fromOffset(12, 12)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	local list = {
		{ "CashSmall", C.green, "+" .. Shop.Products.CashSmall.Amount .. " CASH", "A pile of cash for cosmetics." },
		{ "CashLarge", C.green, "+" .. Shop.Products.CashLarge.Amount .. " CASH", "A bag of cash for cosmetics." },
		{ "XPBoost", Cosmetics.Rarities.Rare.Color, "2X XP · " .. Shop.Products.XPBoost.Minutes .. " MIN",
			"Double XP only. Maps still unlock at 90% clean." },
	}
	for i = #list, 1, -1 do
		if not Shop.OnSale("Product", list[i][1]) then table.remove(list, i) end
	end
	grid.Size = UDim2.new(1, -12, 0, math.ceil(#list / 2) * 182)
	for i, e in ipairs(list) do
		local key, tint, big, sub = table.unpack(e)
		local p = Shop.Products[key]
		local card = frame(grid, key, UDim2.new(), tint, 16)
		card.LayoutOrder = i
		UI.stroke(card, C.title, 3)
		gradient(card, tint, 0.55)
		picture(card, p.Icon, 150, UDim2.fromOffset(6, 10))
		title(card, big, 30, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 16) })
		UI.Text(card, sub, 13, C.ink, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 58), Font = Enum.Font.GothamBold,
			Size = UDim2.new(1, -170, 0, 36), AutomaticSize = Enum.AutomaticSize.None, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Right })
		local label, ok = robuxLabel("Product", key, p)
		buyButton(card, label, ok and "robux" or "soon", function() R.ShopPrompt:FireServer("Product", key) end, 22,
			{ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -16) })
	end
	UI.Text(body, "Extra shift time is sold in the shift menu during a shift.", 13, C.grayLight, { LayoutOrder = 3, Font = Enum.Font.GothamMedium })
end

-- UPGRADES --------------------------------------------------------------------------
local function upgrades()
	sectionHeader(1, "TOOL UPGRADES")
	for i, id in ipairs(Upgrades.Order) do
		local u = Upgrades.Tools[id]
		local tier = (profile.Upgrades and profile.Upgrades[id]) or 0
		local tint = ROW_TINT[(i % #ROW_TINT) + 1]
		local row = frame(body, id, UDim2.new(1, -12, 0, 124), tint, 16)
		row.LayoutOrder = i + 1
		UI.stroke(row, C.title, 3)
		gradient(row, tint, 0.65)
		UI.Text(row, u.Icon, 56, C.ink, { Position = UDim2.fromOffset(22, 26) })
		title(row, string.upper(u.Name), 30, { Position = UDim2.fromOffset(110, 14) })
		local now, nxt = u.Values[tier + 1], u.Values[tier + 2]
		UI.Text(row, ("%s: %d%s"):format(u.Stat, now, u.Unit) .. (nxt and ("  →  %d%s"):format(nxt, u.Unit) or "  (max)"), 17, C.ink,
			{ Position = UDim2.fromOffset(112, 56), Font = Enum.Font.GothamBold })
		local pips = frame(row, "Pips", UDim2.fromOffset(200, 16))
		pips.Position = UDim2.fromOffset(112, 88)
		UI.list(pips, Enum.FillDirection.Horizontal, 6)
		for p = 1, Upgrades.Max do
			local pip = frame(pips, "P" .. p, UDim2.fromOffset(46, 12), p <= tier and C.yellow or C.navyLight, 6)
			pip.LayoutOrder = p
		end
		local label, state
		if tier >= Upgrades.Max then
			label, state = "MAX ✓", "owned"
		elseif profile.Level < Upgrades.NeedLevel[tier + 1] then
			label, state = "LEVEL " .. Upgrades.NeedLevel[tier + 1], "soon"
		elseif profile.Cash < Upgrades.Cost[tier + 1] then
			label, state = "$" .. Upgrades.Cost[tier + 1], "soon"
		else
			label, state = "$" .. Upgrades.Cost[tier + 1], "cash"
		end
		buyButton(row, label, state, function() R.Upgrade:FireServer(id) end, 24,
			{ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0) })
	end
	UI.Text(body, "Upgrades work in every shift. The 90% clean rule and the timer stay the same for everyone.", 13, C.grayLight,
		{ LayoutOrder = 9, Font = Enum.Font.GothamMedium })
end

function M.Draw()
	if not (win and profile and win.Visible) then return end
	cashText.Text = "$ " .. profile.Cash
	local show = { Featured = true, Upgrades = true, Cosmetics = true, Passes = false, Packs = false }
	for k in pairs(Shop.GamePasses) do show.Passes = show.Passes or Shop.OnSale("Pass", k) end
	for _, k in ipairs({ "CashSmall", "CashLarge", "XPBoost" }) do show.Packs = show.Packs or Shop.OnSale("Product", k) end
	if not show[tab] then tab = "Featured" end
	for _, t in ipairs(tabBar:GetChildren()) do
		if t:IsA("GuiButton") then
			t.Visible = show[t.Name] == true
			local on = t.Name == tab
			t.BackgroundColor3 = on and C.yellow or C.navyLight
			t.TextColor3 = on and C.navyDeep or C.ink
			t:FindFirstChildOfClass("UIStroke").Color = on and C.title or C.border
		end
	end
	local keep = body.CanvasPosition
	for _, c in ipairs(body:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	table.clear(spinners)
	if tab == "Featured" then featured()
	elseif tab == "Upgrades" then upgrades()
	elseif tab == "Cosmetics" then cosmetics()
	elseif tab == "Passes" then passes()
	else packs() end
	body.CanvasPosition = keep
end

function M.Build(gui, ui, remotes)
	UI, C, R = ui, ui.Colors, remotes
	local content, close
	win, content, close = UI.Window(gui, "Shop", "JANITOR SHOP", 1000, 600, 7)
	close.Activated:Connect(function() M.Close() end)
	local cash = UI.Text(win, "$ 0", 22, C.navyDeep, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -92, 0, 14), ZIndex = 2 }) -- right side: the title + WET FLOOR sticker own the left
	cash.BackgroundTransparency = 0
	cash.BackgroundColor3 = C.green
	UI.corner(cash, 10)
	UI.pad(cash, 12, 4)
	cashText = cash
	tabBar = frame(content, "Tabs", UDim2.new(1, 0, 0, 44))
	UI.list(tabBar, Enum.FillDirection.Horizontal, 10)
	for i, t in ipairs(TABS) do
		local b = Instance.new("TextButton")
		b.Name = t[1]
		b.Text = t[2]
		b.Font = UI.FONT
		b.TextSize = 17
		b.AutomaticSize = Enum.AutomaticSize.X
		b.Size = UDim2.fromOffset(0, 40)
		b.LayoutOrder = i
		b.AutoButtonColor = false
		UI.corner(b, 10)
		UI.pad(b, 16, 0)
		UI.stroke(b, C.border, 3)
		b.MouseEnter:Connect(UI.HoverClick)
		b.Activated:Connect(function()
			UI.PressClick()
			tab = t[1]
			body.CanvasPosition = Vector2.zero
			M.Draw()
		end)
		b.Parent = tabBar
	end
	body = Instance.new("ScrollingFrame")
	body.Name = "List"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 56)
	body.Size = UDim2.new(1, 0, 1, -82)
	body.ScrollBarThickness = 6
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.Parent = content
	UI.list(body, Enum.FillDirection.Vertical, 12).VerticalAlignment = Enum.VerticalAlignment.Top
	UI.pad(body, 4, 6)
	UI.Text(content, "$ = in-game cash · Upgrades need cash from shifts and a player level · Maps only unlock by cleaning them: no skips.",
		12, C.grayLight, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 4), Font = Enum.Font.GothamMedium })
	RunService.RenderStepped:Connect(function(dt)
		if not win.Visible then return end
		for _, m in ipairs(spinners) do
			if m.Parent then m:PivotTo(m:GetPivot() * CFrame.Angles(0, dt * 0.7, 0)) end
		end
	end)
end

function M.SetProfile(p)
	profile = p
	M.Draw()
end

function M.Open(which)
	if not profile then return end
	if which then tab = which end
	win.Visible = true
	body.CanvasPosition = Vector2.zero
	Sfx.Play("MenuOpen")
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
