-- DragonService: every player spawns as the StarterPlayer.StarterCharacter dragon.
-- Applies base stats as character attributes (server-owned) and stops dragons colliding with each other.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local Config = require(game.ReplicatedStorage.Modules.DragonConfig)

PhysicsService:RegisterCollisionGroup("Dragons")
PhysicsService:CollisionGroupSetCollidable("Dragons", "Dragons", false)

local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid")
	local s = Config.Base
	hum.MaxHealth, hum.Health, hum.WalkSpeed = s.MaxHealth, s.MaxHealth, s.WalkSpeed
	for k, v in s do char:SetAttribute(k, v) end
	char:SetAttribute("Stamina", s.MaxStamina)
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") then p.CollisionGroup = "Dragons" end
	end
end

local function onPlayer(plr)
	plr.CharacterAdded:Connect(onCharacter)
	if plr.Character then onCharacter(plr.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, plr in Players:GetPlayers() do onPlayer(plr) end
