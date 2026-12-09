-- Lobby hero structures come alive (local only, nothing replicates):
--   Blink      the dispatch terminal's beacon pulses
--   Arrow1..3  floor chevrons light up one after another towards the Start-a-Shift pad
--   Bulb       the kiosk's warm bulbs breathe a little
local RunService = game:GetService("RunService")

local heroes = workspace:WaitForChild("Lobby"):WaitForChild("Heroes", 30)
if not heroes then return end

local fx = {}
for _, p in ipairs(heroes:GetChildren()) do
	local kind = p:GetAttribute("FX")
	if kind then
		fx[#fx + 1] = { part = p, kind = kind, light = p:FindFirstChildOfClass("PointLight") }
	end
end

local t = 0
RunService.Heartbeat:Connect(function(dt)
	t += dt
	for _, f in ipairs(fx) do
		local k = f.kind
		if k == "Blink" then
			local on = (t % 1.2) < 0.6
			f.part.Transparency = on and 0 or 0.55
			if f.light then f.light.Enabled = on end
		elseif k:sub(1, 5) == "Arrow" then
			local i = tonumber(k:sub(6)) or 1
			local phase = (t * 2.2 - (i - 1)) % 3 -- one bright chevron walking towards the pad
			f.part.Transparency = phase < 1 and 0 or 0.65
		elseif k == "Bulb" then
			f.part.Transparency = 0.1 + 0.1 * math.sin(t * 2 + f.part.Position.Z)
		end
	end
end)
