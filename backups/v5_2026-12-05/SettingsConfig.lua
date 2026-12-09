-- Player settings: defaults, allowed values, and one Sanitize used by both server and client,
-- so old saves and bad remote input always end up as a complete, valid table.
local S = {}

S.Spec = {
	Sensitivity = { kind = "number", min = 0, max = 1, default = 0.5 }, -- 0 low, 0.5 medium, 1 high
	Master = { kind = "number", min = 0, max = 1, default = 1 },
	Music = { kind = "number", min = 0, max = 1, default = 0.6 },
	SFX = { kind = "number", min = 0, max = 1, default = 1 },
	DayNight = { kind = "enum", values = { "Day", "Night" }, default = "Day" },
	CameraShake = { kind = "bool", default = true },
	ScreenEffects = { kind = "bool", default = true },
	Vibration = { kind = "bool", default = true },
	RagdollCamRecover = { kind = "bool", default = true },
	Quality = { kind = "enum", values = { "Low", "High" }, default = "High" },
}

function S.Sanitize(t)
	local out = {}
	t = type(t) == "table" and t or {}
	for key, spec in pairs(S.Spec) do
		local v = t[key]
		if spec.kind == "number" then
			out[key] = (type(v) == "number" and v == v) and math.clamp(v, spec.min, spec.max) or spec.default
		elseif spec.kind == "bool" then
			if type(v) == "boolean" then out[key] = v else out[key] = spec.default end
		else
			out[key] = table.find(spec.values, v) and v or spec.default
		end
	end
	return out
end

-- Slider 0..1 to the engine's mouse delta multiplier; 0.5 = 1x (Roblox default feel).
function S.MouseMultiplier(s)
	return 2 ^ ((s - 0.5) * 3)
end

return S
