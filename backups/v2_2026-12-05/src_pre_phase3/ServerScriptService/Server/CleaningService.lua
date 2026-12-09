-- Mop and trash bag. Everything is computed on the server from the player's real position:
-- clients only press the tool button (Tool.Activated replicates), they never report progress.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local SoundConfig = require(game:GetService("ReplicatedStorage").Shared.SoundConfig)

local CleaningService = {}

local MOP_RATE = 45 -- dirt per second (stains start at 100)
local MOP_REACH = 2.5 -- studs in front of the janitor
local MOP_RADIUS = 3.6
local BAG_RANGE = 9
local BAG_CAPACITY = 6

local mopping = {} -- [player] = true while the mop button is held
local shift -- set by ShiftService.Begin; nil in the lobby
local hooks = {} -- { onStainCleaned(player), onTrashBagged(player), notify(player, text) }

local function sound(parent, id, vol)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.6
	s.Parent = parent
	s:Play()
	game:GetService("Debris"):AddItem(s, 3)
end

function CleaningService.SetHooks(h)
	hooks = h
end

function CleaningService.SetShift(s)
	shift = s
	table.clear(mopping)
end

local function rootOf(player)
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart"), c
end

local function wireMop(tool, player)
	tool.Activated:Connect(function() mopping[player] = true end)
	local restGrip = tool.Grip
	tool:SetAttribute("RestGrip", restGrip)
	local function stop()
		mopping[player] = nil
		tool.Grip = restGrip
	end
	tool.Deactivated:Connect(stop)
	tool.Unequipped:Connect(stop)
end

local function wireBag(tool, player)
	tool:SetAttribute("Load", 0)
	tool:SetAttribute("Capacity", BAG_CAPACITY)
	local last = 0
	tool.Activated:Connect(function()
		if not shift or os.clock() - last < 0.25 then return end
		last = os.clock()
		local root, char = rootOf(player)
		if not root or char:GetAttribute("Ragdolled") then return end
		if tool:GetAttribute("Load") >= BAG_CAPACITY then
			hooks.notify(player, "Bag full! Empty it in the dumpster.")
			return
		end
		local best, bestDist
		for _, t in ipairs(shift.trashFolder:GetChildren()) do
			local d = (t:GetPivot().Position - root.Position).Magnitude
			if d <= BAG_RANGE and (not bestDist or d < bestDist) then
				best, bestDist = t, d
			end
		end
		if best then
			best:Destroy()
			tool:SetAttribute("Load", tool:GetAttribute("Load") + 1)
			sound(root, "rbxasset://sounds/swoosh.wav", 0.5)
			hooks.onTrashBagged(player)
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
	if bag and bag:GetAttribute("Load") > 0 then
		bag:SetAttribute("Load", 0)
		local root = rootOf(player)
		if root then sound(root, "rbxasset://sounds/electronicpingshort.wav", 0.5) end
		hooks.notify(player, "Bag emptied!")
	end
end

-- Called by ShiftService every tick.
function CleaningService.Step(dt)
	if not shift then return end
	for player in pairs(mopping) do
		local root, char = rootOf(player)
		local mop = char and char:FindFirstChild("Mop")
		if not root or not mop or char:GetAttribute("Ragdolled") then
			mopping[player] = nil
			continue
		end
		local head = root.Position + root.CFrame.LookVector * MOP_REACH
		-- Swing the mop so mopping reads visually without a custom animation.
		mop.Grip = (mop:GetAttribute("RestGrip") or mop.Grip) * CFrame.Angles(0, 0, math.rad(25 * math.sin(os.clock() * 12)))
		for stain, info in pairs(shift.stains) do
			local flat = (stain.Position - head) * Vector3.new(1, 0, 1)
			if flat.Magnitude <= MOP_RADIUS + stain.Size.Y / 2 and math.abs(stain.Position.Y - root.Position.Y) < 6 then
				info.dirt = math.max(0, info.dirt - MOP_RATE * dt)
				local k = 0.35 + 0.65 * info.dirt / 100
				stain.Size = Vector3.new(info.size.X, info.size.Y * k, info.size.Z * k)
				stain.Transparency = 0.15 + 0.6 * (1 - info.dirt / 100)
				if info.dirt <= 0 then
					shift.stains[stain] = nil
					shift.stainsDone += 1
					-- hotel desk bell "ding" (SFXMint service-bell-01), heard by everyone nearby
					local ding = SoundConfig.StainDing
					sound(root, ding.Id ~= "" and ding.Id or "rbxasset://sounds/electronicpingshort.wav", ding.Id ~= "" and ding.Volume or 0.4)
					stain:Destroy()
					hooks.onStainCleaned(player)
				end
			end
		end
	end
end

Players.PlayerRemoving:Connect(function(p)
	mopping[p] = nil
end)

return CleaningService
