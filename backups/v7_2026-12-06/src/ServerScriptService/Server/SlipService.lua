-- Slipping on puddles. The server watches where every janitor walks: stepping onto a puddle is one
-- "slip interaction" that rolls GameplayConfig.Slip.Chance once. A slip ragdolls the janitor
-- (replicated, so everyone sees it) and the owning client gets a small capped push to slide along.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Cfg = require(ReplicatedStorage.Shared.GameplayConfig).Slip
local Sfx = require(ReplicatedStorage.Shared.Sfx)

local SlipService = {}

local CHECK = 0.1
local rng = Random.new()
local state = {} -- [player] = { inside = {[stain]=true}, puddleCd = {[stain]=time}, nextRoll = time }

-- Pure decision, kept separate so it can be checked: returns true when a new step may roll.
function SlipService.CanRoll(now, speed, ragdolled, st, stain)
	if ragdolled or speed < Cfg.MinSpeed or now < st.nextRoll then return false end
	local cd = st.puddleCd[stain]
	return not (cd and now < cd)
end

local function onPuddle(root, stain)
	local flat = (stain.Position - root.Position) * Vector3.new(1, 0, 1)
	local dy = root.Position.Y - stain.Position.Y
	-- stains are flat cylinders: Size.Y/Z are the diameters; the slippery area shrinks with the dirt left
	-- (the server keeps the full size, clients draw the shrinking)
	local k = 0.35 + 0.65 * (stain:GetAttribute("Dirt") or 100) / 100
	return flat.Magnitude <= math.min(stain.Size.Y, stain.Size.Z) * 0.45 * k and dy > 0 and dy < 4.5
end

local function slip(player, root, velocity, ragdoll)
	local flat = velocity * Vector3.new(1, 0, 1)
	local dir = flat.Magnitude > 0.1 and flat.Unit or root.CFrame.LookVector
	local side = dir:Cross(Vector3.yAxis) * rng:NextNumber(-Cfg.SideJitter, Cfg.SideJitter)
	local push = dir * Cfg.Push + side + Vector3.new(0, Cfg.Lift, 0)
	Sfx.Play("Slip", root)
	ragdoll(player, Cfg.RagdollTime, "slip", push)
end

function SlipService.Start(shiftOf, ragdoll)
	task.spawn(function()
		while true do
			task.wait(CHECK)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				local shift = shiftOf(player)
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if not shift or shift.ended or not root then
					state[player] = nil
					continue
				end
				local st = state[player]
				if not st then
					st = { inside = {}, puddleCd = {}, nextRoll = 0 }
					state[player] = st
				end
				local ragdolled = char:GetAttribute("Ragdolled") == true
				if ragdolled then st.nextRoll = now + Cfg.PlayerCooldown end -- counts from getting up
				local vel = root.AssemblyLinearVelocity
				local speed = (vel * Vector3.new(1, 0, 1)).Magnitude
				for stain in pairs(shift.stains) do
					local on = onPuddle(root, stain)
					if on and not st.inside[stain] then
						-- a new step onto this puddle: exactly one roll
						if SlipService.CanRoll(now, speed, ragdolled, st, stain) then
							st.puddleCd[stain] = now + Cfg.PuddleCooldown
							if rng:NextNumber() < Cfg.Chance then
								st.nextRoll = now + Cfg.PlayerCooldown
								slip(player, root, vel, ragdoll)
							end
						end
					end
					st.inside[stain] = on or nil
				end
			end
		end
	end)
end

-- Self-check from the command bar: require(...SlipService).SelfTest()
function SlipService.SelfTest()
	local st = { inside = {}, puddleCd = {}, nextRoll = 0 }
	local stain = {}
	assert(SlipService.CanRoll(10, 10, false, st, stain))
	assert(not SlipService.CanRoll(10, 2, false, st, stain), "standing still never slips")
	assert(not SlipService.CanRoll(10, 10, true, st, stain), "no slip while ragdolled")
	st.puddleCd[stain] = 12
	assert(not SlipService.CanRoll(11, 10, false, st, stain), "same puddle cooldown")
	assert(SlipService.CanRoll(13, 10, false, st, stain))
	st.nextRoll = 20
	assert(not SlipService.CanRoll(15, 10, false, st, stain), "player cooldown")
	-- the chance itself: 20000 independent rolls land close to Cfg.Chance
	local r, hits = Random.new(7), 0
	for _ = 1, 20000 do if r:NextNumber() < Cfg.Chance then hits += 1 end end
	assert(math.abs(hits / 20000 - Cfg.Chance) < 0.02, "chance " .. hits / 20000)
	return "Slip OK"
end

Players.PlayerRemoving:Connect(function(p)
	state[p] = nil
end)

return SlipService
