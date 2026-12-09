-- Emberwing Phase 1 builder: folders, lighting, spawns, camera settings and the temporary dragon.
-- Run in Studio Edit via execute_luau. Safe to re-run: it replaces what it made.
local RS, SSS, SP, SS, L = game.ReplicatedStorage, game.ServerScriptService, game.StarterPlayer, game.ServerStorage, game.Lighting

local function folder(parent, name)
	local f = parent:FindFirstChild(name) or Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end
for _, n in { "Remotes", "Modules", "SharedAssets", "Effects" } do folder(RS, n) end
for _, n in { "Map", "NPCs", "DestructibleBuildings" } do folder(workspace, n) end

-- World settings
workspace.StreamingEnabled = true
workspace.StreamingTargetRadius = 1024
workspace.StreamingMinRadius = 256
-- Lighting.Technology can't be set from a plugin thread; set it to Future by hand in Properties.
L.ClockTime, L.GeographicLatitude = 15.6, 35
L.Brightness, L.EnvironmentDiffuseScale, L.EnvironmentSpecularScale = 2.4, 0.6, 0.6
L.Ambient, L.OutdoorAmbient = Color3.fromRGB(40, 36, 48), Color3.fromRGB(128, 118, 110)
for _, c in L:GetChildren() do c:Destroy() end
local atm = Instance.new("Atmosphere")
atm.Density, atm.Offset, atm.Haze, atm.Glare = 0.32, 0.12, 1.6, 0.4
atm.Color, atm.Decay = Color3.fromRGB(214, 196, 170), Color3.fromRGB(110, 96, 120)
atm.Parent = L
local sky = Instance.new("Sky"); sky.SunAngularSize = 14; sky.Parent = L
local bloom = Instance.new("BloomEffect"); bloom.Intensity, bloom.Size, bloom.Threshold = 0.6, 28, 1.6; bloom.Parent = L
local cc = Instance.new("ColorCorrectionEffect"); cc.Contrast, cc.Saturation, cc.TintColor = 0.08, 0.1, Color3.fromRGB(255, 246, 236); cc.Parent = L
local rays = Instance.new("SunRaysEffect"); rays.Intensity, rays.Spread = 0.06, 0.7; rays.Parent = L

-- Spawns: four invisible points around the village square so dragons don't stack.
local spawns = folder(workspace.Map, "Spawns")
spawns:ClearAllChildren()
for i, p in { Vector3.new(0, 6, 140), Vector3.new(40, 6, 150), Vector3.new(-40, 6, 150), Vector3.new(0, 6, 180) } do
	local s = Instance.new("SpawnLocation")
	s.Name, s.Size, s.CFrame = "Spawn" .. i, Vector3.new(12, 1, 12), CFrame.new(p) -- default facing is -Z, toward the village
	s.Anchored, s.CanCollide, s.Transparency, s.Duration, s.Neutral = true, false, 1, 0, true
	s.Parent = spawns
end

-- Camera: third person only, pulled back for a big character.
SP.CameraMinZoomDistance, SP.CameraMaxZoomDistance = 30, 90
SP.CharacterWalkSpeed = 22

-- Temporary dragon (shortcut: primitive parts, replaced by the Blender rig in Phase 2).
local old = SP:FindFirstChild("StarterCharacter"); if old then old:Destroy() end
local dragon = Instance.new("Model"); dragon.Name = "StarterCharacter"
local root = Instance.new("Part")
root.Name, root.Size, root.Transparency, root.CanCollide = "HumanoidRootPart", Vector3.new(6, 5, 10), 1, true
root.CFrame = CFrame.new(0, 10, 0); root.Parent = dragon
dragon.PrimaryPart = root

local SCALE, HIDE, BELLY, WING, EYE, HORN = Color3.fromRGB(122, 32, 28), Color3.fromRGB(88, 22, 22), Color3.fromRGB(214, 168, 104), Color3.fromRGB(160, 52, 40), Color3.fromRGB(255, 196, 40), Color3.fromRGB(232, 220, 196)
local function part(name, size, cf, color, opts)
	opts = opts or {}
	local p = Instance.new(opts.class or "Part")
	if opts.shape then p.Shape = opts.shape end
	p.Name, p.Size, p.Color = name, size, color
	p.Material = opts.mat or Enum.Material.SmoothPlastic
	p.CFrame = root.CFrame * cf
	p.Massless, p.CanCollide, p.CanTouch, p.CanQuery, p.Anchored = true, false, false, false, false
	if opts.transparency then p.Transparency = opts.transparency end
	local w = Instance.new("WeldConstraint"); w.Part0, w.Part1, w.Parent = root, p, p
	p.Parent = dragon
	return p
end
local R = math.rad
part("Body", Vector3.new(7, 6, 13), CFrame.new(0, 0.5, 0), SCALE)
part("Belly", Vector3.new(5, 1, 11), CFrame.new(0, -2.6, -0.5), BELLY)
part("Chest", Vector3.new(6, 5.5, 5), CFrame.new(0, 1, -6) * CFrame.Angles(R(20), 0, 0), SCALE)
part("Neck", Vector3.new(3, 3, 7), CFrame.new(0, 4, -9) * CFrame.Angles(R(40), 0, 0), SCALE)
part("Head", Vector3.new(4, 3, 5), CFrame.new(0, 6.6, -12.6), SCALE)
part("Snout", Vector3.new(3, 2, 3.5), CFrame.new(0, 6, -16.2), SCALE)
part("Jaw", Vector3.new(2.6, 0.8, 4.5), CFrame.new(0, 4.9, -14.8), HIDE)
for _, s in { -1, 1 } do
	part("Eye", Vector3.new(0.7, 0.7, 0.7), CFrame.new(1.7 * s, 7.4, -14), EYE, { mat = Enum.Material.Neon })
	part("Horn", Vector3.new(0.8, 0.8, 4.5), CFrame.new(1.3 * s, 8.6, -10.4) * CFrame.Angles(R(-30), R(10 * s), 0), HORN, { class = "WedgePart" })
	for _, z in { -4.5, 4.5 } do
		part("Leg", Vector3.new(1.8, 5, 1.8), CFrame.new(3.2 * s, -3.5, z), HIDE)
		part("Claw", Vector3.new(2.2, 0.7, 2.8), CFrame.new(3.2 * s, -6.15, z - 0.4), HORN)
	end
	part("WingArm", Vector3.new(13, 0.9, 0.9), CFrame.new(9.8 * s, 3.4, -2.6) * CFrame.Angles(0, 0, R(14 * s)), HIDE)
	part("Wing", Vector3.new(12, 0.3, 7.5), CFrame.new(9.8 * s, 3, 1) * CFrame.Angles(0, 0, R(14 * s)), WING, { transparency = 0.15 })
end
local tail = { { 3, 5, 0 }, { 2.4, 5, -0.6 }, { 1.8, 5, -1.3 }, { 1.2, 5, -2 } }
for i, t in tail do
	part("Tail" .. i, Vector3.new(t[1], t[1], t[2]), CFrame.new(0, t[3], 6 + 4.6 * i), i % 2 == 0 and HIDE or SCALE)
end
part("TailSpike", Vector3.new(0.4, 2.2, 3), CFrame.new(0, -1.4, 27.5) * CFrame.Angles(0, 0, 0), HORN, { class = "WedgePart" })
for i = 0, 5 do
	part("Spine", Vector3.new(0.4, 1.4, 1.6), CFrame.new(0, 4.1, -4 + i * 2.2), HORN, { class = "WedgePart" })
end

local hum = Instance.new("Humanoid")
hum.HipHeight = 4
hum.RigType = Enum.HumanoidRigType.R15 -- R6 default Animate waits forever for a Torso
hum.WalkSpeed, hum.UseJumpPower, hum.JumpPower = 22, true, 50
hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
hum.CameraOffset = Vector3.new(0, 5, 0)
hum.Parent = dragon
Instance.new("Animator").Parent = hum
dragon.Parent = SP
return "phase1 built: " .. #dragon:GetChildren() .. " dragon parts"
