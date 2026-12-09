-- Server-owned ragdoll state for the R6 janitor rig.
-- The server swaps Motor6Ds for BallSocketConstraints; the owning client switches its
-- Humanoid into the Physics state when the "Ragdolled" attribute flips (Client.client.lua).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sfx = require(ReplicatedStorage.Shared.Sfx)
local Hits = require(ReplicatedStorage.Shared.GameplayConfig).Hits

local RagdollService = {}

local JOINTS = {
	Neck = { limits = 45, twist = 40 },
	["Left Shoulder"] = { limits = 90, twist = 60 },
	["Right Shoulder"] = { limits = 90, twist = 60 },
	["Left Hip"] = { limits = 60, twist = 30 },
	["Right Hip"] = { limits = 60, twist = 30 },
}
local AUTO_RECOVER = 3.5
local COOLDOWN = 1

local lastToggle = {}
local lastOof = {}
local onRagdoll -- callback(player) for stats/missions
local flingRemote -- RemoteEvent: the owning client applies the push (it simulates its own body)

function RagdollService.SetFlingRemote(r)
	flingRemote = r
end

function RagdollService.OnRagdoll(cb)
	onRagdoll = cb
end

-- Built once per character: constraints exist but are disabled until ragdoll.
function RagdollService.Setup(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	local torso = character:WaitForChild("Torso")
	for name, lim in pairs(JOINTS) do
		local motor = torso:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") then
			local a0 = Instance.new("Attachment")
			a0.Name = name .. "_RA0"
			a0.CFrame = motor.C0
			a0.Parent = motor.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = name .. "_RA1"
			a1.CFrame = motor.C1
			a1.Parent = motor.Part1
			local bs = Instance.new("BallSocketConstraint")
			bs.Name = name .. "_Ragdoll"
			bs.Attachment0, bs.Attachment1 = a0, a1
			bs.LimitsEnabled = true
			bs.UpperAngle = lim.limits
			bs.TwistLimitsEnabled = true
			bs.TwistLowerAngle, bs.TwistUpperAngle = -lim.twist, lim.twist
			bs.Enabled = false
			bs.Parent = motor.Part1
			-- Limbs don't collide while animated; this collider gives them a body when floppy.
			local col = Instance.new("Part")
			col.Name = "RagdollCollider"
			col.Size = motor.Part1.Size * 0.8
			col.Transparency = 1
			col.Massless = true
			col.CanCollide = false
			col.CanQuery = false
			col.CFrame = motor.Part1.CFrame
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = col, motor.Part1
			w.Parent = col
			col.Parent = motor.Part1
		end
	end
	character:SetAttribute("Ragdolled", false)
end

local function setRagdoll(character, on)
	local torso = character:FindFirstChild("Torso")
	if not torso then return end
	for name in pairs(JOINTS) do
		local motor = torso:FindFirstChild(name)
		local limb = motor and motor.Part1
		if limb then
			motor.Enabled = not on
			local bs = limb:FindFirstChild(name .. "_Ragdoll")
			if bs then bs.Enabled = on end
			local col = limb:FindFirstChild("RagdollCollider")
			if col then col.CanCollide = on end
		end
	end
	character:SetAttribute("Ragdolled", on)
end

function RagdollService.IsRagdolled(character)
	return character and character:GetAttribute("Ragdolled") == true
end

-- reason: "slip" | "furniture" | "trash" | "fall" | "manual" (the player pressed R: no OOF)
-- push: optional velocity (studs/s), computed and capped by the server
function RagdollService.Ragdoll(player, duration, reason, push)
	local character = player.Character
	if not character or RagdollService.IsRagdolled(character) then return end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	setRagdoll(character, true)
	if onRagdoll then onRagdoll(player) end
	local head = character:FindFirstChild("Head")
	if reason ~= "manual" and reason ~= "dive" and head and os.clock() - (lastOof[player] or 0) >= Hits.OofGap then
		lastOof[player] = os.clock()
		Sfx.Play("Oof", head)
	end
	if push and flingRemote then
		if push.Magnitude > 60 then push = push.Unit * 60 end
		flingRemote:FireClient(player, push)
	end
	local token = {}
	character:SetAttribute("RagdollToken", tostring(token))
	task.delay(duration or AUTO_RECOVER, function()
		if character.Parent and character:GetAttribute("RagdollToken") == tostring(token) then
			RagdollService.Recover(player)
		end
	end)
end

function RagdollService.Recover(player)
	local character = player.Character
	if not RagdollService.IsRagdolled(character) then return end
	setRagdoll(character, false)
	-- Stand back up where the body landed so nobody stays stuck lying in geometry.
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		local pos = root.Position
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
		character:PivotTo(CFrame.lookAt(pos + Vector3.new(0, 2.5, 0), pos + Vector3.new(0, 2.5, 0) + look.Unit))
	end
end

-- Toggle requested by the player (R key / button / gamepad), rate-limited.
-- Belly dive: a short forward launch into a ragdoll. Slides across puddles clean them (CleaningService).
local DIVE = { Cooldown = 2.5, Forward = 30, Up = 11, Time = 1.3 }
local lastDive = {}
function RagdollService.Dive(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	if not root or not hum or RagdollService.IsRagdolled(character) or now - (lastDive[player] or -99) < DIVE.Cooldown then return end
	if hum.FloorMaterial == Enum.Material.Air then return end -- no mid-air chains
	lastDive[player] = now
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then return end
	Sfx.Play("Dive", root)
	RagdollService.Ragdoll(player, DIVE.Time, "dive", look.Unit * DIVE.Forward + Vector3.new(0, DIVE.Up, 0))
end

function RagdollService.Toggle(player)
	local now = os.clock()
	if lastToggle[player] and now - lastToggle[player] < COOLDOWN then return end
	lastToggle[player] = now
	if RagdollService.IsRagdolled(player.Character) then
		RagdollService.Recover(player)
	else
		RagdollService.Ragdoll(player, nil, "manual")
	end
end

-- Long falls flop the janitor on landing.
function RagdollService.WatchFalls(player, character)
	local hum = character:WaitForChild("Humanoid")
	local fallStart
	hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Freefall then
			fallStart = os.clock()
		elseif new == Enum.HumanoidStateType.Landed and fallStart then
			if os.clock() - fallStart > Hits.FallTime then
				RagdollService.Ragdoll(player, Hits.FallRagdoll, "fall")
			end
			fallStart = nil
		end
	end)
end

Players.PlayerRemoving:Connect(function(p)
	lastToggle[p] = nil
	lastOof[p] = nil
end)

return RagdollService
