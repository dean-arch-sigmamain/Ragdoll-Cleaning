-- One shift at a time per server (servers hold 1-2 players). Everyone in the server whose
-- progression allows the map takes part; the map is always within the party's lowest common unlock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local Rules = require(ReplicatedStorage.Shared.Rules)
local DataService = require(script.Parent.DataService)
local CleaningService = require(script.Parent.CleaningService)
local InteractionService = require(script.Parent.InteractionService)
local MonetizationService = require(script.Parent.MonetizationService)

local ShiftService = {}

local MAP_ORIGIN = CFrame.new(0, 0, 600) -- active maps are placed away from the lobby
local TICK = 0.2
local FURNITURE_WEIGHT = 2 -- a furniture piece is worth two units of mess

local shift -- current shift state, nil when in the lobby
local remotes, pushProfile

function ShiftService.Init(r, pushProfileFn)
	remotes, pushProfile = r, pushProfileFn
end

function ShiftService.Active()
	return shift
end

local function lobbyCFrame()
	local spawn = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("LobbySpawn", true)
	return (spawn and spawn.CFrame or CFrame.new(0, 5, 0)) + Vector3.new(0, 4, 0)
end

local function spawnCFrame(i)
	local spawns = shift.model.Spawns:GetChildren()
	local s = spawns[(i - 1) % #spawns + 1]
	return s.CFrame + Vector3.new(0, 4, 0)
end

-- Highest map each player in the server may play.
function ShiftService.PartyHighest()
	local hs = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local d = DataService.Get(p)
		if d then table.insert(hs, d.Highest) end
	end
	return Rules.CommonHighest(hs)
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

local STAIN_COLORS = { Color3.fromRGB(110, 72, 34), Color3.fromRGB(150, 40, 40), Color3.fromRGB(120, 140, 40), Color3.fromRGB(70, 60, 50) }

local function spawnMess(cfg, rng)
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
		stain.Color = STAIN_COLORS[rng:NextInteger(1, #STAIN_COLORS)]
		stain.Material = Enum.Material.SmoothPlastic
		stain.Transparency = 0.15
		stain.Anchored, stain.CanCollide, stain.CanTouch, stain.CastShadow = true, false, false, false
		stain.Parent = shift.stainFolder
		shift.stains[stain] = { dirt = 100, size = stain.Size }
	end
	local templates = ServerStorage.Props.Trash:GetChildren()
	for i = 1, cfg.Spawned.Trash do
		local pos = randomFloorPoint(floor, rng, params)
		local t = templates[rng:NextInteger(1, #templates)]:Clone()
		t.Name = "Trash" .. i
		t:PivotTo(CFrame.new(pos + Vector3.new(0, 0.6, 0)) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)))
		t.Parent = shift.trashFolder
	end
	shift.stainTotal = cfg.Spawned.Stains
	shift.trashTotal = cfg.Spawned.Trash
end

local function progress()
	local stainWork = shift.stainsDone
	for _, info in pairs(shift.stains) do
		stainWork += 1 - info.dirt / 100
	end
	local furn = InteractionService.PlacedCount()
	local total = shift.stainTotal + shift.trashTotal + FURNITURE_WEIGHT * shift.furnitureTotal
	local done = stainWork + shift.trashDone + FURNITURE_WEIGHT * furn
	local obj = shift.cfg.Objectives
	local objectives = {
		{ id = "Trash", label = "Bag trash", have = shift.trashDone, need = obj.Trash },
		{ id = "Stains", label = "Mop stains", have = shift.stainsDone, need = obj.Stains },
		{ id = "Furniture", label = "Put furniture back", have = furn, need = math.min(obj.Furniture, shift.furnitureTotal) },
	}
	local allDone = true
	for _, o in ipairs(objectives) do
		if o.have < o.need then allDone = false end
	end
	return (total > 0 and done / total or 1), objectives, allDone
end

local function broadcast()
	local clean, objectives, allDone = progress()
	shift.clean, shift.allDone = clean, allDone
	remotes.ShiftUpdate:FireAllClients({
		mapId = shift.mapId, name = shift.cfg.Name,
		timeLeft = math.max(0, math.ceil(shift.timeLeft)),
		cleanliness = clean, objectives = objectives,
		canClockOut = clean >= MapConfig.RequiredCleanliness and allDone,
	})
end

function ShiftService.Join(player)
	if not shift or shift.ended then return end
	local d = DataService.Get(player)
	if not d or d.Highest < shift.index then return end -- can't skip locked maps by joining
	shift.players[player] = true
	if player.Character then
		player.Character:PivotTo(spawnCFrame(player.UserId))
	end
	CleaningService.GiveTools(player)
end

-- requestedBy asks to start mapId; validated against everyone's progression.
function ShiftService.Request(requestedBy, mapId)
	if shift then return false, "A shift is already running." end
	if type(mapId) ~= "string" then return false, "Invalid map." end
	local index = MapConfig.IndexOf(mapId)
	if not index then return false, "Invalid map." end
	if index > ShiftService.PartyHighest() then return false, "That location is still locked for your team." end
	if not ServerStorage.Maps:FindFirstChild(mapId) then return false, "This location is still under construction." end

	local cfg = MapConfig.Maps[mapId]
	local rng = Random.new()
	local model = ServerStorage.Maps[mapId]:Clone()
	model:PivotTo(MAP_ORIGIN)
	model.Name = "ActiveShift"
	shift = {
		mapId = mapId, index = index, cfg = cfg, model = model,
		players = {}, stains = {}, stainsDone = 0, trashDone = 0,
		timeLeft = cfg.Time, ended = false, clean = 0, allDone = false,
	}
	shift.stainFolder = Instance.new("Folder")
	shift.stainFolder.Name = "Stains"
	shift.stainFolder.Parent = model
	shift.trashFolder = Instance.new("Folder")
	shift.trashFolder.Name = "Trash"
	shift.trashFolder.Parent = model
	model.Parent = workspace
	spawnMess(cfg, rng)
	shift.furnitureTotal = InteractionService.Begin(model.Furniture, model.Floor, rng)

	local dumpster = model:FindFirstChild("Dumpster", true)
	if dumpster then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Empty bag"
		prompt.ObjectText = "Dumpster"
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 10
		prompt.Parent = dumpster:IsA("Model") and dumpster.PrimaryPart or dumpster
		prompt.Triggered:Connect(CleaningService.EmptyBag)
	end

	CleaningService.SetShift(shift)
	for _, p in ipairs(Players:GetPlayers()) do
		ShiftService.Join(p)
	end
	remotes.ShiftStarted:FireAllClients(mapId)

	task.spawn(function()
		local my = shift
		while shift == my and not my.ended do
			local dt = task.wait(TICK)
			my.timeLeft -= dt
			CleaningService.Step(dt)
			InteractionService.Step()
			broadcast()
			if my.clean >= 0.999 and my.allDone then
				ShiftService.Finish(true)
			elseif my.timeLeft <= 0 then
				ShiftService.Finish(false)
			end
		end
	end)
	return true
end

function ShiftService.ClockOut(player)
	if shift and not shift.ended and shift.players[player] and shift.clean >= MapConfig.RequiredCleanliness and shift.allDone then
		ShiftService.Finish(true)
	end
end

-- clockedOut: players finished before the timer ran out.
function ShiftService.Finish(clockedOut)
	local s = shift
	if not s or s.ended then return end
	s.ended = true
	local clean, objectives, allDone = progress()
	local count = 0
	for p in pairs(s.players) do
		if p.Parent then count += 1 end
	end
	local r = {
		cleanliness = clean, objectivesDone = allDone, finishedInTime = clockedOut and s.timeLeft > 0,
		timeLeft = math.max(0, s.timeLeft), timeTotal = s.cfg.Time, playerCount = count, mapIndex = s.index,
	}
	local success = Rules.IsSuccess(r)
	local cash, xp = Rules.Rewards(r)
	for p in pairs(s.players) do
		local d = DataService.Get(p)
		if not d or not p.Parent then continue end
		local before = d.Highest
		d.Cash += cash
		-- XP boost (Robux) only speeds up levels; map unlocks below still follow Rules exactly
		local myXp = math.floor(xp * MonetizationService.XPMultiplier(p))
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
			mapId = s.mapId, name = s.cfg.Name, success = success,
			cleanliness = clean, objectives = objectives, timeLeft = math.floor(r.timeLeft),
			cash = cash, xp = myXp, levelsGained = levels,
			rank = Rules.Rank(clean, success),
			unlocked = unlocked and MapConfig.Maps[unlocked].Name or nil,
			reason = success and nil
				or (not r.finishedInTime and "The shift timer ran out.")
				or (clean < MapConfig.RequiredCleanliness and "Cleanliness was below 90%.")
				or "Not all objectives were completed.",
		})
		pushProfile(p)
		task.spawn(DataService.Save, p)
	end
	-- give everyone a moment on the results screen, then head home
	task.delay(12, function()
		if shift == s then ShiftService.ReturnToLobby() end
	end)
end

-- Only after the shift has ended (results screen); never cuts a running shift short.
function ShiftService.ReturnToLobby()
	local s = shift
	if not s or not s.ended then return end
	shift = nil
	CleaningService.SetShift(nil)
	InteractionService.End()
	for _, p in ipairs(Players:GetPlayers()) do
		CleaningService.TakeTools(p)
		if p.Character then p.Character:PivotTo(lobbyCFrame()) end
	end
	s.model:Destroy()
	remotes.ShiftEnded:FireAllClients()
end

function ShiftService.OnStainCleaned(player)
	local d = DataService.Get(player)
	if d then d.Stats.Stains += 1 end
end

function ShiftService.OnTrashBagged(player)
	if not shift then return end
	shift.trashDone += 1
	local d = DataService.Get(player)
	if d then d.Stats.Trash += 1 end
end

-- Respawn during a shift puts the janitor back on the job.
function ShiftService.OnCharacter(player, character)
	if shift and not shift.ended and shift.players[player] then
		task.defer(function()
			character:PivotTo(spawnCFrame(player.UserId))
			CleaningService.GiveTools(player)
		end)
	end
end

function ShiftService.OnLeave(player)
	if shift then shift.players[player] = nil end
end

return ShiftService
