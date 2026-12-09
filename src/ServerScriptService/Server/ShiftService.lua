-- Shifts run side by side on the same server: every party from matchmaking gets its own copy of
-- the map at its own spot, its own timer and its own trash/stains. The server owns all of it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local DifficultyConfig = require(ReplicatedStorage.Shared.DifficultyConfig)
local Rules = require(ReplicatedStorage.Shared.Rules)
local DataService = require(script.Parent.DataService)
local CleaningService = require(script.Parent.CleaningService)
local InteractionService = require(script.Parent.InteractionService)
local MonetizationService = require(script.Parent.MonetizationService)
local StyleService = require(script.Parent.StyleService)

local ShiftService = {}
local RESULTS_SECONDS = 20 -- results screen time before undecided janitors are sent to the lobby

local MAX_SHIFTS = 6
local SLOT_SPACING = 500 -- studs between map copies
local TICK = 0.2
local MAX_PAUSE = 180 -- seconds of Settings pause per solo shift (no endless thinking time)
local FURNITURE_WEIGHT = 2 -- a furniture piece is worth two units of mess

local shifts = {} -- [slot] = shift
local playerShift = {} -- [player] = shift
local remotes, pushProfile

function ShiftService.Init(r, pushProfileFn)
	remotes, pushProfile = r, pushProfileFn
end

function ShiftService.Of(player)
	return playerShift[player]
end

function ShiftService.All()
	return shifts
end

local function lobbyCFrame()
	local spawn = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("LobbySpawn", true)
	return (spawn and spawn.CFrame or CFrame.new(0, 5, 0)) + Vector3.new(math.random(-4, 4), 4, math.random(-4, 4))
end

local function spawnCFrame(shift, i)
	local spawns = shift.model.Spawns:GetChildren()
	local s = spawns[(i - 1) % #spawns + 1]
	-- face the middle of the room, never a wall
	local p = s.Position + Vector3.new(0, 4, 0)
	local mid = shift.model:GetBoundingBox().Position
	if ((mid - p) * Vector3.new(1, 0, 1)).Magnitude < 1 then return s.CFrame + Vector3.new(0, 4, 0) end
	return CFrame.lookAt(p, Vector3.new(mid.X, p.Y, mid.Z))
end

local function randomFloorPoint(floor, rng, params)
	local half = floor.Size / 2 - Vector3.new(1.5, 0, 1.5)
	for _ = 1, 25 do
		local p = floor.CFrame:PointToWorldSpace(Vector3.new(rng:NextNumber(-half.X, half.X), half.Y + 10, rng:NextNumber(-half.Z, half.Z)))
		local hit = workspace:Raycast(p, Vector3.new(0, -20, 0), params)
		if hit and hit.Instance == floor then return hit.Position end
	end
	return floor.Position + Vector3.new(0, floor.Size.Y / 2, 0)
end
ShiftService.RandomFloorPoint = randomFloorPoint

local STAIN_COLORS = { Color3.fromRGB(110, 72, 34), Color3.fromRGB(150, 40, 40), Color3.fromRGB(120, 140, 40), Color3.fromRGB(70, 60, 50) }

local function spawnMess(shift, cfg, rng)
	local floor = shift.model.Floor
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { shift.trashFolder, shift.stainFolder }
	for _ = 1, cfg.Spawned.Stains do
		local pos = randomFloorPoint(floor, rng, params)
		local d = rng:NextNumber(3, 5.5)
		local stain = Instance.new("Part")
		stain.Name = "Stain"
		stain.Shape = Enum.PartType.Cylinder
		stain.Size = Vector3.new(0.06, d, d * rng:NextNumber(0.7, 1))
		stain.CFrame = CFrame.new(pos + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(90))
		local colors = cfg.StainColors or STAIN_COLORS
		stain.Color = colors[rng:NextInteger(1, #colors)]
		stain.Material = Enum.Material.Glass -- wet, slippery look
		stain.Reflectance = 0.15
		stain.Transparency = 0.15
		stain.Anchored, stain.CanCollide, stain.CanTouch, stain.CastShadow, stain.CanQuery = true, false, false, false, false
		stain:SetAttribute("Dirt", 100)
		stain.Parent = shift.stainFolder
		shift.stains[stain] = { dirt = 100, size = stain.Size }
	end
	local templates = ServerStorage.Props.Trash:GetChildren()
	local set = cfg.TrashSet and ServerStorage.Props:FindFirstChild(cfg.TrashSet)
	local special = set and set:GetChildren() or {}
	for i = 1, cfg.Spawned.Trash do
		local pos = randomFloorPoint(floor, rng, params)
		local pool = (#special > 0 and rng:NextNumber() < 0.6) and special or templates -- map-themed trash first
		local t = pool[rng:NextInteger(1, #pool)]:Clone()
		if t:IsA("BasePart") then -- templates are single MeshParts; trash code expects a Model with a PrimaryPart
			local m = Instance.new("Model")
			t.Anchored = false
			t.Parent = m
			m.PrimaryPart = t
			t = m
		end
		t.Name = "Trash" .. i
		t:PivotTo(CFrame.new(pos + Vector3.new(0, 0.6, 0)) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)))
		t.Parent = shift.trashFolder
	end
	shift.stainTotal = cfg.Spawned.Stains
	shift.trashTotal = cfg.Spawned.Trash
end

local function progress(shift)
	local stainWork = shift.stainsDone
	for _, info in pairs(shift.stains) do
		stainWork += 1 - info.dirt / 100
	end
	local furn = InteractionService.PlacedCount(shift.furniture)
	local total = shift.stainTotal + shift.trashTotal + FURNITURE_WEIGHT * shift.furnitureTotal
	local done = stainWork + shift.trashDone + FURNITURE_WEIGHT * furn
	local obj = shift.cfg.Objectives
	local objectives = {
		{ id = "Trash", label = "Throw away trash", have = shift.trashDone, need = obj.Trash },
		{ id = "Stains", label = "Mop stains", have = shift.stainsDone, need = obj.Stains },
		{ id = "Furniture", label = "Put furniture back", have = furn, need = math.min(obj.Furniture, shift.furnitureTotal) },
	}
	local allDone = true
	for _, o in ipairs(objectives) do
		if o.have < o.need then allDone = false end
	end
	return (total > 0 and done / total or 1), objectives, allDone
end

local function each(shift, fn)
	for p in pairs(shift.players) do
		if p.Parent then fn(p) end
	end
end

local function broadcast(shift)
	local clean, objectives, allDone = progress(shift)
	shift.clean, shift.allDone = clean, allDone
	local data = {
		mapId = shift.mapId, name = shift.cfg.Name, difficulty = shift.difficulty,
		timeLeft = math.max(0, math.ceil(shift.timeLeft)), extraBought = shift.extraBought, paused = shift.paused ~= nil,
		cleanliness = clean, objectives = objectives,
		canClockOut = clean >= MapConfig.RequiredCleanliness and allDone,
	}
	each(shift, function(p) remotes.ShiftUpdate:FireClient(p, data) end)
end

local function freeSlot()
	for i = 1, MAX_SHIFTS do
		if not shifts[i] then return i end
	end
end

-- members: players from one matchmaking party. Everything is checked again here.
function ShiftService.Start(members, mapId, difficulty)
	if type(mapId) ~= "string" or not MapConfig.Maps[mapId] then return false, "Invalid map." end
	if not DifficultyConfig.Valid(difficulty) then return false, "Invalid difficulty." end
	if not ServerStorage.Maps:FindFirstChild(mapId) then return false, "This location is still under construction." end
	local index = MapConfig.IndexOf(mapId)
	local highests = {}
	for _, p in ipairs(members) do
		local d = DataService.Get(p)
		if not p.Parent or not d then return false, "A party member left." end
		if playerShift[p] then return false, p.DisplayName .. " is already in a shift." end
		table.insert(highests, d.Highest)
	end
	if #members == 0 then return false, "Nobody to start with." end
	if index > Rules.CommonHighest(highests) then return false, "That location is still locked for someone in your party." end
	local slot = freeSlot()
	if not slot then return false, "All shift rooms are busy, try again in a moment." end

	local cfg = MapConfig.Maps[mapId]
	local rng = Random.new()
	local model = ServerStorage.Maps[mapId]:Clone()
	model:PivotTo(CFrame.new((slot - 1) * SLOT_SPACING, 0, 600))
	model.Name = "ActiveShift" .. slot
	local time = DifficultyConfig.Time(mapId, difficulty)
	local shift = {
		slot = slot, mapId = mapId, index = index, cfg = cfg, model = model, difficulty = difficulty,
		players = {}, stains = {}, stainsDone = 0, trashDone = 0, extraBought = 0, again = {},
		timeTotal = time, timeLeft = time, ended = false, clean = 0, allDone = false,
	}
	shifts[slot] = shift
	shift.stainFolder = Instance.new("Folder")
	shift.stainFolder.Name = "Stains"
	shift.stainFolder.Parent = model
	shift.trashFolder = Instance.new("Folder")
	shift.trashFolder.Name = "Trash"
	shift.trashFolder.Parent = model
	model.Parent = workspace
	spawnMess(shift, cfg, rng)
	shift.furniture = InteractionService.Begin(model.Furniture, model.Floor, rng)
	shift.furnitureTotal = #shift.furniture.items

	local dumpster = model:FindFirstChild("Dumpster", true)
	shift.dumpster = dumpster
	if dumpster then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Empty bag"
		prompt.ObjectText = "Dumpster"
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 10
		prompt.Parent = dumpster:IsA("Model") and dumpster.PrimaryPart or dumpster
		prompt.Triggered:Connect(CleaningService.EmptyBag)
	end

	for i, p in ipairs(members) do
		shift.players[p] = true
		playerShift[p] = shift
		local at = spawnCFrame(shift, i)
		if p.Character then p.Character:PivotTo(at) end
		CleaningService.GiveTools(p)
		-- look = where the first-person camera should face on arrival (into the room)
		remotes.ShiftStarted:FireClient(p, { mapId = mapId, name = cfg.Name, difficulty = difficulty, time = time, look = at.LookVector })
	end

	task.spawn(function()
		while shifts[slot] == shift and not shift.ended do
			local dt = task.wait(TICK)
			if shift.paused then
				shift.pauseUsed = (shift.pauseUsed or 0) + dt
				if shift.pauseUsed >= MAX_PAUSE then ShiftService.SetPaused(shift.pausedBy, false, true) end
			else
				shift.timeLeft -= dt
			end
			InteractionService.Step(shift.furniture)
			broadcast(shift)
			if shift.clean >= 0.999 and shift.allDone then
				ShiftService.Finish(shift, true)
			elseif shift.timeLeft <= 0 then
				ShiftService.Finish(shift, false)
			end
		end
	end)
	return true
end

-- Solo-only Settings pause. Server-approved: ignored with 2+ janitors, after the shift ended, or once the
-- pause budget is spent. The janitor is frozen in place while paused, so pausing never helps cleaning.
function ShiftService.SetPaused(player, on, force)
	local s = playerShift[player]
	if not s or s.ended then return end
	if on then
		local count = 0
		each(s, function() count += 1 end)
		if count ~= 1 or s.paused or (s.pauseUsed or 0) >= MAX_PAUSE then return end
		s.paused, s.pausedBy = os.clock(), player
	elseif s.paused and (s.pausedBy == player or force) then
		s.paused, s.pausedBy = nil, nil
	else
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = on end
	broadcast(s)
end

function ShiftService.ClockOut(player)
	local s = playerShift[player]
	if s and not s.ended and s.clean >= MapConfig.RequiredCleanliness and s.allDone then
		ShiftService.Finish(s, true)
	end
end

-- Extends the shared timer for everyone in the shift. Returns false when not allowed.
function ShiftService.AddTime(shift, seconds, max)
	if not shift or shift.ended or shift.extraBought >= max then return false end
	shift.extraBought += 1
	shift.timeLeft += seconds
	shift.timeTotal += seconds
	broadcast(shift)
	return true
end

-- clockedOut: players finished before the timer ran out.
function ShiftService.Finish(s, clockedOut)
	if not s or s.ended then return end
	if s.paused then ShiftService.SetPaused(s.pausedBy, false, true) end
	s.ended = true
	local clean, objectives, allDone = progress(s)
	local count = 0
	each(s, function() count += 1 end)
	local r = {
		cleanliness = clean, objectivesDone = allDone, finishedInTime = clockedOut and s.timeLeft > 0,
		timeLeft = math.max(0, s.timeLeft), timeTotal = s.timeTotal, playerCount = count, mapIndex = s.index,
		rewardMult = DifficultyConfig.Levels[s.difficulty].Mult,
	}
	local success = Rules.IsSuccess(r)
	local cash, xp = Rules.Rewards(r)
	each(s, function(p)
		local d = DataService.Get(p)
		if not d then return end
		local before = d.Highest
		local style = StyleService.Points(s, p) -- server-earned style cash, on top of the Rules reward
		d.Cash += cash + style
		-- XP boost (Robux) only speeds up levels; map unlocks below still follow Rules exactly
		local myXp = math.floor(xp * MonetizationService.XPMultiplier(p) + 0.5)
		local levels = Rules.AddXP(d, myXp)
		d.Stats.Shifts += 1
		d.Best[s.mapId] = math.max(d.Best[s.mapId] or 0, math.floor(clean * 100))
		if success then
			d.Stats.Wins += 1
			d.Completed[s.mapId] = true
		end
		d.Highest = Rules.NextHighest(d.Highest, s.index, success, #MapConfig.Order)
		local unlocked = d.Highest > before and MapConfig.Order[d.Highest] or nil
		remotes.ShiftResult:FireClient(p, {
			mapId = s.mapId, name = s.cfg.Name, success = success, difficulty = s.difficulty,
			rewardMult = r.rewardMult,
			cleanliness = clean, objectives = objectives, timeLeft = math.floor(r.timeLeft),
			cash = cash + style, style = style, xp = myXp, levelsGained = levels,
			rank = Rules.Rank(clean, success),
			unlocked = unlocked and MapConfig.Maps[unlocked].Name or nil,
			reason = success and nil
				or (not r.finishedInTime and "The shift timer ran out.")
				or (clean < MapConfig.RequiredCleanliness and "Cleanliness was below 90%.")
				or "Not all objectives were completed.",
		})
		pushProfile(p)
		task.spawn(DataService.Save, p)
	end)
	-- results screen: everyone picks PLAY AGAIN or LOBBY; whoever has not chosen goes home after this
	task.delay(RESULTS_SECONDS, function()
		s.timeUp = true
		ShiftService.Settle(s)
	end)
end

-- Removes the map and sends its janitors back. Only after the shift has ended.
-- keep: players who go straight into a new shift (no trip to the lobby in between).
function ShiftService.EndShift(s, keep)
	if not s or not s.ended or shifts[s.slot] ~= s then return end
	shifts[s.slot] = nil
	InteractionService.End(s.furniture)
	for p in pairs(s.players) do
		if playerShift[p] == s then playerShift[p] = nil end
		if p.Parent then
			CleaningService.TakeTools(p)
			if not (keep and keep[p]) then
				if p.Character then p.Character:PivotTo(lobbyCFrame()) end
				remotes.ShiftEnded:FireClient(p)
			end
		end
	end
	s.model:Destroy()
end

local function sendHome(p)
	if p.Parent then
		if p.Character then p.Character:PivotTo(lobbyCFrame()) end
		remotes.ShiftEnded:FireClient(p)
	end
end

-- PLAY AGAIN: when every janitor still in the finished shift has chosen (or the results time is up),
-- the ones who pressed PLAY AGAIN start a fresh shift of the same map and difficulty. Start() checks
-- every unlock again, so a replay can never skip progression; s.replayed makes it happen once.
function ShiftService.Settle(s)
	if not s.ended or s.replayed or shifts[s.slot] ~= s then return end
	local again, keep, undecided = {}, {}, false
	for p in pairs(s.players) do
		if p.Parent and playerShift[p] == s then
			if s.again[p] then
				table.insert(again, p)
				keep[p] = true
			else
				undecided = true
			end
		end
	end
	if undecided and not s.timeUp then return end
	s.replayed = true
	ShiftService.EndShift(s, keep)
	if #again == 0 then return end
	local ok, err = ShiftService.Start(again, s.mapId, s.difficulty)
	if not ok then
		for _, p in ipairs(again) do
			sendHome(p)
			remotes.Notify:FireClient(p, err or "Could not start a new shift.")
		end
	end
end

function ShiftService.PlayAgain(player)
	local s = playerShift[player]
	if not (s and s.ended and not s.replayed) or s.again[player] then return end
	s.again[player] = true
	local n, total = 0, 0
	for p in pairs(s.players) do
		if p.Parent and playerShift[p] == s then
			total += 1
			if s.again[p] then n += 1 end
		end
	end
	if total > 1 then
		for p in pairs(s.players) do
			if p.Parent and playerShift[p] == s then
				remotes.Notify:FireClient(p, ("%s wants to play again (%d/%d)"):format(player.DisplayName, n, total))
			end
		end
	end
	ShiftService.Settle(s)
end

-- "Lobby" on the results screen: only this janitor heads home; the others can still replay.
function ShiftService.ReturnToLobby(player)
	local s = playerShift[player]
	if not (s and s.ended) or s.replayed then return end
	playerShift[player] = nil
	s.players[player] = nil
	s.again[player] = nil
	CleaningService.TakeTools(player)
	sendHome(player)
	if next(s.players) == nil then
		s.replayed = true
		ShiftService.EndShift(s)
	else
		ShiftService.Settle(s)
	end
end

function ShiftService.OnStainCleaned(player)
	local d = DataService.Get(player)
	if d then d.Stats.Stains += 1 end
	StyleService.Cleaned(playerShift[player], player)
end

-- Trash left the room: bagged and emptied, or thrown/dropped into the dumpster.
function ShiftService.OnTrashDisposed(shift, player)
	if not shift or shift.ended then return end
	shift.trashDone += 1
	local d = player and DataService.Get(player)
	if d then d.Stats.Trash += 1 end
	StyleService.Cleaned(shift, player)
end

-- Respawn during a shift puts the janitor back on the job.
function ShiftService.OnCharacter(player, character)
	local s = playerShift[player]
	if s and not s.ended then
		task.defer(function()
			character:PivotTo(spawnCFrame(s, 1))
			CleaningService.GiveTools(player)
		end)
	end
end

function ShiftService.OnLeave(player)
	local s = playerShift[player]
	playerShift[player] = nil
	if not s then return end
	s.players[player] = nil
	if next(s.players) == nil then
		-- nobody left to clean: close the room without rewards
		s.ended = true
		ShiftService.EndShift(s)
	end
end


return ShiftService
