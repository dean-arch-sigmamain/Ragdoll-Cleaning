-- First-person viewmodel: the janitor's own cartoon arms and the tool in hand, drawn in front of the
-- camera during a shift. Purely visual and local: the real tool still does the work on the server.
-- Moves with walking (bob), turning (lag sway), mopping (scrub circles), throwing (punch) and
-- tool swaps (drop and rise). Hidden while ragdolled (the camera is third person then) and in the lobby.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local cam = workspace.CurrentCamera

local GLOVE = Color3.fromRGB(77, 176, 255) -- rubber gloves, the UI's primary blue
local TOOL_SCALE = { Mop = 1, TrashBag = 0.42 }

local rig = Instance.new("Model")
rig.Name = "Viewmodel"
local function part(name, size, color, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = rig
	return p
end
local arms = {}
for _, side in ipairs({ "R", "L" }) do
	arms[side] = {
		arm = part(side .. "Arm", Vector3.new(0.22, 0.22, 2), Color3.fromRGB(245, 205, 48)),
		cuff = part(side .. "Cuff", Vector3.new(0.27, 0.27, 0.18), Color3.fromRGB(13, 105, 172)),
		-- rubber glove: the same square shape as the arm, a touch wider, over its last stretch
		wrist = part(side .. "Glove", Vector3.new(0.25, 0.25, 0.4), GLOVE),
	}
end

local held = { tool = nil, parts = {} } -- clones of the equipped tool's parts, in Handle space
local function clearHeld()
	for _, p in ipairs(held.parts) do p.part:Destroy() end
	held = { tool = nil, parts = {} }
end
local function cloneTool(tool)
	clearHeld()
	held.tool = tool
	local handle = tool:FindFirstChild("Handle")
	if not handle then return end
	local s = TOOL_SCALE[tool.Name] or 0.8
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") then
			local c = d:Clone()
			c:ClearAllChildren()
			c.Size = d.Size * s
			c.Anchored, c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = true, false, false, false, false
			c.LocalTransparencyModifier = 0
			c.Parent = rig
			local rel = handle.CFrame:ToObjectSpace(d.CFrame)
			table.insert(held.parts, { part = c, rel = rel.Rotation + rel.Position * s })
		end
	end
	held.grip = tool.Grip.Position * s
	-- the stick points from the grip toward the heaviest end (mop head / bag bottom)
	local far
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") and d ~= handle and (not far or d.Size.Magnitude > far.Size.Magnitude) then far = d end
	end
	local a = far and handle.CFrame:PointToObjectSpace(far.Position) or Vector3.new(0, -1, 0)
	held.axis = a.Magnitude > 0.01 and a.Unit or Vector3.new(0, -1, 0)
end

-- place an arm as a stick from shoulder to hand, with the glove pulled over its end
local function placeArm(a, shoulder, hand)
	local mid = (shoulder + hand) / 2
	local len = (hand - shoulder).Magnitude
	local up = cam.CFrame.UpVector
	local cf = CFrame.lookAt(mid, hand, up)
	a.arm.Size = Vector3.new(0.22, 0.22, math.max(0.22, len))
	a.arm.CFrame = cf
	a.cuff.CFrame = CFrame.lookAt(shoulder:Lerp(hand, 0.08), hand, up)
	local h = CFrame.lookAt(hand, hand + cf.LookVector, up) -- hand frame: -Z along the forearm
	a.wrist.CFrame = h * CFrame.new(0, 0, 0.2) -- ends flush with the hand
end

local function setArmVisible(a, on)
	for _, p in pairs(a) do
		if typeof(p) == "Instance" then p.Transparency = on and 0 or 1 end
	end
end

-- springy state
local t, mopK, throwT, equipT, lastLook = 0, 0, 1, 1, nil
local sway = Vector2.zero
local lastThrowCount, lastLoad = 0, 0
local dipT = 1

local function activeCharacter()
	local char = player.Character
	if not char or player.CameraMode ~= Enum.CameraMode.LockFirstPerson then return end
	if char:GetAttribute("Ragdolled") then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	if (cam.CFrame.Position - (char:FindFirstChild("Head") or char.PrimaryPart).Position).Magnitude > 2 then return end -- zoomed out
	return char
end

RunService:BindToRenderStep("JanitorViewmodel", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local char = activeCharacter()
	if not char then
		rig.Parent = nil
		return
	end
	rig.Parent = cam
	t += dt
	local tool = char:FindFirstChildOfClass("Tool")
	if tool ~= held.tool then
		if tool then cloneTool(tool) else clearHeld() end
		equipT = 0
	end
	-- hide the real tool so it isn't drawn twice
	if tool then
		for _, d in ipairs(tool:GetDescendants()) do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
		end
	end

	-- inputs to the motion
	local root = char:FindFirstChild("HumanoidRootPart")
	local speed = root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude or 0
	local walkK = math.clamp(speed / 16, 0, 1.4)
	local look = cam.CFrame.LookVector
	if lastLook then
		local yaw = math.atan2(look.X, look.Z) - math.atan2(lastLook.X, lastLook.Z)
		yaw = (yaw + math.pi) % (2 * math.pi) - math.pi
		local pitch = math.asin(math.clamp(look.Y, -1, 1)) - math.asin(math.clamp(lastLook.Y, -1, 1))
		sway = sway:Lerp(Vector2.new(math.clamp(yaw * 6, -0.5, 0.5), math.clamp(pitch * 6, -0.4, 0.4)), math.min(1, dt * 10))
	end
	lastLook = look
	sway = sway:Lerp(Vector2.zero, math.min(1, dt * 6))
	mopK += ((tool and tool.Name == "Mop" and tool:GetAttribute("Mopping") and 1 or 0) - mopK) * math.min(1, dt * 10)
	local tc = char:GetAttribute("ThrowCount") or 0
	if tc ~= lastThrowCount then lastThrowCount, throwT = tc, 0 end
	local load = tool and tool:GetAttribute("Load") or 0
	if load > lastLoad then dipT = 0 end
	lastLoad = load
	throwT = math.min(1, throwT + dt / 0.35)
	equipT = math.min(1, equipT + dt / 0.25)
	dipT = math.min(1, dipT + dt / 0.3)

	-- shared offsets (camera space)
	local bob = Vector3.new(math.sin(t * 9) * 0.05, -math.abs(math.cos(t * 9)) * 0.07, 0) * walkK
	local idle = Vector3.new(math.sin(t * 1.3) * 0.02, math.sin(t * 2.1) * 0.025, 0)
	local swayV = Vector3.new(-sway.X * 0.6, -sway.Y * 0.6, 0)
	local rise = Vector3.new(0, -1.4 * (1 - equipT) ^ 2, 0)
	local dip = Vector3.new(0, -0.35 * math.sin(math.pi * dipT), 0)
	local base = bob + idle + swayV + rise + dip
	local C = cam.CFrame
	local function at(v) return C:PointToWorldSpace(v + base) end

	-- shoulders sit below the bottom edge of the screen, in front of the near plane
	local rShoulder, lShoulder = at(Vector3.new(1.0, -1.45, -0.9)), at(Vector3.new(-0.8, -1.45, -0.9))
	local name = tool and tool.Name
	if name == "Mop" then
		-- stick runs from the bottom-right corner to the floor ahead (above the HUD); mopping scrubs it in loops
		local sx, sz = math.sin(t * 9) * 0.9 * mopK, math.cos(t * 9) * 0.45 * mopK
		local rHand = at(Vector3.new(1.0 + sx * 0.2, -0.9, -1.4 + sz * 0.2))
		local floorPt = at(Vector3.new(0.3 + sx, -2.0, -6.5 - 0.4 * mopK + sz))
		local d = (floorPt - rHand).Unit
		local lHand = rHand + d * 1.3
		placeArm(arms.R, rShoulder, rHand)
		placeArm(arms.L, lShoulder, lHand)
		setArmVisible(arms.R, true)
		setArmVisible(arms.L, true)
		if held.axis then
			local R = CFrame.lookAt(rHand, rHand + d, C.UpVector) * CFrame.fromRotationBetweenVectors(held.axis, Vector3.new(0, 0, -1))
			local hcf = R * CFrame.new(-held.grip)
			for _, p in ipairs(held.parts) do p.part.CFrame = hcf * p.rel end
		end
	elseif name == "TrashBag" then
		-- bag dangling from the left hand, right hand ready to stuff trash in
		local swing = math.sin(t * 9) * 0.12 * walkK
		local lHand = at(Vector3.new(-1.0, -0.55, -1.8)) -- bag hangs left of the toolbar
		local rHand = at(Vector3.new(0.75, -0.95 + 0.25 * math.sin(math.pi * dipT), -1.7 - 0.4 * math.sin(math.pi * dipT)))
		placeArm(arms.L, lShoulder, lHand)
		placeArm(arms.R, rShoulder, rHand)
		setArmVisible(arms.L, true)
		setArmVisible(arms.R, true)
		local hcf = CFrame.new(lHand) * (C.Rotation * CFrame.Angles(swing, 0, swing * 0.6)) * CFrame.new(0, -0.35, 0) * CFrame.new(-held.grip * Vector3.new(1, 0, 1))
		for _, p in ipairs(held.parts) do p.part.CFrame = hcf * p.rel end
	else
		-- empty hands: open gloves, reaching for whatever is carried, punching on a throw
		local carrying = char:GetAttribute("Carrying") == true
		local punch = (1 - throwT) * math.sin(math.pi * math.min(1, throwT * 1.6))
		local reach = carrying and 0.6 or 0
		local rHand = at(Vector3.new(1.0 - 0.4 * reach, -0.8 + 0.15 * reach + 0.15 * punch, -1.7 - 0.4 * reach - 1.1 * punch))
		local lHand = at(Vector3.new(-1.0 + 0.4 * reach, -0.8 + 0.15 * reach, -1.7 - 0.4 * reach))
		placeArm(arms.R, rShoulder, rHand)
		placeArm(arms.L, lShoulder, lHand)
		setArmVisible(arms.R, true)
		setArmVisible(arms.L, carrying)
	end
end)

player.CharacterRemoving:Connect(clearHeld)
