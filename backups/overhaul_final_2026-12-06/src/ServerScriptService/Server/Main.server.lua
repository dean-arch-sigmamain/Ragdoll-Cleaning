-- Entry point: creates remotes, loads data, wires services together.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local MonetizationConfig = require(ReplicatedStorage.Shared.MonetizationConfig)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)
local Server = script.Parent
local DataService = require(Server.DataService)
local ShiftService = require(Server.ShiftService)
local CleaningService = require(Server.CleaningService)
local InteractionService = require(Server.InteractionService)
local RagdollService = require(Server.RagdollService)
local MonetizationService = require(Server.MonetizationService)
local SlipService = require(Server.SlipService)
local TrashService = require(Server.TrashService)
local Matchmaking = require(Server.MatchmakingService)
local CosmeticsService = require(Server.CosmeticsService)
local RewardService = require(Server.RewardService)

Sfx.Group("SFX") -- creates SoundService.Master/{SFX,UI,Music} before any client looks for it

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
for _, name in ipairs({
	"ClockOut", "ReturnLobby", "Ragdoll", "ProfileUpdate", "ShiftStarted", "ShiftUpdate", "ShiftResult",
	"ShiftEnded", "Notify", "ShopPrompt", "BuyCosmetic", "BuyExtraTime", "Fling", "Trash", "Party",
	"PartyState", "Settings", "Cosmetics", "Rewards", "Upgrade", "Furniture", "PlayAgain", "Pause", "Style",
}) do
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
end
remotes.Parent = ReplicatedStorage

-- Display-only copy of the mop for the Style Room preview (the real tools stay in ServerStorage).
do
	local mop = game.ServerStorage.Tools:FindFirstChild("Mop")
	if mop and not ReplicatedStorage:FindFirstChild("PreviewMop") then
		local m = Instance.new("Model")
		m.Name = "PreviewMop"
		m:SetAttribute("Grip", mop.Grip)
		for _, d in ipairs(mop:GetChildren()) do
			if d:IsA("BasePart") then d:Clone().Parent = m end
		end
		m.PrimaryPart = m:FindFirstChild("Handle")
		m.Parent = ReplicatedStorage
	end
end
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
		Owned = MonetizationService.Owned(player), Passes = MonetizationService.Passes(player),
		XPBoostLeft = math.max(0, d.XPBoostUntil - os.time()),
		Settings = d.Settings,
		Equipped = d.Equipped,
		Outfits = d.Outfits, OutfitSlots = CosmeticsService.OutfitSlots(player),
		Rewards = RewardService.State(player),
		Upgrades = d.Upgrades,
	})
end

ShiftService.Init(R, pushProfile)
require(Server.StyleService).Init(R.Style)
MonetizationService.Init(R, pushProfile, notify)
CosmeticsService.Init(R.Cosmetics, MonetizationService.Owned, pushProfile, notify, MonetizationService.Passes)
RewardService.Init(R.Rewards, pushProfile, notify, function() end)
MonetizationService.SetExtraTimeHandler(function(player)
	return ShiftService.AddTime(ShiftService.Of(player), MonetizationConfig.ExtraTime.Seconds, MonetizationConfig.ExtraTime.MaxPerShift)
end)
CleaningService.SetHooks({
	shiftOf = ShiftService.Of,
	onStainCleaned = ShiftService.OnStainCleaned,
	onTrashDisposed = ShiftService.OnTrashDisposed,
	notify = notify,
})
RagdollService.SetFlingRemote(R.Fling)
InteractionService.SetHooks(RagdollService.Ragdoll)
InteractionService.OnTeamPlace = function(team)
	for _, p in ipairs(team) do
		require(Server.StyleService).Award(ShiftService.Of(p), p, "TEAMWORK!", 20)
	end
end
SlipService.Start(ShiftService.Of, RagdollService.Ragdoll)
TrashService.Init(R.Trash, {
	shiftOf = ShiftService.Of,
	shifts = ShiftService.All,
	ragdoll = RagdollService.Ragdoll,
	onDisposed = ShiftService.OnTrashDisposed,
	randomFloorPoint = ShiftService.RandomFloorPoint,
})
Matchmaking.Init(R.Party, R.PartyState, notify)
RagdollService.OnRagdoll(function(player)
	local d = DataService.Get(player)
	if d then d.Stats.Ragdolls += 1 end
	TrashService.Drop(player) -- nobody keeps holding trash while flopping around
end)

-- Remote handlers: every argument is checked; clients only ask, the server decides.
R.ClockOut.OnServerEvent:Connect(ShiftService.ClockOut)
R.ReturnLobby.OnServerEvent:Connect(ShiftService.ReturnToLobby)
R.PlayAgain.OnServerEvent:Connect(ShiftService.PlayAgain)
R.Pause.OnServerEvent:Connect(function(player, on) ShiftService.SetPaused(player, on == true) end)
R.Ragdoll.OnServerEvent:Connect(function(player, reason)
	if reason == "dive" then
		RagdollService.Dive(player)
	elseif reason == "fall" then
		if not RagdollService.IsRagdolled(player.Character) then RagdollService.Ragdoll(player, 2.5, "fall") end
	else
		RagdollService.Toggle(player)
	end
end)
-- Settings: sanitized, kept in memory and written with the regular save (autosave / leaving),
-- so moving a slider never costs a DataStore request.
local lastSettings = {}
R.Settings.OnServerEvent:Connect(function(player, t)
	local d = DataService.Get(player)
	local now = os.clock()
	if not d or type(t) ~= "table" or now - (lastSettings[player] or 0) < 0.5 then return end
	lastSettings[player] = now
	d.Settings = SettingsConfig.Sanitize(t)
end)

-- Tool upgrades: cash + level gate, checked here; services read the player attributes.
local function applyUpgrades(player)
	local d = DataService.Get(player)
	if not d then return end
	for _, id in ipairs(UpgradeConfig.Order) do
		d.Upgrades[id] = math.clamp(math.floor(tonumber(d.Upgrades[id]) or 0), 0, UpgradeConfig.Max)
		player:SetAttribute("Up" .. id, d.Upgrades[id])
	end
end
R.Furniture.OnServerEvent:Connect(function(player, action, model)
	local s = ShiftService.Of(player)
	if action == "rotate" and s and not s.ended and s.furniture then
		InteractionService.Rotate(s.furniture, player, model)
	end
end)

R.Upgrade.OnServerEvent:Connect(function(player, id)
	local d = DataService.Get(player)
	if not d or type(id) ~= "string" or not UpgradeConfig.Tools[id] or ShiftService.Of(player) then return end
	local tier = d.Upgrades[id] + 1
	local why = UpgradeConfig.Refusal(id, tier, d.Level, d.Cash)
	if why then return notify(player, why) end
	d.Cash -= UpgradeConfig.Cost[tier]
	d.Upgrades[id] = tier
	applyUpgrades(player)
	pushProfile(player)
	notify(player, ("%s upgraded to level %d!"):format(UpgradeConfig.Tools[id].Name, tier))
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
	task.spawn(CosmeticsService.OnCharacter, player, character)
	ShiftService.OnCharacter(player, character)
	-- respawn after death (CharacterAutoLoads is off)
	character:WaitForChild("Humanoid").Died:Connect(function()
		task.wait(3)
		if player.Parent then player:LoadCharacter() end
	end)
end

-- Test command, owner only: "/cash" (+1,000,000) or "/cash 5000". Ignored for everyone else.
local function isOwner(player)
	if game.CreatorType == Enum.CreatorType.Group then
		return player:GetRankInGroup(game.CreatorId) == 255
	end
	return player.UserId == game.CreatorId or (game:GetService("RunService"):IsStudio() and game.CreatorId == 0)
end
local function onChat(player, msg)
	local amount = msg:lower():match("^/cash%s*(%d*)$")
	if not amount or not isOwner(player) then return end
	local d = DataService.Get(player)
	if not d then return end
	d.Cash += math.clamp(tonumber(amount) or 1000000, 0, 1e9)
	pushProfile(player)
	notify(player, ("Owner cash: $%d"):format(d.Cash))
end
-- TextChatService swallows "/" messages as commands, so register it as one (Chatted stays as legacy fallback)
local cashCmd = Instance.new("TextChatCommand")
cashCmd.Name = "OwnerCash"
cashCmd.PrimaryAlias = "/cash"
cashCmd.Parent = game:GetService("TextChatService")
cashCmd.Triggered:Connect(function(source, msg)
	local p = Players:GetPlayerByUserId(source.UserId)
	if p then onChat(p, msg) end
end)

local function onPlayer(player)
	player.Chatted:Connect(function(msg) onChat(player, msg) end)
	player.CharacterAdded:Connect(function(c) onCharacter(player, c) end)
	DataService.Load(player)
	MonetizationService.LoadPasses(player)
	CosmeticsService.OnLoad(player)
	applyUpgrades(player)
	if not player.Parent then return end
	player:LoadCharacter()
	pushProfile(player)
	Matchmaking.Broadcast()
end

Players.CharacterAutoLoads = false -- wait for data before spawning
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end

Players.PlayerRemoving:Connect(function(player)
	TrashService.Drop(player)
	ShiftService.OnLeave(player)
	DataService.Release(player)
	lastSettings[player] = nil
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
