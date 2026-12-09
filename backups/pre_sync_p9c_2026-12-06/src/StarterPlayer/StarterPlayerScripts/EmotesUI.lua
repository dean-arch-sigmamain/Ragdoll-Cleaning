-- Emotes window (lobby nav rail). Wave is free; the others come with the Extra Emotes pass.
-- The client only asks; CosmeticsService checks the pass and Wobble.client.lua plays the emote.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shop = require(ReplicatedStorage.Shared.MonetizationConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)

local M = {}
local UI, C, R, openShop
local win, row
local profile

function M.Draw()
	if not (win and profile) then return end
	for _, c in ipairs(row:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	for i, e in ipairs(Shop.Emotes) do
		local locked = e.Pass and not (profile.Passes and profile.Passes[e.Pass])
		if locked and not Shop.OnSale("Pass", e.Pass) then continue end -- not on sale: don't show it
		local b = Instance.new("TextButton")
		b.Name = e.Key
		b.Text = ""
		b.AutoButtonColor = false
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(150, 150)
		b.BackgroundColor3 = locked and C.track or C.panel2
		UI.corner(b, 16)
		local s = UI.stroke(b, locked and C.border or C.yellow, 3)
		UI.Text(b, e.Icon, 46, C.ink, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14) })
		UI.Text(b, e.Name, 17, locked and C.muted or C.ink, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 80) })
		UI.Text(b, locked and "🔒 EXTRA EMOTES PASS" or "TAP TO PLAY", 11, locked and C.muted or C.title,
			{ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), Font = Enum.Font.GothamBold })
		local sc = Instance.new("UIScale")
		sc.Parent = b
		b.MouseEnter:Connect(function() sc.Scale = 1.04 s.Thickness = 4 UI.HoverClick() end)
		b.MouseLeave:Connect(function() sc.Scale = 1 s.Thickness = 3 end)
		b.SelectionGained:Connect(function() sc.Scale = 1.04 end)
		b.SelectionLost:Connect(function() sc.Scale = 1 end)
		b.Activated:Connect(function()
			UI.PressClick()
			M.Close()
			if locked then openShop() else R.Cosmetics:FireServer("emote", e.Key) end
		end)
		b.Parent = row
	end
end

function M.Build(gui, ui, remotes, shopOpener)
	UI, C, R, openShop = ui, ui.Colors, remotes, shopOpener
	local body, close
	win, body, close = UI.Window(gui, "Emotes", "EMOTES", 720, 290, 7)
	close.Activated:Connect(function() M.Close() end)
	row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.Parent = body
	UI.list(row, Enum.FillDirection.Horizontal, 16, Enum.HorizontalAlignment.Center)
end

function M.SetProfile(p)
	profile = p
	if win and win.Visible then M.Draw() end
end

function M.Open()
	if not profile then return end
	win.Visible = true
	Sfx.Play("MenuOpen")
	M.Draw()
end

function M.Close()
	if win and win.Visible then
		win.Visible = false
		Sfx.Play("MenuClose")
	end
end

function M.IsOpen()
	return win ~= nil and win.Visible
end

return M
