-- Furniture: knocked out of place at shift start, dragged back with DragDetectors (server-run),
-- snapped and counted when close to its ghost outline. Heavy pieces get stronger with a helper nearby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sfx = require(ReplicatedStorage.Shared.Sfx)
local Hits = require(ReplicatedStorage.Shared.GameplayConfig).Hits

local InteractionService = {}

local SNAP_DIST = 4.5 -- studs (flat) from the outline; big pieces get more (see snapDist), the snap sets spot + rotation
local SNAP_TIME = 0.22 -- seconds of the magnetic glide into the spot
local ROTATE_STEP = math.rad(90)
local ROTATE_GAP = 0.3 -- seconds between two rotations by the same janitor
local lastRotate = setmetatable({}, { __mode = "k" })
local STRENGTH = { Light = 3, Medium = 1.1, Heavy = 0.55 } -- x weight, solo
-- One furniture state per shift: { items = { { model, root, spot, ghost, drag, category, placed } } }
local ragdoll

function InteractionService.SetHooks(ragdollFn)
	ragdoll = ragdollFn
end

local probe
-- True when a box the size of model, pivoted at cf, would hit the static map or another piece.
local function blockedAt(model, cf, furnitureFolder)
	local bcf, size = model:GetBoundingBox()
	local box = cf * model:GetPivot():ToObjectSpace(bcf)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	-- a real part as the query shape: GetPartBoundsInBox would test against the AABB of merged
	-- meshes (the baseboard ring spans the whole room) and block everything
	probe = probe or Instance.new("Part")
	probe.Anchored, probe.CanCollide, probe.CanTouch, probe.CanQuery, probe.Transparency = true, false, false, false, 1
	probe.Name = "FurnitureProbe"
	-- shrink a little so resting on the floor or touching a wall face does not count
	probe.Size = size - Vector3.new(0.4, 0.6, 0.4)
	probe.CFrame = box + Vector3.new(0, 0.3, 0)
	probe.Parent = workspace
	local hits = workspace:GetPartsInPart(probe, params)
	probe.Parent = nil
	for _, hit in ipairs(hits) do
		if hit.CanCollide and (hit.Anchored or hit:IsDescendantOf(furnitureFolder)) then return true end
	end
	return false
end

local function boxesOverlap(aCf, aSize, bCf, bSize)
	-- flat (XZ) radius test is enough to keep shoved pieces off each other's ghost spots
	local ra, rb = math.max(aSize.X, aSize.Z) / 2, math.max(bSize.X, bSize.Z) / 2
	return ((aCf.Position - bCf.Position) * Vector3.new(1, 0, 1)).Magnitude < ra + rb
end

-- Same yellow outline is used for held trash (TrashService); Highlight replicates to everyone.
function InteractionService.Outline(target, on)
	local h = target:FindFirstChild("HeldOutline")
	if on and not h then
		h = Instance.new("Highlight")
		h.Name = "HeldOutline"
		h.FillTransparency = 1
		h.OutlineColor = Color3.fromRGB(255, 199, 44)
		h.OutlineTransparency = 0
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = target
	elseif not on and h then
		h:Destroy()
	end
end

local function makeGhost(model)
	local ghost = model:Clone()
	for _, d in ipairs(ghost:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency >= 1 then
			d:Destroy() -- invisible click shells and colliders stay out of the hologram
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Transparency = 0.62
			d.Color = Color3.fromRGB(70, 230, 130)
			d.Material = Enum.Material.Neon
		elseif not d:IsA("Model") then
			d:Destroy()
		end
	end
	ghost.Name = model.Name .. "_Spot"
	-- hologram: the exact piece, glowing green, readable from any angle (outline shows through other props)
	local h = Instance.new("Highlight")
	h.FillColor = Color3.fromRGB(70, 230, 130)
	h.FillTransparency = 0.75
	h.OutlineColor = Color3.fromRGB(190, 255, 210)
	h.OutlineTransparency = 0.1
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = ghost
	local cf, size = ghost:GetBoundingBox()
	local anchor = Instance.new("Part")
	anchor.Name = "LabelAnchor"
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency = true, false, false, false, 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(cf.Position + Vector3.new(0, size.Y / 2 + 1.2, 0))
	anchor.Parent = ghost
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(150, 30)
	bb.MaxDistance = 70
	bb.AlwaysOnTop = true
	bb.Parent = anchor
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Color3.fromRGB(27, 43, 75)
	t.BackgroundTransparency = 0.15
	t.TextColor3 = Color3.fromRGB(120, 255, 170)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "▼ " .. (model:GetAttribute("DisplayName") or model.Name:gsub("(%l)(%u)", "%1 %2"):upper())
	Instance.new("UICorner", t).CornerRadius = UDim.new(0, 8)
	local pad = Instance.new("UIPadding", t)
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 3), UDim.new(0, 3)
	t.Parent = bb
	return ghost
end

-- floor: BasePart that bounds where furniture may be shoved to.
function InteractionService.Begin(furnitureFolder, floor, rng)
	local items = {}
	local claimed = {} -- {cf, size}: ghost spots and already-shoved pieces
	for _, model in ipairs(furnitureFolder:GetChildren()) do
		if model:IsA("Model") and model.PrimaryPart and model:GetAttribute("Objective") then
			local cf, size = model:GetBoundingBox()
			table.insert(claimed, { cf, size, model })
		end
	end
	for _, model in ipairs(furnitureFolder:GetChildren()) do
		if not (model:IsA("Model") and model.PrimaryPart and model:GetAttribute("Objective")) then continue end
		local root = model.PrimaryPart
		local spot = model:GetPivot()
		local ghost = makeGhost(model)
		ghost.Parent = furnitureFolder.Parent
		-- shove it somewhere else on the floor
		local half = floor.Size / 2 - Vector3.new(4, 0, 4)
		local _, mySize = model:GetBoundingBox()
		local target, fallback = nil, nil
		for _ = 1, 40 do
			local p = floor.CFrame:PointToWorldSpace(Vector3.new(rng:NextNumber(-half.X, half.X), 0, rng:NextNumber(-half.Z, half.Z)))
			local offset = Vector3.new(p.X, spot.Position.Y, p.Z) - spot.Position
			local cf = CFrame.new(offset) * spot * CFrame.Angles(0, math.rad(rng:NextNumber(-50, 50)), 0)
			local free = offset.Magnitude > 8 and not blockedAt(model, cf, furnitureFolder)
			if free then
				fallback = fallback or cf
				for _, c in ipairs(claimed) do
					if c[3] ~= model and boxesOverlap(cf, mySize, c[1], c[2]) then free = false break end
				end
			end
			if free then target = cf break end
		end
		target = target or fallback or (spot + floor.CFrame.LookVector * 9) -- never leave it on its own spot
		model:PivotTo(target)
		table.insert(claimed, { target, mySize })
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.25, 0.1, 1, 1)
			end
		end
		local category = model:GetAttribute("Category") or "Medium"
		-- keep it upright: an AlignOrientation holds the piece at its own yaw (R turns that yaw by 90),
		-- so dragging, bumping and chair corners can no longer tip it over or set it spinning
		local att = Instance.new("Attachment")
		att.Name = "UprightAtt"
		att.Parent = root
		local align = Instance.new("AlignOrientation")
		align.Name = "Upright"
		align.Mode = Enum.OrientationAlignmentMode.OneAttachment
		align.Attachment0 = att
		align.AlignType = Enum.AlignType.AllAxes
		align.RigidityEnabled = false
		align.Responsiveness = 25
		align.MaxTorque = 1e7
		align.CFrame = CFrame.Angles(0, select(2, root.CFrame:ToEulerAnglesYXZ()), 0)
		align.Parent = root
		local drag = Instance.new("DragDetector")
		drag.DragStyle = Enum.DragDetectorDragStyle.TranslatePlane
		drag.Axis = Vector3.new(0, 1, 0) -- slide along the floor
		drag.ResponseStyle = Enum.DragDetectorResponseStyle.Physical
		drag.ApplyAtCenterOfMass = true
		drag.MaxActivationDistance = 14
		drag.Responsiveness = 12
		drag.ActivatedCursorIcon = ""
		drag.Parent = root
		local snap = math.max(SNAP_DIST, math.max(mySize.X, mySize.Z) * 0.6)
		local item = { model = model, root = root, spot = spot, ghost = ghost, drag = drag, category = category, placed = false, folder = furnitureFolder, holders = 0, holding = {}, align = align, snap = snap }
		table.insert(items, item)
		-- outline while anyone holds it (Highlight replicates, so every player sees it)
		drag.DragStart:Connect(function(p)
			item.holders += 1
			if p then item.holding[p] = true end
			InteractionService.Outline(model, true)
			if p then model:SetAttribute("DraggedBy", p.UserId) end -- the client shows ROTATE and maps R to it
		end)
		drag.DragEnd:Connect(function(p)
			item.holders = math.max(0, item.holders - 1)
			if p then item.holding[p] = nil end
			if item.holders == 0 then InteractionService.Outline(model, false) end
			if p and model:GetAttribute("DraggedBy") == p.UserId then model:SetAttribute("DraggedBy", nil) end
		end)
		root.Touched:Connect(function(hit)
			if item.placed or root.AssemblyLinearVelocity.Magnitude < Hits.FurnitureSpeed then return end
			local p = Players:GetPlayerFromCharacter(hit.Parent)
			if p then ragdoll(p, Hits.FurnitureRagdoll, "furniture") end
		end)
	end
	return { items = items }
end

-- Which furniture pieces have a janitor standing on them right now.
local function standingOn(items)
	local folder = items[1] and items[1].folder
	local out = {}
	if not folder then return out end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local hit = r and workspace:Raycast(r.Position, Vector3.new(0, -5, 0), params)
		local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
		while m and m.Parent ~= folder do m = m:FindFirstAncestorOfClass("Model") end
		if m then out[m] = true end
	end
	return out
end

function InteractionService.Step(state)
	local stood = standingOn(state.items)
	for _, item in ipairs(state.items) do
		if item.placed or not item.root.Parent then continue end
		-- Loose furniture drifted out from under janitors standing on it (the bed crept ~0.1 stud/s, the
		-- player slid off). Pin it while someone stands on it and nobody is dragging it; loose otherwise,
		-- because a Physical DragDetector only moves a part that is unanchored when the drag starts.
		local pin = stood[item.model] == true and item.holders == 0
		if item.root.Anchored ~= pin then
			for _, d in ipairs(item.model:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored = pin end
			end
		end
		local pos = item.root.Position
		-- teamwork: every extra janitor nearby adds the base strength again
		local near = 0
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - pos).Magnitude < 12 then near += 1 end
		end
		if not item.root.Anchored then -- anchored (nobody holding it) has no real mass to scale by
			local weight = item.root.AssemblyMass * workspace.Gravity
			item.drag.MaxForce = weight * STRENGTH[item.category] * math.max(1, near)
		end
		-- never let a dragged piece rocket off
		local v = item.root.AssemblyLinearVelocity
		if v.Magnitude > 40 then item.root.AssemblyLinearVelocity = v.Unit * 40 end
		if pos.Y < item.spot.Position.Y - 30 then item.model:PivotTo(item.spot + Vector3.new(6, 2, 0)) end
		-- tipped over anyway (wedged under something)? stand it back up where it is
		if not item.root.Anchored and item.root.CFrame.UpVector.Y < 0.5 then
			local y = select(2, item.align.CFrame:ToEulerAnglesYXZ())
			item.model:PivotTo(CFrame.new(item.model:GetPivot().Position + Vector3.new(0, 1, 0)) * CFrame.Angles(0, y, 0))
			item.root.AssemblyAngularVelocity = Vector3.zero
		end
		local flat = (pos - item.spot.Position) * Vector3.new(1, 0, 1)
		-- No "is the spot free" test here: the spot is the authored layout, and pieces that belong next to
		-- each other (chair tucked under a table) used to block each other, so the last piece never snapped.
		if flat.Magnitude <= item.snap then
			item.placed = true
			-- carried home by two or more janitors together: everyone holding it gets a TEAMWORK bonus
			local team = {}
			for p in pairs(item.holding) do if p.Parent then table.insert(team, p) end end
			if #team >= 2 and InteractionService.OnTeamPlace then InteractionService.OnTeamPlace(team) end
			InteractionService.Outline(item.model, false)
			item.drag:Destroy()
			item.align:Destroy()
			item.model:SetAttribute("DraggedBy", nil)
			for _, d in ipairs(item.model:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored = true end
			end
			item.ghost:Destroy()
			-- magnetic glide: upright first, then ease into the exact spot and rotation
			local from = item.model:GetPivot()
			local fromUp = CFrame.new(from.Position) * CFrame.Angles(0, select(2, from:ToEulerAnglesYXZ()), 0)
			local model, spot = item.model, item.spot
			task.spawn(function()
				local t0 = os.clock()
				while os.clock() - t0 < SNAP_TIME and model.Parent do
					local a = (os.clock() - t0) / SNAP_TIME
					model:PivotTo(fromUp:Lerp(spot, 1 - (1 - a) ^ 3))
					task.wait()
				end
				if model.Parent then
					model:PivotTo(spot)
					model:SetAttribute("Placed", true) -- clients play the snap bounce + dust (FurnitureFX)
				end
			end)
			Sfx.Play("FurniturePlaced", item.root)
		end
	end
end

-- R / ROTATE: turn a piece the player is dragging (or standing next to) by 90 degrees.
function InteractionService.Rotate(state, player, model)
	if typeof(model) ~= "Instance" then return end
	local now = os.clock()
	if lastRotate[player] and now - lastRotate[player] < ROTATE_GAP then return end
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not r then return end
	for _, item in ipairs(state.items) do
		if item.model == model and not item.placed and item.root.Parent then
			if (item.root.Position - r.Position).Magnitude > 16 then return end
			lastRotate[player] = now
			item.align.CFrame = CFrame.Angles(0, ROTATE_STEP, 0) * item.align.CFrame
			item.root.AssemblyAngularVelocity = Vector3.zero
			Sfx.Play("FurnitureBump", item.root)
			return true
		end
	end
end

function InteractionService.PlacedCount(state)
	local n = 0
	for _, i in ipairs(state.items) do
		if i.placed then n += 1 end
	end
	return n
end

function InteractionService.End(state)
	if state then table.clear(state.items) end
end

return InteractionService
