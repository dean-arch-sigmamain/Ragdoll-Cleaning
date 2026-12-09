-- DragonAnimator: drives the dragon bones for every dragon this client can see (own and other players').
-- Animation is procedural (DragonPoses) and runs locally, so it costs no network traffic.
-- Inputs: humanoid health, root velocity, and server-set attributes on the character:
--   Flying (bool), Breathing (bool), Action ("Roar"/"Takeoff"/"Land") + ActionAt (server time).
local RunService = game:GetService("RunService")
local Poses = require(game.ReplicatedStorage.Modules.DragonPoses)

local MAX_DIST = 600 -- dragons further from the camera than this are not animated
local rigs = {}

local function setup(char)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	local mesh = char:WaitForChild("DragonMesh", 10)
	local hum = char:WaitForChild("Humanoid", 10)
	if not (root and mesh and hum) then return end
	local rig = { root = root, hum = hum, bones = {}, t = 0, state = "Idle", stateTime = 0, lastHealth = hum.Health, hurtAt = -1 }
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") then b.Transform = CFrame.identity end
	end
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") then
			local rot = (root.CFrame:Inverse() * b.WorldCFrame).Rotation -- rest orientation in root space
			rig.bones[b.Name] = {
				bone = b, rot = rot, cur = CFrame.identity,
				x = rot:VectorToObjectSpace(Vector3.xAxis), y = rot:VectorToObjectSpace(Vector3.yAxis), z = rot:VectorToObjectSpace(Vector3.zAxis),
			}
		end
	end
	hum.HealthChanged:Connect(function(h)
		if h < rig.lastHealth and h > 0 then rig.hurtAt = os.clock() end
		rig.lastHealth = h
	end)
	rigs[char] = rig
end

local function stateOf(char, rig)
	local v = rig.root.AssemblyLinearVelocity
	local horiz = Vector3.new(v.X, 0, v.Z).Magnitude
	if rig.hum.Health <= 0 then return "Death", horiz, v end
	if char:GetAttribute("Flying") then return "Fly", horiz, v end
	if horiz > 28 then return "Run", horiz, v end
	if horiz > 2 then return "Walk", horiz, v end
	return "Idle", horiz, v
end

RunService.PreRender:Connect(function(dt)
	local camPos = workspace.CurrentCamera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	for char, rig in rigs do
		if not char.Parent then rigs[char] = nil; continue end
		if (rig.root.Position - camPos).Magnitude > MAX_DIST then continue end
		rig.t += dt
		local state, _, v = stateOf(char, rig)
		if state ~= rig.state then rig.state, rig.stateTime = state, 0 else rig.stateTime += dt end

		local action, at = char:GetAttribute("Action"), char:GetAttribute("ActionAt")
		local dur = action and Poses.Durations[action]
		local P = Poses.get(state, rig.t, {
			stateTime = rig.stateTime,
			turn = math.clamp(-rig.root.AssemblyAngularVelocity.Y / 2, -1, 1),
			glide = state == "Fly" and v.Y < -12,
			breathing = char:GetAttribute("Breathing"),
			action = dur and action or nil,
			actionU = dur and at and (now - at) / dur or nil,
			hurtU = (os.clock() - rig.hurtAt) / Poses.Durations.Hurt,
		})

		local alpha = 1 - math.exp(-dt * 12)
		for name, b in rig.bones do
			local q = P[name]
			local target = CFrame.identity
			if q then
				target = CFrame.fromAxisAngle(b.x, q.p or 0) * CFrame.fromAxisAngle(b.y, q.y or 0) * CFrame.fromAxisAngle(b.z, q.r or 0)
				if q.off then target = CFrame.new(b.rot:VectorToObjectSpace(q.off)) * target end
			end
			b.cur = b.cur:Lerp(target, alpha)
			b.bone.Transform = b.cur
		end
	end
end)

local function watch(player)
	player.CharacterAdded:Connect(setup)
	if player.Character then task.spawn(setup, player.Character) end
end
game.Players.PlayerAdded:Connect(watch)
for _, p in game.Players:GetPlayers() do watch(p) end
