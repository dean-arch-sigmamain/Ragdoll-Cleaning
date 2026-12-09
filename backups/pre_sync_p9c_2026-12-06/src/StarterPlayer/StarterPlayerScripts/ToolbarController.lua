-- Custom toolbar (Figma "SC/Toolbar Slot") replacing the Roblox backpack bar during a shift.
-- PC: keys 1-3, controller: L1/R1, mobile: tap (bigger slots). Each slot shows its key, a status
-- badge (bag load, "E" for hands) and a cooldown sweep.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")

local Toolbar = {}
local player = Players.LocalPlayer
local UI, C
local bar
local slots = {} -- [id] = { button, face, lip, scale, badge, cooldown, icon, name }
local order = {}
local selected = "Hands"
local selectedChanged = Instance.new("BindableEvent")
Toolbar.SelectedChanged = selectedChanged.Event

local DEFS = {
	{ id = "Mop", icon = "🧹", name = "MOP", key = "1", tool = "Mop" },
	{ id = "Bag", icon = "🗑️", name = "BAG", key = "2", tool = "TrashBag" },
	{ id = "Hands", icon = "✋", name = "GRAB", key = "3" },
}

local function draw()
	for id, s in pairs(slots) do
		local on = id == selected
		s.face.BackgroundColor3 = on and C.yellow or C.navy
		s.lip.BackgroundColor3 = UI.shade(on and C.yellow or C.navyLight, -0.25)
		s.name.TextColor3 = on and C.navyDeep or C.ink
		s.key.TextColor3 = on and C.navyDeep or C.grayLight
		TweenService:Create(s.scale, TweenInfo.new(0.1), { Scale = on and 1.1 or 1 }):Play()
	end
end

local function toolNamed(name)
	local char = player.Character
	return (char and char:FindFirstChild(name)) or player.Backpack:FindFirstChild(name)
end

function Toolbar.Select(id)
	if not slots[id] then return end
	selected = id
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		local def = slots[id].def
		local tool = def.tool and toolNamed(def.tool)
		if tool then hum:EquipTool(tool) else hum:UnequipTools() end
	end
	draw()
	selectedChanged:Fire(id)
end

function Toolbar.Selected()
	return selected
end

function Toolbar.SetBadge(id, text, color)
	local s = slots[id]
	if s then
		s.badge.BackgroundColor3 = color or C.green
		s.badge.Text = text or ""
		s.badge.Visible = text ~= nil and text ~= ""
	end
end

-- frac 1 = just used, 0 = ready
function Toolbar.Cooldown(id, seconds)
	local s = slots[id]
	if not s then return end
	s.cooldown.Size = UDim2.fromScale(1, 1)
	s.cooldown.Visible = true
	local tw = TweenService:Create(s.cooldown, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 0) })
	tw.Completed:Connect(function() s.cooldown.Visible = false end)
	tw:Play()
end

function Toolbar.Show(on)
	bar.Visible = on
	if on then Toolbar.Select("Hands") end
end

local function makeSlot(def, i, size)
	local b = Instance.new("TextButton")
	b.Name = def.id
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.LayoutOrder = i
	b.Size = UDim2.fromOffset(size, size + UI.LIP)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.Position = UDim2.fromOffset(0, UI.LIP)
	lip.Size = UDim2.new(1, 0, 1, -UI.LIP)
	UI.corner(lip, 16)
	lip.Parent = b
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BorderSizePixel = 0
	face.Size = UDim2.new(1, 0, 1, -UI.LIP)
	face.ClipsDescendants = true
	UI.corner(face, 16)
	UI.stroke(face, C.border, 3)
	UI.sheen(face, 1)
	UI.gloss(face, 8, 0.3, 0.45)
	face.Parent = b
	local icon = UI.Text(face, def.icon, math.floor(size * 0.42), C.ink, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.fromScale(1, 0.6), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
	})
	local name = UI.Text(face, def.name, 13, C.ink, {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), ZIndex = 3,
	})
	local key = UI.Text(face, def.key, 13, C.grayLight, { Position = UDim2.fromOffset(7, 4), ZIndex = 3 })
	key.Visible = not UserInputService.TouchEnabled
	local badge = UI.Text(b, "", 13, C.navyDeep, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -6), BackgroundTransparency = 0,
		BackgroundColor3 = C.green, Visible = false, ZIndex = 5,
	})
	UI.corner(badge, 8)
	UI.pad(badge, 6, 2)
	local cd = Instance.new("Frame")
	cd.Name = "Cooldown"
	cd.AnchorPoint = Vector2.new(0, 1)
	cd.Position = UDim2.fromScale(0, 1)
	cd.BackgroundColor3 = C.track
	cd.BackgroundTransparency = 0.35
	cd.BorderSizePixel = 0
	cd.Visible = false
	cd.ZIndex = 4
	cd.Parent = face
	-- hover lifts the face, press sinks it into the lip
	local hovering, down = false, false
	local function state()
		TweenService:Create(face, TweenInfo.new(0.08), { Position = UDim2.fromOffset(0, down and UI.LIP - 2 or hovering and -3 or 0) }):Play()
	end
	b.MouseEnter:Connect(function() hovering = true state() UI.HoverClick() end)
	b.MouseLeave:Connect(function() hovering, down = false, false state() end)
	b.MouseButton1Down:Connect(function() down = true state() UI.PressClick() end)
	b.MouseButton1Up:Connect(function() down = false state() end)
	b.Activated:Connect(function() Toolbar.Select(def.id) end)
	b.Parent = bar
	slots[def.id] = { def = def, button = b, face = face, lip = lip, scale = scale, badge = badge, cooldown = cd, icon = icon, name = name, key = key }
	table.insert(order, def.id)
end

function Toolbar.Build(gui, ui)
	UI, C = ui, ui.Colors
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	bar = Instance.new("Frame")
	bar.Name = "Toolbar"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -14)
	bar.AutomaticSize = Enum.AutomaticSize.XY
	bar.Visible = false
	bar.Parent = gui
	UI.list(bar, Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center)
	local size = UserInputService.TouchEnabled and 86 or 70 -- easy thumb targets on phones
	for i, def in ipairs(DEFS) do makeSlot(def, i, size) end

	-- PC keys and controller bumpers
	ContextActionService:BindAction("ToolbarKeys", function(_, st, input)
		if st ~= Enum.UserInputState.Begin or not bar.Visible then return Enum.ContextActionResult.Pass end
		local k = input.KeyCode
		if k == Enum.KeyCode.One then Toolbar.Select("Mop")
		elseif k == Enum.KeyCode.Two then Toolbar.Select("Bag")
		elseif k == Enum.KeyCode.Three then Toolbar.Select("Hands")
		else
			local i = table.find(order, selected) or 1
			i = (i + (k == Enum.KeyCode.ButtonR1 and 1 or -1) - 1) % #order + 1
			Toolbar.Select(order[i])
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)

	-- keep the highlight right when a tool is equipped some other way (respawn, server)
	local function watch(char)
		char.ChildAdded:Connect(function(t)
			if not t:IsA("Tool") then return end
			for id, s in pairs(slots) do
				if s.def.tool == t.Name and selected ~= id then selected = id draw() end
			end
		end)
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then watch(player.Character) end
	draw()
end

return Toolbar
