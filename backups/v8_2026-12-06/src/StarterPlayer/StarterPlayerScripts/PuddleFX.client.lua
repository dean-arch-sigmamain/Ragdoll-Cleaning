-- Smooth puddle cleaning visuals. The server owns the progress (Stain attribute "Dirt" 100..0 and
-- "Cleaned"); every client eases the puddle's size and transparency toward that value each frame,
-- shows a few soap bubbles while it is being mopped, and fades it out when it is done.
-- Purely visual: nothing here can change progress or objectives.
local RunService = game:GetService("RunService")

local puddles = {} -- [part] = { size, shown, bubbles, lastDirt, activeUntil, fade, layers }

-- Extra local-only layers so a puddle reads as a spill, not a sticker: a darker wet edge, a few
-- lobes that break the circle, and two soft highlights. Same seed on every client = same shape.
local function layer(stain, size, color, transp, refl)
	local p = Instance.new("Part")
	p.Name = "PuddleLayer"
	p.Shape = Enum.PartType.Cylinder
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = refl or 0
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = stain
	return { part = p, size = size, transp = transp }
end
local function buildLayers(stain)
	local S = stain.Size -- X = thickness (cylinder axis points up), Y/Z = diameter
	local pos = stain.Position
	local rng = Random.new(math.floor(pos.X * 7 + pos.Z * 13))
	local dark = stain.Color:Lerp(Color3.new(0, 0, 0), 0.22)
	local L = {}
	table.insert(L, { off = Vector3.zero, l = layer(stain, Vector3.new(S.X * 0.6, S.Y * 1.16, S.Z * 1.16), dark, 0.55) })
	for i = 1, 3 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = S.Y * rng:NextNumber(0.38, 0.5)
		local d = S.Y * rng:NextNumber(0.32, 0.5)
		table.insert(L, { off = Vector3.new(0, math.cos(a) * r, math.sin(a) * r), l = layer(stain, Vector3.new(S.X * 0.9, d, d), stain.Color, -1) })
	end
	for i = 1, 2 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = S.Y * rng:NextNumber(0.05, 0.22)
		local d = S.Y * (i == 1 and 0.26 or 0.13)
		table.insert(L, { off = Vector3.new(S.X * 0.3, math.cos(a) * r, math.sin(a) * r), l = layer(stain, Vector3.new(S.X * 0.4, d, d), Color3.new(1, 1, 1), 0.6, 0.3) })
	end
	return L
end
local function placeLayers(stain, p, k, transp)
	for _, e in ipairs(p.layers) do
		local sz = e.l.size
		e.l.part.Size = Vector3.new(sz.X, sz.Y * k, sz.Z * k)
		e.l.part.CFrame = p.cf * CFrame.new(e.off * Vector3.new(1, k, k))
		-- lobes (transp -1) follow the puddle; edges and shines stay softer than it
		e.l.part.Transparency = e.l.transp < 0 and transp or math.max(transp, e.l.transp + (1 - e.l.transp) * (transp - 0.1) / 0.9)
	end
end

local function track(part)
	if puddles[part] or not part:IsA("BasePart") or part.Name ~= "Stain" then return end
	local att = Instance.new("Attachment")
	att.Name = "PuddleFX"
	att.Parent = part
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	e.LightEmission = 0.4
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.05) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(1.5, 3)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
	e.Rate = 0
	e.Parent = att
	local dirt = part:GetAttribute("Dirt") or 100
	part.Reflectance = 0.12 -- a little wet shine (local only)
	puddles[part] = { size = part.Size, transp = part.Transparency, shown = dirt, lastDirt = dirt, activeUntil = 0, bubbles = e,
		layers = buildLayers(part), cf = part.CFrame }
end

local function scan(folder)
	for _, d in ipairs(folder:GetDescendants()) do track(d) end
end
workspace.DescendantAdded:Connect(function(d)
	if d.Name == "Stain" then task.defer(track, d) end
end)
scan(workspace)

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	for part, p in pairs(puddles) do
		if not part.Parent then
			puddles[part] = nil
			continue
		end
		local dirt = part:GetAttribute("Dirt") or 100
		if dirt < p.lastDirt then p.activeUntil = now + 0.3 end
		p.lastDirt = dirt
		if part:GetAttribute("Cleaned") then
			-- final fade: shrink to nothing and go clear, with one sparkle puff
			if not p.fade then
				p.fade = 0
				p.fadeFrom = 0.35 + 0.65 * p.shown / 100 -- continue from what is on screen, no jump
				p.bubbles.Rate = 0
				p.bubbles:Emit(14)
			end
			p.fade = math.min(1, p.fade + dt / 0.5)
			local k = p.fadeFrom * (1 - p.fade)
			part.Size = Vector3.new(p.size.X, p.size.Y * k, p.size.Z * k)
			local t0 = p.transp + (0.75 - p.transp) * (1 - p.shown / 100)
			part.Transparency = t0 + (1 - t0) * p.fade
			placeLayers(part, p, k, part.Transparency)
		else
			p.shown += (dirt - p.shown) * math.min(1, dt * 8) -- ease toward the server's value
			local k = 0.35 + 0.65 * p.shown / 100
			part.Size = Vector3.new(p.size.X, p.size.Y * k, p.size.Z * k)
			part.Transparency = p.transp + (0.75 - p.transp) * (1 - p.shown / 100)
			placeLayers(part, p, k, part.Transparency)
			p.bubbles.Rate = now < p.activeUntil and 18 or 0
		end
	end
end)
