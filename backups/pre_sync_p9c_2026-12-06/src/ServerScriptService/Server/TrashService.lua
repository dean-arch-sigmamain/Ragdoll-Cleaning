-- Small trash: pick up, carry, drop and throw. The server decides everything:
-- grab: range, ownership, cooldown; carry: an AlignPosition the holder's client steers (it owns
-- the physics, so it feels instant) but the server drops it when it drifts away; throw: the
-- server sets the speed from GameplayConfig, takes the physics back and watches the flight
-- (no tunnelling through walls, no leaving the room, hits on other janitors, the dumpster).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.GameplayConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)
local Upgrades = require(ReplicatedStorage.Shared.UpgradeConfig)
local InteractionService = require(script.Parent.InteractionService)
local StyleService = require(script.Parent.StyleService)

local TrashService = {}
local T, Th, Hits = Config.Trash, Config.Throw, Config.Hits

local held = {} -- [player] = { model, part, align }
local flights = {} -- [model] = { thrower, part, shift, lastPos, lastSpeed, t0, impacted }
local lastGrab, lastThrow = {}, {}
local hooks -- { shiftOf, ragdoll, onDisposed(shift, player), randomFloorPoint }
local rng = Random.new()

local function mainPart(model)
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

local function headOf(player)
	local c = player.Character
	return c and c:FindFirstChild("Head"), c
end

local function release(player)
	local h = held[player]
	if not h then return end
	held[player] = nil
	if player.Character then player.Character:SetAttribute("Carrying", nil) end -- first-person hands (Viewmodel)
	if h.align then h.align:Destroy() end
	if h.att then h.att:Destroy() end
	if h.model.Parent then
		h.model:SetAttribute("HeldBy", nil)
		h.model:SetAttribute("LastTouchedBy", player.UserId)
		InteractionService.Outline(h.model, false)
	end
	return h
end

function TrashService.Holding(player)
	return held[player] ~= nil
end

function TrashService.Drop(player)
	local h = release(player)
	if h and h.part.Parent then
		pcall(function() h.part:SetNetworkOwnershipAuto() end)
	end
end

local function grab(player, model)
	local shift = hooks.shiftOf(player)
	local head, char = headOf(player)
	if not shift or shift.ended or not head or char:GetAttribute("Ragdolled") then return end
	if typeof(model) ~= "Instance" or model.Parent ~= shift.trashFolder or model:GetAttribute("HeldBy") then return end
	if held[player] then return end
	local now = os.clock()
	if now - (lastGrab[player] or 0) < T.GrabCooldown then return end
	if now - (model:GetAttribute("ThrownAt") or -99) < T.ReGrabDelay then return end
	local part = mainPart(model)
	if not part or (part.Position - head.Position).Magnitude > T.GrabRange * Upgrades.Value(player, "Grab") / 100 then return end
	lastGrab[player] = now
	flights[model] = nil
	local att = Instance.new("Attachment")
	att.Name = "HoldAttachment"
	att.Parent = part
	local align = Instance.new("AlignPosition")
	align.Name = "Hold"
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.ApplyAtCenterOfMass = true
	align.Responsiveness = 35
	align.MaxVelocity = 45
	align.MaxForce = math.max(2000, part.AssemblyMass * workspace.Gravity * 30)
	align.Position = part.Position
	align.Parent = part
	held[player] = { model = model, part = part, align = align, att = att }
	model:SetAttribute("HeldBy", player.UserId)
	char:SetAttribute("Carrying", true)
	InteractionService.Outline(model, true)
	pcall(function() part:SetNetworkOwner(player) end)
	Sfx.Play("Pickup", part)
end

local function throw(player, dir, charge)
	local h = held[player]
	local head, char = headOf(player)
	if not h or not head then return end
	local now = os.clock()
	if now - (lastThrow[player] or 0) < Th.Cooldown then return end
	-- validate input: a real direction and a charge between 0 and 1
	if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 or dir.Magnitude > 2 or dir.X ~= dir.X then return end
	if type(charge) ~= "number" or charge ~= charge then return end
	charge = math.clamp(charge, 0, 1)
	dir = dir.Unit
	local speed
	if charge > 0 and Th.ChargeThrow then
		speed = Th.ChargeMinSpeed + (Th.ChargeMaxSpeed - Th.ChargeMinSpeed) * charge
	elseif Th.CameraThrow then
		speed = Th.CameraSpeed
	else
		return
	end
	local power = Upgrades.Value(player, "Grab") / 100
	speed = math.min(speed * power, Th.MaxSpeed * power)
	local part = h.part
	-- the item must be in front of the janitor with nothing solid in between
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, h.model }
	local gap = part.Position - head.Position
	if gap.Magnitude > T.MaxHoldDistance then return TrashService.Drop(player) end
	local wall = workspace:Raycast(head.Position, gap, params)
	if wall and wall.Instance.Anchored and wall.Instance.CanCollide then
		part.CFrame = CFrame.new(head.Position + dir * 1.5)
	end
	lastThrow[player] = now
	release(player)
	pcall(function() part:SetNetworkOwner(nil) end) -- the server flies it, so it can police it
	part.AssemblyLinearVelocity = dir * speed + Vector3.new(0, Th.Lift * math.min(1, speed / Th.MaxSpeed), 0)
	part.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
	h.model:SetAttribute("ThrownAt", now)
	flights[h.model] = { thrower = player, part = part, shift = hooks.shiftOf(player), lastPos = part.Position, from = part.Position, lastSpeed = speed, t0 = now }
	char:SetAttribute("ThrowCount", (char:GetAttribute("ThrowCount") or 0) + 1) -- arm swing on every client
	Sfx.Play("Throw", head)
end

local function inBox(model, pos, pad)
	local cf, size = model:GetBoundingBox()
	local p = cf:PointToObjectSpace(pos)
	local half = size / 2 + Vector3.new(pad, pad, pad)
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

local function respawn(shift, model, part)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { shift.trashFolder }
	local p = hooks.randomFloorPoint(shift.model.Floor, rng, params)
	model:PivotTo(CFrame.new(p + Vector3.new(0, 1, 0)))
	part.AssemblyLinearVelocity = Vector3.zero
end

local function dispose(shift, model, byUserId)
	local anchor = shift.dumpster:IsA("Model") and shift.dumpster.PrimaryPart or shift.dumpster
	if anchor then Sfx.Play("Impact", anchor) end
	model:Destroy()
	flights[model] = nil
	hooks.onDisposed(shift, byUserId and Players:GetPlayerByUserId(byUserId))
end

-- Flights: every frame, only for the few items in the air.
local function stepFlights()
	local now = os.clock()
	for model, f in pairs(flights) do
		local part = f.part
		if not model.Parent or not part.Parent then flights[model] = nil continue end
		local pos = part.Position
		local vel = part.AssemblyLinearVelocity
		local speed = vel.Magnitude
		-- swept check: fast throws must not pass through thin walls between two physics steps
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { f.shift.trashFolder, f.thrower.Character }
		local hit = workspace:Raycast(f.lastPos, pos - f.lastPos, params)
		if hit and hit.Instance.Anchored and hit.Instance.CanCollide then
			part.CFrame = CFrame.new(hit.Position + hit.Normal * 0.6)
			local bounce = vel - 2 * vel:Dot(hit.Normal) * hit.Normal
			part.AssemblyLinearVelocity = bounce * 0.3
			pos, speed = part.Position, bounce.Magnitude * 0.3
		end
		-- first hard impact makes a sound
		if not f.impacted and f.lastSpeed - speed > 18 then
			f.impacted = true
			Sfx.Play("Impact", part)
		end
		-- hitting another janitor hard enough knocks them over
		if not f.knocked and f.lastSpeed > Hits.TrashSpeed then
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Include
			local chars = {}
			for p in pairs(f.shift.players) do
				if p ~= f.thrower and p.Character then table.insert(chars, p.Character) end
			end
			overlap.FilterDescendantsInstances = chars
			if #chars > 0 then
				local parts = workspace:GetPartBoundsInRadius(pos, 1.6, overlap)
				if parts[1] then
					local victim = Players:GetPlayerFromCharacter(parts[1]:FindFirstAncestorOfClass("Model"))
					if victim then hooks.ragdoll(victim, Hits.TrashRagdoll, "trash", vel.Unit * 12 + Vector3.new(0, 4, 0)) end
					f.knocked = true -- one knock per throw
				end
			end
		end
		f.lastPos, f.lastSpeed = pos, speed
		if speed < 2 or now - f.t0 > 5 then flights[model] = nil end
	end
end

-- Slow checks for all trash: carried too far, out of the room, landed in the dumpster.
local function stepTrash()
	for player, h in pairs(held) do
		local head, char = headOf(player)
		if not head or not h.model.Parent or char:GetAttribute("Ragdolled")
			or (h.part.Position - head.Position).Magnitude > T.MaxHoldDistance
			or not hooks.shiftOf(player) then
			TrashService.Drop(player)
		end
	end
	for _, shift in pairs(hooks.shifts()) do
		if shift.ended then continue end
		local floor = shift.model.Floor
		for _, model in ipairs(shift.trashFolder:GetChildren()) do
			local part = mainPart(model)
			if not part then continue end
			local local_ = floor.CFrame:PointToObjectSpace(part.Position)
			local half = floor.Size / 2
			if local_.Y < -10 or math.abs(local_.X) > half.X + 2 or math.abs(local_.Z) > half.Z + 2 then
				if model:GetAttribute("HeldBy") then
					local holder = Players:GetPlayerByUserId(model:GetAttribute("HeldBy"))
					if holder then TrashService.Drop(holder) end
				end
				respawn(shift, model, part)
			elseif shift.dumpster and not model:GetAttribute("HeldBy") and inBox(shift.dumpster, part.Position, 0.5) then
				local f = flights[model]
				if f then StyleService.Shot(shift, f.thrower, ((f.from - part.Position) * Vector3.new(1, 0, 1)).Magnitude) end
				dispose(shift, model, f and f.thrower.UserId or model:GetAttribute("LastTouchedBy"))
			end
		end
	end
end

function TrashService.Init(remote, h)
	hooks = h
	remote.OnServerEvent:Connect(function(player, action, a, b)
		if action == "grab" then
			grab(player, a)
		elseif action == "drop" then
			TrashService.Drop(player)
		elseif action == "throw" then
			throw(player, a, b)
		end
	end)
	RunService.Heartbeat:Connect(stepFlights)
	task.spawn(function()
		while true do
			task.wait(0.1)
			stepTrash()
		end
	end)
end

Players.PlayerRemoving:Connect(function(p)
	TrashService.Drop(p)
	lastGrab[p], lastThrow[p] = nil, nil
end)

return TrashService
