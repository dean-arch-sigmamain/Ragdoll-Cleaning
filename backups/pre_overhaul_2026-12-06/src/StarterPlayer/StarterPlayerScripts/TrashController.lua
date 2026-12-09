-- Picking up, carrying and throwing trash (client side). The client only aims and asks:
-- the server checks range and ownership and sets the throw speed. While carrying, this client owns
-- the item's physics and steers the server-made AlignPosition, so it follows the camera smoothly
-- and still bumps into walls and furniture.
-- PC: E grab/drop, left click throw (tap = camera throw, hold = charged throw). Also F to throw.
-- Controller: L2 grab/drop, R2 throw. Mobile: GRAB and THROW buttons.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.GameplayConfig)
local Upgrades = require(ReplicatedStorage.Shared.UpgradeConfig)

local Trash = {}
local player = Players.LocalPlayer
local T, Th = Config.Trash, Config.Throw
local remote, refs, toolbar
local active = false
local heldModel -- the model this player carries (confirmed by the server's HeldBy attribute)
local pending -- grab asked, waiting for the server
local target -- trash under the crosshair
local chargeStart -- os.clock() while the throw input is down

local function trashModelOf(part)
	local m = part
	while m and m.Parent do
		if m.Parent.Name == "Trash" and m.Parent:IsA("Folder") and m:IsA("Model") then return m end
		m = m.Parent
	end
end

local function aim()
	local cam = workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, heldModel }
	return cam, params
end

local function holdPart()
	return heldModel and (heldModel.PrimaryPart or heldModel:FindFirstChildWhichIsA("BasePart", true))
end

local function grabOrDrop()
	if not active then return end
	if heldModel then
		remote:FireServer("drop")
		heldModel = nil
	elseif target then
		pending = target
		toolbar.Select("Hands")
		remote:FireServer("grab", target)
		task.delay(1, function() if pending == target then pending = nil end end)
	end
end

local function throwStart()
	if active and heldModel then chargeStart = os.clock() end
end

local function throwEnd()
	if not chargeStart or not heldModel then chargeStart = nil return end
	local held = os.clock() - chargeStart
	chargeStart = nil
	local charge = 0
	if Th.ChargeThrow and held >= Th.TapTime then
		charge = math.clamp((held - Th.TapTime) / Th.ChargeTime, 0.05, 1)
	end
	remote:FireServer("throw", workspace.CurrentCamera.CFrame.LookVector, charge)
	heldModel = nil
	toolbar.Cooldown("Hands", Th.Cooldown)
end

function Trash.SetActive(on)
	active = on
	if not on then
		heldModel, pending, target, chargeStart = nil, nil, nil, nil
	end
	refs.crosshair.Visible = on
	refs.grabTouch.Visible = on and UserInputService.TouchEnabled
	refs.throwTouch.Visible = false
	refs.charge.Parent.Visible = false
	refs.aimHint.Visible = false
end

function Trash.Holding()
	return heldModel ~= nil
end

local function update()
	if not active then return end
	local cam, params = aim()
	-- confirm / lose the held item from the server's attribute
	if pending and pending.Parent and pending:GetAttribute("HeldBy") == player.UserId then
		heldModel, pending = pending, nil
	end
	if heldModel and (not heldModel.Parent or heldModel:GetAttribute("HeldBy") ~= player.UserId) then
		heldModel, chargeStart = nil, nil
	end
	-- what is under the crosshair
	target = nil
	if not heldModel then
		local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * (T.GrabRange * Upgrades.Value(player, "Grab") / 100 + 2), params)
		local m = hit and trashModelOf(hit.Instance)
		if m and not m:GetAttribute("HeldBy") then target = m end
	end
	-- carry: aim point in front of the camera, stopped just before walls
	local part = holdPart()
	local align = part and part:FindFirstChild("Hold")
	if align then
		local dir = cam.CFrame.LookVector * T.HoldDistance
		local hit = workspace:Raycast(cam.CFrame.Position, dir, params)
		local goal = hit and (hit.Position - dir.Unit * 0.8) or (cam.CFrame.Position + dir)
		local charge = chargeStart and math.clamp((os.clock() - chargeStart - Th.TapTime) / Th.ChargeTime, 0, 1) or 0
		if charge >= 1 then -- full power: the item trembles in your hands
			goal += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.25
		end
		align.Position = goal
	end
	-- HUD
	local charging = chargeStart ~= nil and Th.ChargeThrow and os.clock() - chargeStart >= Th.TapTime
	refs.charge.Parent.Visible = charging
	if charging then
		local c = math.clamp((os.clock() - chargeStart - Th.TapTime) / Th.ChargeTime, 0, 1)
		refs.charge.Size = UDim2.fromScale(c, 1)
		refs.charge.BackgroundColor3 = c >= 1 and refs.colors.red or refs.colors.yellow
	end
	local touch = UserInputService.TouchEnabled
	refs.throwTouch.Visible = heldModel ~= nil and touch
	refs.grabTouch.Text = heldModel and "DROP" or "GRAB"
	refs.aimHint.Visible = (target ~= nil or heldModel ~= nil) and not touch
	refs.aimHint.Text = heldModel and "Click: throw · hold to charge · E: drop" or "E: pick up"
	refs.crosshair.BackgroundColor3 = target and refs.colors.yellow or refs.colors.white
end

function Trash.Init(r, uiRefs, bar)
	remote, refs, toolbar = r, uiRefs, bar
	RunService.RenderStepped:Connect(update)
	ContextActionService:BindAction("TrashGrab", function(_, st)
		if st == Enum.UserInputState.Begin and active then grabOrDrop() return Enum.ContextActionResult.Sink end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonL2)
	ContextActionService:BindAction("TrashThrow", function(_, st)
		if not (active and heldModel) then return Enum.ContextActionResult.Pass end
		if st == Enum.UserInputState.Begin then throwStart() elseif st == Enum.UserInputState.End then throwEnd() end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
	-- left mouse: grab what you aim at (hands slot) or throw what you hold
	UserInputService.InputBegan:Connect(function(i, processed)
		if processed or not active or i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if heldModel then throwStart()
		elseif target and toolbar.Selected() == "Hands" then grabOrDrop() end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then throwEnd() end
	end)
	refs.grabTouch.Activated:Connect(grabOrDrop)
	refs.throwTouch.MouseButton1Down:Connect(throwStart)
	refs.throwTouch.MouseButton1Up:Connect(throwEnd)
	toolbar.SelectedChanged:Connect(function(id)
		if id ~= "Hands" and heldModel then grabOrDrop() end -- picking a tool drops the trash
	end)
end

return Trash
