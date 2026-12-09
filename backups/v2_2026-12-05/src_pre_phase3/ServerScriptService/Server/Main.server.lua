-- Entry point: creates remotes, loads data, wires services together.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local Server = script.Parent
local DataService = require(Server.DataService)
local ShiftService = require(Server.ShiftService)
local CleaningService = require(Server.CleaningService)
local InteractionService = require(Server.InteractionService)
local RagdollService = require(Server.RagdollService)
local MonetizationService = require(Server.MonetizationService)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
for _, name in ipairs({ "ShiftRequest", "ClockOut", "ReturnLobby", "Ragdoll", "ProfileUpdate", "ShiftStarted", "ShiftUpdate", "ShiftResult", "ShiftEnded", "Notify", "ShopPrompt", "BuyCosmetic" }) do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
end
remotes.Parent = ReplicatedStorage
local R = {}
for _, r in ipairs(remotes:GetChildren()) do R[r.Name] = r end

local function notify(player, text)
	R.Notify:FireClient(player, text)
end

-- Only what the client needs to draw the lobby; the server keeps the real copy.
local function pushProfile(player)
	local d = DataService.Get(player)
	if not d then return end
	local built = {}
	for _, id in ipairs(MapConfig.Order) do
		built[id] = game.ServerStorage.Maps:FindFirstChild(id) ~= nil
	end
	R.ProfileUpdate:FireClient(player, {
		Cash = d.Cash, XP = d.XP, Level = d.Level, Highest = d.Highest,
		Completed = d.Completed, Best = d.Best, Built = built,
		PartyHighest = ShiftService.PartyHighest(),
		Owned = MonetizationService.Owned(player), Passes = MonetizationService.Passes(player),
		XPBoostLeft = math.max(0, d.XPBoostUntil - os.time()),
	})
end
local function pushAll()
	for _, p in ipairs(Players:GetPlayers()) do pushProfile(p) end
end

ShiftService.Init(R, pushProfile)
MonetizationService.Init(R, pushProfile, notify)
CleaningService.SetHooks({
	onStainCleaned = ShiftService.OnStainCleaned,
	onTrashBagged = ShiftService.OnTrashBagged,
	notify = notify,
})
InteractionService.SetHooks(function() end, RagdollService.Ragdoll)
RagdollService.OnRagdoll(function(player)
	local d = DataService.Get(player)
	if d then d.Stats.Ragdolls += 1 end
end)

-- Remote handlers: every argument is checked; clients only ask, the server decides.
R.ShiftRequest.OnServerEvent:Connect(function(player, mapId)
	if not DataService.Get(player) then return end
	local ok, err = ShiftService.Request(player, mapId)
	if not ok then notify(player, err) end
end)
R.ClockOut.OnServerEvent:Connect(ShiftService.ClockOut)
R.ReturnLobby.OnServerEvent:Connect(function()
	ShiftService.ReturnToLobby()
end)
R.Ragdoll.OnServerEvent:Connect(function(player, reason)
	if reason == "fall" then
		if not RagdollService.IsRagdolled(player.Character) then RagdollService.Ragdoll(player, 2.5) end
	else
		RagdollService.Toggle(player)
	end
end)

local function onCharacter(player, character)
	RagdollService.Setup(character)
	-- trash is light clutter: janitors walk through it instead of tripping (group set up in Studio)
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = "Characters" end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then d.CollisionGroup = "Characters" end
	end)
	ShiftService.OnCharacter(player, character)
	-- respawn after death (CharacterAutoLoads is off)
	character:WaitForChild("Humanoid").Died:Connect(function()
		task.wait(3)
		if player.Parent then player:LoadCharacter() end
	end)
end

local function onPlayer(player)
	player.CharacterAdded:Connect(function(c) onCharacter(player, c) end)
	DataService.Load(player)
	MonetizationService.LoadPasses(player)
	if not player.Parent then return end
	player:LoadCharacter()
	pushAll() -- party unlock may change for everyone
	if ShiftService.Active() then ShiftService.Join(player) end
end

Players.CharacterAutoLoads = false -- wait for data before spawning
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end

Players.PlayerRemoving:Connect(function(player)
	ShiftService.OnLeave(player)
	DataService.Release(player)
	task.defer(pushAll)
end)

task.spawn(function()
	while true do
		task.wait(120)
		DataService.SaveAll()
	end
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(DataService.Release, p)
	end
	task.wait(3)
end)
