-- Client: input, ragdoll state on the local Humanoid, and UI updates. Sends requests only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local HapticService = game:GetService("HapticService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local MapConfig = require(ReplicatedStorage.Shared.MapConfig)
local Difficulty = require(ReplicatedStorage.Shared.DifficultyConfig)
local Shop = require(ReplicatedStorage.Shared.MonetizationConfig)
local CosmeticsConfig = require(ReplicatedStorage.Shared.CosmeticsConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)
local here = script.Parent
local UI = require(here:WaitForChild("UI"))
local Settings = require(here:WaitForChild("SettingsController"))
local Toolbar = require(here:WaitForChild("ToolbarController"))
local Trash = require(here:WaitForChild("TrashController"))
local Menu = require(here:WaitForChild("GameMenu"))
local Matchmaking = require(here:WaitForChild("MatchmakingUI"))
local CosmeticsUI = require(here:WaitForChild("CosmeticsUI"))
local RewardsUI = require(here:WaitForChild("RewardsUI"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local C = UI.Colors

local refs = UI.Build(player:WaitForChild("PlayerGui"))
local R = {}
for _, r in ipairs(Remotes:GetChildren()) do R[r.Name] = r end
Settings.Build(refs.gui, UI, R.Settings)
Toolbar.Build(refs.gui, UI)
Trash.Init(R.Trash, refs, Toolbar)
Menu.Build(refs.gui, UI, R, Settings)
Matchmaking.Build(refs.gui, UI, R.Party)
RewardsUI.Build(refs.gui, UI, R)

local profile
local selectedMap
local inShift = false

-- Fit the 1280x720 Figma frames to any screen.
local function rescale()
	local v = workspace.CurrentCamera.ViewportSize
	refs.scale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.4)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
rescale()

local function toast(text)
	refs.toast.Text = text
	refs.toast.Parent.Visible = true
	local my = {}
	refs.toast:SetAttribute("Token", tostring(my))
	task.delay(2.5, function()
		if refs.toast:GetAttribute("Token") == tostring(my) then refs.toast.Parent.Visible = false end
	end)
end

local function fmtTime(s)
	return ("%d:%02d"):format(s // 60, s % 60)
end

-- music: one quiet loop, controlled by the Music volume slider
task.defer(function() Sfx.Loop("LobbyMusic") end)

-- CAMERA ------------------------------------------------------------------------
-- Forced first person during a shift (camera locked in the head, no zoom-out through walls);
-- third person in the lobby and on the results screen so its buttons can be clicked.
local LOBBY_MAX_ZOOM = 40
local function setFirstPerson(on)
	if on then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = LOBBY_MAX_ZOOM
		player.CameraMinZoomDistance = 0.5
		-- pop back out of the head instead of staying at zoom 0.5
		player.CameraMinZoomDistance = 10
		task.defer(function() player.CameraMinZoomDistance = 0.5 end)
	end
end

-- RAGDOLL ------------------------------------------------------------------------
local function toggleRagdoll()
	Remotes.Ragdoll:FireServer()
end
ContextActionService:BindAction("Ragdoll", function(_, state)
	if state == Enum.UserInputState.Begin then toggleRagdoll() end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.R, Enum.KeyCode.ButtonY)
refs.ragdoll.Activated:Connect(toggleRagdoll)

local blur = Instance.new("BlurEffect")
blur.Size = 0
blur.Parent = Lighting
local function bumpFeedback()
	if Settings.Get("ScreenEffects") then
		blur.Size = 10
		TweenService:Create(blur, TweenInfo.new(0.6), { Size = 0 }):Play()
	end
	if Settings.Get("Vibration") and HapticService:IsVibrationSupported(Enum.UserInputType.Gamepad1) then
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0.7)
		task.delay(0.25, function() HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0) end)
	end
end

-- The server decides a slip/hit and sends the (capped) push; this client simulates its own body.
R.Fling.OnClientEvent:Connect(function(v)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or typeof(v) ~= "Vector3" or v.Magnitude > 60 then return end
	if hum then hum:ChangeState(Enum.HumanoidStateType.Physics) end
	root.AssemblyLinearVelocity += v
end)

local function onCharacter(character)
	local hum = character:WaitForChild("Humanoid")
	character:GetAttributeChangedSignal("Ragdolled"):Connect(function()
		if character:GetAttribute("Ragdolled") then
			hum:ChangeState(Enum.HumanoidStateType.Physics)
			bumpFeedback()
		else
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			-- level the first-person view again after tumbling
			if inShift and Settings.Get("RagdollCamRecover") then
				task.delay(0.2, function()
					local cam = workspace.CurrentCamera
					local root = character:FindFirstChild("HumanoidRootPart")
					if root then
						local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
						if look.Magnitude > 0.1 then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + look.Unit) end
					end
				end)
			end
		end
	end)
	local fallStart
	hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Freefall then
			fallStart = os.clock()
		elseif new == Enum.HumanoidStateType.Landed then
			if fallStart and os.clock() - fallStart > 1.1 then Remotes.Ragdoll:FireServer("fall") end
			fallStart = nil
		end
	end)
	-- bag load on the toolbar badge
	character.ChildAdded:Connect(function(t)
		if t.Name == "TrashBag" then
			local function upd()
				local load, cap = t:GetAttribute("Load") or 0, t:GetAttribute("Capacity") or 6
				Toolbar.SetBadge("Bag", load .. "/" .. cap)
				refs.bag.Text = ("Bag %d/%d"):format(load, cap)
			end
			upd()
			t:GetAttributeChangedSignal("Load"):Connect(upd)
		end
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end

-- LOBBY / MAP PROGRESSION ---------------------------------------------------------
local function mapState(i)
	local id = MapConfig.Order[i]
	if profile.Completed[id] then return "COMPLETED" end
	if i == profile.Highest then return "CURRENT" end
	if i < profile.Highest then return "UNLOCKED" end
	return "LOCKED"
end

local function drawMaps()
	for _, c in ipairs(refs.mapCards:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	for i, id in ipairs(MapConfig.Order) do
		local cfg = MapConfig.Maps[id]
		local state = mapState(i)
		local sub
		if state == "LOCKED" then
			sub = ("Complete %s to unlock this location."):format(MapConfig.Maps[MapConfig.Order[i - 1]].Name)
		elseif not profile.Built[id] then
			sub = "Unlocked! This location is still under construction."
		elseif state == "COMPLETED" then
			sub = ("✓ Best %d%% · replay for cash & XP"):format(profile.Best[id] or 0)
		else
			sub = "Reach 90% clean + finish every objective."
		end
		local card = UI.MapCard(refs.mapCards, i, cfg.Name, cfg.Difficulty, state, sub, id == selectedMap)
		card.Activated:Connect(function()
			if state ~= "LOCKED" then
				selectedMap = id
				drawMaps()
			end
		end)
	end
	refs.mapsPlay.Text = "PLAY " .. string.upper(MapConfig.Maps[selectedMap].Name)
end

local function drawLobby()
	refs.level.Text = "LEVEL " .. profile.Level
	local need = 100 * profile.Level
	refs.xp.Text = ("%d / %d XP"):format(profile.XP, need)
	refs.xpFill.Size = UDim2.fromScale(math.clamp(profile.XP / need, 0, 1), 1)
	refs.cash.Text = "$ " .. profile.Cash
	if not selectedMap or MapConfig.IndexOf(selectedMap) > profile.Highest then
		selectedMap = MapConfig.Order[profile.Highest]
	end
	local cfg = MapConfig.Maps[selectedMap]
	refs.nextName.Text = cfg.Name
	refs.nextInfo.Text = ("Easy %s · Medium %s · Hard %s"):format(fmtTime(Difficulty.Time(selectedMap, "Easy")),
		fmtTime(Difficulty.Time(selectedMap, "Medium")), fmtTime(Difficulty.Time(selectedMap, "Hard")))
	drawMaps()
end

-- SHOP -------------------------------------------------------------------------------
local shopTab = Shop.Categories[1]
local function drawShop()
	if not profile then return end
	refs.shopCash.Text = "$ " .. profile.Cash
	for _, c in ipairs(refs.shopTabs:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	for i, name in ipairs(Shop.Categories) do
		local t = UI.Button(refs.shopTabs, name, 15, name == shopTab and C.yellow or C.navyLight, name == shopTab and C.navyDeep or C.white, { LayoutOrder = i })
		t.Activated:Connect(function() shopTab = name drawShop() end)
	end
	for _, c in ipairs(refs.shopGrid:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	-- entries: { name, sub, kind, price text, on buy }
	local entries = {}
	local function robux(kind, key, entry, owned)
		local k = owned and "Owned" or entry.Id == 0 and "Soon" or "Robux"
		local sub = entry.Perk or entry.Type
		if entry.Pool then -- transparent crate: show the odds before buying
			local total, parts = 0, {}
			for _, e in ipairs(entry.Pool) do total += e.Weight end
			for _, e in ipairs(entry.Pool) do table.insert(parts, ("%s %d%%"):format(Shop.Cosmetics[e.Item].Name, math.floor(100 * e.Weight / total + 0.5))) end
			sub = table.concat(parts, " · ")
		end
		table.insert(entries, { entry.Name, sub, k, owned and "OWNED" or entry.Id == 0 and "SOON" or "R$",
			function() Remotes.ShopPrompt:FireServer(kind, key) end })
	end
	if shopTab == "Gamepasses" then
		for key, pass in pairs(Shop.GamePasses) do robux("Pass", key, pass, profile.Passes and profile.Passes[key]) end
	elseif shopTab == "Currency" then
		for key, p in pairs(Shop.Products) do
			if p.Type ~= "ExtraTime" then robux("Product", key, p, false) end -- extra time is sold in the shift menu
		end
	else
		for id, item in pairs(Shop.Cosmetics) do
			if item.Category == shopTab then
				local owned = profile.Owned and profile.Owned[id]
				local kind, label, buy
				if owned then kind, label = "Owned", "OWNED"
				elseif item.Free then kind, label = "Free", "FREE · LVL " .. (item.Level or 1)
				elseif item.Cash then kind, label, buy = "Cash", "$ " .. item.Cash, function() Remotes.BuyCosmetic:FireServer(id) end
				elseif item.Pass then kind, label, buy = "Robux", "R$ PASS", function() Remotes.ShopPrompt:FireServer("Pass", item.Pass) end
				elseif item.Product then kind, label, buy = "Robux", "R$ BUNDLE", function() Remotes.ShopPrompt:FireServer("Product", item.Product) end
				else kind, label = "Soon", "REWARD" end -- daily / timed / event items can't be bought
				table.insert(entries, { item.Name, item.Rarity .. " · " .. CosmeticsConfig.Unlock(item), kind, label, buy })
			end
		end
	end
	table.sort(entries, function(a, b) return a[1] < b[1] end)
	for i, e in ipairs(entries) do
		local _, btn = UI.ShopCard(refs.shopGrid, i, e[1], e[2], e[3], e[4])
		if e[5] and e[3] ~= "Owned" then btn.Activated:Connect(e[5]) end
	end
end

-- One lobby window at a time.
local function closeLobbyWindows()
	refs.shop.Visible, refs.maps.Visible = false, false
	Matchmaking.Close()
	CosmeticsUI.Close()
	RewardsUI.Close()
	if Settings.IsOpen() then Settings.Close() end
end
local function anyWindowOpen()
	return refs.shop.Visible or refs.maps.Visible or Matchmaking.IsOpen() or Settings.IsOpen() or CosmeticsUI.IsOpen() or RewardsUI.IsOpen()
end
local function openShop()
	if inShift then return end
	closeLobbyWindows()
	refs.shop.Visible = true
	Sfx.Play("MenuOpen")
	drawShop()
end
local function openMatchmaking()
	if inShift then return end
	closeLobbyWindows()
	Matchmaking.Open()
end
refs.shopButton.Activated:Connect(function()
	if refs.shop.Visible then refs.shop.Visible = false else openShop() end
end)
refs.shopClose.Activated:Connect(function() refs.shop.Visible = false Sfx.Play("MenuClose") end)
refs.settingsButton.Activated:Connect(function()
	local open = not Settings.IsOpen()
	closeLobbyWindows()
	if open then Settings.Open() end
end)
CosmeticsUI.Build(refs.gui, UI, R, openShop)
refs.cosmeticsButton.Activated:Connect(function()
	local open = not CosmeticsUI.IsOpen()
	closeLobbyWindows()
	if open and not inShift then CosmeticsUI.Open() end
end)
local function toggleRewards()
	local open = not RewardsUI.IsOpen()
	closeLobbyWindows()
	if open and not inShift then RewardsUI.Open() end
end
refs.rewardsButton.Activated:Connect(toggleRewards)
refs.timedPill.Activated:Connect(toggleRewards)

-- Lobby chrome: PLAY / next-shift card hide behind any open window (they used to show through),
-- the rewards dot and the play-time pill follow the server's reward state.
RunService.Heartbeat:Connect(function()
	local open = anyWindowOpen()
	refs.play.Visible = not open
	refs.nextCard.Visible = not open
	refs.timedPill.Visible = not open
end)
task.spawn(function()
	while true do
		refs.rewardsDot.Visible = RewardsUI.HasClaimable()
		local m, p, left = RewardsUI.NextMilestone()
		if m then
			refs.timedText.Text = p >= 1 and "Gift ready!" or ("Next gift " .. fmtTime(math.ceil(left)))
			refs.timedFill.Size = UDim2.fromScale(p, 1)
		else
			refs.timedText.Text = "All gifts today ✓"
			refs.timedFill.Size = UDim2.fromScale(1, 1)
		end
		task.wait(1)
	end
end)
-- Escape / B closes whatever lobby window is open
UserInputService.InputBegan:Connect(function(i, processed)
	if inShift or UserInputService:GetFocusedTextBox() then return end
	if (i.KeyCode == Enum.KeyCode.Escape or i.KeyCode == Enum.KeyCode.ButtonB) and anyWindowOpen() then closeLobbyWindows() end
end)

-- Physical counters in the lobby open the same windows (ProximityPrompt with an OpenUI attribute).
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local what = prompt:GetAttribute("OpenUI")
	if what == "Shop" then openShop() elseif what == "Matchmaking" then openMatchmaking() end
end)

Remotes.ProfileUpdate.OnClientEvent:Connect(function(p)
	local first = profile == nil
	profile = p
	if first and p.Settings then Settings.Load(p.Settings) end
	drawLobby()
	Matchmaking.SetProfile(p)
	CosmeticsUI.SetProfile(p)
	RewardsUI.SetState(p.Rewards)
	if refs.shop.Visible then drawShop() end
end)
R.PartyState.OnClientEvent:Connect(Matchmaking.SetState)

refs.play.Activated:Connect(openMatchmaking)
refs.mapsPlay.Activated:Connect(openMatchmaking)
refs.mapsButton.Activated:Connect(function()
	local open = not refs.maps.Visible
	closeLobbyWindows()
	refs.maps.Visible = open
end)
refs.mapsClose.Activated:Connect(function() refs.maps.Visible = false end)

-- SHIFT -------------------------------------------------------------------------------
Remotes.ShiftStarted.OnClientEvent:Connect(function(info)
	inShift = true
	setFirstPerson(true)
	closeLobbyWindows()
	refs.lobby.Visible, refs.results.Visible = false, false
	refs.hud.Visible = true
	refs.bag.Text = "Bag 0/6"
	Toolbar.Show(true)
	Toolbar.SetBadge("Bag", "0/6")
	Toolbar.SetBadge("Hands", UserInputService.TouchEnabled and "" or "E")
	Trash.SetActive(true)
	Menu.SetShift(true)
	toast(Difficulty.Levels[info.difficulty].Name .. " shift started! Clean up this mess!")
end)

Remotes.ShiftUpdate.OnClientEvent:Connect(function(s)
	if not inShift then return end
	local pct = math.floor(s.cleanliness * 100)
	refs.clean.Text = pct .. "%"
	refs.clean.TextColor3 = pct >= 90 and C.green or C.white
	TweenService:Create(refs.cleanFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(s.cleanliness, 1) }):Play()
	refs.timer.Text = fmtTime(s.timeLeft)
	refs.timer.TextColor3 = s.timeLeft <= 30 and C.red or C.white
	for i, o in ipairs(s.objectives) do
		local done = o.have >= o.need
		refs.objLines[i].Text = ("%s %s %d/%d"):format(done and "✓" or "○", o.label, math.min(o.have, o.need), o.need)
		refs.objLines[i].TextColor3 = done and C.green or C.white
	end
	refs.clockOut.Visible = s.canClockOut
	Menu.Update(s)
end)
refs.clockOut.Activated:Connect(function() Remotes.ClockOut:FireServer() end)
-- first person locks the mouse, so clocking out also has a key
ContextActionService:BindAction("ClockOut", function(_, state)
	if state == Enum.UserInputState.Begin and inShift and refs.clockOut.Visible then Remotes.ClockOut:FireServer() end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.C, Enum.KeyCode.ButtonX)

local function leaveShiftUI()
	setFirstPerson(false)
	Toolbar.Show(false)
	Trash.SetActive(false)
	Menu.SetShift(false)
	refs.hud.Visible = false
end

Remotes.ShiftResult.OnClientEvent:Connect(function(r)
	leaveShiftUI()
	Sfx.Play(r.success and "ShiftSuccess" or "ShiftFail")
	refs.results.Visible = true
	refs.resTitle.Text = r.success and "SHIFT COMPLETE!" or "SHIFT FAILED"
	refs.resTitle.TextColor3 = r.success and C.yellow or C.red
	refs.resMap.Text = ("%s · %s"):format(r.name, Difficulty.Levels[r.difficulty].Name) .. (r.success and "" or ("\n" .. r.reason))
	refs.resRank.Text = "RANK " .. r.rank
	local done, total = 0, #r.objectives
	for _, o in ipairs(r.objectives) do
		if o.have >= o.need then done += 1 end
	end
	local mult = r.rewardMult ~= 1 and ("  (x%s)"):format(tostring(r.rewardMult)) or ""
	refs.resRows["Cleanliness"].Text = math.floor(r.cleanliness * 100) .. "%"
	refs.resRows["Objectives"].Text = done .. " / " .. total
	refs.resRows["Time remaining"].Text = fmtTime(r.timeLeft)
	refs.resRows["Cash earned"].Text = "+$ " .. r.cash .. mult
	refs.resRows["XP earned"].Text = "+" .. r.xp .. " XP" .. mult .. (r.levelsGained > 0 and "  LEVEL UP!" or "")
	refs.resBanner.Visible = r.unlocked ~= nil or not r.success
	refs.resBanner.BackgroundColor3 = r.success and C.green or C.navyLight
	refs.resBanner.TextColor3 = r.success and C.navyDeep or C.white
	refs.resBanner.Text = r.unlocked and ("🔓 " .. r.unlocked .. " unlocked!") or "Map not completed. Try again!"
end)
refs.resLobby.Activated:Connect(function() Remotes.ReturnLobby:FireServer() end)

Remotes.ShiftEnded.OnClientEvent:Connect(function()
	inShift = false
	leaveShiftUI()
	refs.results.Visible = false
	refs.lobby.Visible = true
	R.Party:FireServer("refresh") -- get the open-party list again
end)

Remotes.Notify.OnClientEvent:Connect(toast)
