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
local Sfx = require(ReplicatedStorage.Shared.Sfx)
local Upgrades = require(ReplicatedStorage.Shared.UpgradeConfig)
local here = script.Parent
local UI = require(here:WaitForChild("UI"))
local Settings = require(here:WaitForChild("SettingsController"))
local Toolbar = require(here:WaitForChild("ToolbarController"))
local Trash = require(here:WaitForChild("TrashController"))
local Menu = require(here:WaitForChild("GameMenu"))
local Matchmaking = require(here:WaitForChild("MatchmakingUI"))
local CosmeticsUI = require(here:WaitForChild("CosmeticsUI"))
local RewardsUI = require(here:WaitForChild("RewardsUI"))
local ShopUI = require(here:WaitForChild("ShopUI"))
local EmotesUI = require(here:WaitForChild("EmotesUI"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local C = UI.Colors

local refs = UI.Build(player:WaitForChild("PlayerGui"))
refs.nextCard.Visible = false -- PLAY SHIFT is the one entry point; the old card repeated it
local R = {}
for _, r in ipairs(Remotes:GetChildren()) do R[r.Name] = r end
Settings.Build(refs.gui, UI, R.Settings)
Toolbar.Build(refs.gui, UI)
Trash.Init(R.Trash, refs, Toolbar)
Menu.Build(refs.gui, UI, R, Settings)
Matchmaking.Build(refs.gui, UI, R.Party)
RewardsUI.Build(refs.gui, UI, R)
ShopUI.Build(refs.gui, UI, R)

local profile
local HINTS
local selectedMap
local inShift = false

-- Fit the 1280x720 Figma frames to any screen: measured inside the safe area (notches, Roblox top
-- bar), so phones never put buttons under a cut-out; big TVs / 4K scale up instead of staying tiny.
-- Phones: the layout still scales down, but small text gets a floor so it stays readable
-- (about 9 px on screen, and never more than 1.5x its design size so layouts don't burst).
-- Tablets and desktops are untouched. QA: set the LocalPlayer attribute ForcePhoneUI = true to try it.
local PHONE_MIN_PX, PHONE_MAX_GROW = 9, 1.5
local phone, uiScale = false, 1
local function fitText(o)
	if not (o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox")) or o.TextScaled then return end
	local base = o:GetAttribute("BaseTextSize")
	if not base then
		base = o.TextSize
		o:SetAttribute("BaseTextSize", base)
	end
	local want = base
	if phone then want = math.min(math.max(base, math.ceil(PHONE_MIN_PX / uiScale)), math.floor(base * PHONE_MAX_GROW)) end
	if o.TextSize ~= want then o.TextSize = want end
end
local function rescale()
	local v = refs.gui.AbsoluteSize
	if v.X < 1 or v.Y < 1 then v = workspace.CurrentCamera.ViewportSize end
	uiScale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.45, 3)
	refs.scale.Scale = uiScale
	local wasPhone = phone
	phone = Players.LocalPlayer:GetAttribute("ForcePhoneUI") == true
		or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and math.min(v.X, v.Y) < 500)
	if phone or wasPhone then
		for _, d in ipairs(refs.gui:GetDescendants()) do fitText(d) end
	end
end
refs.gui.DescendantAdded:Connect(function(d)
	if phone then task.defer(fitText, d) end
end)
Players.LocalPlayer:GetAttributeChangedSignal("ForcePhoneUI"):Connect(rescale)
refs.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
rescale()

local function toast(text)
	Sfx.Play(type(text) == "string" and text:find("^Bought") and "Purchase" or "Pop")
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
local function setFirstPerson(on, zoom)
	if on then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = LOBBY_MAX_ZOOM
		player.CameraMinZoomDistance = 0.5
		-- pop back out of the head instead of staying at zoom 0.5
		player.CameraMinZoomDistance = zoom or 10
		task.defer(function() player.CameraMinZoomDistance = 0.5 end)
	end
end

-- RAGDOLL ------------------------------------------------------------------------
-- the furniture piece this player is dragging right now (server marks it DraggedBy)
local function draggedFurniture()
	if not inShift then return end
	for _, shift in ipairs(workspace:GetChildren()) do
		local furn = shift.Name:sub(1, 11) == "ActiveShift" and shift:FindFirstChild("Furniture")
		if furn then
			for _, m in ipairs(furn:GetChildren()) do
				if m:GetAttribute("DraggedBy") == player.UserId then return m end
			end
		end
	end
end
local function rotateFurniture()
	local m = draggedFurniture()
	if m then R.Furniture:FireServer("rotate", m) return true end
end
local function toggleRagdoll()
	Remotes.Ragdoll:FireServer()
end
-- R / Y: only rotates the furniture you are dragging (no more double meaning with ragdoll)
ContextActionService:BindAction("RotateFurniture", function(_, state)
	if state == Enum.UserInputState.Begin and rotateFurniture() then return Enum.ContextActionResult.Sink end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.R, Enum.KeyCode.ButtonY)
refs.rotate.Activated:Connect(rotateFurniture)
refs.ragdoll.Activated:Connect(toggleRagdoll)
-- Q / B / DIVE button = RAGDOLL/DIVE: running in a shift -> belly dive (server checks cooldown);
-- standing still, in the lobby, or already floppy -> ragdoll on/off
local function dive()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local moving = hum and hum.MoveDirection.Magnitude > 0.1
	if inShift and moving and not (char and char:GetAttribute("Ragdolled")) then
		Remotes.Ragdoll:FireServer("dive")
	else
		toggleRagdoll()
	end
end
ContextActionService:BindAction("Dive", function(_, state, input)
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	if input.KeyCode == Enum.KeyCode.ButtonB and not inShift then return Enum.ContextActionResult.Pass end -- B closes lobby windows
	dive()
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
refs.dive.Activated:Connect(dive)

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
			-- tumbling in first person spins the view through furniture: follow from behind instead
			if inShift then setFirstPerson(false, 11) end
		else
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			if inShift then
				task.delay(0.3, function()
					if inShift and not character:GetAttribute("Ragdolled") then setFirstPerson(true) end
				end)
			end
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
end

-- bag load on the toolbar badge: watches the server's bag wherever it is (backpack or hand), so the
-- badge always shows the server's Load/Capacity, never a guess
local watchedBags = setmetatable({}, { __mode = "k" })
local function watchBag(t)
	if t.Name ~= "TrashBag" or watchedBags[t] then return end
	watchedBags[t] = true
	local function upd()
		local load, cap = t:GetAttribute("Load") or 0, t:GetAttribute("Capacity") or 6
		Toolbar.SetBadge("Bag", load .. "/" .. cap, load >= cap and C.red or nil)
		if Toolbar.Selected() == "Bag" then HINTS.show("Bag") end
		refs.bag.Text = ("Bag %d/%d"):format(load, cap)
	end
	upd()
	t:GetAttributeChangedSignal("Load"):Connect(upd)
	t:GetAttributeChangedSignal("Capacity"):Connect(upd)
end
local function watchContainer(container)
	container.ChildAdded:Connect(watchBag)
	for _, t in ipairs(container:GetChildren()) do watchBag(t) end
end
player.CharacterAdded:Connect(watchContainer)
if player.Character then watchContainer(player.Character) end
player.ChildAdded:Connect(function(c) if c:IsA("Backpack") then watchContainer(c) end end)
local bp = player:FindFirstChildOfClass("Backpack")
if bp then watchContainer(bp) end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end

-- One short line for the tool in hand, worded for the device in use.
local function touch() return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled end
local function pad() return UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled end
-- Compact key chips above the toolbar: only the controls of the tool in hand, in the device's own
-- terms (keys on PC, pad buttons on a controller, on-screen button names / gestures on touch).
local function chip(key, action, color)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color or C.navyDeep
	f.BackgroundTransparency = 0.12
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.Size = UDim2.new()
	UI.corner(f, 10)
	UI.pad(f, 6, 4)
	UI.list(f, Enum.FillDirection.Horizontal, 6)
	local k = UI.Text(f, key, 18, C.navyDeep, { BackgroundTransparency = 0, BackgroundColor3 = C.white, LayoutOrder = 1 })
	UI.corner(k, 6)
	UI.pad(k, 6, 1)
	UI.Text(f, action, 19, C.white, { LayoutOrder = 2 })
	f.Parent = refs.toolHint
end
local function bagState()
	local char = player.Character
	local t = (char and char:FindFirstChild("TrashBag")) or player.Backpack:FindFirstChild("TrashBag")
	return t and (t:GetAttribute("Load") or 0) >= (t:GetAttribute("Capacity") or 6)
end
local dragging = false -- set by the furniture watcher below
local draggedModel -- the piece itself, while dragging

-- First person while dragging furniture: the view may not tip down past ~38 degrees (no staring at the
-- floor or pulling the piece into your own feet), and a piece right in front of the eyes turns see-through
-- so tables never fill the screen. The camera module reads cam.CFrame every frame, so the clamp sticks.
do
	local MIN_PITCH, MAX_PITCH = math.rad(-38), math.rad(35)
	local faded = {}
	local function fade(m, on)
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") then p.LocalTransparencyModifier = on and 0.6 or 0 end
		end
		faded[m] = on or nil
	end
	RunService:BindToRenderStep("DragCamera", Enum.RenderPriority.Camera.Value + 1, function()
		for m in pairs(faded) do
			if m ~= draggedModel or not m.Parent then fade(m, false) end
		end
		if not draggedModel or player.CameraMode ~= Enum.CameraMode.LockFirstPerson then return end
		local cam = workspace.CurrentCamera
		local cf = cam.CFrame
		local x, y = cf:ToEulerAnglesYXZ()
		local cx = math.clamp(x, MIN_PITCH, MAX_PITCH)
		if cx ~= x then cam.CFrame = CFrame.new(cf.Position) * CFrame.fromEulerAnglesYXZ(cx, y, 0) end
		local ok, bcf, size = pcall(draggedModel.GetBoundingBox, draggedModel)
		if ok then
			local p = bcf:PointToObjectSpace(cam.CFrame.Position)
			local d = (p:Abs() - size / 2):Max(Vector3.zero).Magnitude -- distance from the eye to the box
			local near = d < 2.5
			if near ~= (faded[draggedModel] == true) then fade(draggedModel, near) end
		end
	end)
end
HINTS = {
	Mop = function() return { { touch() and "HOLD" or pad() and "R2" or "LMB", "Mop" } } end,
	Bag = function()
		if bagState() then return { { "!", "Bag full: empty it at the dumpster", C.red } } end
		return { { touch() and "TAP" or pad() and "R2" or "LMB", "Bag trash" } }
	end,
	Hands = function()
		local c = touch() and { { "GRAB", "Pick up" }, { "DIVE", "Slide" } }
			or pad() and { { "L2", "Grab" }, { "R2", "Throw" }, { "B", "Ragdoll/Dive" } }
			or { { "E", "Grab" }, { "LMB", "Throw" }, { "Q", "Ragdoll/Dive" } }
		-- R is always listed on PC/pad (it only works while dragging furniture, highlighted then)
		if dragging or not touch() then table.insert(c, { touch() and "ROTATE" or pad() and "Y" or "R", dragging and "Rotate furniture!" or "Rotate furniture", dragging and C.green or nil }) end
		return c
	end,
}
function HINTS.show(id)
	for _, ch in ipairs(refs.toolHint:GetChildren()) do
		if ch:IsA("Frame") then ch:Destroy() end
	end
	if not HINTS[id] or id == "show" then return end
	for _, c in ipairs(HINTS[id]()) do chip(c[1], c[2], c[3]) end
end
Toolbar.SelectedChanged:Connect(function(id) HINTS.show(id) end)
-- furniture you are dragging: R / ROTATE turns it (and the chip + touch button appear)
task.spawn(function()
	while true do
		task.wait(0.25)
		draggedModel = inShift and draggedFurniture() or nil
		local now = draggedModel ~= nil
		if now ~= dragging then
			dragging = now
			refs.rotate.Visible = now and touch()
			HINTS.show(Toolbar.Selected())
		end
	end
end)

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
		if not profile.Built[id] then continue end -- only maps that really exist are shown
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
	if not selectedMap or MapConfig.IndexOf(selectedMap) > profile.Highest or not profile.Built[selectedMap] then
		selectedMap = MapConfig.Order[1]
		for i = profile.Highest, 1, -1 do
			if profile.Built[MapConfig.Order[i]] then selectedMap = MapConfig.Order[i] break end
		end
	end
	local cfg = MapConfig.Maps[selectedMap]
	refs.nextName.Text = cfg.Name
	refs.nextInfo.Text = ("Easy %s · Medium %s · Hard %s"):format(fmtTime(Difficulty.Time(selectedMap, "Easy")),
		fmtTime(Difficulty.Time(selectedMap, "Medium")), fmtTime(Difficulty.Time(selectedMap, "Hard")))
	drawMaps()
end

-- SHOP: ShopUI.lua builds and draws the shop window.

-- One lobby window at a time.
local function closeLobbyWindows()
	refs.maps.Visible = false
	ShopUI.Close()
	Matchmaking.Close()
	CosmeticsUI.Close()
	RewardsUI.Close()
	EmotesUI.Close()
	if Settings.IsOpen() then Settings.Close() end
end
local function anyWindowOpen()
	return ShopUI.IsOpen() or refs.maps.Visible or Matchmaking.IsOpen() or Settings.IsOpen() or CosmeticsUI.IsOpen() or RewardsUI.IsOpen() or EmotesUI.IsOpen()
end
local function openShop()
	if inShift then return end
	closeLobbyWindows()
	ShopUI.Open()
end
local function openMatchmaking()
	if inShift then return end
	closeLobbyWindows()
	Matchmaking.Open()
end
refs.shopButton.Activated:Connect(function()
	if ShopUI.IsOpen() then ShopUI.Close() else openShop() end
end)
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
EmotesUI.Build(refs.gui, UI, R, openShop)
refs.emotesButton.Activated:Connect(function()
	local open = not EmotesUI.IsOpen()
	closeLobbyWindows()
	if open and not inShift then EmotesUI.Open() end
end)
refs.timedPill.Activated:Connect(toggleRewards)

-- Lobby chrome: PLAY / next-shift card hide behind any open window (they used to show through),
-- the rewards dot and the play-time pill follow the server's reward state.
RunService.Heartbeat:Connect(function()
	local open = anyWindowOpen()
	refs.play.Visible = not open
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
	ShopUI.SetProfile(p)
	EmotesUI.SetProfile(p)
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
-- Cleaning feedback: each thing cleaned pops a short label; quick successive ones grow a combo
-- with a rising bell. Purely visual: rewards and objectives are decided by the server.
local popLabel = UI.Text(refs.hud, "", 34, C.yellowDark, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Visible = false })
do
	local st = Instance.new("UIStroke")
	st.Color = C.white
	st.Thickness = 3
	st.Parent = popLabel
end
local popScale = Instance.new("UIScale")
popScale.Parent = popLabel
local lastHave, combo, comboAt = nil, 0, 0
local WHAT = { Trash = "TRASH", Stains = "PUDDLE", Furniture = "FURNITURE" }
local function pop(text, color, big)
	popLabel.Text = text
	popLabel.TextColor3 = color or C.title
	popLabel.Visible = true
	popScale.Scale = big and 1.7 or 1.35
	TweenService:Create(popScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = big and 1.15 or 1 }):Play()
	local my = {}
	popLabel:SetAttribute("Token", tostring(my))
	task.delay(big and 1.8 or 1.1, function()
		if popLabel:GetAttribute("Token") == tostring(my) then popLabel.Visible = false end
	end)
end
local function onProgress(objectives)
	if lastHave then
		for i, o in ipairs(objectives) do
			local before = lastHave[i] or 0
			if o.have > before then
				local now = os.clock()
				combo = now - comboAt < 3.5 and combo + 1 or 1
				comboAt = now
				if before < o.need and o.have >= o.need then
					pop("✓ " .. string.upper(o.label) .. " DONE!", C.green, true)
					Sfx.Play("ObjectiveDone")
				elseif combo >= 2 then
					pop(("COMBO x%d!"):format(combo), C.yellowDark)
					local s = Sfx.Play("Combo")
					if s then s.PlaybackSpeed = math.min(2, 1 + 0.08 * (combo - 1)) end
				else
					pop("+1 " .. (WHAT[o.id] or ""))
				end
			end
		end
	end
	lastHave = {}
	for i, o in ipairs(objectives) do lastHave[i] = o.have end
end

Remotes.ShiftStarted.OnClientEvent:Connect(function(info)
	inShift = true
	lastHave, combo = nil, 0
	setFirstPerson(true)
	if typeof(info.look) == "Vector3" then
		-- arrive facing into the room, not wherever the lobby camera happened to point
		task.delay(0.1, function()
			local cam = workspace.CurrentCamera
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + info.look)
		end)
	end
	closeLobbyWindows()
	refs.lobby.Visible, refs.results.Visible = false, false
	refs.hud.Visible = true
	local cap0 = Upgrades.Value(player, "Bag")
	refs.bag.Text = "Bag 0/" .. cap0
	Toolbar.Show(true)
	refs.dive.Visible = UserInputService.TouchEnabled
	Toolbar.SetBadge("Bag", "0/" .. cap0)
	Toolbar.SetBadge("Hands", UserInputService.TouchEnabled and "" or "E")
	Trash.SetActive(true)
	Menu.SetShift(true)
	toast(Difficulty.Levels[info.difficulty].Name .. " shift started! Clean up this mess!")
end)

Remotes.ShiftUpdate.OnClientEvent:Connect(function(s)
	if not inShift then return end
	local pct = math.floor(s.cleanliness * 100)
	refs.clean.Text = pct .. "%"
	refs.clean.TextColor3 = pct >= 90 and C.green or C.ink
	TweenService:Create(refs.cleanFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(s.cleanliness, 1) }):Play()
	refs.timer.Text = s.paused and "PAUSED" or fmtTime(s.timeLeft)
	refs.timer.TextColor3 = s.paused and C.title or s.timeLeft <= 30 and C.red or C.ink
	for i, o in ipairs(s.objectives) do
		local done = o.have >= o.need
		refs.objLines[i].Text = ("%s %s %d/%d"):format(done and "✓" or "○", o.label, math.min(o.have, o.need), o.need)
		refs.objLines[i].TextColor3 = done and C.green or C.ink
	end
	refs.clockOut.Visible = s.canClockOut
	onProgress(s.objectives)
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

-- Shift Complete: panel pops in, the rank medal lands, cash and XP count up from 0 to the exact
-- server amounts, then the buttons appear. Any click on the panel skips straight to the end.
local resultToken
local resultSkip = false
refs.results.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then resultSkip = true end
end)
local function countTo(label, fmt, value, seconds, token)
	local t0 = os.clock()
	while resultToken == token do
		local k = math.min(1, (os.clock() - t0) / seconds)
		k = 1 - (1 - k) ^ 3
		label.Text = fmt(math.floor(value * k + 0.5))
		if k >= 1 then break end
		RunService.RenderStepped:Wait()
	end
	label.Text = fmt(value)
end
-- soft blur behind the results so the frozen room reads as background, not as a hang
do
	local blur = Instance.new("BlurEffect")
	blur.Name = "ResultsBlur"
	blur.Size = 0
	blur.Parent = game:GetService("Lighting")
	refs.results:GetPropertyChangedSignal("Visible"):Connect(function()
		TweenService:Create(blur, TweenInfo.new(0.25), { Size = refs.results.Visible and 14 or 0 }):Play()
	end)
end
local RANK_COLOR = { S = Color3.fromHex("FFC72C"), A = Color3.fromHex("FFB21E"), B = Color3.fromHex("4DB0FF"), F = Color3.fromHex("EF5157") }

Remotes.ShiftResult.OnClientEvent:Connect(function(r)
	leaveShiftUI()
	Sfx.Play(r.success and "ShiftSuccess" or "ShiftFail")
	refs.results.Visible = true
	local token = {}
	resultToken = token
	resultSkip = false
	local rows = { "Cleanliness", "Objectives", "Time remaining", "Cash earned", "XP earned" }
	local resScale = refs.results:FindFirstChildOfClass("UIScale")
	resScale.Scale = 0.6
	TweenService:Create(resScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local col = RANK_COLOR[r.rank] or RANK_COLOR.B
	refs.resBadge.BackgroundColor3 = col
	refs.resHalo.BackgroundColor3 = col
	local badgeScale = refs.resBadge:FindFirstChildOfClass("UIScale")
	badgeScale.Scale = 0
	refs.resBtns.Visible = false
	refs.resAgain.Text = "PLAY AGAIN"
	refs.resAgain.Active = true
	refs.resSkip.Visible = true
	for _, k in ipairs(rows) do refs.resRows[k].Parent.Visible = false end
	refs.resBanner.Visible = false
	task.spawn(function()
		local function wait(s) if not resultSkip and resultToken == token then task.wait(s) end end
		wait(0.35)
		if resultToken ~= token then return end
		TweenService:Create(badgeScale, TweenInfo.new(resultSkip and 0 or 0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		refs.resBadge.Rotation = resultSkip and 0 or -12
		TweenService:Create(refs.resBadge, TweenInfo.new(resultSkip and 0 or 0.5, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
		if not resultSkip then Sfx.Play("Reward") end
		wait(0.45)
		for _, k in ipairs(rows) do
			if resultToken ~= token then return end
			refs.resRows[k].Parent.Visible = true
			if k == "Cash earned" or k == "XP earned" then
				local value = k == "Cash earned" and r.cash or r.xp
				local label = refs.resRows[k]
				local final = label.Text
				if resultSkip then label.Text = final else
					countTo(label, function(n) return (final:gsub("%d+", tostring(n), 1)) end, value, 0.9, token)
					label.Text = final
				end
			else
				wait(0.15)
			end
		end
		if resultToken ~= token then return end
		refs.resBanner.Visible = r.unlocked ~= nil or not r.success
		refs.resBtns.Visible = true
		refs.resSkip.Visible = false
	end)

	refs.resTitle.Text = r.success and "SHIFT COMPLETE!" or "SHIFT FAILED"
	refs.resTitle.TextColor3 = r.success and C.white or C.red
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
	refs.resRows["Cash earned"].Text = "+$ " .. r.cash .. mult .. ((r.style or 0) > 0 and ("  (style +$" .. r.style .. ")") or "")
	refs.resRows["XP earned"].Text = "+" .. r.xp .. " XP" .. mult .. (r.levelsGained > 0 and "  LEVEL UP!" or "")
	refs.resBanner.BackgroundColor3 = r.success and C.green or C.navyLight
	refs.resBanner.TextColor3 = r.success and C.navyDeep or C.ink
	refs.resBanner.Text = r.unlocked and ("🔓 " .. r.unlocked .. " unlocked!") or "Map not completed. Try again!"
end)
refs.resLobby.Activated:Connect(function() Remotes.ReturnLobby:FireServer() end)

-- STYLE POPUPS: the server awards style cash (slides, trick shots, combos); this only shows it
do
	local slot = 0
	R.Style.OnClientEvent:Connect(function(label, points)
		if type(label) ~= "string" or type(points) ~= "number" then return end
		slot = (slot + 1) % 3
		local t = UI.Text(refs.gui, label .. "  +$" .. points, 34, C.sticker or C.title, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.3 + slot * 0.06, 0), ZIndex = 40,
			Size = UDim2.fromOffset(420, 48), Rotation = math.random(-6, 6) })
		if not t:FindFirstChildOfClass("UIStroke") then
			local st = Instance.new("UIStroke")
			st.Thickness = 3
			st.Color = C.outline or C.navyDeep
			st.Parent = t
		end
		local sc = Instance.new("UIScale")
		sc.Scale = 0.3
		sc.Parent = t
		Sfx.Play("Pop")
		TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		task.delay(1.1, function()
			TweenService:Create(t, TweenInfo.new(0.5), { Position = t.Position - UDim2.fromOffset(0, 40), TextTransparency = 1 }):Play()
			for _, st in ipairs(t:GetChildren()) do
				if st:IsA("UIStroke") then TweenService:Create(st, TweenInfo.new(0.5), { Transparency = 1 }):Play() end
			end
			task.delay(0.55, function() t:Destroy() end)
		end)
	end)
end
refs.resAgain.Activated:Connect(function()
	if not refs.resAgain.Active then return end
	refs.resAgain.Active = false
	refs.resAgain.Text = "WAITING..."
	R.PlayAgain:FireServer()
end)

Remotes.ShiftEnded.OnClientEvent:Connect(function()
	inShift = false
	leaveShiftUI()
	refs.results.Visible = false
	refs.lobby.Visible = true
	R.Party:FireServer("refresh") -- get the open-party list again
end)

Remotes.Notify.OnClientEvent:Connect(toast)

-- VIP pass: gold [VIP] tag in front of the chat messages of VIP players (the server sets the attribute).
local TextChatService = game:GetService("TextChatService")
TextChatService.OnIncomingMessage = function(msg)
	local src = msg.TextSource and Players:GetPlayerByUserId(msg.TextSource.UserId)
	if src and src:GetAttribute("VIP") then
		local props = Instance.new("TextChatMessageProperties")
		props.PrefixText = '<font color="#FFC72C">[VIP]</font> ' .. msg.PrefixText
		return props
	end
end
