-- Comical wobble on every R6 janitor: torso leans on acceleration and turns (springy, overshoots),
-- head and arms lag behind, an idle sway, and a "bonk" when running into something.
-- Purely visual: Motor6D.Transform offsets on top of the Animate script, never touching physics,
-- so movement stays exactly as controllable as before. Each client wobbles all characters itself
-- (Transform does not replicate), driven by replicated velocity, so both players see it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LOCAL_FP_SCALE = 0.35 -- own torso lean in first person moves the camera; keep it gentle
-- Phase 6: one knob for how unstable the janitor is (1 = Phase 5 feel). Visual only, never physics.
local WOBBLE = 1.8

local rigs = {} -- [character] = state

local function spring(s, target, k, c, dt)
	s.v += (k * (target - s.x) - c * s.v) * dt
	s.x += s.v * dt
	return s.x
end

local function newState(character)
	local torso = character:FindFirstChild("Torso")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (torso and root) then return end
	local function motor(parent, name)
		local m = parent:FindFirstChild(name)
		return m and m:IsA("Motor6D") and m or nil
	end
	return {
		root = root,
		hum = character:FindFirstChildOfClass("Humanoid"),
		joints = {
			RootJoint = motor(root, "RootJoint") or motor(root, "Root Hip"),
			Neck = motor(torso, "Neck"),
			RS = motor(torso, "Right Shoulder"),
			LS = motor(torso, "Left Shoulder"),
			RH = motor(torso, "Right Hip"),
			LH = motor(torso, "Left Hip"),
		},
		last = {}, -- [motor] = { base, written }
		pitch = { x = 0, v = 0 }, roll = { x = 0, v = 0 },
		head = { x = 0, v = 0 }, arms = { x = 0, v = 0 },
		prevVel = Vector3.zero, prevYaw = nil, prevSpeed = 0,
		phase = math.random() * 10,
		bumpCooldown = 0,
		wasRagdolled = false, recoverT = nil, floorT = 0,
	}
end

-- Apply offset on top of whatever the Animator wrote this frame; if nothing animated the joint,
-- reuse the base we saw last time so offsets never accumulate.
local function apply(st, m, offset)
	if not m then return end
	local rec = st.last[m]
	local base = m.Transform
	if rec and base == rec.written then base = rec.base end
	local written = base * offset
	m.Transform = written
	st.last[m] = { base = base, written = written }
end

local Sfx = require(game:GetService("ReplicatedStorage").Shared.Sfx)
local function bonk(root)
	Sfx.Play("FurnitureBump", root)
end

-- EMOTES ---------------------------------------------------------------------------------------------
-- The server sets Emote + EmoteAt on the character (CosmeticsService); every client poses the joints
-- from those, so all players see the same emote. Procedural: no animation assets needed.
local Emotes = require(game:GetService("ReplicatedStorage").Shared.MonetizationConfig)
local ang = CFrame.Angles
local POSES = {
	-- R6 frames: RootJoint X right / Y forward / Z up; shoulders: Z swings the arm forward and up
	-- (left side mirrored), negative X lifts it out sideways.
	Wave = function(t)
		return { RS = ang(0.35 * math.sin(t * 10), 0, 2.9), Neck = ang(0, 0.15, 0) }
	end,
	MopTwirl = function(t, p)
		local spin = (p * p * (3 - 2 * p)) * math.pi * 4 -- two eased turns, ends facing forward
		return { RootJoint = ang(0, 0, spin), RS = ang(-1.3, 0, 0.3), LS = ang(-1.3, 0, -0.3) }
	end,
	NoodleDance = function(t)
		local s = math.sin(t * 8)
		return {
			RootJoint = ang(0, 0.3 * s, 0), Neck = ang(0.2 * math.sin(t * 16), 0, -0.3 * s),
			RS = ang(-0.9 + 0.6 * math.sin(t * 8 + 1), 0, 0.9 * s), LS = ang(-0.9 + 0.6 * math.sin(t * 8 + 2), 0, 0.9 * s),
			RH = ang(0, 0, 0.35 * s), LH = ang(0, 0, 0.35 * s),
		}
	end,
	VictoryFlex = function(t)
		local pump = math.abs(math.sin(t * 6)) * 0.35
		return { RootJoint = ang(-0.12, 0, 0), Neck = ang(-0.25, 0, 0), RS = ang(-(2.1 + pump), 0, 0.2), LS = ang(-(2.1 + pump), 0, -0.2) }
	end,
}
local function emotePose(character)
	local key = character:GetAttribute("Emote")
	local e = key and Emotes.Emote(key)
	if not (e and POSES[key]) then return end
	local t = workspace:GetServerTimeNow() - (character:GetAttribute("EmoteAt") or 0)
	if t < 0 or t > e.Seconds then return end
	local pose = POSES[key](t, t / e.Seconds)
	-- blend in and out so it never snaps
	local w = math.clamp(math.min(t / 0.2, (e.Seconds - t) / 0.25), 0, 1)
	if key ~= "MopTwirl" then
		for k, cf in pairs(pose) do pose[k] = CFrame.identity:Lerp(cf, w) end
	end
	return pose
end

local floorP = RaycastParams.new()
floorP.FilterType = Enum.RaycastFilterType.Exclude
local function floorParams(character)
	floorP.FilterDescendantsInstances = { character }
	return floorP
end

local function step(character, st, dt, t)
	if character:GetAttribute("Ragdolled") then st.wasRagdolled = true return end
	if not st.hum or st.hum.Health <= 0 then return end
	if st.wasRagdolled then -- just got back up: dizzy stagger for a moment
		st.wasRagdolled = false
		st.recoverT = 0
		st.roll.v += (math.random() < 0.5 and -1 or 1) * 7
		st.pitch.v += 6
		st.head.v -= 8
		st.arms.v += 10
	end
	local pose = emotePose(character)
	if pose then
		for name, m in pairs(st.joints) do apply(st, m, pose[name] or CFrame.identity) end
		return
	end
	local root = st.root
	local cf = root.CFrame
	local vel = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local speed = vel.Magnitude
	local accel = (vel - st.prevVel) / dt
	st.prevVel = vel
	local localAcc = cf:VectorToObjectSpace(accel)
	local _, yaw = cf:ToEulerAnglesYXZ()
	local yawRate = 0
	if st.prevYaw then
		yawRate = (yaw - st.prevYaw + math.pi) % (2 * math.pi) - math.pi
		yawRate /= dt
	end
	st.prevYaw = yaw

	-- bump: was running, intends to keep going, but speed collapsed (hit furniture or a wall)
	st.bumpCooldown -= dt
	local moving = st.hum.MoveDirection.Magnitude > 0.5
	if st.bumpCooldown <= 0 and moving and st.prevSpeed > 12 and speed < st.prevSpeed * 0.35 then
		st.pitch.v -= 9 * WOBBLE -- snap the torso backwards
		st.head.v += 10 * WOBBLE
		st.arms.v += 14 * WOBBLE
		st.bumpCooldown = 0.6
		bonk(root)
	end
	st.prevSpeed = speed

	local speedK = math.clamp(speed / 16, 0, 1)
	local fastK = math.clamp((speed - 16) / 10, 0, 1) -- extra flail above walk speed
	-- standing on furniture (a wobbly bed or chair): sway more, eased in and out
	st.floorT = (st.floorT or 0) + dt
	if st.floorT > 0.25 then
		st.floorT = 0
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -4, 0), floorParams(character))
		local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
		st.onFurniture = m ~= nil and m:GetAttribute("Category") ~= nil
	end
	st.furnK = (st.furnK or 0) + ((st.onFurniture and 1 or 0) - (st.furnK or 0)) * math.min(1, dt * 3)
	-- dizzy stagger for ~1.6 s after getting up from a ragdoll or slip
	local dizzy = 0
	if st.recoverT then
		st.recoverT += dt
		dizzy = math.max(0, 1 - st.recoverT / 1.6)
		if dizzy <= 0 then st.recoverT = nil end
	end
	local idle = (1 - speedK) * (1 + st.furnK * 1.5)
	-- targets (radians): lean back when speeding up, forward when braking; lean out of sharp turns
	local pitchT = math.clamp(-localAcc.Z * 0.012 * WOBBLE, -0.45, 0.45)
		+ math.sin(t * 1.7 + st.phase) * 0.03 * WOBBLE * idle
		+ math.sin(t * 13 + st.phase) * 0.04 * fastK * WOBBLE -- running bounce
		+ math.sin(t * 4.3) * 0.12 * dizzy
	local rollT = math.clamp(-yawRate * speedK * 0.12 * WOBBLE, -0.5, 0.5)
		+ math.sin(t * 9 + st.phase) * 0.07 * WOBBLE * speedK -- waddle
		+ math.sin(t * 2.1 + st.phase) * 0.04 * WOBBLE * idle -- idle sway
		+ math.sin(t * 3.1 + st.phase) * 0.16 * dizzy
	-- underdamped springs so it overshoots and wobbles back
	local pitch = spring(st.pitch, pitchT, 90, 7, dt)
	local roll = spring(st.roll, rollT, 70, 6, dt)
	local head = spring(st.head, -pitch * 0.8 + math.sin(t * 3.1 + st.phase) * 0.05 * WOBBLE, 120, 6, dt)
	local arms = spring(st.arms, math.abs(roll) * 1.5 + (speedK * 0.15 + fastK * 0.25 + dizzy * 0.4) * WOBBLE + math.abs(yawRate) * 0.04, 60, 5, dt)

	local scale = 1
	if character == Players.LocalPlayer.Character and Players.LocalPlayer.CameraMode == Enum.CameraMode.LockFirstPerson then
		-- "First-Person Wobble / Camera Shake" Off: your own body stays still so the view does too
		scale = Players.LocalPlayer:GetAttribute("CameraShake") == "Off" and 0 or LOCAL_FP_SCALE
	end
	-- throw: the server bumps ThrowCount, every client swings the right arm forward
	local tc = character:GetAttribute("ThrowCount") or 0
	if tc ~= st.throwCount then
		if st.throwCount then st.throwT = 0 end
		st.throwCount = tc
	end
	local swing = 0
	if st.throwT then
		st.throwT += dt
		swing = math.sin(math.clamp(st.throwT / 0.35, 0, 1) * math.pi) * 1.8
		if st.throwT > 0.35 then st.throwT = nil end
	end
	-- mopping: the server flags the Mop tool, every client sweeps the arm and twists the torso
	local mop = character:FindFirstChild("Mop")
	st.mopK = (st.mopK or 0) + (((mop and mop:GetAttribute("Mopping")) and 1 or 0) - (st.mopK or 0)) * math.min(1, dt * 8)
	local sweep = math.sin(t * 7) * st.mopK
	swing += st.mopK * 0.7 + sweep * 0.35
	local j = st.joints
	-- R6 RootJoint frame: X right, Y forward, Z up (Motor6D C0 is rotated -90 about X)
	apply(st, j.RootJoint, CFrame.Angles((pitch + st.mopK * 0.12) * scale, roll * scale, sweep * 0.3 * scale))
	apply(st, j.Neck, CFrame.Angles(head * scale, 0, -roll * 0.6 * scale))
	-- shoulder X axis points along the body (mirrored per side), so the same sign flops both arms
	-- out sideways; a little Z adds a lagging swing
	apply(st, j.RS, CFrame.Angles(-arms * 0.6, 0, roll * 0.3 + swing))
	apply(st, j.LS, CFrame.Angles(-arms * 0.6, 0, roll * 0.3))
end

local function track(character)
	task.defer(function()
		character:WaitForChild("HumanoidRootPart", 5)
		character:WaitForChild("Torso", 5)
		if character.Parent then rigs[character] = newState(character) end
	end)
end

local function hookPlayer(p)
	p.CharacterAdded:Connect(track)
	if p.Character then track(p.Character) end
end
Players.PlayerAdded:Connect(hookPlayer)
for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end

RunService.PreSimulation:Connect(function(dt)
	if dt <= 0 then return end
	dt = math.min(dt, 1 / 20)
	local t = os.clock()
	for character, st in pairs(rigs) do
		if not character.Parent then
			rigs[character] = nil
		elseif st then
			step(character, st, dt, t)
		end
	end
end)

-- FIRST-PERSON CAMERA SHAKE ------------------------------------------------------------------------
-- A small rotation offset on the camera, driven by the local wobble springs (walking, furniture bumps)
-- and by the tumbling body while ragdolled or slipping. It is taken off again before the camera scripts
-- run each frame and put back after them, so it never accumulates into the real view direction.
local SettingsConfig = require(game:GetService("ReplicatedStorage").Shared.SettingsConfig)
local MAX_TILT = 0.13 -- radians (about 7.5 degrees), even on High
local smooth = CFrame.identity -- low-passed offset, so the view eases back to level when wobble ends
local applied, written -- offset added last frame, and the camera CFrame we wrote with it
local tumble = 0

RunService:BindToRenderStep("FPShakeRemove", Enum.RenderPriority.Camera.Value - 1, function()
	local cam = workspace.CurrentCamera
	-- only undo if nothing else moved the camera since (e.g. the ragdoll camera recovery)
	if applied and cam.CFrame == written then cam.CFrame = written * applied:Inverse() end
	applied, written = nil, nil
end)

RunService:BindToRenderStep("FPShakeApply", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local lp = Players.LocalPlayer
	local char = lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local amount = SettingsConfig.ShakeAmount[lp:GetAttribute("CameraShake")] or 1
	if amount == 0 or not root or lp.CameraMode ~= Enum.CameraMode.LockFirstPerson then
		tumble = 0
		smooth = CFrame.identity
		return
	end
	local t = os.clock()
	local ragdolled = char:GetAttribute("Ragdolled")
	local speedK = math.clamp((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude / 16, 0, 1)
	local tumbleT = ragdolled and math.clamp(root.AssemblyAngularVelocity.Magnitude / 10, 0.3, 1) or 0
	tumble += (tumbleT - tumble) * math.min(1, dt * 6)

	local pitch, roll = 0, 0
	local st = rigs[char]
	if st and not ragdolled then -- torso lean, overshoot and the bump kick from the wobble springs
		pitch = st.pitch.x * 0.2 + st.head.x * 0.05
		roll = st.roll.x * 0.22
	end
	pitch += math.sin(t * 11) * 0.012 * speedK -- walking bob
	roll += math.sin(t * 5.5) * 0.016 * speedK
	pitch += math.noise(t * 7, 1.3) * 0.05 * tumble -- slip / ragdoll tumble
	roll += math.noise(t * 7, 7.9) * 0.06 * tumble

	local target = CFrame.Angles(math.clamp(pitch * amount, -MAX_TILT, MAX_TILT), 0, math.clamp(roll * amount, -MAX_TILT, MAX_TILT))
	smooth = smooth:Lerp(target, math.min(1, dt * 14))
	local off = smooth
	local cam = workspace.CurrentCamera
	cam.CFrame = cam.CFrame * off
	applied, written = off, cam.CFrame
end)
