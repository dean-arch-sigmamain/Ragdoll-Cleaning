-- Settings menu (Figma "SC/Settings Slider", "SC/Toggle Switch") and applying settings locally:
-- mouse sensitivity, SoundGroup volumes, day/night lighting, effects. Changes apply at once and
-- are sent to the server 1.5 s after the last change (one save request per burst of slider moves).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SettingsConfig = require(ReplicatedStorage.Shared.SettingsConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)

local Settings = {}
local player = Players.LocalPlayer
local current = SettingsConfig.Sanitize(nil)
local remote, UI, C
local panel
local controls = {} -- [key] = function(value) redraws that control
local changed = Instance.new("BindableEvent")
Settings.Changed = changed.Event

-- DAY / NIGHT -------------------------------------------------------------------------------
-- Two fixed lighting modes, nothing in between: the time of day never moves on its own.
-- Every value is set explicitly (not "whatever the place had"), so the lobby and every map look the
-- same in the same mode, and anything that nudges the clock is put straight back.
local RGB = Color3.fromRGB
local PRESETS = {
	Day = {
		-- warm key light, cool fill: shadows lean blue, lit faces lean warm; a light grade adds depth
		Lighting = { ClockTime = 14, Brightness = 2.3, Ambient = RGB(118, 124, 146), OutdoorAmbient = RGB(146, 152, 170),
			ExposureCompensation = 0, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 0.8,
			ColorShift_Top = RGB(255, 236, 208), ColorShift_Bottom = RGB(0, 0, 0), GlobalShadows = true },
		Bloom = { Intensity = 0.35, Size = 20, Threshold = 2.4 },
		SunRays = true, Tint = { TintColor = RGB(255, 247, 236), Saturation = 0.1, Contrast = 0.1, Brightness = 0.01 }, Lamps = false,
		-- light warm haze: depth in big rooms without hiding anything (cheap on phones, no extra lights)
		Atmosphere = { Density = 0.26, Offset = 0.05, Color = RGB(236, 226, 206), Decay = RGB(128, 138, 170), Glare = 0, Haze = 0.8 },
	},
	Night = {
		Lighting = { ClockTime = 0, Brightness = 1, Ambient = RGB(84, 90, 124), OutdoorAmbient = RGB(62, 70, 106),
			ExposureCompensation = 0, EnvironmentDiffuseScale = 0.8, EnvironmentSpecularScale = 0.4,
			ColorShift_Top = RGB(190, 205, 255), ColorShift_Bottom = RGB(0, 0, 0), GlobalShadows = true },
		Bloom = { Intensity = 0.5, Size = 22, Threshold = 2 },
		SunRays = false, Tint = { TintColor = RGB(214, 224, 255), Saturation = -0.08, Contrast = 0.06, Brightness = 0 }, Lamps = true,
		Atmosphere = { Density = 0.3, Offset = 0.05, Color = RGB(92, 102, 140), Decay = RGB(40, 46, 82), Glare = 0, Haze = 1.2 },
	},
}
Settings.LightingPresets = PRESETS
local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "Grade" -- colour grade for the current mode (both modes have one)
tint.Enabled = false
tint.Parent = Lighting
local mode = "Day"
local applying = false
local function lampLight(on)
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Light") and d:GetAttribute("NightLight") then d.Enabled = on end
	end
end
workspace.DescendantAdded:Connect(function(d) -- maps loaded later (shifts) follow the current mode
	if d:IsA("Light") and d:GetAttribute("NightLight") then d.Enabled = PRESETS[mode].Lamps end
end)
local function applyDayNight(m)
	mode = PRESETS[m] and m or "Day"
	local p = PRESETS[mode]
	applying = true
	for k, v in pairs(p.Lighting) do Lighting[k] = v end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Parent = Lighting
	end
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	for k, v in pairs(p.Atmosphere) do atmo[k] = v end
	if bloom then for k, v in pairs(p.Bloom) do bloom[k] = v end end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then rays.Enabled = p.SunRays end
	tint.Enabled = p.Tint ~= nil
	for k, v in pairs(p.Tint or {}) do tint[k] = v end
	lampLight(p.Lamps)
	applying = false
end
-- no day/night cycle: if anything moves the clock or brightness, snap back to the chosen mode
for _, prop in ipairs({ "ClockTime", "Brightness", "Ambient", "OutdoorAmbient" }) do
	Lighting:GetPropertyChangedSignal(prop):Connect(function()
		if not applying and Lighting[prop] ~= PRESETS[mode].Lighting[prop] then task.defer(applyDayNight, mode) end
	end)
end

-- CAMERA SENSITIVITY ----------------------------------------------------------------------------
-- The PlayerModule camera reads rotation from the CameraRotationAction input action; each binding's
-- Scale is set by the PlayerModule from the Roblox menu sensitivity (UserGameSettings).
-- UserInputService.MouseDeltaSensitivity is never read by that camera, so it did nothing.
-- We multiply the bindings' Scale by our slider, and put it back whenever the PlayerModule resets it.
local StarterPlayer = game:GetService("StarterPlayer")
local UserGameSettings = UserSettings():GetService("UserGameSettings")
local POINTER = { MouseBinding = true, TrackpadBinding = true, TouchBinding = true }
local STICK = { GamepadBinding = true, MicroGamepadBinding = true }
local rotationAction
local watched = {}
local keyBase = {} -- arrow-key turn speed is a fixed PlayerModule value: remember it once
local function wantScale(binding)
	local mult = SettingsConfig.MouseMultiplier(current.Sensitivity)
	if POINTER[binding.Name] then return UserGameSettings.MouseSensitivity * mult end
	if STICK[binding.Name] then return UserGameSettings.GamepadCameraSensitivity * mult end
	if binding.Name == "KeyboardBinding" then
		keyBase[binding] = keyBase[binding] or binding.Scale
		return keyBase[binding] * mult
	end
end
local function fixBinding(b)
	local want = wantScale(b)
	if want and math.abs(b.Scale - want) > 1e-4 then b.Scale = want end
end
local function findRotationAction()
	if rotationAction and rotationAction.Parent then return rotationAction end
	local ps = player:FindFirstChild("PlayerScripts")
	rotationAction = (ps and ps:FindFirstChild("CameraRotationAction", true)) or StarterPlayer:FindFirstChild("CameraRotationAction", true)
	return rotationAction
end
local function applySensitivity()
	local action = findRotationAction()
	if not action then
		-- older PlayerModule without input actions reads mouse deltas directly
		UserInputService.MouseDeltaSensitivity = SettingsConfig.MouseMultiplier(current.Sensitivity)
		return false
	end
	for _, b in ipairs(action:GetChildren()) do
		if b:IsA("InputBinding") then
			fixBinding(b)
			if not watched[b] then
				watched[b] = true
				b:GetPropertyChangedSignal("Scale"):Connect(function() fixBinding(b) end)
			end
		end
	end
	return true
end
UserGameSettings:GetPropertyChangedSignal("MouseSensitivity"):Connect(function() task.defer(applySensitivity) end)
UserGameSettings:GetPropertyChangedSignal("GamepadCameraSensitivity"):Connect(function() task.defer(applySensitivity) end)
player.CharacterAdded:Connect(function() task.defer(applySensitivity) end)
-- the camera's input actions are created by the PlayerModule a moment after join
task.spawn(function()
	for _ = 1, 60 do
		if applySensitivity() then return end
		task.wait(0.5)
	end
end)

local function apply()
	applySensitivity()
	local master = Sfx.Group("SFX") and Sfx.Group("SFX").Parent
	if master then
		master.Volume = current.Master
		Sfx.Group("Music").Volume = current.Music
		Sfx.Group("SFX").Volume = current.SFX
		Sfx.Group("UI").Volume = current.SFX
	end
	applyDayNight(current.DayNight)
	applying = true
	Lighting.GlobalShadows = current.Quality == "High"
	applying = false
	player:SetAttribute("CameraShake", current.CameraShake)
	changed:Fire(current)
end

function Settings.Get(key)
	return current[key]
end

local saveToken = 0
local function set(key, value)
	if current[key] == value then return end
	current[key] = value
	current = SettingsConfig.Sanitize(current)
	apply()
	saveToken += 1
	local my = saveToken
	task.delay(1.5, function()
		if my == saveToken then remote:FireServer(current) end
	end)
end

-- Values from the saved profile (join, or after the server answered).
function Settings.Load(t)
	current = SettingsConfig.Sanitize(t)
	apply()
	for key, draw in pairs(controls) do draw(current[key]) end
end

-- CONTROLS -----------------------------------------------------------------------------------
local ROW_W = 680
local function row(parent, order, label)
	local r = Instance.new("Frame")
	r.Name = label
	r.BackgroundTransparency = 1
	r.Size = UDim2.fromOffset(ROW_W, 44)
	r.LayoutOrder = order
	r.Parent = parent
	UI.Text(r, label, 19, C.ink, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
	return r
end

-- Slider 0..1 (Figma SC/Settings Slider): track, glossy fill, knob; mouse, touch and gamepad.
local function slider(parent, order, label, key, fmt)
	local r = row(parent, order, label)
	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = C.track
	track.AnchorPoint = Vector2.new(1, 0.5)
	track.Position = UDim2.new(1, -70, 0.5, 0)
	track.Size = UDim2.fromOffset(260, 14)
	UI.corner(track, 7)
	track.Parent = r
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = C.yellow
	fill.BorderSizePixel = 0
	UI.corner(fill, 7)
	UI.sheen(fill, 0.4)
	fill.Parent = track
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(26, 26)
	knob.BackgroundColor3 = C.white
	UI.corner(knob, 13)
	UI.stroke(knob, C.yellowDark, 3)
	knob.Parent = track
	local value = UI.Text(r, "", 17, C.title, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
	local function draw(v)
		fill.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.fromScale(v, 0.5)
		value.Text = fmt(v)
	end
	controls[key] = draw
	local dragging = false
	local function at(x)
		local v = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		v = math.floor(v * 20 + 0.5) / 20 -- 5% steps
		draw(v)
		set(key, v)
	end
	track.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			at(i.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			at(i.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
	-- gamepad: select the track and push the thumbstick left/right
	track.SelectionGained:Connect(function() track.BackgroundColor3 = C.border end)
	track.SelectionLost:Connect(function() track.BackgroundColor3 = C.track end)
	UserInputService.InputBegan:Connect(function(i)
		if game:GetService("GuiService").SelectedObject ~= track then return end
		local step = (i.KeyCode == Enum.KeyCode.DPadRight and 0.05) or (i.KeyCode == Enum.KeyCode.DPadLeft and -0.05)
		if step then
			local v = math.clamp(current[key] + step, 0, 1)
			draw(v)
			set(key, v)
		end
	end)
	draw(current[key])
end

-- Toggle switch (Figma SC/Toggle Switch): pill with a sliding knob.
local function toggle(parent, order, label, key)
	local r = row(parent, order, label)
	local pill = Instance.new("TextButton")
	pill.Text = ""
	pill.AutoButtonColor = false
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position = UDim2.new(1, 0, 0.5, 0)
	pill.Size = UDim2.fromOffset(70, 34)
	UI.corner(pill, 17)
	UI.stroke(pill, C.border, 2)
	UI.sheen(pill, 0.5)
	pill.Parent = r
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.Size = UDim2.fromOffset(26, 26)
	knob.BackgroundColor3 = C.white
	UI.corner(knob, 13)
	knob.Parent = pill
	local function draw(on)
		pill.BackgroundColor3 = on and C.yellow or C.gray
		TweenService:Create(knob, TweenInfo.new(0.12), { Position = UDim2.new(0, on and 40 or 4, 0.5, 0) }):Play()
	end
	controls[key] = draw
	pill.MouseEnter:Connect(UI.HoverClick)
	pill.Activated:Connect(function()
		UI.PressClick()
		set(key, not current[key])
		draw(current[key])
	end)
	draw(current[key])
end

-- Option selector (Day/Night, Low/High, Off/Low/Medium/High).
local function choice(parent, order, label, key, options)
	local r = row(parent, order, label)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(1, 0.5)
	holder.Position = UDim2.new(1, 0, 0.5, 0)
	holder.Size = UDim2.fromOffset(#options * 66, 44)
	holder.Parent = r
	UI.list(holder, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Right)
	local buttons = {}
	local function draw(v)
		for opt, b in pairs(buttons) do
			b.BackgroundColor3 = opt == v and C.yellow or C.navyLight
			b.TextColor3 = opt == v and C.navyDeep or C.ink
		end
	end
	for i, opt in ipairs(options) do
		local b = UI.Button(holder, string.upper(opt), 15, C.navyLight, C.ink, { LayoutOrder = i })
		b.Activated:Connect(function()
			set(key, opt)
			draw(opt)
		end)
		buttons[opt] = b
	end
	controls[key] = draw
	draw(current[key])
end

function Settings.Build(gui, ui, settingsRemote)
	UI, C, remote = ui, ui.Colors, settingsRemote
	panel = UI.Panel(gui, "Settings", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 30,
	})
	panel:FindFirstChildOfClass("UIPadding"):Destroy()
	UI.pad(panel, 30, 22)
	UI.list(panel, nil, 4)
	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.Size = UDim2.fromOffset(ROW_W, 50)
	head.LayoutOrder = 0
	head.Parent = panel
	UI.Text(head, "SETTINGS", 30, C.title, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
	UI.Bubbles(head, { { ROW_W - 150, 4, 20 }, { ROW_W - 118, 28, 12 }, { ROW_W - 182, 26, 9 } }, 1, C.yellow)
	local close = UI.Button(head, "X", 18, C.red, C.white, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
	close.Activated:Connect(function() Settings.Close() end)
	local pct = function(v) return math.floor(v * 100 + 0.5) .. "%" end
	local function section(order, text)
		UI.Text(panel, text, 14, C.grayLight, { LayoutOrder = order, Font = Enum.Font.GothamBold })
	end
	section(1, "CAMERA")
	slider(panel, 2, "Camera sensitivity", "Sensitivity", function(v)
		return v < 0.34 and "LOW" or v > 0.66 and "HIGH" or "MEDIUM"
	end)
	choice(panel, 3, "First-Person Wobble / Camera Shake", "CameraShake", { "Off", "Low", "Medium", "High" })
	toggle(panel, 4, "Auto camera recovery after ragdoll", "RagdollCamRecover")
	section(5, "AUDIO")
	slider(panel, 6, "Master volume", "Master", pct)
	slider(panel, 7, "Music volume", "Music", pct)
	slider(panel, 8, "Sound effects volume", "SFX", pct)
	section(9, "VISUALS")
	choice(panel, 10, "Day / Night", "DayNight", { "Day", "Night" })
	toggle(panel, 11, "Screen effects", "ScreenEffects")
	choice(panel, 12, "Graphics quality", "Quality", { "Low", "High" })
	toggle(panel, 13, "Vibration (controller)", "Vibration")
	apply()
	return panel
end

local onClose
function Settings.Open(closeCallback)
	onClose = closeCallback
	panel.Visible = true
	Sfx.Play("MenuOpen")
	-- solo shift: ask the server to pause the timer (it ignores this in multiplayer / outside a shift)
	local pause = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Pause")
	if pause then pause:FireServer(true) end
end

function Settings.Close()
	if not panel.Visible then return end
	panel.Visible = false
	Sfx.Play("MenuClose")
	local pause = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Pause")
	if pause then pause:FireServer(false) end
	if onClose then onClose() end
end

function Settings.IsOpen()
	return panel.Visible
end

return Settings
