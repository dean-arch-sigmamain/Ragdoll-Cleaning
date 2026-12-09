-- Furniture: knocked out of place at shift start, dragged back with DragDetectors (server-run),
-- snapped and counted when close to its ghost outline. Heavy pieces get stronger with a helper nearby.
local Players = game:GetService("Players")

local InteractionService = {}

local SNAP_DIST = 3
local STRENGTH = { Light = 3, Medium = 1.1, Heavy = 0.55 } -- x weight, solo
local HIT_SPEED = 20 -- furniture faster than this flattens janitors

local items = {} -- { model, root, spot, ghost, drag, category, placed }
local onPlaced, ragdoll

function InteractionService.SetHooks(placedCb, ragdollFn)
	onPlaced, ragdoll = placedCb, ragdollFn
end

local function makeGhost(model)
	local ghost = model:Clone()
	for _, d in ipairs(ghost:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Transparency = 0.8
			d.Color = Color3.fromRGB(61, 190, 106)
			d.Material = Enum.Material.ForceField
		elseif not d:IsA("Model") then
			d:Destroy()
		end
	end
	ghost.Name = model.Name .. "_Spot"
	return ghost
end

-- floor: BasePart that bounds where furniture may be shoved to.
function InteractionService.Begin(furnitureFolder, floor, rng)
	table.clear(items)
	for _, model in ipairs(furnitureFolder:GetChildren()) do
		if not (model:IsA("Model") and model.PrimaryPart and model:GetAttribute("Objective")) then continue end
		local root = model.PrimaryPart
		local spot = model:GetPivot()
		local ghost = makeGhost(model)
		ghost.Parent = furnitureFolder.Parent
		-- shove it somewhere else on the floor
		local half = floor.Size / 2 - Vector3.new(4, 0, 4)
		local offset
		for _ = 1, 10 do
			local p = floor.CFrame:PointToWorldSpace(Vector3.new(rng:NextNumber(-half.X, half.X), 0, rng:NextNumber(-half.Z, half.Z)))
			offset = Vector3.new(p.X, spot.Position.Y, p.Z) - spot.Position
			if offset.Magnitude > 8 then break end
		end
		model:PivotTo(CFrame.new(offset) * spot * CFrame.Angles(0, math.rad(rng:NextNumber(-50, 50)), 0))
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.25, 0.1, 1, 1)
			end
		end
		local category = model:GetAttribute("Category") or "Medium"
		local drag = Instance.new("DragDetector")
		drag.DragStyle = Enum.DragDetectorDragStyle.TranslatePlane
		drag.Axis = Vector3.new(0, 1, 0) -- slide along the floor
		drag.ResponseStyle = Enum.DragDetectorResponseStyle.Physical
		drag.ApplyAtCenterOfMass = true
		drag.MaxActivationDistance = 14
		drag.Responsiveness = 12
		drag.ActivatedCursorIcon = ""
		drag.Parent = root
		local item = { model = model, root = root, spot = spot, ghost = ghost, drag = drag, category = category, placed = false }
		table.insert(items, item)
		root.Touched:Connect(function(hit)
			if item.placed or root.AssemblyLinearVelocity.Magnitude < HIT_SPEED then return end
			local p = Players:GetPlayerFromCharacter(hit.Parent)
			if p then ragdoll(p, 2.5) end
		end)
	end
	return #items
end

function InteractionService.Step()
	for _, item in ipairs(items) do
		if item.placed or not item.root.Parent then continue end
		local pos = item.root.Position
		-- teamwork: every extra janitor nearby adds the base strength again
		local near = 0
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - pos).Magnitude < 12 then near += 1 end
		end
		local weight = item.root.AssemblyMass * workspace.Gravity
		item.drag.MaxForce = weight * STRENGTH[item.category] * math.max(1, near)
		-- never let a dragged piece rocket off
		local v = item.root.AssemblyLinearVelocity
		if v.Magnitude > 40 then item.root.AssemblyLinearVelocity = v.Unit * 40 end
		if pos.Y < item.spot.Position.Y - 30 then item.model:PivotTo(item.spot + Vector3.new(6, 2, 0)) end
		local flat = (pos - item.spot.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude <= SNAP_DIST then
			item.placed = true
			item.drag:Destroy()
			item.model:PivotTo(item.spot)
			for _, d in ipairs(item.model:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored = true end
			end
			item.ghost:Destroy()
			local s = Instance.new("Sound")
			s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
			s.Parent = item.root
			s:Play()
			onPlaced()
		end
	end
end

function InteractionService.PlacedCount()
	local n = 0
	for _, i in ipairs(items) do
		if i.placed then n += 1 end
	end
	return n
end

function InteractionService.End()
	table.clear(items)
end

return InteractionService
