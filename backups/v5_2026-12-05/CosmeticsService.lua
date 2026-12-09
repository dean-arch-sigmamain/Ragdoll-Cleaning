-- Equipping cosmetics. The client only asks "equip X" / "unequip slot"; the server checks the item
-- exists, the player owns it (MonetizationService.Owned: cash buys, rewards, passes, bundles, free/level)
-- and builds it on the character, so every client sees the same janitor.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.CosmeticsConfig)
local DataService = require(script.Parent.DataService)

local CosmeticsService = {}
local owned = function() return {} end -- set in Init: player -> { [id] = true }
local pushProfile, notify = function() end, function() end
local last = {}

local function equippedOf(player)
	local d = DataService.Get(player)
	return d and d.Equipped or {}
end

-- Wear exactly the equipped set on a janitor model (character or NPC).
function CosmeticsService.Dress(character, equipped)
	for id in pairs(Cosmetics.Items) do Cosmetics.Remove(character, id) end
	for slot, id in pairs(equipped) do
		local item = Cosmetics.Items[id]
		if item and item.Slot == slot and slot ~= "Mop" then Cosmetics.Apply(character, id) end
	end
end

local function tintMops(player)
	local id = equippedOf(player).Mop
	for _, holder in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		local mop = holder and holder:FindFirstChild("Mop")
		if mop then Cosmetics.TintMop(mop, id) end
	end
end

local function refresh(player)
	if player.Character then CosmeticsService.Dress(player.Character, equippedOf(player)) end
	tintMops(player)
end

-- Called after data loads: one-time refund for retired items, drop anything no longer owned.
function CosmeticsService.OnLoad(player)
	local d = DataService.Get(player)
	if not d then return end
	if not d.Refunded then
		for id, cash in pairs(Cosmetics.Retired) do
			if d.Owned[id] then
				d.Owned[id] = nil
				d.Cash += cash
			end
		end
		d.Refunded = true
	end
	local have = owned(player)
	for slot, id in pairs(d.Equipped) do
		local item = Cosmetics.Items[id]
		if type(slot) ~= "string" or not item or item.Slot ~= slot or not have[id] then d.Equipped[slot] = nil end
	end
	for slot, id in pairs(Cosmetics.Default) do
		if d.Equipped[slot] == nil and have[id] then d.Equipped[slot] = id end
	end
end

function CosmeticsService.OnCharacter(player, character)
	character:WaitForChild("Torso", 5)
	CosmeticsService.Dress(character, equippedOf(player))
	-- tools are handed out later (shift start): tint the mop whenever it shows up
	local function watch(holder)
		holder.ChildAdded:Connect(function(t)
			if t.Name == "Mop" and t:IsA("Tool") then Cosmetics.TintMop(t, equippedOf(player).Mop) end
		end)
	end
	watch(character)
	local bp = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 5)
	if bp then watch(bp) end
	tintMops(player)
end

function CosmeticsService.Init(remote, ownedFn, push, note)
	owned, pushProfile, notify = ownedFn, push, note
	remote.OnServerEvent:Connect(function(player, action, arg)
		local d = DataService.Get(player)
		local now = os.clock()
		if not d or now - (last[player] or 0) < 0.2 then return end
		last[player] = now
		if action == "equip" then
			local item = type(arg) == "string" and Cosmetics.Items[arg]
			if not item then return end
			if not owned(player)[arg] then return notify(player, "You don't own " .. item.Name .. " yet.") end
			d.Equipped[item.Slot] = arg
		elseif action == "unequip" then
			if type(arg) ~= "string" or d.Equipped[arg] == nil then return end
			d.Equipped[arg] = nil
		else
			return
		end
		refresh(player)
		pushProfile(player)
	end)
end

-- Purchases/rewards call this so a newly owned item can be worn right away.
CosmeticsService.Refresh = refresh

Players.PlayerRemoving:Connect(function(p) last[p] = nil end)

return CosmeticsService
