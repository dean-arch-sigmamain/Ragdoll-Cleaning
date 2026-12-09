-- Mop and trash bag. Everything is computed on the server from the player's real position:
-- clients only press the tool button (Tool.Activated replicates), they never report progress.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Sfx = require(game:GetService("ReplicatedStorage").Shared.Sfx)
local Upgrades = require(game:GetService("ReplicatedStorage").Shared.UpgradeConfig)

local StyleService = require(script.Parent.StyleService)

local CleaningService = {}

local MOP_RATE = 45 -- dirt per second (stains start at 100)
local MOP_REACH = 2.5 -- studs in front of the janitor
local MOP_RADIUS = 3.6
local BAG_RANGE = 9
local BAG_CAPACITY = 6
local STEP = 0.1 -- progress ticks; clients animate the puddle smoothly in between (PuddleFX)

local mopping = {} -- [player] = true while the mop button is held
-- hooks: shiftOf(player), onStainCleaned(player), onTrashDisposed(shift, player), notify(player, text)
local hooks = {}

function CleaningService.SetHooks(h)
	hooks = h
end

local function rootOf(player)
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart"), c
end

local function wireMop(tool, player)
	tool.Activated:Connect(function() mopping[player] = true tool:SetAttribute("Mopping", true) end)
	local function stop()
		mopping[player] = nil
		tool:SetAttribute("Mopping", nil)
	end
	tool.Deactivated:Connect(stop)
	tool.Unequipped:Connect(stop)
end

-- Bag capacity always comes from the server-side upgrade tier (player attribute UpBag, set by Main
-- from saved data; client-side attribute edits never replicate), read fresh on every use.
local function bagCapacity(player)
	return Upgrades.Value(player, "Bag") or BAG_CAPACITY
end

local function wireBag(tool, player)
	tool:SetAttribute("Load", 0)
	tool:SetAttribute("Capacity", bagCapacity(player))
	local conn = player:GetAttributeChangedSignal("UpBag"):Connect(function()
		tool:SetAttribute("Capacity", bagCapacity(player))
	end)
	tool.Destroying:Connect(function() conn:Disconnect() end)
	local last = 0
	tool.Activated:Connect(function()
		local shift = hooks.shiftOf(player)
		if not shift or shift.ended or os.clock() - last < 0.25 then return end
		last = os.clock()
		local root, char = rootOf(player)
		if not root or char:GetAttribute("Ragdolled") then return end
		local capacity = bagCapacity(player)
		tool:SetAttribute("Capacity", capacity) -- the badge always shows the number the server uses
		if tool:GetAttribute("Load") >= capacity then
			hooks.notify(player, "Bag full! Empty it in the dumpster.")
			return
		end
		local best, bestDist
		for _, t in ipairs(shift.trashFolder:GetChildren()) do
			if t:GetAttribute("HeldBy") then continue end -- someone is carrying it
			local d = (t:GetPivot().Position - root.Position).Magnitude
			if d <= BAG_RANGE and (not bestDist or d < bestDist) then
				best, bestDist = t, d
			end
		end
		if best then
			best:Destroy()
			tool:SetAttribute("Load", tool:GetAttribute("Load") + 1)
			Sfx.Play("Pickup", root)
			hooks.onTrashDisposed(shift, player)
		end
	end)
end

-- Clones the tools into the backpack; called at shift start and on respawn mid-shift.
function CleaningService.GiveTools(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	for _, name in ipairs({ "Mop", "TrashBag" }) do
		if not backpack:FindFirstChild(name) and not (player.Character and player.Character:FindFirstChild(name)) then
			local tool = ServerStorage.Tools[name]:Clone()
			if name == "Mop" then wireMop(tool, player) else wireBag(tool, player) end
			tool.Parent = backpack
		end
	end
end

function CleaningService.TakeTools(player)
	for _, container in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		if container then
			for _, name in ipairs({ "Mop", "TrashBag" }) do
				local t = container:FindFirstChild(name)
				if t then t:Destroy() end
			end
		end
	end
	mopping[player] = nil
end

function CleaningService.EmptyBag(player)
	local char = player.Character
	local bag = (char and char:FindFirstChild("TrashBag")) or player.Backpack:FindFirstChild("TrashBag")
	local load = bag and bag:GetAttribute("Load") or 0
	if load > 0 then
		bag:SetAttribute("Load", 0)
		local root = rootOf(player)
		if root then Sfx.Play("BagEmptied", root) end
		hooks.notify(player, "Bag emptied!")
	end
end

-- Takes dirt off every puddle within radius of center; a puddle reaching 0 counts once.
local function scrub(player, shift, root, center, radius, rate, dt, slide)
	for stain, info in pairs(shift.stains) do
		local flat = (stain.Position - center) * Vector3.new(1, 0, 1)
		if flat.Magnitude <= radius + info.size.Y / 2 and math.abs(stain.Position.Y - root.Position.Y) < 6 then
			-- shared dirt per puddle: two janitors on one puddle just finish it faster, it counts once
			info.dirt = math.max(0, info.dirt - rate * dt)
			stain:SetAttribute("Dirt", math.floor(info.dirt + 0.5))
			if info.dirt <= 0 then
				shift.stains[stain] = nil -- removed before anything else, so it can only count once
				shift.stainsDone += 1
				stain:SetAttribute("Cleaned", true) -- clients play the fade-out
				Sfx.Play("StainDing", root) -- hotel desk bell, heard by everyone nearby
				task.delay(0.7, function() stain:Destroy() end)
				hooks.onStainCleaned(player)
				if slide then StyleService.Award(shift, player, "SOAP SLIDE!", 12) end
			end
		end
	end
end

-- Belly slide: a ragdolled janitor skidding across a puddle wipes it with their body.
local SLIDE_SPEED, SLIDE_RATE, SLIDE_RADIUS = 7, 260, 2.2 -- one good belly slide wipes most of a puddle

local function step(dt)
	for player in pairs(mopping) do
		local shift = hooks.shiftOf(player)
		local root, char = rootOf(player)
		local mop = char and char:FindFirstChild("Mop")
		if not shift or shift.ended or not root or not mop or char:GetAttribute("Ragdolled") then
			mopping[player] = nil
			if mop then mop:SetAttribute("Mopping", nil) end
			continue
		end
		-- the arm swing is drawn by every client (Wobble.client.lua) from the Mopping attribute
		local tier = Upgrades.Get(player, "Mop")
		local rate = MOP_RATE * Upgrades.Value(player, "Mop") / 100
		scrub(player, shift, root, root.Position + root.CFrame.LookVector * MOP_REACH, MOP_RADIUS + 0.25 * tier, rate, dt)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local root, char = rootOf(player)
		if root and char:GetAttribute("Ragdolled") and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude >= SLIDE_SPEED then
			local shift = hooks.shiftOf(player)
			if shift and not shift.ended then scrub(player, shift, root, root.Position, SLIDE_RADIUS, SLIDE_RATE, dt, true) end
		end
	end
end

task.spawn(function()
	while true do
		step(task.wait(STEP))
	end
end)

Players.PlayerRemoving:Connect(function(p)
	mopping[p] = nil
end)

return CleaningService
