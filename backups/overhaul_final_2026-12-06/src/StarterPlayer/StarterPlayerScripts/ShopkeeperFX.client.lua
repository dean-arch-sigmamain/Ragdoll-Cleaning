-- Lobby shopkeeper: breathes, glances at you, and waves when you walk up to the counter.
-- Local-only Motor6D.Transform offsets (like an animation), so nothing replicates or collides.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local keeper = workspace:WaitForChild("Lobby"):WaitForChild("Shopkeeper", 30)
if not keeper then return end
local torso = keeper:WaitForChild("Torso")
local root = keeper:WaitForChild("HumanoidRootPart")
local neck, rShoulder, rootJoint = torso:WaitForChild("Neck"), torso:WaitForChild("Right Shoulder"), root:WaitForChild("RootJoint")
local lShoulder = torso:WaitForChild("Left Shoulder")

local GREET_RANGE = 16
local t, waveT, near, yaw = 0, 99, false, 0

RunService.RenderStepped:Connect(function(dt)
	t += dt
	local char = player.Character
	local me = char and char:FindFirstChild("HumanoidRootPart")
	-- glance toward the local player when they are around, else idle look-around
	local want = math.sin(t * 0.4) * 0.35
	local dist = math.huge
	if me then
		local rel = root.CFrame:PointToObjectSpace(me.Position)
		dist = rel.Magnitude
		if dist < 40 and rel.Z < 0 then want = math.clamp(math.atan2(-rel.X, -rel.Z), -0.7, 0.7) end
	end
	yaw += (want - yaw) * math.min(1, dt * 3)
	-- one wave per approach
	if dist < GREET_RANGE and not near then waveT = 0 end
	near = dist < GREET_RANGE
	waveT += dt
	local breathe = math.sin(t * 1.8)
	-- R6: Neck turns around its Y axis in C0 space (the rig is rotated), RootJoint bobs the body
	neck.Transform = CFrame.Angles(0, 0, yaw) * CFrame.Angles(math.sin(t * 0.9) * 0.05, 0, 0)
	rootJoint.Transform = CFrame.new(0, 0, breathe * 0.04) * CFrame.Angles(0, 0, math.sin(t * 0.6) * 0.04)
	lShoulder.Transform = CFrame.Angles(breathe * 0.04, 0, 0)
	if waveT < 1.6 then
		local up = math.sin(math.min(1, waveT / 0.25) * math.pi / 2) * math.min(1, (1.6 - waveT) / 0.25)
		rShoulder.Transform = CFrame.Angles(0, 0, up * 2.6) * CFrame.Angles(math.sin(waveT * 14) * 0.35 * up, 0, 0)
	else
		rShoulder.Transform = CFrame.Angles(-breathe * 0.04, 0, 0)
	end
end)
