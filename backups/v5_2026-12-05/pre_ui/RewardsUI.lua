-- Rewards window: 7-day login calendar + play-time milestones. Times come from the server
-- (NextIn, TimedSeconds); the client only counts down between profile pushes for display.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.RewardConfig)
local Cosmetics = require(ReplicatedStorage.Shared.CosmeticsConfig)
local Sfx = require(ReplicatedStorage.Shared.Sfx)

local M = {}
local UI, C, remotes
local win, days, miles, streakText, dailyBtn, dailyHint, timedBtn, oddsText
local state, stamp = nil, 0 -- last server state and os.clock() when it arrived

local function rewardText(r)
	local parts = {}
	if r.Cosmetic then table.insert(parts, Cosmetics.Items[r.Cosmetic].Name) end
	if r.Crate then table.insert(parts, "Mystery crate") end
	if r.Cash then table.insert(parts, "$" .. r.Cash) end
	if r.XP then table.insert(parts, r.XP .. " XP") end
	return table.concat(parts, " + ")
end

local function rewardIcon(r)
	return r.Cosmetic and "👕" or r.Crate and "🎁" or r.XP and "⭐" or "💵"
end

local function clock(s)
	s = math.max(0, math.floor(s))
	if s >= 3600 then return ("%dh %02dm"):format(s // 3600, s % 3600 // 60) end
	return ("%d:%02d"):format(s // 60, s % 60)
end

-- Live numbers (server value + time since it arrived).
function M.Now()
	if not state then return nil end
	local dt = os.clock() - stamp
	return {
		nextIn = state.NextIn - dt,
		played = state.TimedSeconds + (state.Counting and dt or 0),
	}
end

-- Next unclaimed milestone and how far along it is (for the HUD pill too).
function M.NextMilestone()
	if not state then return nil end
	local m = Config.Timed.Milestones[state.TimedClaimed + 1]
	if not m then return nil end
	local played = M.Now().played
	return m, math.clamp(played / (m.Minutes * 60), 0, 1), m.Minutes * 60 - played
end

function M.HasClaimable()
	if not state then return false end
	local m, p = M.NextMilestone()
	return state.CanClaim or (m ~= nil and p >= 1)
end

local function dayCard(i)
	local r = Config.Daily.Cycle[i]
	local f = Instance.new("Frame")
	f.Name = "Day" .. i
	f.LayoutOrder = i
	f.BackgroundColor3 = C.navyLight
	UI.corner(f, 14)
	f:SetAttribute("Index", i)
	local s = UI.stroke(f, C.navyDeep, 3)
	s.Name = "Edge"
	UI.Text(f, "DAY " .. i, 15, C.grayLight, { Name = "Day", Position = UDim2.fromOffset(10, 8) })
	UI.Text(f, rewardIcon(r), 34, C.white, { Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45) })
	UI.Text(f, rewardText(r), 13, C.white, { Name = "What", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -12, 0, 30), AutomaticSize = Enum.AutomaticSize.None, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Bottom })
	local tag = UI.Text(f, "", 12, C.navyDeep, { Name = "Tag", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8) })
	tag.BackgroundTransparency = 0
	UI.corner(tag, 6)
	UI.pad(tag, 6, 2)
	f.Parent = days
end

local function mileRow(i)
	local m = Config.Timed.Milestones[i]
	local f = Instance.new("Frame")
	f.Name = "Mile" .. i
	f.LayoutOrder = i
	f.Size = UDim2.new(1, 0, 0, 46)
	f.BackgroundColor3 = C.navyLight
	UI.corner(f, 12)
	UI.Text(f, rewardIcon(m.Reward), 24, C.white, { Position = UDim2.fromOffset(12, 9) })
	UI.Text(f, ("%d MIN"):format(m.Minutes), 16, C.yellow, { Position = UDim2.fromOffset(52, 4) })
	UI.Text(f, rewardText(m.Reward), 14, C.white, { Position = UDim2.fromOffset(52, 24), Font = Enum.Font.GothamMedium })
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.new(1, -184, 0, 15)
	holder.Size = UDim2.fromOffset(120, 16)
	holder.Parent = f
	local fill = UI.Bar(holder, 120, C.green)
	fill.Name = "Fill"
	UI.Text(f, "", 14, C.grayLight, { Name = "State", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0) })
	f.Parent = miles
	return fill
end

local fills = {}

local function paint()
	if not (win and state and win.Visible) then return end
	local now = M.Now()
	-- daily: everything below the next index is claimed this cycle
	local claimedUpTo = state.CanClaim and state.NextIndex - 1 or ((state.Streak - 1) % 7 + 1)
	if state.Streak == 0 then claimedUpTo = 0 end
	for _, f in ipairs(days:GetChildren()) do
		local i = f:GetAttribute("Index")
		if i then
			local tag, edge = f.Tag, f.Edge
			if i <= claimedUpTo then
				tag.Text, tag.BackgroundColor3, tag.Visible = "✓", C.green, true
				f.BackgroundColor3, edge.Color = C.navyDeep, C.green
			elseif state.CanClaim and i == state.NextIndex then
				tag.Text, tag.BackgroundColor3, tag.Visible = "TODAY", C.yellow, true
				f.BackgroundColor3, edge.Color = C.navyLight, C.yellow
			else
				tag.Visible = false
				f.BackgroundColor3, edge.Color = C.navyLight, C.navyDeep
			end
		end
	end
	streakText.Text = ("🔥 %d-day streak"):format(state.Streak)
	dailyBtn.Visible = state.CanClaim
	dailyHint.Text = state.CanClaim and "" or ("Next reward in " .. clock(now.nextIn))
	-- timed
	local nextM = state.TimedClaimed + 1
	for i, m in ipairs(Config.Timed.Milestones) do
		local row = miles:FindFirstChild("Mile" .. i)
		local p = math.clamp(now.played / (m.Minutes * 60), 0, 1)
		fills[i].Size = UDim2.fromScale(i <= state.TimedClaimed and 1 or p, 1)
		row.State.Text = i <= state.TimedClaimed and "✓ CLAIMED" or p >= 1 and "READY!" or clock(m.Minutes * 60 - now.played)
		row.State.TextColor3 = i <= state.TimedClaimed and C.green or p >= 1 and C.yellow or C.grayLight
		row.BackgroundColor3 = i == nextM and C.navyLight or C.navyDeep
	end
	local m, p = M.NextMilestone()
	timedBtn.Visible = m ~= nil and p >= 1
	if not state.Counting then
		oddsText.Text = "⏸ Paused: you've been standing still. Move to keep earning!"
	end
end

function M.Build(gui, ui, r)
	UI, C, remotes = ui, ui.Colors, r
	local body, close
	win, body, close = UI.Window(gui, "Rewards", "REWARDS", 960, 560, 7)
	close.Activated:Connect(function() M.Close() end)
	-- daily
	UI.Text(body, "DAILY LOGIN", 20, C.white, { Position = UDim2.fromOffset(0, 0) })
	streakText = UI.Text(body, "", 16, C.yellow, { Position = UDim2.fromOffset(170, 3) })
	days = Instance.new("Frame")
	days.BackgroundTransparency = 1
	days.Position = UDim2.fromOffset(0, 34)
	days.Size = UDim2.new(1, 0, 0, 130)
	days.Parent = body
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(1 / 7, -8, 1, 0)
	gl.CellPadding = UDim2.fromOffset(8, 0)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = days
	for i = 1, #Config.Daily.Cycle do dayCard(i) end
	dailyBtn = UI.Button(body, "CLAIM DAILY", 20, C.green, C.navyDeep, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 174) })
	dailyBtn.Activated:Connect(function() remotes.Rewards:FireServer("daily") end)
	dailyHint = UI.Text(body, "", 16, C.grayLight, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 184), Font = Enum.Font.GothamMedium })
	UI.Text(body, ("Skip a day and your streak is safe; miss %d in a row and it starts over."):format(Config.Daily.GraceDays + 1),
		14, C.gray, { Position = UDim2.fromOffset(0, 186), Font = Enum.Font.GothamMedium })
	-- timed
	UI.Text(body, "PLAY-TIME REWARDS (today)", 20, C.white, { Position = UDim2.fromOffset(0, 236) })
	miles = Instance.new("Frame")
	miles.BackgroundTransparency = 1
	miles.Position = UDim2.fromOffset(0, 268)
	miles.Size = UDim2.new(1, -220, 0, 228)
	miles.Parent = body
	UI.list(miles, Enum.FillDirection.Vertical, 6)
	for i = 1, #Config.Timed.Milestones do fills[i] = mileRow(i) end
	timedBtn = UI.Button(body, "CLAIM", 20, C.green, C.navyDeep, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 268) })
	timedBtn.Activated:Connect(function() remotes.Rewards:FireServer("timed") end)
	-- crate odds, so the free rolls are transparent
	local lines = {}
	for name, pool in pairs(Config.Crates) do
		local total = 0
		for _, e in ipairs(pool) do total += e.Weight end
		local odds = {}
		for _, e in ipairs(pool) do table.insert(odds, ("%s %d%%"):format(Cosmetics.Items[e.Item].Name, math.round(e.Weight / total * 100))) end
		table.insert(lines, name .. " crate: " .. table.concat(odds, ", "))
	end
	table.sort(lines)
	oddsText = UI.Text(body, "", 13, C.gray, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(200, 150),
		AutomaticSize = Enum.AutomaticSize.None, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Bottom, Font = Enum.Font.GothamMedium })
	oddsText:SetAttribute("Odds", "🎁 " .. table.concat(lines, "\n🎁 ") .. "\nDuplicates turn into cash. Standing still for 2 min pauses the clock.")
	oddsText.Text = oddsText:GetAttribute("Odds")
	task.spawn(function()
		while true do
			task.wait(1)
			paint()
		end
	end)
end

function M.SetState(s)
	if not s then return end
	state, stamp = s, os.clock()
	if oddsText and s.Counting then oddsText.Text = oddsText:GetAttribute("Odds") end
	paint()
end

function M.Open()
	if not state then return end
	win.Visible = true
	Sfx.Play("MenuOpen")
	paint()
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
