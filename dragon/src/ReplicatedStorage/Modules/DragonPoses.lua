-- DragonPoses: procedural animation poses for the dragon rig (pure functions, no instances).
-- A pose maps bone name -> { p = pitch, y = yaw, r = roll, off = Vector3 }.
-- Angles are radians about the dragon's own axes (HumanoidRootPart space):
--   p about +X (right): positive tips a forward-pointing bone up / swings a leg forward.
--   y about +Y (up). r about +Z (backward): positive raises the right wing.
-- both() writes the right-side bone and mirrors it onto the left (y, r and off.X flip).
local Poses = {}
local sin, cos, max, min, pi = math.sin, math.cos, math.max, math.min, math.pi

Poses.Durations = { Roar = 1.6, Hurt = 0.45, Takeoff = 0.9, Land = 0.7, Death = 1.2 }

local function both(P, pattern, v)
	P[pattern:format("R")] = v
	P[pattern:format("L")] = { p = v.p, y = v.y and -v.y, r = v.r and -v.r, off = v.off and v.off * Vector3.new(-1, 1, 1) }
end
local function add(P, name, v)
	local o = P[name] or {}
	P[name] = { p = (o.p or 0) + (v.p or 0), y = (o.y or 0) + (v.y or 0), r = (o.r or 0) + (v.r or 0), off = o.off or v.off }
end

local function foldWings(P)
	both(P, "Wing%s1", { y = -0.55, r = 0.15 })
	both(P, "Wing%s2", { y = -2.3, r = 0.1 })
	both(P, "Wing%s3", { y = 2.1, r = -0.15 })
end

local function tailSway(P, t, amp, speed)
	for i = 1, 4 do P["Tail" .. i] = { y = amp * sin(t * speed - i * 0.7), p = 0.02 * i } end
end

local function gait(P, t, freq, amp, bend)
	local ph = t * freq * 2 * pi
	for _, leg in { { "FrontLegR", 0 }, { "BackLegL", 0 }, { "FrontLegL", pi }, { "BackLegR", pi } } do
		local a = ph + leg[2]
		P[leg[1] .. "1"] = { p = amp * sin(a) }
		P[leg[1] .. "2"] = { p = -bend * max(0, cos(a)) }
		P[leg[1] .. "3"] = { p = 0.4 * bend * max(0, cos(a)) }
	end
	P.Root = { off = Vector3.new(0, 0.25 * math.abs(sin(ph)), 0) }
	return ph
end

local states = {}
function states.Idle(P, t)
	local breathe = sin(t * 1.6)
	P.Chest = { p = 0.03 * breathe }
	P.Neck1 = { p = 0.04 * sin(t * 0.8) }
	P.Neck2 = { y = 0.08 * sin(t * 0.5) }
	P.Head = { y = 0.15 * sin(t * 0.37), p = 0.04 * sin(t * 0.6) }
	P.Jaw = { p = -0.03 - 0.03 * max(0, breathe) }
	P.Root = { off = Vector3.new(0, 0.08 * breathe, 0) }
	tailSway(P, t, 0.15, 0.9)
	foldWings(P)
end
function states.Walk(P, t)
	local ph = gait(P, t, 0.9, 0.45, 0.5)
	P.Neck1 = { p = -0.08 + 0.05 * sin(ph * 2) }
	P.Head = { p = 0.06 - 0.05 * sin(ph * 2) }
	tailSway(P, t, 0.22, 2.8)
	foldWings(P)
end
function states.Run(P, t)
	local ph = gait(P, t, 1.6, 0.75, 0.8)
	P.Neck1 = { p = -0.3 + 0.06 * sin(ph * 2) }
	P.Neck2 = { p = -0.1 }
	P.Head = { p = 0.3 }
	tailSway(P, t, 0.12, 5)
	both(P, "Wing%s1", { y = -0.35, r = 0.3 + 0.1 * sin(ph * 2) })
	both(P, "Wing%s2", { y = -1.6 })
	both(P, "Wing%s3", { y = 1.4 })
end
function states.Fly(P, t, k)
	local w = t * (k.flapRate or 1.1) * 2 * pi
	if k.glide then
		both(P, "Wing%s1", { r = 0.18 + 0.03 * sin(t * 3) })
		both(P, "Wing%s2", { r = 0.05 })
		both(P, "Wing%s3", { r = 0.02 * sin(t * 3 - 1) })
	else
		both(P, "Wing%s1", { r = 0.15 + 0.7 * sin(w), y = 0.1 })
		both(P, "Wing%s2", { r = 0.35 * sin(w - 0.7) })
		both(P, "Wing%s3", { r = 0.3 * sin(w - 1.2) })
		P.Root = { off = Vector3.new(0, -0.4 * sin(w), 0) }
	end
	both(P, "FrontLeg%s1", { p = -1.0 })
	both(P, "FrontLeg%s2", { p = -0.6 })
	both(P, "BackLeg%s1", { p = -1.2 })
	both(P, "BackLeg%s2", { p = 0.5 })
	P.Neck1, P.Neck2, P.Head = { p = -0.45 }, { p = -0.2 }, { p = 0.45 }
	for i = 1, 4 do P["Tail" .. i] = { p = 0.06, y = 0.1 * sin(t * 1.5 - i * 0.6) } end
	local turn = k.turn or 0
	for i = 1, 4 do add(P, "Tail" .. i, { y = -0.18 * turn }) end
	add(P, "Neck1", { y = 0.2 * turn }); add(P, "Head", { y = 0.15 * turn })
end
function states.Death(P, t, k)
	local e = min(1, (k.stateTime or 0) / Poses.Durations.Death); e = 1 - (1 - e) ^ 3
	P.Root = { off = Vector3.new(0, -3 * e, 0), r = 0.12 * e }
	both(P, "FrontLeg%s1", { p = 0.9 * e, r = 0.5 * e })
	both(P, "BackLeg%s1", { p = -0.8 * e, r = 0.4 * e })
	both(P, "FrontLeg%s2", { p = -0.5 * e })
	P.Neck1, P.Neck2, P.Head, P.Jaw = { p = -0.6 * e }, { p = -0.3 * e }, { p = -0.3 * e }, { p = -0.25 * e }
	both(P, "Wing%s1", { r = -0.45 * e, y = -0.3 * e })
	both(P, "Wing%s2", { r = -0.3 * e })
	for i = 1, 4 do P["Tail" .. i] = { p = -0.08 * e } end
end

-- One-shot / held overlays replace only the bones they name.
local overlays = {}
function overlays.Fire(P, u, t)
	P.Neck1, P.Neck2 = { p = -0.35 }, { p = -0.15 }
	P.Head = { p = 0.2 + 0.04 * sin(t * 30), y = 0.03 * sin(t * 23) }
	P.Jaw = { p = -0.6 }
end
function overlays.Roar(P, u, t, flying)
	local f = sin(pi * u) ^ 0.5
	P.Chest = { p = 0.15 * f }
	P.Neck1, P.Neck2 = { p = 0.35 * f }, { p = 0.25 * f }
	P.Head = { p = 0.35 * f + 0.05 * sin(t * 40) * f }
	P.Jaw = { p = -0.9 * f }
	if not flying then
		both(P, "Wing%s1", { r = 0.8 * f, y = -0.55 * (1 - f) })
		both(P, "Wing%s2", { y = -2.3 * (1 - f) })
		both(P, "Wing%s3", { y = 2.1 * (1 - f) })
		P.Root = { off = Vector3.new(0, 1.0 * f, 0) }
	end
end
function overlays.Hurt(P, u)
	local f = sin(pi * u)
	add(P, "Neck1", { y = 0.35 * f }); add(P, "Head", { p = 0.4 * f }); add(P, "Chest", { p = -0.1 * f })
	P.Jaw = { p = -0.3 * f }
end
function overlays.Takeoff(P, u, t)
	local w = u * 2 * pi * 2
	both(P, "Wing%s1", { r = 0.25 + 0.9 * sin(w) })
	both(P, "Wing%s2", { r = 0.4 * sin(w - 0.7) })
	both(P, "Wing%s3", { r = 0.3 * sin(w - 1.2) })
	both(P, "FrontLeg%s1", { p = -0.4 * u }); both(P, "BackLeg%s1", { p = -0.5 * u })
	P.Root = { off = Vector3.new(0, -1.2 * sin(pi * min(1, u * 2)) * (1 - u), 0) }
end
function overlays.Land(P, u)
	local f = 1 - u
	both(P, "Wing%s1", { r = 0.9 * f, y = 0.3 * f })
	both(P, "Wing%s2", { r = 0.2 * f, y = -2.3 * u })
	both(P, "Wing%s3", { y = 2.1 * u })
	both(P, "FrontLeg%s1", { p = 0.4 * f }); both(P, "BackLeg%s1", { p = 0.3 * f })
	P.Root = { off = Vector3.new(0, -1.2 * sin(pi * u), 0) }
end

-- k: { stateTime, turn (-1..1), glide, flapRate, breathing, action, actionU (0..1), hurtU (0..1 or nil) }
function Poses.get(state, t, k)
	local P = {}
	states[state](P, t, k)
	if state == "Death" then return P end
	if k.action and overlays[k.action] and k.actionU and k.actionU <= 1 then
		overlays[k.action](P, k.actionU, t, state == "Fly")
	end
	if k.breathing then overlays.Fire(P, 0, t) end
	if k.hurtU and k.hurtU <= 1 then overlays.Hurt(P, k.hurtU) end
	return P
end

function Poses.SelfTest()
	local n = 0
	for _, s in { "Idle", "Walk", "Run", "Fly", "Death" } do
		for _, a in { false, "Roar", "Takeoff", "Land" } do
			for _, t in { 0, 0.37, 2.9 } do
				local P = Poses.get(s, t, { stateTime = t, turn = 0.5, action = a or nil, actionU = 0.4, breathing = s == "Fly", hurtU = 0.5, glide = t > 1 })
				for name, v in P do
					for _, x in { v.p or 0, v.y or 0, v.r or 0 } do
						assert(x == x and math.abs(x) < 4, ("%s %s bad angle %s"):format(s, name, tostring(x)))
					end
					n += 1
				end
			end
		end
	end
	assert(Poses.get("Fly", 0, {}).WingL1.r == -Poses.get("Fly", 0, {}).WingR1.r, "wing mirror")
	return n
end

return Poses
