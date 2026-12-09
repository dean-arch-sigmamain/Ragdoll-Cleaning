-- Robux purchases and the cosmetic shop, all validated here. Clients only ask; the server checks
-- ids against MonetizationConfig, ownership with MarketplaceService, and cash against saved data.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.MonetizationConfig)
local DataService = require(script.Parent.DataService)

local MonetizationService = {}
local pushProfile, notify = function() end, function() end
local addExtraTime = function() return false end -- set by Main: (player) -> ok
local lastExtra = {}

function MonetizationService.SetExtraTimeHandler(fn)
	addExtraTime = fn
end
local passCache = {} -- [player] = { [passKey] = true }

local function owns(player, passKey)
	return passCache[player] and passCache[player][passKey] == true
end

-- Cosmetics this player can wear, from free/level, cash buys, Robux grants and passes.
function MonetizationService.Owned(player)
	local d = DataService.Get(player)
	local out = {}
	if not d then return out end
	for id, item in pairs(Config.Cosmetics) do
		if d.Owned[id] or (item.Free and d.Level >= (item.Level or 1)) or (item.Pass and owns(player, item.Pass)) then
			out[id] = true
		end
	end
	return out
end

function MonetizationService.Passes(player)
	return table.clone(passCache[player] or {})
end

function MonetizationService.XPMultiplier(player)
	local d = DataService.Get(player)
	return (d and d.XPBoostUntil > os.time()) and Config.XPBoostMultiplier or 1
end

local function grant(player, d, product)
	if product.Type == "Cash" then
		d.Cash += product.Amount
	elseif product.Type == "XPBoost" then
		d.XPBoostUntil = math.max(d.XPBoostUntil, os.time()) + product.Minutes * 60
	elseif product.Type == "Bundle" then
		for _, id in ipairs(product.Items) do d.Owned[id] = true end
	elseif product.Type == "ExtraTime" then
		-- shift already over (or never started): nothing is lost, the player gets the cash price back
		if addExtraTime(player) then
			notify(player, ("+%d seconds for the whole team!"):format(Config.ExtraTime.Seconds))
		else
			d.Cash += Config.ExtraTime.Cash
			notify(player, ("Extra time could not be added, you got $%d instead."):format(Config.ExtraTime.Cash))
		end
	elseif product.Type == "Crate" then
		local total = 0
		for _, e in ipairs(product.Pool) do total += e.Weight end
		local roll, pick = Random.new():NextNumber(0, total), product.Pool[#product.Pool].Item
		for _, e in ipairs(product.Pool) do
			roll -= e.Weight
			if roll <= 0 then pick = e.Item break end
		end
		if d.Owned[pick] then
			d.Cash += product.DuplicateCash
			notify(player, ("Crate: %s (duplicate, +$%d)"):format(Config.Cosmetics[pick].Name, product.DuplicateCash))
		else
			d.Owned[pick] = true
			notify(player, "Crate: you got " .. Config.Cosmetics[pick].Name .. "!")
		end
	end
end

-- Grant once per purchase id, and only report success after the grant is saved,
-- so Roblox retries instead of charging for something that was lost.
local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local _, product = Config.ProductById(info.ProductId)
	local d = player and DataService.Get(player)
	if not (product and d and DataService.CanSave(player)) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if d.Receipts[info.PurchaseId] then return Enum.ProductPurchaseDecision.PurchaseGranted end
	grant(player, d, product)
	d.Receipts[info.PurchaseId] = os.time()
	-- keep the receipt list small: Roblox only retries recent purchases
	local n = 0
	for _ in pairs(d.Receipts) do n += 1 end
	if n > 50 then
		local oldest, at = nil, math.huge
		for id, t in pairs(d.Receipts) do if t < at then oldest, at = id, t end end
		d.Receipts[oldest] = nil
	end
	if not DataService.Save(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	pushProfile(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- VIP pass: gold tag above the janitor (the [VIP] chat tag is added on each client, Client.client.lua).
local function vipTag(player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not head then return end
	local old = head:FindFirstChild("VIPTag")
	if not player:GetAttribute("VIP") then
		if old then old:Destroy() end
		return
	end
	if old then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "VIPTag"
	bb.Size = UDim2.fromOffset(96, 30)
	bb.StudsOffset = Vector3.new(0, 2.3, 0)
	bb.MaxDistance = 80
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.Text = "⭐ VIP"
	t.TextScaled = true
	t.TextColor3 = Color3.fromHex("FFC72C")
	t.TextStrokeColor3 = Color3.fromHex("1B2B4B")
	t.TextStrokeTransparency = 0
	t.Parent = bb
	bb.Parent = head
end

function MonetizationService.LoadPasses(player)
	if not passCache[player] then
		player:GetAttributeChangedSignal("VIP"):Connect(function() vipTag(player) end)
		player.CharacterAdded:Connect(function(c)
			c:WaitForChild("Head", 5)
			vipTag(player)
		end)
	end
	local cache = {}
	passCache[player] = cache
	for key, pass in pairs(Config.GamePasses) do
		if pass.Id ~= 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.Id)
			if ok and has then cache[key] = true end
		end
	end
	player:SetAttribute("VIP", cache.VIP == true)
	vipTag(player)
end

-- Remotes: ShopPrompt(kind "Pass"|"Product", key), BuyCosmetic(itemId)
function MonetizationService.Init(remotes, pushFn, notifyFn)
	pushProfile, notify = pushFn, notifyFn
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if not bought then return end
		for key, pass in pairs(Config.GamePasses) do
			if pass.Id ~= 0 and pass.Id == passId then
				passCache[player] = passCache[player] or {}
				passCache[player][key] = true
				if key == "VIP" then player:SetAttribute("VIP", true) end
				pushProfile(player)
			end
		end
	end)
	remotes.ShopPrompt.OnServerEvent:Connect(function(player, kind, key)
		local entry = (kind == "Pass" and Config.GamePasses or kind == "Product" and Config.Products or {})[key]
		if type(key) ~= "string" or not entry then return end
		if entry.Id == 0 then
			notify(player, entry.Name .. " is coming soon!")
		elseif kind == "Pass" then
			if owns(player, key) then return notify(player, "You already own " .. entry.Name) end
			MarketplaceService:PromptGamePassPurchase(player, entry.Id)
		else
			MarketplaceService:PromptProductPurchase(player, entry.Id)
		end
	end)
	-- Extra shift time for cash. One request per 1.5 s, so a laggy double click never buys twice.
	remotes.BuyExtraTime.OnServerEvent:Connect(function(player)
		local d = DataService.Get(player)
		local now = os.clock()
		if not d or now - (lastExtra[player] or 0) < 1.5 then return end
		lastExtra[player] = now
		if d.Cash < Config.ExtraTime.Cash then return notify(player, "Not enough cash for extra time.") end
		if not addExtraTime(player) then return notify(player, "No more extra time available for this shift.") end
		d.Cash -= Config.ExtraTime.Cash
		notify(player, ("+%d seconds for the whole team!"):format(Config.ExtraTime.Seconds))
		pushProfile(player)
	end)
	remotes.BuyCosmetic.OnServerEvent:Connect(function(player, id)
		local item = type(id) == "string" and Config.Cosmetics[id]
		local d = DataService.Get(player)
		if not (item and d and item.Cash) then return end
		if MonetizationService.Owned(player)[id] then return notify(player, "Already owned") end
		if d.Cash < item.Cash then return notify(player, "Not enough cash yet: keep cleaning!") end
		d.Cash -= item.Cash
		d.Owned[id] = true
		notify(player, "Bought " .. item.Name .. "!")
		pushProfile(player)
	end)
end

Players.PlayerRemoving:Connect(function(p)
	passCache[p] = nil
	lastExtra[p] = nil
end)

return MonetizationService
