-- Player settings: defaults, allowed values, and one Sanitize used by both server and client,
-- so old saves and bad remote input always end up as a complete, valid table.
local S = {}

S.Spec = {
	Sensitivity = { kind = "number", min = 0, max = 1, default = 0.5 }, -- 0 low, 0.5 medium, 1 high
	Master = { kind = "number", min = 0, max = 1, default = 1 },
	Music = { kind = "number", min = 0, max = 1, default = 0.6 },
	SFX = { kind = "number", min = 0, max = 1, default = 1 },
	DayNight = { kind = "enum", values = { "Day", "Night" }, default = "Day" },
	-- first-person wobble / camera shake; old saves stored a bool (true = on, false = off)
	CameraShake = { kind = "enum", values = { "Off", "Low", "Medium", "High" }, default = "Medium", legacy = { [true] = "Medium", [false] = "Off" } },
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
			if spec.legacy and spec.legacy[v] ~= nil then v = spec.legacy[v] end
			out[key] = table.find(spec.values, v) and v or spec.default
		end
	end
	return out
end

-- Slider 0..1 to the camera turn multiplier. Phase 6: slower overall; Low 0.25x, Medium 0.65x, High 1.69x.
function S.MouseMultiplier(s)
	return 0.65 * 2.6 ^ ((s - 0.5) * 2)
end

-- Camera shake level to a strength multiplier (Wobble.client.lua).
S.ShakeAmount = { Off = 0, Low = 0.7, Medium = 1.3, High = 2 } -- Phase 6: each level stronger than Phase 5

-- self-check: old bool saves migrate, junk falls back to the default
assert(S.Sanitize({ CameraShake = false }).CameraShake == "Off" and S.Sanitize({ CameraShake = true }).CameraShake == "Medium"
	and S.Sanitize({ CameraShake = "High" }).CameraShake == "High" and S.Sanitize({ CameraShake = 5 }).CameraShake == "Medium")

return S
