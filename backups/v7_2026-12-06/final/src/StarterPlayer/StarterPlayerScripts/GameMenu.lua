-- In-shift menu and cursor unlock. First person stays on; TAB (controller: Select, mobile: MENU)
-- only frees the mouse so buttons can be clicked. Opening the menu stops your own movement, but
-- the shift timer keeps running for everyone: extra time can only be bought, never paused for.
local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shop = require(ReplicatedStorage.Shared.MonetizationConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)

local Menu = {}
local player = Players.LocalPlayer
local UI, C, R, Settings
local panel, modal, extraInfo, extraCash, extraRobux, clockOut, timerLine
local inShift = false
local open = false
local canClockOut = false

local function controls(on)
	local ok, pm = pcall(function()
		return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
	end)
	if ok and pm then
		if on then pm:Enable() else pm:Disable() end
	end
end

-- A visible Modal button is the engine's way to free the mouse in first person without
-- touching the camera mode, so the view stays exactly where it was.
local function setCursorFree(on)
	modal.Visible = on
	UserInputService.MouseIconEnabled = true
end

function Menu.IsOpen()
	return open
end

function Menu.Open()
	if open or not inShift then return end
	open = true
	panel.Visible = true
	setCursorFree(true)
	controls(false)
	clockOut.Visible = canClockOut
	Sfx.Play("MenuOpen")
	if UserInputService.GamepadEnabled then GuiService.SelectedObject = panel:FindFirstChild("RESUME", true) end
end

function Menu.Close()
	if not open then return end
	open = false
	panel.Visible = false
	if Settings.IsOpen() then Settings.Close() end
	setCursorFree(false)
	controls(true)
	GuiService.SelectedObject = nil
	Sfx.Play("MenuClose")
end

function Menu.Toggle()
	if open then Menu.Close() else Menu.Open() end
end

function Menu.SetShift(on)
	inShift = on
	-- the built-in player list also listens to TAB; hide it during a shift so TAB is ours
	pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not on) end)
	if not on then Menu.Close() end
	Menu.mobileButton.Visible = on and UserInputService.TouchEnabled
	Menu.tabHint.Visible = on and not UserInputService.TouchEnabled
end

-- s = ShiftUpdate data
function Menu.Update(s)
	canClockOut = s.canClockOut
	timerLine.Text = ("⏱ %d:%02d left · the timer keeps running while this menu is open"):format(s.timeLeft // 60, s.timeLeft % 60)
	timerLine.TextColor3 = s.timeLeft <= 30 and C.red or C.ink
	if open then clockOut.Visible = canClockOut end
	local left = Shop.ExtraTime.MaxPerShift - (s.extraBought or 0)
	extraInfo.Text = ("+%d seconds on the shift timer for the whole team · %d left this shift"):format(Shop.ExtraTime.Seconds, math.max(0, left))
	extraCash.Active = left > 0
	extraCash.BackgroundColor3 = left > 0 and C.yellow or C.gray
	local robux = Shop.Products.ExtraTime
	extraRobux.Visible = robux.Id ~= 0 -- only shown once the product really exists
	extraRobux.Text = "R$"
	extraRobux.Active = left > 0 and robux.Id ~= 0
	extraRobux.BackgroundColor3 = extraRobux.Active and C.yellow or C.gray
end

function Menu.Build(gui, ui, remotes, settings)
	UI, C, R, Settings = ui, ui.Colors, remotes, settings
	modal = Instance.new("TextButton")
	modal.Name = "CursorUnlock"
	modal.Modal = true
	modal.Text = ""
	modal.BackgroundTransparency = 1
	modal.Size = UDim2.fromOffset(0, 0)
	modal.Visible = false
	modal.Parent = gui

	panel = UI.Panel(gui, "GameMenu", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = 25,
	})
	panel:FindFirstChildOfClass("UIPadding"):Destroy()
	UI.pad(panel, 30, 24)
	UI.list(panel, nil, 12, Enum.HorizontalAlignment.Center)
	UI.Text(panel, "MENU", 30, C.title, { LayoutOrder = 1 })
	timerLine = UI.Text(panel, "The shift timer keeps running!", 17, C.ink, { LayoutOrder = 2, Font = Enum.Font.GothamBold })
	local resume = UI.Button(panel, "RESUME [TAB]", 22, C.yellow, C.navyDeep, { LayoutOrder = 3 })
	resume.Name = "RESUME"
	resume.Activated:Connect(Menu.Close)
	local settingsBtn = UI.Button(panel, "SETTINGS", 20, C.navyLight, C.ink, { LayoutOrder = 4 })
	settingsBtn.Activated:Connect(function()
		panel.Visible = false
		Settings.Open(function() if open then panel.Visible = true end end)
	end)

	-- Extra Time card (Figma "SC/Extra Time Card")
	local card = Instance.new("Frame")
	card.Name = "ExtraTime"
	card.BackgroundColor3 = C.white
	card.AutomaticSize = Enum.AutomaticSize.XY
	card.LayoutOrder = 5
	UI.corner(card, 16)
	UI.stroke(card, C.yellowDark, 3)
	UI.sheen(card, 1)
	UI.pad(card, 16, 12)
	UI.list(card, nil, 8, Enum.HorizontalAlignment.Center)
	card.Parent = panel
	local pic = Instance.new("ImageLabel")
	pic.Image = Shop.Products.ExtraTime.Icon
	pic.Size = UDim2.fromOffset(64, 64)
	pic.BackgroundTransparency = 1
	pic.LayoutOrder = 0
	UI.corner(pic, 12)
	pic.Parent = card
	UI.Text(card, "EXTRA TIME", 22, C.title, { LayoutOrder = 1 })
	extraInfo = UI.Text(card, "", 14, C.grayLight, { LayoutOrder = 2, Font = Enum.Font.GothamMedium })
	local buy = Instance.new("Frame")
	buy.BackgroundTransparency = 1
	buy.AutomaticSize = Enum.AutomaticSize.XY
	buy.LayoutOrder = 3
	buy.Parent = card
	UI.list(buy, Enum.FillDirection.Horizontal, 10)
	extraCash = UI.Button(buy, ("$ %d"):format(Shop.ExtraTime.Cash), 18, C.yellow, C.navyDeep, { LayoutOrder = 1 })
	extraRobux = UI.Button(buy, "R$", 18, C.gray, C.ink, { LayoutOrder = 2, Visible = Shop.Products.ExtraTime.Id ~= 0 })
	local busy = false
	extraCash.Activated:Connect(function()
		if busy or not extraCash.Active then return end
		busy = true -- one request in flight; the server also rate-limits
		R.BuyExtraTime:FireServer()
		task.delay(1.5, function() busy = false end)
	end)
	extraRobux.Activated:Connect(function()
		if extraRobux.Active then R.ShopPrompt:FireServer("Product", "ExtraTime") end
	end)

	clockOut = UI.Button(panel, "CLOCK OUT", 20, C.yellow, C.navyDeep, { LayoutOrder = 6, Visible = false })
	clockOut.Activated:Connect(function()
		R.ClockOut:FireServer()
		Menu.Close()
	end)

	Menu.mobileButton = UI.Button(gui, "MENU", 16, C.yellow, C.navyDeep, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 90), Visible = false,
	})
	Menu.mobileButton.Activated:Connect(Menu.Toggle)
	Menu.tabHint = UI.Text(gui, "TAB: cursor & menu", 13, C.grayLight, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 92), Visible = false, Font = Enum.Font.GothamMedium,
	})

	ContextActionService:BindActionAtPriority("CursorMenu", function(_, st)
		if st ~= Enum.UserInputState.Begin or not inShift then return Enum.ContextActionResult.Pass end
		Menu.Toggle()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonSelect)
	-- TAB via UserInputService: the core scripts mark it as processed, so do not skip processed input here
	UserInputService.InputBegan:Connect(function(i)
		if i.KeyCode == Enum.KeyCode.Tab and inShift and not UserInputService:GetFocusedTextBox() then Menu.Toggle() end
	end)
end

return Menu
